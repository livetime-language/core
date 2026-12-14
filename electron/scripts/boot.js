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
app.commandLine.appendSwitch('enable-features', 'SharedArrayBuffer');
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

// Quit when all windows are closed.
app.on('window-all-closed', function() {
	app.quit();
});

app.on('ready', function() {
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

	if(urlArgument)	{mainWindow.loadURL(urlArgument);}
	else	{mainWindow.loadURL('file://' + __dirname + '/index.html');  mainWindow.setFullScreen(false); }

	if(shouldOpenDevTools) mainWindow.openDevTools();

	mainWindow.on('closed', function() {
		mainWindow = null;
	});
});

// Windows and webviews (pages tested in a webview with nodeintegration behave like Electron apps) can use @electron/remote
app.on('web-contents-created', (_, webContents) => remoteMain.enable(webContents))
