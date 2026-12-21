// File System abstraction for Desktop, Mobile and Web platforms. 
// Capacitor (Capacitor.Plugins.Filesystem)
// Node.js (require("fs") or process.getBuiltinModule("fs"))
// File System API (showDirectoryPicker, FileSystemDirectoryHandle, etc), if above not available
// IndexedDB, if the base path is null or above not available

class DirEntry
	string name
	bool isDir
	
enum BasePathType
	Custom	// Use basePathOrHandle
	Home	// Windows/Mac/Linux: user's home directory, Android: /sdcard/Android/data/{packageName}/files, iOS: the app's Documents directory, Web: IndexedDB
	UserData	// Windows: %APPDATA%/{appName}, Mac: ~/Library/Application Support/{appName}, Linux: ~/.config/{appName}, Android: /sdcard/Android/data/{packageName}/files, iOS: the app's Documents directory, Web: IndexedDB

// Binary data, a JavaScript Uint8Array
js Uint8Array
immutable Bytes
	inline js Bytes(int[] list) new Uint8Array(list)

	inline js int get: implicit int index
		this[index]

	importance:5 inline js int length() this.length

	inline js int[] toList() Array.from(this)

	// Copy of the bytes from start (inclusive) to end (exclusive)
	inline js Bytes slice: int start, int end
		this.slice(start, end)

	// A url of the bytes, e.g. for an image element (svg images need their type "image/svg+xml"). They stay in memory until the page closes
	// or storage.revokeObjectUrl frees them
	inline js string objectUrl: string mimeType = ""
		URL.createObjectURL(new Blob([this], {type: mimeType}))

transient storage
	// Frees the bytes of a url of objectUrl, once nothing loads it anymore
	inline js void revokeObjectUrl: string url
		URL.revokeObjectURL(url)

	private dynamic basePathOrHandle = ""
	private dynamic systemPaths = {}	// Resolved Home and UserData paths by BasePathType
	private dynamic lastUnfinishedWriteByFile = {}	// The Promise of the last write of each file that isn't done yet, by base path type and path

	setBasePathOrHandle: dynamic pathOrHandle
		this.basePathOrHandle = pathOrHandle

	// basePathOrHandle for Custom, otherwise the absolute path (Node) or file: URL (Capacitor) of the system directory, null on the web
	private js async dynamic resolveBase: BasePathType basePath
		if (basePath == 0) return this.basePathOrHandle;
		if (this.systemPaths[basePath]) return this.systemPaths[basePath];
		let base = null;
		if (typeof Capacitor !== "undefined" && Capacitor.isNativePlatform?.() && Capacitor.Plugins.Filesystem)
			base = (await Capacitor.Plugins.Filesystem.getUri({directory: Capacitor.getPlatform() === "ios" ? "DOCUMENTS" : "EXTERNAL", path: ""})).uri;
		else if (typeof require === "function" || globalThis.process?.getBuiltinModule) {
			const home = this.nodeModule("os").homedir(), env = process.env;
			base = basePath == 1 ? home : this.nodeModule("path").join(process.platform === "win32" ? env.APPDATA : process.platform === "darwin" ? home + "/Library/Application Support" : env.XDG_CONFIG_HOME || home + "/.config", _appName);
		}
		return this.systemPaths[basePath] = this.normalizePath(base);

	// The absolute path (Node) or file: URL (Capacitor) of a path relative to a base path, null where files are in IndexedDB or a
	// FileSystemDirectoryHandle (web)
	async js async string absolutePath: string path, BasePathType basePath = Custom
		const base = await this.resolveBase(basePath);
		return typeof base === "string" ? this.joinPath(path, base) : null;

	// Pick the backend based on the base path or handle and the current platform's capabilities
	private js string backend: dynamic h
		if (h && typeof h.getDirectoryHandle === "function") return "fsapi"; // FileSystemDirectoryHandle
		if (typeof h === "string") {
			if (typeof Capacitor !== "undefined" && Capacitor.Plugins && Capacitor.Plugins.Filesystem) return "capacitor";
			if (typeof require === "function" || globalThis.process?.getBuiltinModule) return "node";
		}
		return "idb";

	// Show a directory picker dialog and set basePathOrHandle (string for Capacitor/Node.js, FileSystemDirectoryHandle for Web)
	// Use this basePathOrHandle for all subsequent file system operations
	async js async dynamic showDirectoryPicker
		if(_global.core && !_global.core.isPremiere) return;
		// Electron/Node desktop: native folder dialog returns an absolute path string
		if (typeof require === "function") {
			try {
				const remote = require("@electron/remote");
				const result = await remote.dialog.showOpenDialog({properties: ["openDirectory"]});
				if (result.canceled || !result.filePaths || !result.filePaths.length) return null;
				return this.basePathOrHandle = this.normalizePath(result.filePaths[0]);
			} catch (e) {}
		}
		// Web: File System Access API returns a FileSystemDirectoryHandle
		if (typeof window !== "undefined" && window.showDirectoryPicker) {
			const handle = await window.showDirectoryPicker({mode: "readwrite"});
			this.basePathOrHandle = handle;
			return handle;
		}
		return null;

	// Show a dialog to pick a file to open, returns null if canceled
	// The file can be passed to readBinaryFile, writeFile and writeBinaryFile, getFileName returns its name. It is
	// Electron: an absolute path, Web: a FileSystemFileHandle or a File where the File System API is not available (Firefox, Safari, Capacitor)
	// startIn is the system's folder it shows first: "desktop", "documents", "downloads", "music", "pictures" or "videos" (Electron and the
	// File System API know these names), or on Electron the path of a folder (browsers ignore paths). Without it, or where the browser can't
	// choose (Firefox, Safari, Capacitor), the system decides
	async js async dynamic showOpenFilePicker: string description
		                                       string mimeType
											   string[] extensions
											   string startIn = ""
		if(_global.core && !_global.core.isPremiere) return null;
		const isFolderPath = /[\/\\]/.test(startIn);
		if (typeof require === "function") {
			try {
				const remote = require("@electron/remote");
				const defaultPath = isFolderPath ? require("path").normalize(startIn) : startIn ? remote.app.getPath(startIn) : undefined;
				const result = await remote.dialog.showOpenDialog({defaultPath, filters: [{name: description, extensions: extensions.map(e => e.replace(".", ""))}], properties: ["openFile"]});
				return result.canceled || !result.filePaths.length ? null : this.normalizePath(result.filePaths[0]);
			} catch (e) {}
		}
		if (typeof window === "undefined") return null;
		if (window.showOpenFilePicker) {
			try {
				return (await window.showOpenFilePicker({startIn: startIn && !isFolderPath ? startIn : undefined, types: [{description, accept: {[mimeType]: extensions}}]}))[0];
			} catch (e) { return null; }
		}
		return await new Promise(resolve => {
			const input = document.createElement("input");
			input.type = "file";
			input.accept = extensions.join(",");
			input.onchange = () => resolve(input.files[0] || null);
			input.oncancel = () => resolve(null);
			input.click();
		});

	// Show a dialog to pick where to save a file, returns null if canceled
	// Electron: an absolute path, Web: a FileSystemFileHandle, or an empty Blob named like the suggested name if the File System API is not available,
	// writeFile and writeBinaryFile download it then (Firefox, Safari). Capacitor has no dialog, it returns the suggested name, a path relative to
	// basePathOrHandle. startIn: on Electron the path of the folder it shows first (browsers ignore it)
	async js async dynamic showSaveFilePicker: string suggestedName
		                                       string description
											   string mimeType
											   string[] extensions
											   string startIn = ""
		if(_global.core && !_global.core.isPremiere) return null;
		if (typeof require === "function") {
			try {
				const defaultPath = startIn ? require("path").join(require("path").normalize(startIn), suggestedName) : suggestedName;
				const result = await require("@electron/remote").dialog.showSaveDialog({defaultPath, filters: [{name: description, extensions: extensions.map(e => e.replace(".", ""))}], properties: ["createDirectory"]});
				return result.canceled || !result.filePath ? null : this.normalizePath(result.filePath);
			} catch (e) {}
		}
		if (typeof Capacitor !== "undefined" && Capacitor.isNativePlatform?.()) return suggestedName;
		if (typeof window === "undefined") return null;
		if (window.showSaveFilePicker) {
			try {
				return await window.showSaveFilePicker({suggestedName, types: [{description, accept: {[mimeType]: extensions}}]});
			} catch (e) { return null; }
		}
		return Object.assign(new Blob(), {name: suggestedName});	// The File constructor is replaced by the LiveTime class File

	// The path as the app keeps, compares and shows paths on all platforms: on Windows, where Node's path functions, dialogs, dropped files,
	// fs.watch, terminals, agents and other programs give "\" and file urls may give a lowercase drive letter, with "/" and "C:". On other
	// platforms "\" is a character of names and the path stays as it is
	js string normalizePath: string path
		return path && globalThis.process?.platform == "win32" ? path.replace(/\\/g, "/").replace(/^[a-z](?=:)/, letter => letter.toUpperCase()) : path;

	// Name of a file returned by a file picker or the last part of a path
	js string getFileName: dynamic file
		return typeof file === "string" ? file.split(/[\\/]/).pop() : file.name;

	// Read a utf8 string from relative path using Capacitor/Node/File System API, or IndexedDB if the base path is null
	async js async string readFile: string path
		                            BasePathType basePath = Custom
		const base = await this.resolveBase(basePath);
		switch (this.backend(base)) {
			case "capacitor": {
				try {
					const result = await Capacitor.Plugins.Filesystem.readFile({path: this.joinPath(path, base), encoding: "utf8"});
					return result.data;
				} catch (e) { return null; }
			}
			case "node": {
				try {
					return await this.nodeModule("fs").promises.readFile(this.joinPath(path, base), "utf8");
				} catch (e) { return null; }
			}
			case "fsapi": {
				try {
					const parts = path.split("/").filter(p => p.length);
					const name = parts.pop();
					let dir = base;
					for (const part of parts) dir = await dir.getDirectoryHandle(part);
					const file = await (await dir.getFileHandle(name)).getFile();
					return await file.text();
				} catch (e) { return null; }
			}
			default: {
				const store = await this.idbStore("readonly");
				return await new Promise((resolve, reject) => {
					const r = store.get(path);
					r.onsuccess = () => resolve(r.result === undefined ? null : r.result);
					r.onerror = () => reject(r.error);
				});
			}
		}

	// Read the raw bytes of a file returned by a file picker or of the file at path (absolute or relative)
	// using Capacitor/Node/File System API, or IndexedDB if the base path is null
	// Returns null if the file doesn't exist
	async js async Bytes readBinaryFile: dynamic path
		                                 BasePathType basePath = Custom
		try {
			if (typeof path !== "string") return new Uint8Array(await (path.getFile ? await path.getFile() : path).arrayBuffer());
			const base = await this.resolveBase(basePath);
			switch (this.backend(base)) {
				case "capacitor": {
					// Native platforms return base64, the web implementation returns a Blob
					const data = (await Capacitor.Plugins.Filesystem.readFile({path: this.joinPath(path, base)})).data;
					if (typeof data !== "string") return new Uint8Array(await data.arrayBuffer());
					const binary = atob(data), bytes = new Uint8Array(binary.length);
					for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
					return bytes;
				}
				case "node": {
					const data = await this.nodeModule("fs").promises.readFile(this.joinPath(path, base));
					return new Uint8Array(data.buffer, data.byteOffset, data.byteLength);
				}
				case "fsapi": {
					const parts = path.split("/").filter(p => p.length);
					const name = parts.pop();
					let dir = base;
					for (const part of parts) dir = await dir.getDirectoryHandle(part);
					const file = await (await dir.getFileHandle(name)).getFile();
					return new Uint8Array(await file.arrayBuffer());
				}
				default: {
					const store = await this.idbStore("readonly");
					const data = await new Promise((resolve, reject) => {
						const r = store.get(path);
						r.onsuccess = () => resolve(r.result);
						r.onerror = () => reject(r.error);
					});
					if (data == null) return null;
					if (typeof data === "string") return new TextEncoder().encode(data);
					if (data instanceof Blob) return new Uint8Array(await data.arrayBuffer());
					if (ArrayBuffer.isView(data)) return new Uint8Array(data.buffer, data.byteOffset, data.byteLength);
					return new Uint8Array(data);
				}
			}
		} catch (e) { return null; }

	// Calls performWrite when the previous write of the same file is done, so the file gets the content of the last call. Writes of a file
	// that overlap mix their content in Node: a shorter content leaves the end of a longer one behind it
	private js dynamic runAfterPreviousWriteOfFile: string file
		                                            dynamic performWrite
		const previousWrite = this.lastUnfinishedWriteByFile[file];
		const thisWrite = this.lastUnfinishedWriteByFile[file] = (async () => { try { await previousWrite; } catch (e) {} return performWrite(); })();
		thisWrite.catch(() => {}).finally(() => { if (this.lastUnfinishedWriteByFile[file] === thisWrite) delete this.lastUnfinishedWriteByFile[file]; });
		return thisWrite;

	// Write a utf8 string to relative path using Capacitor/Node/File System API, or IndexedDB if the base path is null.
	// atomically (Node): writes a temporary file next to it and renames it, so other processes that read the file at the same
	// time get the old or the new content, never a part of it. The file is then a new one (a symbolic link is replaced by it).
	// Also to a file returned by a file picker, like writeBinaryFile (a File or Blob is downloaded)
	async js async void writeFile: dynamic path
		                           string content
		                           BasePathType basePath = Custom
		                           bool atomically = false
		if (typeof path !== "string") {
			if (!await this.writeBinaryFile(path, new TextEncoder().encode(content))) throw new Error("Could not write " + this.getFileName(path));
			return;
		}
		return this.runAfterPreviousWriteOfFile(basePath + ":" + this.normalizePath(path), async () => {
			const base = await this.resolveBase(basePath);
			switch (this.backend(base)) {
				case "capacitor":
					await Capacitor.Plugins.Filesystem.writeFile({path: this.joinPath(path, base), data: content, encoding: "utf8", recursive: true});
					return;
				case "node": {
					const fs = this.nodeModule("fs").promises;
					const full = this.joinPath(path, base);
					await fs.mkdir(this.nodeModule("path").dirname(full), {recursive: true});
					if (!atomically) return await fs.writeFile(full, content, "utf8");
					const temporary = full + "." + process.pid + "." + Math.random().toString(36).slice(2) + ".tmp";
					await fs.writeFile(temporary, content, "utf8");
					// Windows refuses to replace a file that another process has open, which then gets the content directly
					try { await fs.rename(temporary, full); }
					catch (e) { await fs.writeFile(full, content, "utf8"); await fs.rm(temporary, {force: true}); }
					return;
				}
				case "fsapi": {
					const parts = path.split("/").filter(p => p.length);
					const name = parts.pop();
					let dir = base;
					for (const part of parts) dir = await dir.getDirectoryHandle(part, {create: true});
					const writable = await (await dir.getFileHandle(name, {create: true})).createWritable();
					await writable.write(content);
					await writable.close();
					return;
				}
				default: {
					const store = await this.idbStore("readwrite");
					await new Promise((resolve, reject) => {
						const r = store.put(content, path);
						r.onsuccess = () => resolve();
						r.onerror = () => reject(r.error);
					});
					return;
				}
			}
		});

	// Write raw bytes to a file returned by a file picker or to the file at path (absolute or relative)
	// using Capacitor/Node/File System API, or IndexedDB if the base path is null
	// A File or Blob (from the pickers without the File System API) can't be written, it is downloaded with its name
	// Returns false on failure
	async js async bool writeBinaryFile: dynamic path
		                                 Bytes bytes
		                                 BasePathType basePath = Custom
		try {
			if (path instanceof Blob) {
				const link = document.createElement("a");
				link.href = URL.createObjectURL(new Blob([bytes]));
				link.download = path.name;
				link.click();
				setTimeout(() => URL.revokeObjectURL(link.href), 10000);
				return true;
			}
			if (typeof path !== "string") {
				if (await path.queryPermission?.({mode: "readwrite"}) === "prompt") await path.requestPermission({mode: "readwrite"});
				const writable = await path.createWritable();
				await writable.write(bytes);
				await writable.close();
				return true;
			}
			return await this.runAfterPreviousWriteOfFile(basePath + ":" + this.normalizePath(path), async () => {
				const base = await this.resolveBase(basePath);
				switch (this.backend(base)) {
					case "capacitor": {
						let binary = "";
						for (let i = 0; i < bytes.length; i += 0x8000) binary += String.fromCharCode.apply(null, bytes.subarray(i, i + 0x8000));
						await Capacitor.Plugins.Filesystem.writeFile({path: this.joinPath(path, base), data: btoa(binary), recursive: true});
						return true;
					}
					case "node": {
						const fs = this.nodeModule("fs").promises;
						const full = this.joinPath(path, base);
						await fs.mkdir(this.nodeModule("path").dirname(full), {recursive: true});
						await fs.writeFile(full, bytes);
						return true;
					}
					case "fsapi": {
						const parts = path.split("/").filter(p => p.length);
						const name = parts.pop();
						let dir = base;
						for (const part of parts) dir = await dir.getDirectoryHandle(part, {create: true});
						const writable = await (await dir.getFileHandle(name, {create: true})).createWritable();
						await writable.write(bytes);
						await writable.close();
						return true;
					}
					default: {
						const store = await this.idbStore("readwrite");
						await new Promise((resolve, reject) => {
							const r = store.put(bytes, path);
							r.onsuccess = () => resolve();
							r.onerror = () => reject(r.error);
						});
						return true;
					}
				}
			});
		} catch (e) { return false; }

	// Delete the file at relative path using Capacitor/Node/File System API, or IndexedDB if the base path is null
	async js async void deleteFile: string path
		                            BasePathType basePath = Custom
		const base = await this.resolveBase(basePath);
		switch (this.backend(base)) {
			case "capacitor":
				try { await Capacitor.Plugins.Filesystem.deleteFile({path: this.joinPath(path, base)}); } catch (e) {}
				return;
			case "node":
				try { await this.nodeModule("fs").promises.unlink(this.joinPath(path, base)); } catch (e) {}
				return;
			case "fsapi": {
				try {
					const parts = path.split("/").filter(p => p.length);
					const name = parts.pop();
					let dir = base;
					for (const part of parts) dir = await dir.getDirectoryHandle(part);
					await dir.removeEntry(name);
				} catch (e) {}
				return;
			}
			default: {
				const store = await this.idbStore("readwrite");
				await new Promise((resolve, reject) => {
					const r = store.delete(path);
					r.onsuccess = () => resolve();
					r.onerror = () => reject(r.error);
				});
				return;
			}
		}

	// Delete the folder at relative or absolute path with everything in it using Capacitor/Node/File System API, or IndexedDB if the base
	// path is null. Nothing happens if it doesn't exist, throws if it can't be deleted. Node tries again for about a second while other
	// processes change it (Finder writes a .DS_Store into a folder that was just emptied, Windows keeps files that are in use). Not with
	// Node's maxRetries: it retries at every level of the folder, as long as a program runs from it on Windows
	async js async void deleteFolder: string path
		                              BasePathType basePath = Custom
		const base = await this.resolveBase(basePath);
		try {
			switch (this.backend(base)) {
				case "capacitor":
					await Capacitor.Plugins.Filesystem.rmdir({path: this.joinPath(path, base), recursive: true});
					break;
				case "node":
					for (let attempt = 1; ; attempt++) {
						try {
							await this.nodeModule("fs").promises.rm(this.joinPath(path, base), {recursive: true, force: true});
							break;
						} catch (error) {
							if (attempt == 5 || !["EBUSY", "EPERM", "ENOTEMPTY", "EMFILE", "ENFILE"].includes(error.code)) throw error;
							await new Promise(resolve => setTimeout(resolve, attempt * 100));
						}
					}
					break;
				case "fsapi": {
					const parts = path.split("/").filter(p => p.length), name = parts.pop();
					let dir = base;
					for (const part of parts) dir = await dir.getDirectoryHandle(part);
					await dir.removeEntry(name, {recursive: true});
					break;
				}
				default: {
					// The files whose paths start with "<folder>/": "0" is the character after "/"
					const folder = path.replace(/\/+$/, ""), store = await this.idbStore("readwrite");
					await new Promise((resolve, reject) => {
						const r = store.delete(IDBKeyRange.bound(folder + "/", folder + "0", false, true));
						r.onsuccess = () => resolve();
						r.onerror = () => reject(r.error);
					});
				}
			}
		} catch (e) { if (await this.exists(path, basePath)) throw e; }

	// Create a folder and the folders it is in (relative or absolute path) using Capacitor/Node. Throws on other platforms
	async js async void createDirectory: string path
		                                 BasePathType basePath = Custom
		const base = await this.resolveBase(basePath);
		switch (this.backend(base)) {
			case "capacitor":
				try { await Capacitor.Plugins.Filesystem.mkdir({path: this.joinPath(path, base), recursive: true}); } catch (e) { if (!/exist/i.test(e.message)) throw e; }
				return;
			case "node":
				await this.nodeModule("fs").promises.mkdir(this.joinPath(path, base), {recursive: true});
				return;
			default: throw new Error("Folders can't be created here");
		}

	// Move or rename a file or folder (relative or absolute paths) using Capacitor/Node, the folders of the new path are created. Throws if
	// something is at the new path already (except the item itself under another case) or on other platforms
	async js async void moveFile: string from
		                          string to
		                          BasePathType basePath = Custom
		const base = await this.resolveBase(basePath), source = this.joinPath(from, base), target = this.joinPath(to, base);
		if (this.normalizePath(source).toLowerCase() != this.normalizePath(target).toLowerCase() && await this.exists(to, basePath)) throw new Error(this.getFileName(to) + " already exists");
		switch (this.backend(base)) {
			case "capacitor":
				await Capacitor.Plugins.Filesystem.rename({from: source, to: target});
				return;
			case "node": {
				const fs = this.nodeModule("fs").promises;
				await fs.mkdir(this.nodeModule("path").dirname(target), {recursive: true});
				await fs.rename(source, target);
				return;
			}
			default: throw new Error("Files can't be moved here");
		}

	// Copy a file or a folder with its content (relative or absolute paths) using Capacitor/Node. Throws if something is at the new path
	// already or on other platforms
	async js async void copyFile: string from
		                          string to
		                          BasePathType basePath = Custom
		const base = await this.resolveBase(basePath), source = this.joinPath(from, base), target = this.joinPath(to, base);
		if (await this.exists(to, basePath)) throw new Error(this.getFileName(to) + " already exists");
		switch (this.backend(base)) {
			case "capacitor":
				await Capacitor.Plugins.Filesystem.copy({from: source, to: target});
				return;
			case "node":
				await this.nodeModule("fs").promises.cp(source, target, {recursive: true, errorOnExist: true, force: false, preserveTimestamps: true});
				return;
			default: throw new Error("Files can't be copied here");
		}

	// Whether a file or folder exists at the path (relative or absolute) using Capacitor/Node/File System API, or IndexedDB if the base path is null
	async js async bool exists: string path
		                        BasePathType basePath = Custom
		const base = await this.resolveBase(basePath);
		try {
			switch (this.backend(base)) {
				case "capacitor": await Capacitor.Plugins.Filesystem.stat({path: this.joinPath(path, base)}); return true;
				case "node": await this.nodeModule("fs").promises.lstat(this.joinPath(path, base)); return true;
				case "fsapi": {
					const parts = path.split("/").filter(p => p.length), name = parts.pop();
					let dir = base;
					for (const part of parts) dir = await dir.getDirectoryHandle(part);
					if (name) for await (const entry of dir.keys()) if (entry == name) return true;
					return !name;
				}
				default: return await this.readFile(path, basePath) != null;
			}
		} catch (e) { return false; }

	// Return a list of DirEntry objects for relative path using Capacitor/Node/File System API, or IndexedDB if the base path is null
	async js async DirEntry[] readDirectory: string path
		                                     BasePathType basePath = Custom
		const base = await this.resolveBase(basePath);
		switch (this.backend(base)) {
			case "capacitor": {
				const result = await Capacitor.Plugins.Filesystem.readdir({path: this.joinPath(path, base)});
				return result.files.map(f => new DirEntry(f.name, f.type === "directory"));
			}
			case "node": {
				const entries = await this.nodeModule("fs").promises.readdir(this.joinPath(path, base), {withFileTypes: true});
				return entries.map(e => new DirEntry(e.name, e.isDirectory()));
			}
			case "fsapi": {
				const parts = path.split("/").filter(p => p.length);
				let dir = base;
				for (const part of parts) dir = await dir.getDirectoryHandle(part);
				const entries = [];
				for await (const [name, handle] of dir.entries()) entries.push(new DirEntry(name, handle.kind === "directory"));
				return entries;
			}
			default: {
				const store = await this.idbStore("readonly");
				const keys = await new Promise((resolve, reject) => {
					const r = store.getAllKeys();
					r.onsuccess = () => resolve(r.result);
					r.onerror = () => reject(r.error);
				});
				const prefix = path && !path.endsWith("/") ? path + "/" : path;
				const seen = new Set();
				const entries = [];
				for (const key of keys) {
					if (prefix && key.indexOf(prefix) !== 0) continue;
					const rest = key.slice(prefix.length);
					if (!rest.length) continue;
					const slash = rest.indexOf("/");
					const name = slash >= 0 ? rest.slice(0, slash) : rest;
					if (seen.has(name)) continue;
					seen.add(name);
					entries.push(new DirEntry(name, slash >= 0));
				}
				return entries;
			}
		}

	// Load a built-in Node.js module, require is not available in ES modules
	private js dynamic nodeModule: string name
		return typeof require === "function" ? require(name) : process.getBuiltinModule(name);

	// Join the base path string (Capacitor/Node) with a relative path, file: URLs and absolute Node paths are kept
	private js string joinPath: string path, dynamic base
		if (!base || path.startsWith("file:") || this.backend(base) === "node" && this.nodeModule("path").isAbsolute(path)) return path;
		return base.replace(/\/+$/, "") + "/" + path.replace(/^\/+/, "");

	// Open the IndexedDB object store used as the fallback file system, in the given transaction mode
	private js dynamic idbStore: string mode
		return new Promise((resolve, reject) => {
			const request = indexedDB.open("FileSystem", 1);
			request.onupgradeneeded = () => request.result.createObjectStore("files");
			request.onerror = () => reject(request.error);
			request.onsuccess = () => resolve(request.result.transaction("files", mode).objectStore("files"));
		});
