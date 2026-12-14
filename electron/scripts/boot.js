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

// Quit when all windows are closed.
app.on('window-all-closed', function() {
	app.quit();
});

app.on('ready', function() {
		mainWindow = new BrowserWindow({
		width:	780,
		height:	585,
		icon:	__dirname + '/icon-v1.png',
		acceptFirstMouse:	true,
		show:	!inBackground,
		titleBarStyle:	isDebug ? "default" : "hiddenInset",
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
