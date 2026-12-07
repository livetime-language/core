CompilerSettings
	// Snapshots (rollback netcode) need the generated serialize_internal/deserialize_internal
	serializeInternal = true
	logSerialize = false
	
enum PlayMode: Stop, Pause, Manipulator, Slide, Play, Record
enum OperatingSystem: Windows, Mac, Linux, Android, iOS
enum IntervalMode: JavaScriptInterval, AnimationFrame
transient dynamic TestFunction
	string name

// graphics.onResize uses the first entry of system.referenceSizes whose forWidthBelow is above the window width (0 while isSmallScreen)
// and, if forPortrait, whose window is portrait (inner width < inner height)
transient class ReferenceSize
	Vector2 referenceSize = {1920, 1080}
	float forWidthBelow = float.maxValue
	bool forPortrait = false
	bool isMobile = false

global transient skipInit unit system
	// Configuration
	public int userCount = 2
	public supportedUserCount = Range 2..4
	public bool showDebugInfo = false
	public bool isLocal = false
	public bool isHeadless = false
	public bool showPlayModeInPageIcon = true
	public IntervalMode intervalMode = JavaScriptInterval
	public bool enableStatusLogging = true
	// Set in app.init, e.g. [{{1080,1920} forPortrait:true isMobile:true}, {}] - no match: graphics.referenceSize and isMobile stay as they are
	public ReferenceSize[] referenceSizes
	
	// Rewind: while any player holds rewindInput, all clients step the world state BACKWARD by
	// rewindFrames frames per tick instead of simulating forward, and on release the game
	// continues forward from the rewound moment (see core.checkRewindMechanic). rewindInput
	// supports every key input.isPressed supports - gamepad buttons (LeftTrigger, A, ...),
	// keyboard keys (ShiftLeft, Space, ...) and mouse buttons/touches (LeftMouseButton, ...) -
	// and the hold rides the input records those keys already produce, so the mechanic adds
	// nothing to the input streams. rewindHistoryFrames bounds how far back a rewind can reach
	// and the memory the history uses (rewindHistoryFrames / rewindFrames snapshot buffers).
	// All four values are compile-time configuration: they feed the deterministic simulation,
	// so every client of a room must run the same values (changing them mid-session desyncs)
	public bool enableRewind = true
	public Input rewindInput = LeftTrigger
	public int rewindFrames = 4
	public int rewindHistoryFrames = 900
	
	// Rollback netcode (default): frames are predicted with the inputs at hand, serialized
	// snapshots pin the last certain state, and late inputs rewind+replay the world. Set to
	// false when the game holds state in external (non-LiveTime) libraries that the serializer
	// cannot snapshot: the engine then runs delay-based LOCKSTEP instead - it only ever steps
	// frames whose inputs are final from every user (core.lockstepCertainInputFrame), so the
	// applied timeline never needs a correction and nothing is ever serialized. Claims advance
	// on the wall clock (see core.onFrame), new records are stamped targetFrame+1, so local
	// input takes effect after ~one-way latency and the world freezes while a peer's claims
	// are missing. Compile-time configuration like the rewind values: every client of a room
	// must run the same value (set it in app.init)
	public bool enableRollback = true
	
	// Info
	public inline js string appName	=> _appName
	public inline js int buildVersion	=> _buildVersion
	
	global visible bool isDebug
	global public bool isOnlineMultiplayer
	global visible bool isMobile

	visible OperatingSystem os
	visible bool isBrowser
	visible bool isNode
	visible bool isSmallScreen
	public bool isStaging
	public bool isEmbedded
	
	// Internal
	internal bool engineStarted
	internal PlayMode playMode
	internal int homeFrame
	internal int homeInterrruptAtOutputIndex
	internal bool fastForward
	internal bool isDrawing
	internal int waitingForInitialData
	internal int receivedInitialData
	internal bool logSerialize
	
	private inline js void initMedia
		if(typeof _constCache != "undefined") _constCache = [null]	// Only declared with serialization (serializeInternal or serializeExternal)
		Colors.init();
		sounds.init();
		media.init();
		_global.fonts?.init();
		
	// Headless tests: drain node's microtask queue so pending awaits resume between simulated frames,
	// like the browser event loop does between animation frames. process._tickCallback is internal but
	// stable node API; if it ever disappears this becomes a no-op and awaits only resume at process end
	internal js void resumePendingAwaits
		if(typeof process != "undefined" && process._tickCallback) process._tickCallback()

	private js void initPlatform: bool isHeadless = false, bool isEmbedded = false
		if(isHeadless) {
			// In headless mode (node.js), there is no window object. Alias it to globalThis so that
			// guarded accesses like window.location?.href work without throwing
			if(typeof window == "undefined") globalThis.window = globalThis
			// An async error that no caller awaits would die silently as an unhandled rejection:
			// count it as an error of the currently running test (resumePendingAwaits resumes awaits
			// inside core.tick, so the rejection surfaces while its test is still running)
			process.on("unhandledRejection", error => core.onError(error instanceof Error ? error : new Error(String(error))))
			// Node's built-in localStorage warns without --localstorage-file, so we use a simple in-memory storage
			for(let name of ["localStorage", "sessionStorage"]) {
				let map = new Map
				Object.defineProperty(globalThis, name, {configurable:true, value:{
					getItem: key => map.has(key) ? map.get(key) : null,
					setItem: (key, value) => map.set(key, String(value)),
					removeItem: key => map.delete(key),
					clear: () => map.clear(),
				}})
			}
		}
		// Polyfill
		if(!String.prototype.replaceAll) {
			String.prototype.replaceAll = function(a, b) { return this.split(a).join(b); }
		}
		Object.prototype.toString = function() { return JSON.stringify(this) }
		statistics.init();
		IndexedDB?.init();
		PlainDate.init();
		system.init();
		system.isHeadless = isHeadless || false;
		system.isEmbedded = isEmbedded || false;
		graphics.init();
		math.init();
		core.init();
		input.init();
		gizmo.init();
		Loca.init();
		ServerNetwork.init();
		PeerNetwork.init();
		if(typeof(pocketBase) != "undefined") pocketBase.init();
		system.isMobile = false;
		system.isBrowser = !isHeadless && !window.require;
		system.isNode = typeof(process) != "undefined" && process.versions.node
		system.logSerialize = false
		let platform = navigator.platform
		system.os = platform.startsWith("Win") ? 0 : platform.startsWith("Mac") ? 1 : 2
		if(/(android|bb\d+|meego).+mobile|avantgo|bada\/|blackberry|blazer|compal|elaine|fennec|hiptop|iemobile|ip(hone|od)|ipad|iris|kindle|Android|Silk|lge |maemo|midp|mmp|netfront|opera m(ob|in)i|palm( os)?|phone|p(ixi|re)\/|plucker|pocket|psp|series(4|6)0|symbian|treo|up\.(browser|link)|vodafone|wap|windows (ce|phone)|xda|xiino/i.test(navigator.userAgent) 
			|| /1207|6310|6590|3gso|4thp|50[1-6]i|770s|802s|a wa|abac|ac(er|oo|s\-)|ai(ko|rn)|al(av|ca|co)|amoi|an(ex|ny|yw)|aptu|ar(ch|go)|as(te|us)|attw|au(di|\-m|r |s )|avan|be(ck|ll|nq)|bi(lb|rd)|bl(ac|az)|br(e|v)w|bumb|bw\-(n|u)|c55\/|capi|ccwa|cdm\-|cell|chtm|cldc|cmd\-|co(mp|nd)|craw|da(it|ll|ng)|dbte|dc\-s|devi|dica|dmob|do(c|p)o|ds(12|\-d)|el(49|ai)|em(l2|ul)|er(ic|k0)|esl8|ez([4-7]0|os|wa|ze)|fetc|fly(\-|_)|g1 u|g560|gene|gf\-5|g\-mo|go(\.w|od)|gr(ad|un)|haie|hcit|hd\-(m|p|t)|hei\-|hi(pt|ta)|hp( i|ip)|hs\-c|ht(c(\-| |_|a|g|p|s|t)|tp)|hu(aw|tc)|i\-(20|go|ma)|i230|iac( |\-|\/)|ibro|idea|ig01|ikom|im1k|inno|ipaq|iris|ja(t|v)a|jbro|jemu|jigs|kddi|keji|kgt( |\/)|klon|kpt |kwc\-|kyo(c|k)|le(no|xi)|lg( g|\/(k|l|u)|50|54|\-[a-w])|libw|lynx|m1\-w|m3ga|m50\/|ma(te|ui|xo)|mc(01|21|ca)|m\-cr|me(rc|ri)|mi(o8|oa|ts)|mmef|mo(01|02|bi|de|do|t(\-| |o|v)|zz)|mt(50|p1|v )|mwbp|mywa|n10[0-2]|n20[2-3]|n30(0|2)|n50(0|2|5)|n7(0(0|1)|10)|ne((c|m)\-|on|tf|wf|wg|wt)|nok(6|i)|nzph|o2im|op(ti|wv)|oran|owg1|p800|pan(a|d|t)|pdxg|pg(13|\-([1-8]|c))|phil|pire|pl(ay|uc)|pn\-2|po(ck|rt|se)|prox|psio|pt\-g|qa\-a|qc(07|12|21|32|60|\-[2-7]|i\-)|qtek|r380|r600|raks|rim9|ro(ve|zo)|s55\/|sa(ge|ma|mm|ms|ny|va)|sc(01|h\-|oo|p\-)|sdk\/|se(c(\-|0|1)|47|mc|nd|ri)|sgh\-|shar|sie(\-|m)|sk\-0|sl(45|id)|sm(al|ar|b3|it|t5)|so(ft|ny)|sp(01|h\-|v\-|v )|sy(01|mb)|t2(18|50)|t6(00|10|18)|ta(gt|lk)|tcl\-|tdg\-|tel(i|m)|tim\-|t\-mo|to(pl|sh)|ts(70|m\-|m3|m5)|tx\-9|up(\.b|g1|si)|utst|v400|v750|veri|vi(rg|te)|vk(40|5[0-3]|\-v)|vm40|voda|vulc|vx(52|53|60|61|70|80|81|83|85|98)|w3c(\-| )|webc|whit|wi(g |nc|nw)|wmlb|wonu|x700|yas\-|your|zeto|zte\-/i.test(navigator.userAgent.substr(0,4))) { 
			system.isMobile = true;
		}
		if(!isHeadless && !isEmbedded) {
			// An app that doesn't run (Stop, Pause, Manipulator, Slide) shows the same moment again at the new size: a tick would advance it
			window.onresize = e => {
				graphics.onResize();
				if(system.playMode > 3 || !system.engineStarted) return
				if(system.runningTestName) core.runTest(system.runningTestFunction(), -1, core.frame - 1, core.interrruptAtOutputIndex)
				else core.goToFrame(core.frame - 1, core.interrruptAtOutputIndex, false)
			}
		}
			
	private async inline js void initBackend
		if(typeof(backend) != "undefined") await backend.connect2()

	// This is called when the application starts for the first time
	// The application is edited and run by an IDE (in vscode or a web browser) with debug, or if the page defines _sendToEditor (hasEditor).
	// After that start reads isDebug
	private start: bool debug = false
	               bool isEmbedded = false	// The application is embedded in a web worker of the web based IDE
		try
			system.log "system.start"
			let now = PlainDate.preciseTime
			this.referenceSizes = []

			initMedia
			initPlatform isHeadless:false, isEmbedded
			isDebug = debug or hasEditor
			app??.init()
			this.engineStarted = false
			this.homeFrame = 0
			this.homeInterrruptAtOutputIndex = -1
			if backend?? then await backend??.connect2()
			statistics.startTime = now
			showDebugInfo = getLocalStorageObject("showDebugInfo") == "true"
			isSmallScreen = getLocalStorageObject("smallScreen") == "true"
		
			// isMobile = true
			// await graphics.setup {referenceSizeX, referenceSizeY}
			// await graphics.setup isMobile ? new Vector2(960, 540) : new Vector2(1920, 1080)
			graphics.setup
			graphics.onResize
			playMode = Stop
			let path = url.getUntil("?").split("/")
			let gameId = path[3]
			let roomId = path[4]
			
			// If the roomId "staging", "latest" switch to staging mode (no audio, no fullscreen)
			isStaging = isDebug or roomId == "staging" or roomId == "latest"
				
			// For testing, support joining a room with a given userId using the format /gameId/{roomId}u{userId}
			// because starting the app in two browser tabs overwrites the userId in the local storage
			let userId = -1
			if roomId
				let dashIndex = roomId.indexOf("x")
				if dashIndex != -1 then	isStaging = true;
				else	dashIndex = roomId.indexOf("u")
				
				if dashIndex != -1
					userId = cast roomId.substring(dashIndex+1)
					roomId = roomId.substring(0,dashIndex)
				
			if app??.preload then await app??.preload()
			media.openMedia
				try
					this.engineStarted = true
					statistics.loadTime = PlainDate.preciseTime - statistics.startTime
					if not isEmbedded then startInterval
					// A localhost page with an explicit room in the URL is online multiplayer too:
					// the Go signaling server serves the page locally for development and testing
					isOnlineMultiplayer = not (isDebug or isLocal or roomId == "local" or url.startsWith("file") or ((hostname == "localhost" or hostname == "127.0.0.1") and not roomId))
					if isOnlineMultiplayer	core.join gameId, roomId, userId
					else	core.startLocal
					
					// If we are debugging, the app should show the first frame but not run yet
					// Only in release mode the app should start running and record the input event stream
					if !isDebug then record
					
					// Tell the editor that we can call "replay" when the code changes
					// If we didn't reach this point, we call "start" again when the code changes
					sendToEditor {type:"startupComplete"}
						
				catch
					core.onError .
				finally 
					updatePageIconAndTitle
		catch
			core.onError .
			updatePageIconAndTitle
		
	// The test that runs in the app until Stop (runTest): its class, a dot and its function's name. Each run looks its function up, so
	// after a code change the new code of the test runs
	string runningTestName = ""

	// The function of runningTestName: the class ends at the first dot (the name of a test may contain dots), without one it is of tests
	dynamic runningTestFunction
		int dot = runningTestName.indexOf(".")
		return dot >= 0 ? global[runningTestName.substring(0 to dot)][runningTestName.substring(dot + 1)] : global["tests"][runningTestName]

	private runTest: string testFunctionName, int id
		playMode = Pause
		runningTestName = testFunctionName or "main"
		core.output.clear
		core.runTest runningTestFunction, id

	private runHeadlessTests: TestFunction[] testFunctions
		try
			initMedia
			initPlatform isHeadless:true
			app??.init()
			isDebug = isStaging = false
			playMode = Pause
			core.output = []
			int passedTests, failedTests
			for testFunctions as f
				system.log f.name
				core.runTest testFunction:f.func
				// Settle the test's leftover async work (pending saves, rejections) before judging it,
				// so nothing leaks into the next test or the end of the process
				resumePendingAwaits
				if core.errorCount > 0
					failedTests++
					system.log "FAILED with {core.errorCount} {core.errorCount == 1 ? "error" : "errors"}\n"
				else
					passedTests++
					system.log "PASSED\n"

			system.log "{passedTests} {passedTests == 1 ? "test" : "tests"} passed"
			system.log "{failedTests} {failedTests == 1 ? "test" : "tests"} failed"
			return core.output
		catch
			system.logError .
			return [.stack]
			
	// This is called after every code change to replay all inputs with the new code
	internal async replay: bool updateMedia
		system.log "system.replay"
		if runningTestName
			core.runTest runningTestFunction, targetFrame:core.frame-1, interrruptAtOutputIndex:core.interrruptAtOutputIndex
		else
			core.goToFrame core.frame-1, core.interrruptAtOutputIndex, codeChanged:true

	private async home
		goToFrame homeFrame, homeInterrruptAtOutputIndex

	private async clearHomeAndGoToEnd
		homeFrame = 0
		homeInterrruptAtOutputIndex = -1
		goToFrame core.frames-1, interrruptAtOutputIndex:-1

	// This is called when clicking on an event stream item
	goToFrame: int targetFrame, int interrruptAtOutputIndex, bool saveHome = false
		if playMode != Pause
			playMode = Pause
			updatePageIconAndTitle
		if saveHome
			homeFrame = targetFrame
			homeInterrruptAtOutputIndex = interrruptAtOutputIndex
		if runningTestName
			core.runTest runningTestFunction, targetFrame, interrruptAtOutputIndex
		else
			core.goToFrame targetFrame, interrruptAtOutputIndex, codeChanged:false
			
	object interval
	private js void startInterval
		if(system.interval) clearInterval(system.interval)
		if(window.tick) return
			
		if(system.intervalMode == 0) {
			system.interval = setInterval(() => system.tick(), 1000/core.ticksPerSecond)
		} else {
			window.tick = function() {
				system.tick();
				window.requestAnimationFrame(window.tick);
			}
			window.tick();
		}

	
	// This is called every animation frame
	private tick
		if playMode == Play or playMode == Record or waitingForInitialData
			core.onFrame
				
	private startManipulator:PlayMode playMode
		this.playMode = playMode
		gizmo.clear
		updatePageIconAndTitle
		replay updateMedia:false
	
	internal stop
		playMode = Stop
		gizmo.clear
		runningTestName = ""
		// Its frames are gone
		homeFrame = 0
		homeInterrruptAtOutputIndex = -1
		updatePageIconAndTitle
		try
			core.stop
		catch
			core.onError .

	internal pause
		playMode = Pause
		gizmo.clear
		updatePageIconAndTitle
		core.sendOutputToEditor
		sounds.stop

	internal record
		core.adjustStartTimeIfNeeded
		playMode = Record
		gizmo.clear
		updatePageIconAndTitle
		core.record

	internal play
		gizmo.clear
		goToFrame core.frame-1, interrruptAtOutputIndex:-1, saveHome:false
		core.adjustStartTimeIfNeeded
		playMode = Play
		updatePageIconAndTitle

	internal togglePlay
		if playMode == Play or playMode == Record then	pause
		else	play
	
	internal switchToPlayer(int index)
		core.switchToPlayer(input.players[index]);
		if playMode == Pause or playMode == Stop then core.step fastForward:false draw:true
		
	internal js void sendWatch: int frame, string text, int location, string file
		_sendToEditor({type:"watch", frame, text, location, file})
	
	internal js void sendClearTimeline:
		_sendToEditor({type:"clearTimeline"})
	
	inline js void sendToEditor: dynamic message
		if(system.isDebug) _sendToEditor(message)
		
	internal inline js void sendStringToEditor: string message
		if(system.isDebug) _sendStringToEditor(message)
	
	private void toggleDebugInfo
		showDebugInfo = !showDebugInfo;
		setLocalStorageObject("showDebugInfo", showDebugInfo ? "true" : "false")
		graphics.updateBaseMatrix
		
	private void toggleSmallScreen
		isSmallScreen = !isSmallScreen;
		print isSmallScreen
		setLocalStorageObject("smallScreen", isSmallScreen ? "true" : "false")
		graphics.onResize
		
	js string generateObjectId
		var result = (Date.now() / 1000 | 0).toString(16)
		for(let i=0; i<16; i++)
			result += (Math.random() * 16 | 0).toString(16)
		return result.toLowerCase()
		
	js object stack
		try      { _ }
		catch(e) { return e.stack }
		
	inline js string getHostnameFromUrl: string url
		new URL(url).hostname

	js void navigate: string url
		window.location.href = url

	// Defined by the dev server page (live value) and the web IDE's worker shims (true); other
	// editor hosts like the vscode webview don't define it but are connected by construction
	inline js bool isConnectedToEditor => (typeof globalThis._isConnectedToEditor == "undefined" ? true : globalThis._isConnectedToEditor)

	// An editor runs the app: the page defined _sendToEditor before the app's code (the dev page of the LiveTime extension, the
	// Application panel of an IDE), so system.start starts in debug
	inline js bool hasEditor => typeof _sendToEditor == "function"


	const string[PlayMode] iconForPlayMode = {
		Stop:	"⏹"
		Pause:	"⏸"
		Play:	"▶"
		Record:	"⏺"
		Manipulator:	"✥"
		Slide:	"⏭"
	}

	internal updatePageIconAndTitle
		if not isDebug then return
		let playerName = input.localPlayer?.toString or ""

		if showPlayModeInPageIcon
			setPageTitle "{playerName}"
			switch
				not isConnectedToEditor	then setPageIcon "/_dev/NotConnected.png"
				playMode == Stop	then setPageIcon "/_dev/Stop.png"
				playMode == Pause	then setPageIcon "/_dev/Pause.png"
				playMode == Play	then setPageIcon "/_dev/Play.png"
				playMode == Record 	then setPageIcon "/_dev/Record.png"
				playMode == Manipulator	then setPageIcon "/_dev/Manipulator.png"
				playMode == Slide	then setPageIcon "/_dev/Slide.png";
		else
			setPageTitle "{iconForPlayMode[playMode]} | {playerName}"
	
	js void setPageTitle: string title
		document.title = title;

	js void setPageIcon: string iconUrl
		console.log("Setting page icon to " + iconUrl)
		var link = document.querySelector("link[rel~='icon']");
		if (!link) {
			link = document.createElement('link');
			link.rel = 'icon';
			document.head.appendChild(link);
		}
		link.href = iconUrl;
		


// In LiveTime, the term "time" always means the number of milliseconds since 1 January 1970
skipInit static class Time
	// The number of milliseconds elapsed since 1 January 1970
	importance:5 float now
	
	// The wall clock time in milliseconds since 1 January 1970. Be careful: Do not use when you need network synchronization or deterministic replay.
	internal static inline js float realtime => Date.now()
	
	// The total amount of ticks passed since the app started (by default, there are 30 ticks per second).
	// Counted along the SURVIVING timeline (the rewind playhead), like Time.now: without rewinds this
	// equals the frame counter, and after a shared rewind (system.rewindInput) it continues from the
	// rewound moment - so a run that was rewound away and replayed behaves identically to the first
	// one. Engine code that needs a per-step identity must use core.frame instead (a playhead value
	// recurs after a rewind, a frame number never does)
	static importance:5 inline js int ticks => input.rewindPlayhead
