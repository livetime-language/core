const app = require('electron').app;
const remoteMain = require('@electron/remote/main')
remoteMain.initialize()

const isDebug = process.argv.includes("debug");
const shouldOpenDevTools = process.argv.includes("devTools");
const inBackground = process.argv.includes("background");	// For tests: the window stays hidden, so it never takes the focus or covers other windows
// e.g. electron dist/pb_public http://localhost:24000. It must be the last argument: on Windows, Electron quits before it runs anything
// (exit code -1, no output) when another argument follows a url
const urlArgument = process.argv.find(arg => /^(https?|file):\/\//.test(arg));

// Node.js packages that run in the renderer (e.g. the Claude Agent SDK) need SharedArrayBuffer, which browsers only offer to cross-origin isolated pages
// DocumentPolicyIncludeJSCallStacksInCrashReports: the log of a hung page gets its JavaScript call stack (handleFailuresOfPage)
app.commandLine.appendSwitch('enable-features', 'SharedArrayBuffer,DocumentPolicyIncludeJSCallStacksInCrashReports');
if(isDebug) app.commandLine.appendSwitch('remote-debugging-port', '5198');
if(inBackground) app.dock?.hide();	// No Dock icon on macOS

// Chromium's data of the sessions (cookies, localStorage, IndexedDB, …) can only be open in one process: in a second instance of the app
// with the same data folder (e.g. a debug build next to the app that is running) the pages would keep it in memory and lose it when it
// quits. So each instance that runs at the same time gets a folder of its own: the first one the standard folder, others "<folder> 2",
// "<folder> 3", … which they keep across restarts while the instances before them run. A folder is in use while the process in its file
// "instance" runs (not requestSingleInstanceLock: after it failed once, "ready" never comes)
const fs = require('fs'), userData = app.getPath('userData');
for(let instance = 2; ; instance++) {
	const folder = app.getPath('userData'), pid = Number(fs.existsSync(folder + "/instance") && fs.readFileSync(folder + "/instance", "utf8"));
	let running = pid > 0 && pid != process.pid;	// A process of an earlier run may have had this one's pid
	try { if(running) process.kill(pid, 0) } catch { running = false }
	if(!running) {
		fs.mkdirSync(folder, {recursive:true});
		fs.writeFileSync(folder + "/instance", String(process.pid));
		break;
	}
	app.setPath('userData', `${userData} ${instance}`);
	app.setPath('sessionData', `${userData} ${instance}`);
}
// Native crashes of the app's processes leave a minidump in "Crashpad" of the app's data, never uploaded
app.setPath('crashDumps', require('path').join(app.getPath('userData'), "Crashpad"));
require('electron').crashReporter.start({uploadToServer:false});

const BrowserWindow = require('electron').BrowserWindow;
var mainWindow = null;

// The options the page saves for the next window (system.saveWindowOptions), in the data folder all instances share, with their defaults:
// nativeTitleBar (Windows and Linux: the system's title bar and menu bar instead of the page's html.titleBar)
const windowOptionsFile = userData + "/window.json";
global.windowOptions = {nativeTitleBar:true};
try { Object.assign(global.windowOptions, JSON.parse(fs.readFileSync(windowOptionsFile, "utf8"))) } catch {}
global.saveWindowOptions = options => { global.windowOptions = options; fs.writeFileSync(windowOptionsFile, JSON.stringify(options)) };

// The Copilot key of Windows keyboards sends Shift+Win+F23, which Windows takes before any window gets it: it opens the Copilot app or
// Search. html.onKeyboardShortcut "CopilotKey" calls this with true, html.removeKeyboardShortcut with false. While it is on, a low-level
// keyboard hook takes F23 pressed with Win from Windows while a window of the app is in front and sends it to the window's page. The hook
// runs on this thread: while the thread is busy, the keys of the whole system wait, and Windows removes a hook that takes too long
global.interceptCopilotKey = intercept => {
	global.isCopilotKeyIntercepted = intercept;
	if(process.platform != "win32" || global.copilotKeyHook) return;
	const koffi = require('koffi'), user32 = koffi.load('user32.dll'), kernel32 = koffi.load('kernel32.dll');
	const KeyboardHook = koffi.proto('intptr __stdcall KeyboardHook(int code, uintptr message, void *keyInfo)');
	const SetWindowsHookExW = user32.func('void * __stdcall SetWindowsHookExW(int type, KeyboardHook *hook, void *module, uint32 thread)');
	const CallNextHookEx = user32.func('intptr __stdcall CallNextHookEx(void *hook, int code, uintptr message, void *keyInfo)');
	const GetAsyncKeyState = user32.func('int16 __stdcall GetAsyncKeyState(int key)');
	const keybd_event = user32.func('void __stdcall keybd_event(uint8 key, uint8 scanCode, uint32 flags, uintptr extraInfo)');
	const GetModuleHandleW = kernel32.func('void * __stdcall GetModuleHandleW(void *name)');
	const isKeyDown = key => GetAsyncKeyState(key) < 0;
	const modifierKeys = [{key:0x10, name:'shift'}, {key:0x11, name:'control'}, {key:0x12, name:'alt'}];	// VK_SHIFT, VK_CONTROL, VK_MENU
	let isPressTaken = false;	// F23 went down with Win and went to the page: its repeats and its keyup go there too
	const takeCopilotKey = (code, message, keyInfo) => {
		// The key's virtual-key code is the first field of KBDLLHOOKSTRUCT. 0x86: F23. 0x5B, 0x5C: the left and right Win key
		if(code < 0 || koffi.decode(keyInfo, 'uint32') != 0x86) return CallNextHookEx(null, code, message, keyInfo);
		const isUp = message == 0x101 || message == 0x105;	// WM_KEYUP, WM_SYSKEYUP
		const window = BrowserWindow.getFocusedWindow(), isRepeat = isPressTaken && !isUp;
		isPressTaken = !!window && (isPressTaken || !isUp && global.isCopilotKeyIntercepted && (isKeyDown(0x5B) || isKeyDown(0x5C)));
		if(!isPressTaken) return CallNextHookEx(null, code, message, keyInfo);
		// While the key is held, Windows repeats its keydown: the page gets these as repeats (KeyboardEvent.repeat), so a shortcut with a
		// release isn't pressed again
		const modifiers = [...modifierKeys.filter(modifier => isKeyDown(modifier.key)).map(modifier => modifier.name), 'meta', ...(isRepeat ? ['isAutoRepeat'] : [])];
		window.webContents.sendInputEvent({type:isUp ? 'keyUp' : 'keyDown', keyCode:'F23', modifiers});
		if(isUp) {
			isPressTaken = false;
			// Windows opens the Start menu when Win goes up and no other key went down since Win did: an unassigned key (0xE8, AutoHotkey's
			// "menu mask key") goes down and up. After the page got F23's keyup: a key during the press would cancel the shortcut's hold
			keybd_event(0xE8, 0, 0, 0);
			keybd_event(0xE8, 0, 2, 0);	// 2: KEYEVENTF_KEYUP
		}
		return 1;
	};
	global.copilotKeyHook = SetWindowsHookExW(13, koffi.register(takeCopilotKey, koffi.pointer(KeyboardHook)), GetModuleHandleW(null), 0);	// 13: WH_KEYBOARD_LL
};

// The page's process can end (a crash, out of memory, killed by the system), fail to load or hang while the main process with the window
// and its native menu runs on: the window would stay white or frozen without a word. A page that ended loads again at once and a dialog
// says why; one that ends again within 10 s of that (e.g. at every start) and one that fails to load get an error page with a Reload
// button instead, so it never reloads in a loop. A page that hangs gets the choice to wait or reload. On Windows the exit of a page's process
// can hang (e.g. after V8 aborted it): its memory is freed, but no render-process-gone comes and forcefullyCrashRenderer does nothing,
// so a new window from createWindow replaces the window. Tests ("background") get no dialogs.
// Each of these goes into "crashes.log" in the app's data with what tells its cause: the last 200 lines of the page's console (with its
// uncaught errors, collected here, so they outlast the page), the memory of the page's process every 30 s of the last 5 minutes and, of a
// hang, the JavaScript call stack. Collecting costs the main process an array entry per console line and one getAppMetrics every 30 s
const descriptionsOfPageEndings = {crashed:"crashed", oom:"ran out of memory", killed:"was ended by the system", "launch-failed":"could not be started",
	"integrity-failure":"failed the code integrity check", "abnormal-exit":"ended unexpectedly", "memory-eviction":"was ended to free memory"};
function handleFailuresOfPage(window, createWindow) {
	const {dialog, ipcMain, shell} = require('electron'), os = require('os'), webContents = window.webContents;
	const logPath = require('path').join(app.getPath('userData'), "crashes.log");
	let pageUrl = "", lastAutomaticReload = 0, isQuitting = false, isReloadingHungPage = false, hungPageDialog = null;
	// Quitting, logging off and shutting down (Windows) may end the page's process before the window: no reload, no dialog that holds them up
	app.on('before-quit', () => isQuitting = true);
	window.on('session-end', () => isQuitting = true);
	// The last page the window started to load other than the error page: the one to load again
	webContents.on('did-start-navigation', ({url, isMainFrame, isSameDocument}) => {
		if(isMainFrame && !isSameDocument && !url.startsWith("data:")) pageUrl = url;
	});
	const loadPage = url => webContents.loadURL(url).catch(() => {});	// A failure shows through did-fail-load

	// Ring buffers: count is the number of entries ever added, the oldest one is at count % capacity once they are full
	const consoleLines = [], memorySamples = [];
	let consoleLineCount = 0, memorySampleCount = 0;
	const oldestFirst = (entries, count) => [...entries.slice(count % entries.length), ...entries.slice(0, count % entries.length)];
	webContents.on('console-message', ({level, message, sourceId, lineNumber}) => consoleLines[consoleLineCount++ % 200] = [Date.now(), level, message, sourceId, lineNumber]);
	const sampleMemory = () => {
		const pid = webContents.getOSProcessId(), metric = pid && app.getAppMetrics().find(metric => metric.pid == pid);
		if(metric) memorySamples[memorySampleCount++ % 10] = [Date.now(), metric.memory];
		return metric;
	};
	// Windows only (privateBytes): the process of a page whose memory was freed has ended, even if it didn't exit
	const hasProcessOfPageEnded = () => sampleMemory()?.memory.privateBytes < 10000;
	const memoryTimer = setInterval(sampleMemory, 30000);
	window.on('closed', () => clearInterval(memoryTimer));
	const appendToCrashLog = (title, callStack) => {
		const formatTime = milliseconds => new Date(milliseconds).toISOString();
		const text = [`${formatTime(Date.now())} ${title}`, `Page: ${pageUrl}`,
			`${app.getName()} ${app.getVersion()}, Electron ${process.versions.electron}, ${process.platform} ${process.arch} ${os.release()}, ${Math.round(os.freemem()/2**20)} of ${Math.round(os.totalmem()/2**20)} MB free`,
			...callStack ? ["JavaScript call stack:", callStack] : [],
			"Memory of the page's process (KB):", ...oldestFirst(memorySamples, memorySampleCount).map(([sampled, memory]) => `${formatTime(sampled)} ${JSON.stringify(memory)}`),
			"Last lines of the page's console:", ...oldestFirst(consoleLines, consoleLineCount).map(([logged, level, message, sourceId, lineNumber]) =>
				`${formatTime(logged)} ${level} ${message.slice(0, 4000)}${sourceId ? ` (${sourceId}:${lineNumber})` : ""}`)].join("\n");
		console.error(text);
		try {
			if(fs.statSync(logPath, {throwIfNoEntry:false})?.size > 4e6) fs.renameSync(logPath, logPath.replace(/\.log$/, ".old.log"));
			fs.appendFileSync(logPath, text + "\n\n");
		} catch(error) { console.error(error) }
	};

	// The JavaScript that runs in a hung page: Chromium interrupts it for collectJavaScriptCallStack only with the feature
	// DocumentPolicyIncludeJSCallStacksInCrashReports (enable-features above) and in pages with the header Document-Policy, which main
	// frames of the window's session get here. The filter of types keeps all other requests from calling into this process
	webContents.session.webRequest.onHeadersReceived({urls:["<all_urls>"], types:["mainFrame"]}, ({responseHeaders}, callback) =>
		callback({responseHeaders:{...responseHeaders, "Document-Policy":["include-js-call-stacks-in-crash-reports"]}}));
	const collectCallStack = async () => {
		try {
			const callStack = await Promise.race([webContents.mainFrame.collectJavaScriptCallStack(), new Promise(resolve => setTimeout(resolve, 5000, "(none within 5 s)"))]);
			return callStack?.replace(/^\s*\n/, "").trimEnd() || "(not available)";	// It starts with an empty line
		} catch(error) { return `(${error.message})` }
	};

	const showError = async (message, parent = window) => {
		if(inBackground) return;
		const {response} = await dialog.showMessageBox(parent, {type:"error", message, detail:`Its log: ${logPath}`, buttons:["OK", "Show Log"], defaultId:0}).catch(() => ({response:0}));
		if(response == 1) shell.showItemInFolder(logPath);
	};
	// The error page has Node.js like the app's page (webPreferences): its buttons send to ipcMain. Its top moves the window, which may have no title bar
	const showErrorPage = message => {
		const escapeHtml = text => text.replace(/[&<>"]/g, character => `&#${character.charCodeAt(0)};`);
		const drawButton = (label, channel) => `<button style="font:inherit; padding:6px 16px" onclick="require('electron').ipcRenderer.send('${channel}')">${label}</button>`;
		loadPage("data:text/html;charset=utf-8," + encodeURIComponent(`<!DOCTYPE html><title>${escapeHtml(app.getName())}</title>
			<body style="margin:0; height:100vh; display:flex; align-items:center; justify-content:center; font:14px system-ui, sans-serif; color-scheme:light dark">
			<div style="position:fixed; top:0; left:0; right:0; height:40px; -webkit-app-region:drag"></div>
			<div style="max-width:520px; padding:24px"><h2 style="margin:0 0 8px; font-weight:600">The app's page stopped</h2>
			<p style="margin:0 0 8px; opacity:.7">${escapeHtml(message)}</p>
			<p style="margin:0 0 20px; opacity:.7; overflow-wrap:anywhere">Its log: ${escapeHtml(logPath)}</p>
			<div style="display:flex; gap:8px">${drawButton("Reload", "errorPage.reload")}${drawButton("Show Log", "errorPage.showLog")}${drawButton("Quit", "errorPage.quit")}</div></div>`));
	};
	ipcMain.on('errorPage.reload', event => event.sender == webContents && loadPage(pageUrl));
	ipcMain.on('errorPage.showLog', event => event.sender == webContents && shell.showItemInFolder(logPath));
	ipcMain.on('errorPage.quit', event => event.sender == webContents && app.quit());

	// The new window loads the page with the bounds of this one, maximized or in full screen like it
	const replaceWindow = () => {
		isReloadingHungPage = false;
		hungPageDialog?.abort();	// A dialog of a destroyed window would stay open
		if(window.isDestroyed() || isQuitting) return null;
		const replacement = createWindow(pageUrl);
		replacement.setBounds(window.getNormalBounds());
		if(window.isFullScreen()) replacement.setFullScreen(true);
		else if(window.isMaximized() && !inBackground) replacement.maximize();
		window.destroy();
		return replacement;
	};

	webContents.on('render-process-gone', (event, {reason, exitCode}) => {
		hungPageDialog?.abort();
		if(reason == "clean-exit" || isQuitting || window.isDestroyed()) return;
		if(isReloadingHungPage) {
			isReloadingHungPage = false;
			return loadPage(pageUrl);
		}
		const isAgain = Date.now() - lastAutomaticReload < 10000;
		// Windows' exit codes are NTSTATUS values, known by their hex form (0xc0000005: access violation)
		const message = `The app's page ${descriptionsOfPageEndings[reason] ?? reason} (exit code ${exitCode}${process.platform == "win32" ? `, 0x${(exitCode >>> 0).toString(16)}` : ""})${isAgain ? " again right after it was reloaded" : ""}`;
		appendToCrashLog(message);
		if(isAgain) return showErrorPage(message + ".");
		lastAutomaticReload = Date.now();
		loadPage(pageUrl);
		showError(`${message} and was reloaded.`);
	});
	webContents.on('did-fail-load', (event, errorCode, errorDescription, url, isMainFrame) => {
		if(!isMainFrame || errorCode == -3 || isQuitting) return;	// -3: aborted, e.g. by another load
		const message = `${url} could not be loaded: ${errorDescription} (${errorCode}).`;
		appendToCrashLog(message);
		showErrorPage(message);
	});
	const replaceWindowOfEndedPage = () => {
		const message = "The app's page ended, but its process didn't exit";
		appendToCrashLog(message);
		const replacement = replaceWindow();
		if(replacement) showError(`${message}. It was reloaded in a new window.`, replacement);
	};
	window.on('unresponsive', async () => {
		if(hasProcessOfPageEnded()) return replaceWindowOfEndedPage();
		collectCallStack().then(callStack => appendToCrashLog("The app's page isn't responding", callStack));
		if(inBackground || hungPageDialog) return;
		hungPageDialog = new AbortController();
		const {response} = await dialog.showMessageBox(window, {type:"warning", message:"The app's page isn't responding", buttons:["Wait", "Reload"], cancelId:0, defaultId:0,
			detail:`It may still be busy. Reloading it stops what it is doing, also its agents and terminals.\nIts log: ${logPath}`, signal:hungPageDialog.signal}).catch(() => ({response:0}));
		hungPageDialog = null;
		if(response != 1 || window.isDestroyed()) return;
		if(hasProcessOfPageEnded()) return replaceWindowOfEndedPage();	// It ended while the dialog was open
		isReloadingHungPage = true;	// Its render-process-gone loads the page again without a dialog
		webContents.forcefullyCrashRenderer();	// Writes a crash dump first, which takes seconds
		setTimeout(() => {
			if(!isReloadingHungPage) return;
			appendToCrashLog("The app's page didn't end within 10 s of Reload");
			replaceWindow();
		}, 10000);
	});
	window.on('responsive', () => hungPageDialog?.abort());	// Closes the dialog like Wait
	// Something dropped on the window that no element takes (a link, a file) would replace the app's page
	webContents.on('will-navigate', (event, url) => {
		const withoutQueryAndHash = url => url.replace(/[?#].*/, "");
		if(withoutQueryAndHash(url) != withoutQueryAndHash(webContents.getURL())) event.preventDefault();
	});
}

// Quit when all windows are closed.
app.on('window-all-closed', function() {
	app.quit();
});

// Creates the window that loads url (also to replace one whose page's process doesn't exit: handleFailuresOfPage)
function createMainWindow(url) {
	const titleBarStyle = isDebug ? "default" : process.platform == "darwin" ? "hiddenInset" : global.windowOptions.nativeTitleBar ? "default" : "hidden";
	global.windowHasNativeTitleBar = titleBarStyle == "default";	// For the page (system.readWindowState)
	mainWindow = new BrowserWindow({
		width:	780,
		height:	585,
		icon:	__dirname + '/icon-v1.png',
		acceptFirstMouse:	true,
		show:	!inBackground,
		titleBarStyle:	titleBarStyle,
		webPreferences: { 
			nodeIntegration:	true,
			nodeIntegrationInWorker:	true,
			nodeIntegrationInSubFrames:	true,
			sandbox:	false,
			webSecurity:	false,
			webviewTag:	true,
			enableRemoteModule:	true,
			contextIsolation:	false,
			zoomFactor:	1,
		},
	});
	
	mainWindow.setMenu(null);

	// The page of a hidden window has no focus (document.hasFocus) and paints one frame per second once it was reloaded.
	// With the emulated focus it behaves like the page of the frontmost window, also for other DevTools clients
	if(inBackground) {
		mainWindow.webContents.debugger.attach();
		mainWindow.webContents.debugger.sendCommand('Emulation.setFocusEmulationEnabled', {enabled:true});
	}

	// Electron has no Bluetooth device chooser: navigator.bluetooth.requestDevice gets the first matching device
	mainWindow.webContents.on('select-bluetooth-device', (event, devices, callback) => {
		event.preventDefault();
		if(devices.length) callback(devices[0].deviceId);
	});

	handleFailuresOfPage(mainWindow, createMainWindow);
	mainWindow.loadURL(url);
	if(shouldOpenDevTools) mainWindow.openDevTools();

	const window = mainWindow;
	window.on('closed', () => { if(mainWindow == window) mainWindow = null });
	return window;
}

app.on('ready', function() {
	createMainWindow(urlArgument || 'file://' + __dirname + '/index.html');
});

// A page with Node.js in a webview (an Electron app in a Browser panel) can have webviews of its own, like in a window: Electron only
// forbids them with the preference is_webview, which it sets if the type of the options is "webview" when it reads it the second time (the
// first time decides what kind of contents it creates). Websites don't get them. An Electron update may break it
const {webContents:allWebContents} = require('electron'), createWebContents = allWebContents.create;
allWebContents.create = options => {
	if(options?.type == 'webview' && options.nodeIntegration) {
		let reads = 0;
		options.webviewTag = true;
		Object.defineProperty(options, 'type', {enumerable:true, configurable:true, get:() => reads++ ? 'webviewWithWebviews' : 'webview'});
	}
	return createWebContents(options);
};

// Windows and webviews (pages tested in a webview with nodeintegration behave like Electron apps) can use @electron/remote
app.on('web-contents-created', (_, webContents) => {
	remoteMain.enable(webContents);
	if(webContents.getType() == 'webview') webContents.on('will-frame-navigate', details => urlsNavigatedToByPages.set(webContents, details.url));
});

// A page of a webview (a Browser panel) opens another app (mailto:, zoommtg:, an unknown scheme asks the system for one) only when it
// navigates there itself, e.g. a link the user clicks (will-frame-navigate, which urls the app loads don't fire). An address the app
// loads into it (typed into the address bar, shown by an agent) never does: the panel says it can't be opened. Electron grants the
// other permissions, as it does without a handler
const urlsNavigatedToByPages = new WeakMap();
app.on('session-created', session => session.setPermissionRequestHandler((webContents, permission, callback, details) => {
	if(permission != 'openExternal' || webContents?.getType() != 'webview') return callback(true);
	const isNavigatedToByPage = urlsNavigatedToByPages.get(webContents) == details.externalURL;
	urlsNavigatedToByPages.delete(webContents);
	callback(isNavigatedToByPage);
}));

// A webview whose element has onOpenInNewTab (html.webview) asks for it once its page is ready: links it opens in a new tab (Ctrl/Cmd+click,
// middle-click, target=_blank) go to the element instead of a window (WebView.routeNewTabsToElement). Popups (window.open with a size or
// without a url, Shift+click) stay windows: sign-in popups need their opener, a script writes into an empty one
require('electron').ipcMain.on('webview.routeNewTabsToHost', (event, guestId) => {
	const guest = require('electron').webContents.fromId(guestId);
	if(!guest || guest.hostWebContents != event.sender) return;
	guest.setWindowOpenHandler(({url, disposition}) => {
		if(disposition != 'foreground-tab' && disposition != 'background-tab' || url == 'about:blank') return {action:'allow'};
		// A link to another app (mailto:, zoommtg:) opens it, like in Chrome: a tab can't show it, and the app's Browser wouldn't open it
		if(!/^(https?|file|data|blob|about|javascript):/i.test(url)) { require('electron').shell.openExternal(url).catch(() => {}); return {action:'deny'}; }
		event.sender.send('webview.openInNewTab', guestId, url, disposition == 'background-tab');
		return {action:'deny'};
	});
});
