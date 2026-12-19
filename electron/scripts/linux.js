// Packages an Electron app that @electron/packager built for Linux as .deb, .rpm and Arch package (with nfpm), AppImage and .tar.gz.
// Runs on macOS, Windows and Linux with nothing but Node (22.15+, for zstd): it downloads nfpm and the AppImage runtime (pinned by SHA-256)
// and writes the AppImage's squashfs image and the tar itself. Called by build.js, which documents the options.
// File modes come from the files' contents (ELF binaries and scripts are executable), not from the file system: Windows has none,
// and every host builds the same packages.
const {execFileSync} = require("child_process"), crypto = require("crypto"), fs = require("fs"), os = require("os"), path = require("path"), zlib = require("zlib")
const {promisify} = require("util"), {pipeline} = require("stream/promises")

const nfpmVersion = "2.49.2", runtimeVersion = "20251108"
const nfpmDownloads = {
	"darwin-arm64":	{file:`nfpm_${nfpmVersion}_Darwin_arm64.tar.gz`,	sha256:"fefbb37d38ab236eb467d01ae231354e87bdeca49556fab0a3799d75de1900c5"},
	"darwin-x64":	{file:`nfpm_${nfpmVersion}_Darwin_x86_64.tar.gz`,	sha256:"9d1da4552d61985a234904fb09323b0df334392e439f5957e3bff85408e71d1e"},
	"linux-arm64":	{file:`nfpm_${nfpmVersion}_Linux_arm64.tar.gz`,	sha256:"c8fbda66464c76d0dff238ac6edbca5d818c14b333a10611f7dd9a492b7cefde"},
	"linux-x64":	{file:`nfpm_${nfpmVersion}_Linux_x86_64.tar.gz`,	sha256:"494554fc9105c0bcea5c5e8e6cb9b4ac155ff5b22f27501c9e9e8d8803ca1c15"},
	"win32-arm64":	{file:`nfpm_${nfpmVersion}_Windows_arm64.zip`,	sha256:"1bc443d600727be7c3304032c4ce29ef09f0bc8f03ccdd9a030d1742dfa357c5"},
	"win32-x64":	{file:`nfpm_${nfpmVersion}_Windows_x86_64.zip`,	sha256:"bff0281ea31e9606b203809750309073b7a721bac09e6d866b9b917125c73aa0"},
}
// The names of the target architecture in ELF headers, nfpm (which renames it for rpm and Arch) and AppImages, and the hash of the
// AppImage runtime: it is static (it needs no libfuse2 on the target) and mounts the squashfs image appended to it with FUSE
const architectures = {
	x64:	{elfMachine:62,	nfpm:"amd64",	appImage:"x86_64",	runtimeSha256:"2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d"},
	arm64:	{elfMachine:183,	nfpm:"arm64",	appImage:"aarch64",	runtimeSha256:"00cbdfcf917cc6c0ff6d3347d59e0ca1f7f45a6df1a428a0d6d8a78664d87444"},
}
// Libraries of the system that the app's binaries link, with the packages that contain them on Debian/Ubuntu and Arch (rpm requires the
// libraries themselves, which works on Fedora and openSUSE alike, whose package names differ).
// "t64": Ubuntu 24.04 and Debian 13 renamed these packages for the 64-bit time_t transition
const glibc = {deb:"libc6", arch:"glibc"}, glib = {deb:"libglib2.0-0t64 | libglib2.0-0", arch:"glib2"}, nss = {deb:"libnss3", arch:"nss"}
const systemLibraries = {
	"libc.so.6":	glibc,
	"libm.so.6":	glibc,
	"libdl.so.2":	glibc,
	"libpthread.so.0":	glibc,
	"librt.so.1":	glibc,
	"libutil.so.1":	glibc,
	"libresolv.so.2":	glibc,
	"ld-linux-x86-64.so.2":	glibc,
	"ld-linux-aarch64.so.1":	glibc,
	"libgcc_s.so.1":	{deb:"libgcc-s1 | libgcc1",	arch:"gcc-libs"},
	"libstdc++.so.6":	{deb:"libstdc++6",	arch:"gcc-libs"},
	"libglib-2.0.so.0":	glib,
	"libgobject-2.0.so.0":	glib,
	"libgio-2.0.so.0":	glib,
	"libgmodule-2.0.so.0":	glib,
	"libnspr4.so":	{deb:"libnspr4",	arch:"nspr"},
	"libnss3.so":	nss,
	"libnssutil3.so":	nss,
	"libsmime3.so":	nss,
	"libatk-1.0.so.0":	{deb:"libatk1.0-0t64 | libatk1.0-0",	arch:"at-spi2-core"},
	"libatk-bridge-2.0.so.0":	{deb:"libatk-bridge2.0-0t64 | libatk-bridge2.0-0",	arch:"at-spi2-core"},
	"libatspi.so.0":	{deb:"libatspi2.0-0t64 | libatspi2.0-0",	arch:"at-spi2-core"},
	"libcups.so.2":	{deb:"libcups2t64 | libcups2",	arch:"libcups"},
	"libdbus-1.so.3":	{deb:"libdbus-1-3",	arch:"dbus"},
	"libcairo.so.2":	{deb:"libcairo2",	arch:"cairo"},
	"libgtk-3.so.0":	{deb:"libgtk-3-0t64 | libgtk-3-0",	arch:"gtk3"},
	"libpango-1.0.so.0":	{deb:"libpango-1.0-0",	arch:"pango"},
	"libX11.so.6":	{deb:"libx11-6",	arch:"libx11"},
	"libXcomposite.so.1":	{deb:"libxcomposite1",	arch:"libxcomposite"},
	"libXdamage.so.1":	{deb:"libxdamage1",	arch:"libxdamage"},
	"libXext.so.6":	{deb:"libxext6",	arch:"libxext"},
	"libXfixes.so.3":	{deb:"libxfixes3",	arch:"libxfixes"},
	"libXrandr.so.2":	{deb:"libxrandr2",	arch:"libxrandr"},
	"libgbm.so.1":	{deb:"libgbm1",	arch:"mesa"},
	"libexpat.so.1":	{deb:"libexpat1",	arch:"expat"},
	"libxcb.so.1":	{deb:"libxcb1",	arch:"libxcb"},
	"libxkbcommon.so.0":	{deb:"libxkbcommon0",	arch:"libxkbcommon"},
	"libudev.so.1":	{deb:"libudev1",	arch:"systemd-libs"},
	"libasound.so.2":	{deb:"libasound2t64 | libasound2",	arch:"alsa-lib"},
	"libz.so.1":	{deb:"zlib1g",	arch:"zlib"},
	"libvulkan.so.1":	{deb:"libvulkan1",	arch:"vulkan-icd-loader"},
}
// Electron opens these with dlopen (passwords of safeStorage, notifications) and works without them
const recommendedLibraries = [
	{deb:"libsecret-1-0",	rpm:"libsecret-1.so.0()(64bit)",	arch:"libsecret"},
	{deb:"libnotify4",	rpm:"libnotify.so.4()(64bit)",	arch:"libnotify"},
]
// Icon themes look for an icon in the folders of these sizes, other sizes are found in the legacy folder /usr/share/pixmaps
const hicolorIconSizes = [16, 22, 24, 32, 48, 64, 96, 128, 256, 512]

module.exports = async function packageLinux({appDir, out, name, packageName, version, arch, icon, description, maintainer, homepage, license, categories, depends}) {
	// The names and versions all package managers accept (rpm and pacman separate the release with "-"), and safe in paths and shell scripts
	if(!/^[a-z0-9][a-z0-9+.-]+$/.test(packageName)) throw new Error(`Invalid package name "${packageName}" (--packageName): lowercase letters, digits, "+", "-" and "."`)
	if(!/^[0-9][A-Za-z0-9.+~]*$/.test(version)) throw new Error(`Invalid version "${version}": a digit, then letters, digits, ".", "+" and "~"`)
	if(!zlib.zstdCompress) throw new Error("Linux packages need Node 22.15 or later (for zstd)")
	const iconData = fs.readFileSync(icon)
	if(iconData.toString("latin1", 1, 4) != "PNG") throw new Error(`The icon ${icon} isn't a PNG file`)
	const iconSize = iconData.readUInt32BE(16), architecture = architectures[arch], mtime = Math.floor(Date.now() / 1000)
	const installDir = `/opt/${packageName}`, executable = `${installDir}/${packageName}`, temp = fs.mkdtempSync(path.join(os.tmpdir(), "electron-linux-"))
	try {
		// Entries of the app folder with their modes, and the system libraries its binaries need (binaries for this architecture: npm packages
		// bring those of others too). A library is the app's own if the loader finds it next to the binary or in its RUNPATH ("$ORIGIN/../lib"),
		// not if it is in an absolute folder of the RUNPATH: that is a folder of the target, not of this computer
		const entries = [], neededLibraries = new Set()
		let glibcVersion = "2.17"
		const addEntries = (dir, relative) => {
			for(const item of fs.readdirSync(dir, {withFileTypes:true})) {
				const src = path.join(dir, item.name), file = relative ? `${relative}/${item.name}` : item.name
				if(item.isSymbolicLink()) entries.push({path:file, type:"symlink", mode:0o777, target:fs.readlinkSync(src).replaceAll("\\", "/")})
				else if(item.isDirectory()) { entries.push({path:file, type:"dir", mode:0o755}); addEntries(src, file) }
				else if(item.isFile()) {
					const firstBytes = Buffer.alloc(4), fd = fs.openSync(src, "r")
					fs.readSync(fd, firstBytes, 0, 4, 0)
					fs.closeSync(fd)
					const isElf = firstBytes.toString("latin1") == "\x7fELF"
					entries.push({path:file, type:"file", mode:isElf || firstBytes.toString("latin1", 0, 2) == "#!" ? 0o755 : 0o644, src})
					// A file that only starts like an ELF binary (e.g. test data of an npm package) isn't one
					let binary = null
					try { binary = isElf && readElf(fs.readFileSync(src)) } catch {}
					if(binary?.machine == architecture.elfMachine && !binary.needed.some(library => library.startsWith("libc.musl"))) {
						const libraryFolders = [dir, ...binary.runpath.filter(folder => /^\$\{?ORIGIN\b\}?/.test(folder)).map(folder => folder.replace(/^\$\{?ORIGIN\}?/, dir))]
						for(const library of binary.needed) if(!libraryFolders.some(folder => fs.existsSync(path.join(folder, library)))) neededLibraries.add(library)
						if(compareVersions(binary.glibcVersion, glibcVersion) > 0) glibcVersion = binary.glibcVersion
					}
				}
			}
		}
		addEntries(appDir, "")
		const libraries = [...neededLibraries].sort(), knownLibraries = libraries.filter(library => systemLibraries[library])
		for(const library of libraries.filter(library => !systemLibraries[library])) console.warn(`Unknown system library ${library}: add its packages to systemLibraries in ${__filename}`)
		const packagesOf = (format, glibcPackage) => [...new Set([glibcPackage, ...knownLibraries.map(library => systemLibraries[library][format]).filter(name => name != glibc[format]), "xdg-utils", ...depends])]
		const debDepends = packagesOf("deb", `libc6 (>= ${glibcVersion})`), archDepends = packagesOf("arch", `glibc>=${glibcVersion}`)
		const rpmDepends = [`libc.so.6(GLIBC_${glibcVersion})(64bit)`, ...libraries.map(library => `${library}()(64bit)`), "xdg-utils", ...depends]

		// The desktop entry (StartupWMClass is the windows' class, Electron's app name; their app id on Wayland is package.json's desktopName)
		fs.writeFileSync(`${temp}/${packageName}.desktop`, `[Desktop Entry]\nType=Application\nName=${name}\nComment=${description.replace(/\s*\n\s*/g, " ")}\n` +
			`Exec=${packageName}\nIcon=${packageName}\nTerminal=false\nCategories=${categories.replace(/;?$/, ";")}\nStartupWMClass=${name}\n`)

		// Chromium's sandbox needs user namespaces: Ubuntu 24.04+ (AppArmor with abi 4.0) only allows them for programs with a profile that grants "userns".
		// Where they are disabled, Chromium falls back to the setuid helper chrome-sandbox. The profile is removed with the app, not on upgrades
		const profile = `/etc/apparmor.d/${packageName}`
		fs.writeFileSync(`${temp}/postinstall.sh`, `#!/bin/sh
if [ -f /etc/apparmor.d/abi/4.0 ]; then
	cat > ${profile} <<'EOF'
abi <abi/4.0>,
include <tunables/global>

profile ${packageName} ${executable} flags=(unconfined) {
  userns,

  include if exists <local/${packageName}>
}
EOF
	apparmor_parser --replace --write-cache ${profile} 2>/dev/null || true
fi
`)
		fs.writeFileSync(`${temp}/postremove.sh`, `#!/bin/sh
if [ ! -e ${executable} ] && [ -f ${profile} ]; then
	apparmor_parser --remove ${profile} 2>/dev/null
	rm -f ${profile}
fi
`)

		// .deb, .rpm and Arch package with nfpm. Its configuration is YAML, of which JSON is a subset. Without globbing, since npm packages
		// have files like "[id].js"
		const nfpm = await downloadNfpm(path.resolve("build/tools"))
		const iconPath = hicolorIconSizes.includes(iconSize) ? `/usr/share/icons/hicolor/${iconSize}x${iconSize}/apps/${packageName}.png` : `/usr/share/pixmaps/${packageName}.png`
		const contents = [
			{dst:installDir, type:"dir", file_info:{mode:0o755}},
			...entries.map(entry => entry.type == "dir" ? {dst:`${installDir}/${entry.path}`, type:"dir", file_info:{mode:0o755}}
				: entry.type == "symlink" ? {src:entry.target, dst:`${installDir}/${entry.path}`, type:"symlink"}
				: {src:entry.src, dst:`${installDir}/${entry.path}`, file_info:{mode:entry.path == "chrome-sandbox" ? 0o4755 : entry.mode}}),
			{src:executable, dst:`/usr/bin/${packageName}`, type:"symlink"},
			{src:`${temp}/${packageName}.desktop`, dst:`/usr/share/applications/${packageName}.desktop`, file_info:{mode:0o644}},
			{src:icon, dst:iconPath, file_info:{mode:0o644}},
		]
		const config = {name:packageName, arch:architecture.nfpm, platform:"linux", version, version_schema:"none", release:"1", section:"misc", priority:"optional",
			maintainer, vendor:maintainer, description, homepage, license, disable_globbing:true, contents,
			scripts:{postinstall:`${temp}/postinstall.sh`, postremove:`${temp}/postremove.sh`},
			overrides:{
				deb:{depends:debDepends, recommends:recommendedLibraries.map(library => library.deb)},
				rpm:{depends:rpmDepends, recommends:recommendedLibraries.map(library => library.rpm)},
				archlinux:{depends:archDepends, recommends:recommendedLibraries.map(library => library.arch)}},
			deb:{compression:"zstd:19"}, rpm:{compression:"zstd:19"},
			archlinux:{packager:maintainer, scripts:{postupgrade:`${temp}/postinstall.sh`}}}
		fs.writeFileSync(`${temp}/nfpm.yaml`, JSON.stringify(config))
		for(const packager of ["deb", "rpm", "archlinux"]) execFileSync(nfpm, ["package", "--config", `${temp}/nfpm.yaml`, "--packager", packager, "--target", out], {stdio:"inherit"})

		// AppImage: the runtime followed by a squashfs image of the AppDir. AppRun starts the app without Chromium's sandbox where it can't work
		// (user namespaces restricted, as on Ubuntu 24.04+, or disabled), since an AppImage can neither have an AppArmor profile nor a setuid helper
		const runtime = await download(`https://github.com/AppImage/type2-runtime/releases/download/${runtimeVersion}/runtime-${architecture.appImage}`,
			architecture.runtimeSha256, path.resolve(`build/tools/appimage-runtime-${runtimeVersion}-${architecture.appImage}`))
		fs.writeFileSync(`${temp}/AppRun`, `#!/bin/sh
here="\${APPDIR:-$(dirname "$(readlink -f "$0")")}"
if ! unshare --user --map-root-user true 2>/dev/null; then set -- --no-sandbox "$@"; fi
exec "$here/${packageName}" "$@"
`)
		const appImage = `${out}/${packageName}-${version}-${architecture.appImage}.AppImage`, appImageFile = fs.openSync(appImage, "w")
		try {
			const runtimeData = fs.readFileSync(runtime)
			fs.writeSync(appImageFile, runtimeData)
			await writeSquashfs(appImageFile, runtimeData.length, [...entries,
				{path:"AppRun", type:"file", mode:0o755, src:`${temp}/AppRun`},
				{path:`${packageName}.desktop`, type:"file", mode:0o644, src:`${temp}/${packageName}.desktop`},
				{path:`${packageName}.png`, type:"file", mode:0o644, src:icon},
				{path:".DirIcon", type:"symlink", mode:0o777, target:`${packageName}.png`}], mtime)
		}
		finally { fs.closeSync(appImageFile) }
		fs.chmodSync(appImage, 0o755)
		console.log(`Created ${appImage}`)

		// .tar.gz with the app in a folder of its own
		const folder = `${packageName}-${version}-linux-${arch}`, tarGz = `${out}/${folder}.tar.gz`
		await writeTarGz(tarGz, [{path:folder, type:"dir", mode:0o755}, ...entries.map(entry => ({...entry, path:`${folder}/${entry.path}`}))], mtime)
		console.log(`Created ${tarGz}`)
	}
	finally { fs.rmSync(temp, {recursive:true, force:true}) }
}

// The architecture, the libraries in DT_NEEDED, the folders of DT_RUNPATH and DT_RPATH and the highest GLIBC_ symbol version of a 64-bit
// little-endian ELF binary, read like the loader does: from the dynamic segment, so stripped binaries without section headers work too
function readElf(data) {
	if(data[4] != 2 || data[5] != 1) return null
	const programHeadersAt = Number(data.readBigUInt64LE(0x20)), programHeaderSize = data.readUInt16LE(0x36)
	const segments = Array.from({length:data.readUInt16LE(0x38)}, (_, i) => {
		const at = programHeadersAt + i * programHeaderSize
		return {type:data.readUInt32LE(at), offset:Number(data.readBigUInt64LE(at + 8)), address:Number(data.readBigUInt64LE(at + 16)), size:Number(data.readBigUInt64LE(at + 32))}
	})
	const binary = {machine:data.readUInt16LE(18), needed:[], runpath:[], glibcVersion:"2.0"}
	// PT_DYNAMIC: none in static binaries
	const dynamic = segments.find(segment => segment.type == 2)
	if(!dynamic) return binary
	// Its entries (tag and value, up to DT_NULL) give addresses in memory: the loadable segments (PT_LOAD) map them to the file
	const offsetOf = address => { const load = segments.find(segment => segment.type == 1 && segment.address <= address && address < segment.address + segment.size); return load.offset + address - load.address }
	const tags = []
	for(let at = dynamic.offset; data.readBigUInt64LE(at); at += 16) tags.push({tag:Number(data.readBigUInt64LE(at)), value:Number(data.readBigUInt64LE(at + 8))})
	const valueOf = tag => tags.find(entry => entry.tag == tag)?.value
	const strings = offsetOf(valueOf(5)), readString = offset => data.toString("latin1", strings + offset, data.indexOf(0, strings + offset))
	for(const {tag, value} of tags) {
		if(tag == 1) binary.needed.push(readString(value))	// DT_NEEDED
		else if(tag == 15 || tag == 29) binary.runpath.push(...readString(value).split(":"))	// DT_RPATH, DT_RUNPATH
	}
	// DT_VERNEED and DT_VERNEEDNUM: for each library the symbol versions it needs
	const versionNeeds = valueOf(0x6ffffffe)
	if(versionNeeds) for(let i = 0, at = offsetOf(versionNeeds); i < valueOf(0x6fffffff); i++, at += data.readUInt32LE(at + 12))
		for(let j = 0, version = at + data.readUInt32LE(at + 8); j < data.readUInt16LE(at + 2); j++, version += data.readUInt32LE(version + 12)) {
			const glibcVersion = readString(data.readUInt32LE(version + 8)).match(/^GLIBC_([\d.]+)$/)?.[1]
			if(glibcVersion && compareVersions(glibcVersion, binary.glibcVersion) > 0) binary.glibcVersion = glibcVersion
		}
	return binary
}

function compareVersions(a, b) {
	const x = a.split(".").map(Number), y = b.split(".").map(Number)
	for(let i = 0; i < Math.max(x.length, y.length); i++) if((x[i] ?? 0) != (y[i] ?? 0)) return (x[i] ?? 0) - (y[i] ?? 0)
	return 0
}

// Downloads a file once into the cache: a cached file is used as long as it has the expected hash
async function download(url, sha256, file) {
	const hashOf = data => crypto.createHash("sha256").update(data).digest("hex")
	if(fs.existsSync(file) && hashOf(fs.readFileSync(file)) == sha256) return file
	console.log(`Downloading ${url}`)
	// GitHub's downloads sometimes break off: those are tried again, not answers with an error status
	let data
	for(let attempt = 1; !data; attempt++) {
		let response
		try { response = await fetch(url); if(response.ok) data = Buffer.from(await response.arrayBuffer()) }
		catch(error) { if(attempt == 3) throw error; continue }
		if(!response.ok) throw new Error(`${url}: ${response.status} ${response.statusText}`)
	}
	if(hashOf(data) != sha256) throw new Error(`${url} has the SHA-256 ${hashOf(data)} instead of ${sha256}`)
	// Written under another name first, so an interrupted write or a build running at the same time never leaves a broken file
	fs.mkdirSync(path.dirname(file), {recursive:true})
	fs.writeFileSync(`${file}.${process.pid}`, data)
	fs.renameSync(`${file}.${process.pid}`, file)
	return file
}

// nfpm for this computer, unpacked with the tar of the system: Windows 10+ has one that also unpacks .zip files (Git's GNU tar in the PATH can't)
async function downloadNfpm(tools) {
	const {file, sha256} = nfpmDownloads[`${process.platform}-${process.arch}`] ?? {}
	if(!file) throw new Error(`No nfpm for ${process.platform}-${process.arch}`)
	const dir = `${tools}/nfpm-${nfpmVersion}`, nfpm = `${dir}/nfpm${process.platform == "win32" ? ".exe" : ""}`
	if(fs.existsSync(nfpm)) return nfpm
	const archive = await download(`https://github.com/goreleaser/nfpm/releases/download/v${nfpmVersion}/${file}`, sha256, `${tools}/${file}`)
	const tar = process.platform == "win32" ? path.join(process.env.SystemRoot ?? "C:\\Windows", "System32", "tar.exe") : "tar", unpacked = `${dir}.${process.pid}`
	fs.mkdirSync(unpacked, {recursive:true})
	execFileSync(tar, ["-xf", archive, "-C", unpacked, path.basename(nfpm)])
	fs.rmSync(dir, {recursive:true, force:true})
	// Another build may have unpacked it at the same time
	try { fs.renameSync(unpacked, dir) } catch { fs.rmSync(unpacked, {recursive:true, force:true}) }
	return nfpm
}

// Writes the entries as a squashfs 4.0 image compressed with zstd at the position start of the open file. Its layout: superblock, data
// blocks (the ends of files are packed into fragment blocks), inode table, directory table, fragment table, id table. The tables of inodes
// and directories consist of metadata blocks of 8 KiB, which refer to each other by the position of a block in its table and an offset in it
async function writeSquashfs(file, start, entries, mtime) {
	const blockSize = 1 << 17, metadataBlockSize = 8192, noFragment = 0xFFFFFFFF, threads = os.availableParallelism()
	const zstd = promisify(zlib.zstdCompress), zstdOptions = {params:{[zlib.constants.ZSTD_c_compressionLevel]:19}}
	let position = 96
	const write = data => { fs.writeSync(file, data, 0, data.length, start + position); position += data.length }
	// A block is stored uncompressed (bit 24 of its size) if compressing doesn't make it smaller. zstd sizes its tables (tens of MB at level 19)
	// by the pledged size, and each call allocates them at once: so only as many blocks as there are threads are compressed at the same time
	const compressBlock = async data => {
		const compressed = await zstd(data, {...zstdOptions, pledgedSrcSize:data.length})
		return compressed.length < data.length ? {data:compressed, size:compressed.length} : {data, size:data.length | 1 << 24}
	}
	const compressBlocks = async blocks => {
		const results = []
		let next = 0
		await Promise.all(Array.from({length:threads}, async () => { while(next < blocks.length) { const i = next++; results[i] = await compressBlock(blocks[i]) } }))
		return results
	}

	const root = {mode:0o755, children:new Map()}
	for(const entry of entries) {
		const parts = entry.path.split("/"), name = parts.pop()
		let dir = root
		for(const part of parts) { if(!dir.children.has(part)) dir.children.set(part, {mode:0o755, children:new Map()}); dir = dir.children.get(part) }
		if(entry.type != "dir") dir.children.set(name, {...entry})
		else if(!dir.children.has(name)) dir.children.set(name, {mode:entry.mode, children:new Map()})
	}

	// The data, and the numbers of the inodes in the order they are written: the children of a directory (sorted by name like the
	// listings) before it, so the root is the last one
	const fragments = [], fragmentParts = []
	let fragmentSize = 0, inodeCount = 0
	const writeFragment = async () => {
		if(!fragmentSize) return
		const block = await compressBlock(Buffer.concat(fragmentParts))
		fragments.push({start:position, size:block.size})
		write(block.data)
		fragmentParts.length = fragmentSize = 0
	}
	const writeDataAndNumberInodes = async node => {
		if(node.children) node.children = [...node.children].sort(([a], [b]) => Buffer.compare(Buffer.from(a), Buffer.from(b)))
		for(const [, child] of node.children ?? []) await writeDataAndNumberInodes(child)
		node.inode = ++inodeCount
		if(node.type != "file") return
		const data = fs.readFileSync(node.src), fullBlocks = Math.floor(data.length / blockSize), tail = data.length % blockSize
		const blocks = await compressBlocks(Array.from({length:fullBlocks}, (_, i) => data.subarray(i * blockSize, (i + 1) * blockSize)))
		Object.assign(node, {size:data.length, start:position, blockSizes:blocks.map(block => block.size), fragment:noFragment, fragmentOffset:0})
		blocks.forEach(block => write(block.data))
		if(!tail) return
		if(fragmentSize + tail > blockSize) await writeFragment()
		Object.assign(node, {fragment:fragments.length, fragmentOffset:fragmentSize})
		// A copy, so the fragment doesn't keep the whole file in memory
		fragmentParts.push(Buffer.from(data.subarray(fullBlocks * blockSize)))
		fragmentSize += tail
	}
	await writeDataAndNumberInodes(root)
	await writeFragment()
	// Basic inodes have 32-bit positions and sizes
	if(position >= 2 ** 32) throw new Error("The AppImage's squashfs image is larger than 4 GiB")

	const createMetadataTable = () => ({blocks:[], size:0, buffer:Buffer.alloc(metadataBlockSize), used:0,
		reference() { return {block:this.size, offset:this.used} },
		add(...buffers) {
			for(const data of buffers) for(let i = 0; i < data.length; ) {
				const count = Math.min(metadataBlockSize - this.used, data.length - i)
				data.copy(this.buffer, this.used, i, i + count)
				this.used += count
				i += count
				if(this.used == metadataBlockSize) this.flush()
			}
		},
		// Each block starts with its size, bit 15 set if it is uncompressed
		flush() {
			if(!this.used) return
			const raw = this.buffer.subarray(0, this.used), compressed = zlib.zstdCompressSync(raw, zstdOptions), isCompressed = compressed.length < raw.length
			const header = Buffer.alloc(2)
			header.writeUInt16LE(isCompressed ? compressed.length : raw.length | 0x8000)
			this.blocks.push(header, isCompressed ? compressed : Buffer.from(raw))
			this.size += 2 + (isCompressed ? compressed.length : raw.length)
			this.used = 0
		}})
	const inodes = createMetadataTable(), directories = createMetadataTable()
	const basicInodeTypes = {dir:1, file:2, symlink:3}, typeOf = node => node.children ? "dir" : node.type
	const inodeHeader = (type, node) => {
		const header = Buffer.alloc(16)
		header.writeUInt16LE(type, 0)
		header.writeUInt16LE(node.mode & 0o7777, 2)	// uid and gid are the first id of the id table: root
		header.writeUInt32LE(mtime, 8)
		header.writeUInt32LE(node.inode, 12)
		return header
	}
	const writeInodes = (node, parentInode) => {
		if(node.children) {
			for(const [, child] of node.children) writeInodes(child, node.inode)
			// The listing: groups of up to 256 entries whose inodes are in the same metadata block, each entry with its inode's offset
			// in that block and its number relative to the group's
			const listing = directories.reference()
			let listingSize = 0
			for(let i = 0; i < node.children.length; ) {
				const first = node.children[i][1], group = []
				const fitsGroup = child => child.reference.block == first.reference.block && Math.abs(child.inode - first.inode) < 32768
				while(i < node.children.length && group.length < 256 && fitsGroup(node.children[i][1])) group.push(node.children[i++])
				const header = Buffer.alloc(12)
				header.writeUInt32LE(group.length - 1, 0)
				header.writeUInt32LE(first.reference.block, 4)
				header.writeUInt32LE(first.inode, 8)
				directories.add(header)
				listingSize += 12
				for(const [name, child] of group) {
					const nameBytes = Buffer.from(name), entry = Buffer.alloc(8)
					entry.writeUInt16LE(child.reference.offset, 0)
					entry.writeInt16LE(child.inode - first.inode, 2)
					entry.writeUInt16LE(basicInodeTypes[typeOf(child)], 4)
					entry.writeUInt16LE(nameBytes.length - 1, 6)
					directories.add(entry, nameBytes)
					listingSize += 8 + nameBytes.length
				}
			}
			// The size of a directory counts 3 bytes more than its listing (for "." and ".."); larger ones need an extended directory inode
			node.reference = inodes.reference()
			const links = 2 + node.children.filter(([, child]) => child.children).length, size = listingSize + 3
			if(size <= 0xFFFF) {
				const body = Buffer.alloc(16)
				body.writeUInt32LE(listing.block, 0); body.writeUInt32LE(links, 4); body.writeUInt16LE(size, 8); body.writeUInt16LE(listing.offset, 10); body.writeUInt32LE(parentInode, 12)
				inodes.add(inodeHeader(1, node), body)
			}
			else {
				const body = Buffer.alloc(24)	// no index, no extended attributes
				body.writeUInt32LE(links, 0); body.writeUInt32LE(size, 4); body.writeUInt32LE(listing.block, 8); body.writeUInt32LE(parentInode, 12); body.writeUInt16LE(listing.offset, 18); body.writeUInt32LE(0xFFFFFFFF, 20)
				inodes.add(inodeHeader(8, node), body)
			}
		}
		else if(node.type == "symlink") {
			node.reference = inodes.reference()
			const target = Buffer.from(node.target), body = Buffer.alloc(8)
			body.writeUInt32LE(1, 0); body.writeUInt32LE(target.length, 4)
			inodes.add(inodeHeader(3, node), body, target)
		}
		else {
			node.reference = inodes.reference()
			const body = Buffer.alloc(16 + 4 * node.blockSizes.length)
			body.writeUInt32LE(node.start, 0); body.writeUInt32LE(node.fragment, 4); body.writeUInt32LE(node.fragmentOffset, 8); body.writeUInt32LE(node.size, 12)
			node.blockSizes.forEach((size, i) => body.writeUInt32LE(size, 16 + 4 * i))
			inodes.add(inodeHeader(2, node), body)
		}
	}
	// The parent of the root is the number after the last inode
	writeInodes(root, inodeCount + 1)
	inodes.flush()
	directories.flush()
	const inodeTableStart = position
	inodes.blocks.forEach(write)
	const directoryTableStart = position
	directories.blocks.forEach(write)

	// Fragment and id table: metadata blocks, followed by the positions of the blocks
	const writeLookupTable = data => {
		const table = createMetadataTable(), blockPositions = []
		table.add(data)
		table.flush()
		for(let i = 0; i < table.blocks.length; i += 2) { blockPositions.push(position); write(table.blocks[i]); write(table.blocks[i + 1]) }
		const lookup = Buffer.alloc(8 * blockPositions.length)
		blockPositions.forEach((at, i) => lookup.writeBigUInt64LE(BigInt(at), 8 * i))
		const tableStart = position
		write(lookup)
		return tableStart
	}
	const fragmentTable = Buffer.alloc(16 * fragments.length)
	fragments.forEach((fragment, i) => { fragmentTable.writeBigUInt64LE(BigInt(fragment.start), 16 * i); fragmentTable.writeUInt32LE(fragment.size, 16 * i + 8) })
	const fragmentTableStart = writeLookupTable(fragmentTable), idTableStart = writeLookupTable(Buffer.alloc(4))

	const superblock = Buffer.alloc(96)
	superblock.writeUInt32LE(0x73717368, 0)	// "hsqs"
	superblock.writeUInt32LE(inodeCount, 4)
	superblock.writeUInt32LE(mtime, 8)
	superblock.writeUInt32LE(blockSize, 12)
	superblock.writeUInt32LE(fragments.length, 16)
	superblock.writeUInt16LE(6, 20)	// zstd
	superblock.writeUInt16LE(Math.log2(blockSize), 22)
	superblock.writeUInt16LE(0x0200, 24)	// no extended attributes
	superblock.writeUInt16LE(1, 26)	// ids
	superblock.writeUInt16LE(4, 28)	// version 4.0
	superblock.writeBigUInt64LE(BigInt(root.reference.block) << 16n | BigInt(root.reference.offset), 32)
	superblock.writeBigUInt64LE(BigInt(position), 40)
	superblock.writeBigUInt64LE(BigInt(idTableStart), 48)
	superblock.writeBigUInt64LE(0xFFFFFFFFFFFFFFFFn, 56)	// no table of extended attributes
	superblock.writeBigUInt64LE(BigInt(inodeTableStart), 64)
	superblock.writeBigUInt64LE(BigInt(directoryTableStart), 72)
	superblock.writeBigUInt64LE(BigInt(fragmentTableStart), 80)
	superblock.writeBigUInt64LE(0xFFFFFFFFFFFFFFFFn, 88)	// no export table
	fs.writeSync(file, superblock, 0, 96, start)
	// Like mksquashfs, pad the image to a multiple of 4 KiB
	if(position % 4096) write(Buffer.alloc(4096 - position % 4096))
}

// Writes the entries as a gzipped tar (ustar, with pax headers for paths longer than 100 bytes), owned by root
async function writeTarGz(file, entries, mtime) {
	const padding = size => Buffer.alloc((512 - size % 512) % 512)
	const header = (name, type, mode, size, link = "") => {
		const block = Buffer.alloc(512)
		Buffer.from(name).copy(block, 0, 0, 100)
		block.write(mode.toString(8).padStart(7, "0"), 100)
		block.write("0000000", 108)	// uid
		block.write("0000000", 116)	// gid
		block.write(size.toString(8).padStart(11, "0"), 124)
		block.write(mtime.toString(8).padStart(11, "0"), 136)
		block.fill(" ", 148, 156)	// the checksum counts its own field as spaces
		block.write(type, 156)
		Buffer.from(link).copy(block, 157, 0, 100)
		block.write("ustar\x0000root", 257)	// magic, version, user name
		block.write("root", 297)	// group name
		block.write(block.reduce((sum, byte) => sum + byte, 0).toString(8).padStart(6, "0") + "\0 ", 148)
		return block
	}
	await pipeline(async function* () {
		for(const entry of entries) {
			const name = entry.type == "dir" ? entry.path + "/" : entry.path, link = entry.target ?? ""
			// A pax record is "<length> <key>=<value>\n", its length counting its own digits
			const records = [["path", name], ["linkpath", link]].filter(([, value]) => Buffer.byteLength(value) > 100).map(([key, value]) => {
				const rest = ` ${key}=${value}\n`, length = Buffer.byteLength(rest)
				return String(length + String(length + String(length).length).length) + rest
			}).join("")
			if(records) { const pax = Buffer.from(records); yield header("PaxHeader", "x", 0o644, pax.length); yield pax; yield padding(pax.length) }
			const data = entry.type == "file" ? fs.readFileSync(entry.src) : Buffer.alloc(0)
			yield header(name, {dir:"5", file:"0", symlink:"2"}[entry.type], entry.mode, data.length, link)
			if(data.length) { yield data; yield padding(data.length) }
		}
		yield Buffer.alloc(1024)
	}, zlib.createGzip(), fs.createWriteStream(file))
}
