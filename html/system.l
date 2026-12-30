CompilerSettings
	serializeInternal = false
	serializeExternal = false
	sourceCodeLocation = true
	clone = true
	
// html.resize uses the first entry of system.referenceSizes whose forWidthBelow is above the window width (0 while isMobile is toggled on)
// and, if forPortrait, whose window is portrait (inner width < inner height)
class ReferenceSize
	float referenceWidth = 1920
	float forWidthBelow = float.maxValue
	bool forPortrait = false
	bool isMobile = false
	
enum TickMode: Interval, AnimationFrame
	
global transient skipInit unit system
	public ticksPerSecond = 0
	public TickMode tickMode = Interval
	public resetWhenCodeChanged = false	// Whether a replay (new code) empties the page first. Without it the draw updates the elements that are there, so images and filters don't load again and CSS animations go on
		
	Vector2 size, nativeSize
	float scale
	float debugScale = 1
	ReferenceSize[] referenceSizes
	
	// Info
	public inline js string appName	=> _appName
	public inline js int buildVersion	=> _buildVersion

	// Environment
	bool isDebug
	bool isInitialized	// Whether the app's variables have their initial values (initAll): refresh draws only then, not on events (a resize) while start awaits the font
	global bool isMobile
	bool isElectron
	bool isWebview	// An Electron page in a webview of another app (e.g. an app tested in an app's browser): the window and its menu belong to that app
	string os

	// The window of the Desktop app (Electron, not a webview)
	bool hasNativeTitleBar = true	// Whether the system gave the window its title bar (full screen hides it, isFullScreen). Without it (titleBarStyle "hidden" or "hiddenInset" of boot.js) the page draws it (html.titleBar)
	// Windows and Linux: whether the window opens with the system's title bar and menu bar instead of the page's (html.titleBar). boot.js
	// creates the window with it: after a change, saveWindowOptions and restart (askToRestart)
	bool opensWithNativeTitleBar
	bool isFullScreen	// Read when the window's size changes (html.resize), as is isMaximized
	bool isMaximized
	public inline js bool primaryPointerIsTouch() matchMedia("(pointer: coarse)").matches	// A finger on a touch screen, where focusing a text field brings up the onscreen keyboard
	
	// Location
	public inline js string url	=> location.href
	public inline js string host	=> location.host
	public inline js string origin	=> location.origin
	public inline js string locationHash	=> location.hash
	public inline js string urlParameter(string name) (new URLSearchParams(location.search).get(name) ?? "")	// The value of a parameter of the page's url ("?email=…"), "" without it
	public inline js string basePath	=> _basePath
	public inline js string referrer	=> document.referrer
	public inline js string protocolAndHost() (window.location?.host && !system.isDebug ? location.origin : "http://localhost")
	// An editor runs the app: the page defined _sendToEditor before the app's code (the dev page of the LiveTime extension, the
	// Application panel of an IDE), so system.start starts in debug
	inline js bool hasEditor => typeof _sendToEditor == "function"
	public inline js dynamic networkInformation() navigator.connection
	public inline js void reload() location.reload(/*forceReload=*/true)

	// Encode
	public inline js string encodeURIComponent(string value) encodeURIComponent(value)
	public inline js string decodeURIComponent(string value) decodeURIComponent(value)

	private inline js void initMedia
		this.isElectron = !!window?.process?.versions?.electron
		try { this.isWebview = this.isElectron && require('@electron/remote').getCurrentWebContents().getType() == 'webview' } catch {}
		// How boot.js created the window, and how it creates it at the next start. A boot.js that doesn't tell it: a window whose frame is
		// higher than its content has the system's title bar (not on Windows when maximized: the frame reaches beyond the screen there)
		if(this.isElectron && !this.isWebview) {
			const remote = require('@electron/remote'), win = remote.getCurrentWindow()
			this.hasNativeTitleBar = remote.getGlobal('windowHasNativeTitleBar') ?? win.getBounds().height != win.getContentBounds().height
			this.opensWithNativeTitleBar = !!remote.getGlobal('windowOptions')?.nativeTitleBar
		}
		
		// Detect the operating system
		const ua = navigator.userAgent;
		switch (true) {
			case /Android/i.test(ua):             this.os = "Android"; break;
			case /iPhone|iPad|iPod/i.test(ua):    this.os = "iOS";     break;
			case /Windows/i.test(ua):             this.os = "Windows"; break;
			case /Mac OS X|Macintosh/i.test(ua):  this.os = "macOS";   break;
			case /Linux/i.test(ua):               this.os = "Linux";   break;
			default:                              this.os = "Unknown";
		}
		
		// Polyfill
		if(!String.prototype.replaceAll) {
			String.prototype.replaceAll = function(a, b) { return this.split(a).join(b); }
		}
		
		IndexedDB.stores = []
		audio.init();
		media.init();
		PlainDate.init();
		html.init();
		app.init?.()

	inline js float startTime => _startTime
			
	// The app is edited and run by an IDE with isDebug, or if the page defines _sendToEditor (hasEditor)
	async start: bool isDebug
		try
			this.isDebug = isDebug or hasEditor
			// print Time.preciseTime - startTime
			restoreDefaultSettings
			initMedia

			await loadFont "OpenSans.woff2"
			try
				html.reset
				initAll
				html.resize
				app.start??()
				refresh

				// Do we sill need this? In which case would it prevent "unwanted scrolling"?
				// We need to call resize again after the first refresh to prevent unwanted scrolling
				// html.resize

				startTickInterval
				sendToEditor {type:"startupComplete"}
			finally
				sendFinished
				updatePageIconAndTitle
		finally 
			sendFinished
			updatePageIconAndTitle
		
	// Load a font file as a css font family. Text that is shown before the font is loaded uses the next font of its font family list
	// until then, so await the call if the first text needs the font. With a unicodeRange (CSS syntax: "U+F8D0-F8FF"), the font only draws
	// those characters, the others are drawn by the next font of the list, even if the font has them. Calling it again (a replay) gets the
	// face of the first call: the page neither downloads the font again nor collects faces
	// Example:
	//     system.loadFont "media/Inter.woff2", family:"Inter"
	//     div "Hello", fontFamily:"Inter, sans-serif"
	js async void loadFont: string file, string family = "OpenSans", string unicodeRange = "U+0-10FFFF"
		const key = family + "|" + file + "|" + unicodeRange
		window._loadedFonts ??= new Map
		let font = window._loadedFonts.get(key)
		if(!font || font.status == "error" || !document.fonts.has(font)) {
			font = new FontFace(family, `url("${_basePath}${file}")`, {display:"swap", unicodeRange});
			document.fonts.add(font);
			window._loadedFonts.set(key, font)
		}
		await font.load();
		
	js void initAll
		if(window.reset_state != undefined) reset_state()
		init()
		this.isInitialized = true
		
	// Starts the app again in the same page (its editor sends it after new code). app.onBeforeReplay ends what the last start began, e.g.
	// processes: then the statics are new, and new code has replaced the classes (static classes keep their fields until then). The page's
	// elements stay unless resetWhenCodeChanged: the editor gives the moves of the code since the page's last code (html.moveSourceLocations)
	async replay: dynamic[] codeMoves = null
		try
			app.onBeforeReplay??()
			sendStringToEditor "start"
			if resetWhenCodeChanged then html.reset
			else
				html.clearGlobalEventHandlers
				if codeMoves then html.moveSourceLocations codeMoves
			restoreDefaultSettings
			initMedia
			initAll
			html.resize
			app.start??()
			refresh
		catch
			onError .
		finally
			sendFinished

	// Before app.init sets them, also before a replay: a setting the new code no longer sets gets its default
	private restoreDefaultSettings
		referenceSizes = [{500 forWidthBelow:1000 isMobile:true}]
		ticksPerSecond = 0
		tickMode = Interval
		resetWhenCodeChanged = false

	inline js void resetStateIndex
		if(window.reset_state_index != undefined) reset_state_index()
		
	stop
		html.reset
		replay
		
	private js void tick
		if(app.tick) app.tick()
		Time.ticks++
		
	private js void startTickInterval
		if(window._tickInterval) {
			clearInterval(window._tickInterval)
		}
		if(system.ticksPerSecond) {
			if(system.tickMode == 0) {
				window._tickInterval = setInterval(() => system.tick(), 1000/system.ticksPerSecond)
			} else {
				window.tick = function() {
					system.tick();
					window.requestAnimationFrame(window.tick);
				}
				window.tick();
			}
		}

	onError: Error error
		system.logError error
		sendStringToEditor("exception|{(error?.stack or "{error}").replaceAll("\n", "\\n")}||0")

	internal inline js void sendToEditor: dynamic message
		if(system.isDebug) _sendToEditor(message)
		
	internal inline js void sendStringToEditor: string message
		if(system.isDebug) _sendStringToEditor(message)	
		
	private inline js void sendFinished
		console.log("[app] ----- Finished -----")
		if(system.isDebug) _sendToEditor({type:"finished"})
		
	js string generateObjectId
		const timestamp = Math.floor(new Date().getTime() / 1000).toString(16);
		const machineIdentifier = Math.floor(Math.random() * 0xFFFFFF).toString(16).padStart(6, '0');
		const processIdentifier = Math.floor(Math.random() * 0xFFFF).toString(16).padStart(4, '0');
		const counter = Math.floor(Math.random() * 0xFFFFFF).toString(16).padStart(6, '0');
		return (timestamp + machineIdentifier + processIdentifier + counter).toLowerCase();
		
	toggleSmallScreen
		isMobile = !isMobile;
		setLocalStorageString("isMobile", isMobile ? "true" : "false")
		html.resize
		refresh

	inline js void setLocalStorageString: string key, string value
		localStorage.setItem(key, value)
		
	inline js string getLocalStorageString: string key
		(localStorage.getItem(key) || "")
		
	inline js void setLocalStorageObject: string key, dynamic value
		localStorage.setItem(key, JSON.stringify(value))
		
	js dynamic getLocalStorageObject: string key
		                              dynamic defaultValue = null
		let str = localStorage.getItem(key)
		return str ? JSON.parse(str) : defaultValue

	js void removeLocalStorageItem: string key
		localStorage.removeItem(key)
			
	inline js void openLink: string url
		window.open(url)
		
	inline js void redirect: string url
		location.href = url
		
	inline js void copyToClipboard: string text
		navigator.clipboard.writeText(text)

	// The text of the clipboard. Browsers ask the user for permission (or to confirm each read)
	js async string readClipboard
		return await navigator.clipboard.readText()

	// Runs an editing command of the browser where the focus is: undo, redo, cut, copy, paste, delete or selectAll. In Electron on the
	// focused web contents (also a webview or the developer tools), like the roles of a native menu. Browsers can't paste this way
	js void runEditingCommand: string command
		if(!system.isElectron) return void document.execCommand(command)
		const remote = require('@electron/remote')
		const contents = remote.webContents.getFocusedWebContents() || remote.getCurrentWebContents()
		contents[command]?.()

	global inline js int delay: float time // The delay in milliseconds
		                        void() do
		setTimeout(do, time)
		
	global inline js async void delay: float time // The delay in milliseconds
		new Promise(resolve => setTimeout(resolve, time))
		
	global inline js int clearDelay: int handle
		clearTimeout(handle)
		
	// Call a function before the browser paints the next frame
	global inline js int nextFrame: void() do
		requestAnimationFrame(do)
		
	// Call a function when the page is about to be closed or reloaded
	inline js void onBeforeUnload: void() do
		window.addEventListener("beforeunload", do)
		
	// Call a function when web fonts finished loading, e.g. to measure text again
	inline js void onFontsLoaded: void() do
		document.fonts.addEventListener("loadingdone", do)
		
	// Open a url in the browser (also from the desktop app)
	js void openInBrowser: string url
		if(system.isElectron) require("electron").shell.openExternal(url)
		else window.open(url, "_blank")
		
	// Shows a file or folder selected in the file manager of the system (Finder, File Explorer). Electron only. File Explorer needs "\"
	js void showItemInFolder: string path
		require("electron").shell.showItemInFolder(require("path").normalize(path))

	// Opens a file with the application the system registered for its type, a folder in its file manager, like a double click in Finder or
	// File Explorer. Throws if the system can't open it. Electron only
	js async void openWithDefaultApplication: string path
		const error = await require("electron").shell.openPath(path)
		if(error) throw new Error(error)

	inline js void onBlur: void() do
		window.onblur = do

	// Whether the document has the focus. It doesn't while another window or app has it, also while an element loses the focus for this reason
	inline js bool hasFocus() document.hasFocus()
		
	inline js void onFocus: void() do
		window.onfocus = do
		
	global inline js int interval: float time // The interval in milliseconds
		                           void() do
		setInterval(do, time)
		
	global inline js int clearInterval: int handle
		clearInterval(handle)
		
	js object stack
		try { _ }
		catch(e) { return e.stack.split("\n").slice(2).join("\n") }
		
	inline js void pushState: string url
		                      object state = null
		history.pushState(state, "", url);
		
	inline js void replaceState: string url
		                         object state = null
		history.replaceState(state, "", url);
		
	global js void onPopState: void() do
		window.onpopstate = $do
		
	global js void onPaste: void(DateTransfer data) do
		document.onpaste = e => do(e.clipboardData)
		
	inline js void blur() document.activeElement.blur()
	
	// Sets the native menu of the window (macOS: of the application). Not in a webview: it would replace the menu of the app that shows it
	js void setMenu: MenuItem[] menuTemplate
		if(!system.isElectron || system.isWebview || !document.hasFocus()) return;
		const remote = require('@electron/remote');
		if (process.platform == 'darwin') {
			menuTemplate.unshift({
				label: "",
				submenu: [
					{role: 'about'},
					{type: 'separator'},
					{role: 'hide'},
					{role: 'hideothers'},
					{role: 'unhide'},
					{type: 'separator'},
					{role: 'quit'},
				]
			})
			let menu = remote.Menu.buildFromTemplate(menuTemplate)
			remote.Menu.setApplicationMenu(menu)
		} else {
			let menu = remote.Menu.buildFromTemplate(menuTemplate)
			remote.getCurrentWindow().setMenu(menu)
		}
		
	js async Vector2 getCurrentLocation: enableHighAccuracy = true
		                                 maximumAge = 5000
		                                 timeout = 3000
		return new Promise((resolve, reject) => {
			navigator.geolocation.getCurrentPosition(pos => {
				resolve(new Vector2(pos.coords.longitude, pos.coords.latitude, "geo"))
			}, error => {
				reject(error)
			}, {maximumAge, timeout, enableHighAccuracy})
		})
		
	js async void onDeviceOrientation: void(Angle angle) do
		                               void(string error) else = null
		if(window.ondeviceorientationabsolute !== undefined) {
			window.ondeviceorientationabsolute = e => {
				do(new Angle(e.alpha, "deg"));
			}
		} else {
			try {
				window.ondeviceorientation = e => {
					do(new Angle(e.alpha, "deg"));
				}
			} catch(e) {
				let response = await DeviceOrientationEvent.requestPermission();
				if (response == "granted") {
				} else {
					else?.(response);
				}
				else?.(e.message);
			}
		}
		
	js void onCurrentLocation: void(Vector2 location, Angle heading) do
		                       void(string error) else = null
		                       enableHighAccuracy = true
		                       maximumAge = 5000
		                       timeout = 5000
		try {
			navigator.geolocation.watchPosition(pos => {
				do(new Vector2(pos.coords.longitude, pos.coords.latitude, "geo"), new Angle(pos.coords.heading, "deg"))
			}, e => {
				do(new Vector2(Number.POSITIVE_INFINITY, Number.POSITIVE_INFINITY, "geo"), new Angle(float.null, "deg"))
				else?.(e.message)
			}, {maximumAge, timeout, enableHighAccuracy})
		} catch(e) {
			else?.(e.message)
		}
		
	inline js void openPrintDialog
		window.print()

	internal updatePageIconAndTitle
		system.log("Updating page title and icon")
		if not isDebug then return
		setPageTitle appName
		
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
	
	js void readWindowState
		if(!system.isElectron || system.isWebview) return
		const win = require('@electron/remote').getCurrentWindow()
		system.isFullScreen = win.isFullScreen()
		system.isMaximized = win.isMaximized()

	// Saves the options of the window for the next start (boot.js)
	js void saveWindowOptions
		require('@electron/remote').getGlobal('saveWindowOptions')?.({nativeTitleBar:system.opensWithNativeTitleBar})

	// Asks the user to restart the app for a change that takes effect when it starts, and restarts it if they agree
	askToRestart: string message = "The app needs to be restarted for this to take effect."
		if confirm(message, ok:"Restart Now", cancel:"Restart Later") then restart

	// Quits the Desktop app and starts it again with the same arguments, once it has quit (the page unloads as when the user quits).
	// Elsewhere (also in a webview, whose app isn't this one) it loads the page again
	js void restart
		if(!system.isElectron || system.isWebview) return location.reload()
		const remote = require('@electron/remote')
		remote.app.relaunch()
		remote.app.quit()

	inline js void minimizeWindow() require('@electron/remote').getCurrentWindow().minimize()
	inline js void closeWindow() require('@electron/remote').getCurrentWindow().close()
	js void toggleMaximizedWindow
		const win = require('@electron/remote').getCurrentWindow()
		if(win.isMaximized()) win.unmaximize(); else win.maximize()

	js void toggleDevTools
		if(typeof require != "undefined") require('@electron/remote').getCurrentWindow().toggleDevTools()
		
	// Asks the user a question in a dialog with a button to confirm and one to cancel. Returns whether the user confirmed
	// Example:
	//     if system.confirm "Delete {item.name}?", ok:"Delete" then items.remove item
	js bool confirm: string message     // The question
	                 string ok = "OK"   // The label of the button that confirms (browsers always show "OK")
	                 string cancel = "Cancel"   // The label of the button that cancels (browsers always show "Cancel")
		// The native dialog of Electron: after its window.confirm, text fields can't get the focus on Windows
		if(!system.isElectron) return window.confirm(message)
		const remote = require('@electron/remote')
		return remote.dialog.showMessageBoxSync(remote.getCurrentWindow(), {type:"question", message, buttons:[ok, cancel ?? "Cancel"], defaultId:0, cancelId:1}) == 0

	// Asks the user to choose one of several buttons in a dialog. Returns the index of the chosen button, that of the cancel button if the
	// user closes the dialog. Browsers can only ask whether to take the first button
	// Example:
	//     int choice = system.choose("Overwrite {file}?", ["Overwrite", "Keep Both", "Cancel"])
	js int choose: string message     // The question
	               string[] buttons   // The labels of the buttons, the first is the default
	               int cancel = -1    // The index of the button that cancels, -1 for the last one
		const cancelId = cancel < 0 ? buttons.length - 1 : cancel
		if(!system.isElectron) return window.confirm(message + "\n\n" + buttons[0] + "?") ? 0 : cancelId
		const remote = require('@electron/remote')
		return remote.dialog.showMessageBoxSync(remote.getCurrentWindow(), {type:"question", message, buttons, defaultId:0, cancelId})

	// Shows a message in a dialog with an OK button and waits until the user closes it
	// Example:
	//     system.showMessage "Could not save {item.name}"
	js void showMessage: string message
		// The native dialog of Electron: after its window.alert, text fields can't get the focus on Windows
		if(!system.isElectron) return window.alert(message)
		const remote = require('@electron/remote')
		remote.dialog.showMessageBoxSync(remote.getCurrentWindow(), {message})

enum lowercase string DataTransferItemKind: String, File
		
interface DataTransferItem
	DataTransferItemKind kind // The kind of drag item, string or file
	string type               // The data item's type, typically a MIME type
	
	inline js async string getAsString
		new Promise(resolve => this.getAsString(a => resolve(a)))
		
	inline js File getAsFile
		this.getAsFile()
		
interface DateTransfer
	DataTransferItem[] items
	
MenuItem
	string label
	string accelerator = null
	native void() click
	string type = null
	string role = null
	MenuItem[] submenu = null
	bool checked
	
global transient skipInit unit system
	// Prints a message to the console
	global js void print: logstring text	// The text, variables or expressions to print
	                      PrintType type = Info	// Action: Action performed by a player, Reaction: Consequence of an action, Debug: Temporary debug information, Info: Information, Error: Error, Warning: Warning
						  Color color = null	// The color to use when showing the message in the console or the event stream panel
		                  SourceCodeLocation location
		if(color) console.log(`%c${text}`, `color: ${color.colorString}`)
		else      console.log(text)
		if(system.isDebug && location) {
			_sendStringToEditor(`${type}|${text.replaceAll("\n", "\\n")}|${location.file}|${location.start}|${color ? color.colorString : ""}`)
		}
	
global skipInit unit math
	// Generates a random integer
	global js int randomInteger: int min // The inclusive lower bound of the random integer
		                         int max // The exclusive upper bound of the random integer
		return min + Math.floor(Math.random() * (max-min))
	
	global js int randomInteger: int max = 2147483647 // The exclusive upper bound of the random integer
		return Math.floor(Math.random() * max)
	
	// Generates a random float
	global inline js int randomFloat
		Math.random()

// A color comprised of a red, green, blue and alpha component
class Color
	global const Color white       = {"#ffffff", "White"}
	global const Color black       = {"#000000", "Black"}
	global const Color red         = {"#ef476f", "Red"}
	global const Color yellow      = {"#ffd166", "Yellow"}
	global const Color green       = {"#06d6a0", "Green"}
	global const Color blue        = {"#118ab2", "Blue"}
	global const Color gray        = {"#3d3d3d", "Gray"}
	global const Color transparent = {"#00000000", "Transparent"}
		
	const Color transparentRed     = {"#ff000080", "Transparent Red"}
	
	string colorString
	string name
	
	string toString => colorString
	
	Color: string colorString = ""
		let firstChar = colorString[0]
		if ("0" <= firstChar <= "9") or ("a" <= firstChar <= "f") or ("A" <= firstChar <= "F")
			colorString = "#" + colorString
		this.colorString = colorString

	Color: int red = 0
		   int green = 0
		   int blue = 0
		   int alpha = 255
		this.colorString = "#" + componentToHex(red) + componentToHex(green) + componentToHex(blue) + componentToHex(alpha)
			
	// Creates a color from an hue and a saturation and lightness percentage
	// Example:
	//     const primaryColor = Color.hsl(34, 95%, 55%)
	static Color hsl: float hue            // A value between 0 and 360, e.g. 34
		              Dimension saturation // A value between 0 and 100 followed by a "%" sign, e.g. 50%
		              Dimension lightness  // A value between 0 and 100 followed by a "%" sign, e.g. 50%
		return new Color(colorString:"hsl(" + hue.toString + ", " + saturation.toString + ", " + lightness.toString + ")")

	// Creates a color from an hue and a saturation and lightness percentage and an alpha value
	// Example:
	//     const primaryColor = Color.hsla(34, 95%, 55%, 0.5)
	static Color hsla: float hue            // A value between 0 and 360, e.g. 34
		               Dimension saturation // A value between 0 and 100 followed by a "%" sign, e.g. 50%
		               Dimension lightness  // A value between 0 and 100 followed by a "%" sign, e.g. 50%
		               float alpha          // A value between 0 and 1, e.g. 0.5 (0: fully transparent, 1: fully opaque)
		return new Color(colorString:"hsla(" + hue.toString + ", " + saturation.toString + ", " + lightness.toString + ", " + alpha.toString + ")")

	static js string componentToHex: int c
		var hex = c.toString(16);
		return hex.length == 1 ? "0" + hex : hex;
		
	inline js bool == Color other: this?.colorString == other?.colorString
	inline js bool != Color other: this?.colorString != other?.colorString
	
	Color withAlpha: float alpha
		return {colorString[1..7]+componentToHex(math.floor(alpha*255))}

immutable class string
	implicit Color toColor() return Color(this)
