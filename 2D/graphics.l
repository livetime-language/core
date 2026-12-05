static class Colors
	global const Color White	=  {"#ffffff", "White"}
	global const Color Black	= { "#000000", "Black"}
	global const Color Red	= { "#ef476f", "Red"}
	global const Color Yellow	= { "#ffd166", "Yellow"}
	global const Color Green	= { "#06d6a0", "Green"}
	global const Color Blue	= { "#118ab2", "Blue"}
	global const Color DarkGray 	= { "#5F574F", "Dark Gray" }
	global const Color LightGray 	= { "#C2C3C7", "Light Gray" }
	const Color TransparentRed	= { "#ff000080", "Transparent Red"}
	
// A color comprised of a red, green, blue and alpha component
immutable Color	
	importance:4 string hex
	string name
	
	string toString => name or hex
	
	int red()   return hex[1..3].parseInt(16)
	int green() return hex[3..5].parseInt(16)
	int blue()  return hex[5..7].parseInt(16)
	
	Color * float other: return {math.floor(red*other), math.floor(green*other), math.floor(blue*other)}
	
	inline js bool == Color other: this?.hex == other?.hex
	inline js bool != Color other: this?.hex != other?.hex
	
	importance:4 Color: string hex = ""
		this.hex = hex[0] == "#" ? hex : "#"+hex

	Color: int red = 0
		   int green = 0
		   int blue = 0
		this.hex = "#" + componentToHex(red) + componentToHex(green) + componentToHex(blue)
			
	Color: int red
		   int green
		   int blue
		   int alpha
		this.hex = "#" + componentToHex(red) + componentToHex(green) + componentToHex(blue) + componentToHex(alpha)
			
	static private js string componentToHex: int c
		var hex = c.toString(16);
		return hex.length == 1 ? "0" + hex : hex;
		
	Color withAlpha: float alpha
		return {hex[1..7]+componentToHex(math.floor(alpha*255))}

	// Interpolates to another color
	Color interpolateTo: Color target
		                 float progress
		if progress <= 0	then return this
		if progress >= 1	then return target
		let iprogress = 1 - progress
		return {
			math.floor(red   * iprogress + target.red   * progress)
			math.floor(green * iprogress + target.green * progress)
			math.floor(blue  * iprogress + target.blue  * progress)
		}
		
enum TextOverflow: Visible, Scale, CutOff, Ellipsis, Wrap, WrapAndScale, WrapAndCutOff, WrapAndEllipsis

// A texture that can be loaded into video memory
immutable Texture
	string file
	Vector2 size
	transient dynamic imageOrCanvas, context
	transient bool loadFailed	// The image could not be loaded (drawImageFromUrl draws its fallbackUrl instead)
	
	Texture
		// Headless mode has no Image: the texture counts as available (ensureIsAvailable), so display items are still recorded
		if system.engineStarted and file and not system.isHeadless
			open
			
	internal js bool ensureIsAvailable()
		// In headless mode (node.js), images can't be loaded, but display items are still recorded for printWhatIsOnScreen
		if(system.isHeadless) return true
		if(!this.imageOrCanvas && this.file) {
			this.imageOrCanvas = window._htmlImageCache[this.file]
		}
		return this.imageOrCanvas != null

	js bool isAvailable
		return this.imageOrCanvas != null || system.isHeadless
	
	internal js void open
		if(!window._htmlImageCache) window._htmlImageCache = {}
		let image = window._htmlImageCache[this.file]
		if(!image) {
			return new Promise((resolve, reject) => {
				image = new Image()
				image.onload = e => {
					this.imageOrCanvas = image
					window._htmlImageCache[this.file] = image
					this.size = new Vector2(image.width, image.height, null)
					resolve(this);
				}
				image.onerror = e => {
					console.log("Error loading image: ", this.file, e)
					this.loadFailed = true
					reject(e)
				}
				image.src = system.getAbsoluteUrl(this.file)
			})
		} else {
			this.imageOrCanvas = image
			this.size = new Vector2(image.width, image.height, null)
			return this
		}
		
	js void setSize: Vector2 size
		if((size.x != this.size.x || size.y != this.size.y) && this.imageOrCanvas) {
			this.imageOrCanvas.width = size.x
			this.imageOrCanvas.height = size.y
		}
		this.size.assign(size);
		
	js void modify: implicit Player[] visibleFor = null // Only make any modification for this player or list of players
		            void() do                           // This block of code will draw on the created image instead of drawing on the screen
		let isVisible = graphics.isVisibleFor(visibleFor)
		if(isVisible) {
			// Save previous canvas
			var prevContext = graphics.context
			var prevPixelSizeX = graphics.pixelSize.x
			var prevPixelSizeY = graphics.pixelSize.y
			var prevItems = graphics.items
			var prevFastForward = system.fastForward
			
			// Create canvas
			if(!this.context) {
				this.imageOrCanvas = document.createElement("canvas")
				this.imageOrCanvas.width = this.size.x
				this.imageOrCanvas.height = this.size.y
				this.context = this.imageOrCanvas.getContext("2d")
			}
			
			// Setup canvas
			graphics.context = this.context
			graphics.pixelSize.x = this.size.x
			graphics.pixelSize.y = this.size.y
			graphics.items = []
			system.fastForward = false
			var a = graphics.localMatrix.matrix, b = graphics.totalMatrix.matrix
			var a0 = graphics.localMatrix.m0, a1 = graphics.localMatrix.m1, a2 = graphics.localMatrix.m2, a3 = graphics.localMatrix.m3, a4 = graphics.localMatrix.m4, a5 = graphics.localMatrix.m5
			var b0 = graphics.totalMatrix.m0, b1 = graphics.totalMatrix.m1, b2 = graphics.totalMatrix.m2, b3 = graphics.totalMatrix.m3, b4 = graphics.totalMatrix.m4, b5 = graphics.totalMatrix.m5
			graphics.localMatrix.set(1, 0, 0, 1, -this.size.x/2, -this.size.y/2)
			graphics.totalMatrix.set(1, 0, 0, 1, this.size.x/2, this.size.y/2)
			graphics.context.clearRect(0, 0, graphics.pixelSize.x, graphics.pixelSize.y)
			graphics.context.textBaseline = "top"
		}
		
		// Draw on canvas
		do()
			
		if(isVisible) {
			// Draw all display items
			graphics.drawItems()
			
			// Restore previous canvas
			graphics.localMatrix.m0 = a0; graphics.localMatrix.m1 = a1; graphics.localMatrix.m2 = a2; graphics.localMatrix.m3 = a3; graphics.localMatrix.m4 = a4; graphics.localMatrix.m5 = a5
			graphics.totalMatrix.m0 = b0; graphics.totalMatrix.m1 = b1; graphics.totalMatrix.m2 = b2; graphics.totalMatrix.m3 = b3; graphics.totalMatrix.m4 = b4; graphics.totalMatrix.m5 = b5
			graphics.context = prevContext
			graphics.pixelSize.x = prevPixelSizeX
			graphics.pixelSize.y = prevPixelSizeY
			graphics.items = prevItems
			system.fastForward = system.fastForward
		}
		
// A font that can be used to draw text
skipInit immutable Font
	string name
	string file
	Vector2 offset
	actualHeightFactor = .76
	
	js void open
		if(!window._fontCache) window._fontCache = {}
		let font = window._fontCache[this.file]
		if(!font) {
			let font = new FontFace(this.name, "url("+system.getAbsoluteUrl(this.file)+")");
			await font.load();
			document.fonts.add(font);
			window._fontCache[this.file] = font;
			setTimeout(() => this.calculateOffset(), 0)
		}
		this.calculateOffset()
		return this
		
	private js void calculateOffset
		const fontsize = 64.0
		const margin = 32.0
		const canvas = document.createElement("canvas");
		const context=canvas.getContext("2d");
		const w = fontsize*2+margin, h = fontsize*2+margin;
		canvas.height = h;
		canvas.width = w;
		context.textBaseline="top";
		context.font=fontsize+"px "+this.name;
		context.fillStyle="red";
		context.fillText("M", margin, margin);
		let pixels = context.getImageData(0,0,w,h).data;
		
		let minY = 0
		findMinY:
		for(var y=0;y<h;y++) {
			for(var x=0;x<w;x++) {
			    if(pixels[(y*w+x)*4+3] > 0) {
				  minY = y-margin; break findMinY;
			    }
			}
		}
		
		let minX = 0
		findMinX:
		for(var x=0;x<w;x++) {
			for(var y=0;y<h;y++) {
			    if(pixels[(y*w+x)*4+3] > 0) {
        			minX = x-margin; break findMinX;
			    }
			}
		}
		this.offset = new Vector2(minX/fontsize, minY/(fontsize*this.actualHeightFactor))
		// log(this.name+" "+this.offset)

// A single frame of an animated image
internal immutable struct ImageFrame
	float x1, y1, x2, y2, w, h

// An image that can be drawn on the screen and can have several frames of animation
skipInit immutable Image
	string name
	string file
	Texture texture
	Vector2 size
	ImmutableList<ImageFrame> frames
	
enum DrawingOrder
	FirstDrawnWillBeInFront	// Items drawn first will be in front of items drawn later
	LastDrawnWillBeInFront	// Items drawn last will be in front of items drawn earlier
		
enum ScaleMode: Auto, FixedWidth, FixedHeight, None
enum AnchorMode: TopLeft, TopCenter, Center
enum HorizontalAlignment: Left, Center, Right
enum VerticalAlignment: Top, Middle, Bottom
enum FontStyle: Normal, Bold

internal immutable ClippingPath
	ImmutableList<Vector2> points
	bool show
	Matrix2D matrix	// Clone of graphics.totalMatrix when clip was called (a rotated image draws with its own matrix)
	object path	// The Path2D of the points, built once by the first item drawn in the clip and shared by all of them
	
internal TextHighlight
	string from
	string to
	Color color
	Color backgroundColor
	float cornerRadius
	Vector2 padding
	Vector2 margin
	bool wrap = true
	
// Draw on the screen
// Screen space
// - has always the reference size (1920 x 1080 by default) on all platforms
// - the origin is in the middle of the screen
//
//          Top              → x
//     Left  +  Right      ↓ 
//         Bottom          y
//
// Pixel space
// - the size in the screen size in pixels of the target platform
// - the origin in the top left corner
transient skipInit global unit graphics
	private dynamic canvas
	internal dynamic context
	internal Matrix2D baseMatrix, totalMatrix, localMatrix
	bool isTransforming
	internal DisplayItem[] items		
	private const alignmentFactor = [0, .5, 1]
	
	public Vector2 referenceSize = {1920, 1080}
	public importance:4 DrawingOrder drawingOrder = LastDrawnWillBeInFront
	public ScaleMode scaleMode = Auto, effectiveScaleMode
	public AnchorMode anchor = Center
	
	public Color topAndBottomMarginColor // If the screen is higher than the reference, show a letterbox in this color
	public Color leftAndRightMarginColor // If the screen is wider than the reference, show a letterbox in this color
	
	private Vector2 pixelSize
	internal Vector2 size
	internal float pixelRatio

	private DisplayItem[] debugInfoItems		
	bool isDrawingDebugInfo
	
	async setup
		// if system.isDebug then topAndBottomMarginColor = leftAndRightMarginColor = #202020
	
	internal js void onResize
		graphics.canvas = document.querySelector("canvas");
		if(!graphics.canvas) {
			graphics.canvas = document.createElement("canvas");
			document.body.append(graphics.canvas)
		}
		graphics.pixelRatio = window.devicePixelRatio;
		graphics.pixelSize = new Vector2(window.innerWidth*graphics.pixelRatio, window.innerHeight*graphics.pixelRatio, null);
		let screenWidth = system.isSmallScreen ? 0 : window.innerWidth
		let isPortrait = window.innerWidth < window.innerHeight
		let entry = system.referenceSizes.find(entry => screenWidth < entry.forWidthBelow && (!entry.forPortrait || isPortrait))
		if(entry) {
			graphics.referenceSize = entry.referenceSize
			system.isMobile = entry.isMobile
		}
		graphics.canvas.style.width = window.innerWidth + "px";
		graphics.canvas.style.height = window.innerHeight + "px";
		graphics.canvas.width = graphics.pixelSize.x;
		graphics.canvas.height = graphics.pixelSize.y;
		graphics.canvas.imageSmoothingQuality = "high";
		
		graphics.context = graphics.canvas.getContext("2d");
		graphics.updateBaseMatrix()

	// Update the base matrix
	// Called when resizing and after calling init() because we could change the scaleMode and anchor in App.init
	internal updateBaseMatrix
		// In headless mode (node.js), there is no window, so we treat the reference size as the pixel size
		if system.isHeadless then pixelSize = referenceSize; pixelRatio = 1
		let statisticsMargin = system.showDebugInfo ? statistics.margin : {}
		let referenceSizeWithMargin = referenceSize + statisticsMargin
		Vector2 ratio = {pixelSize.x / referenceSizeWithMargin.x, pixelSize.y / referenceSizeWithMargin.y}
		float scale
		if scaleMode == Auto
			if ratio.x < ratio.y then	effectiveScaleMode = FixedWidth;  scale = ratio.x
			else	effectiveScaleMode = FixedHeight; scale = ratio.y
		else
			effectiveScaleMode = scaleMode
			
		if effectiveScaleMode == FixedWidth
			scale = ratio.x
			size = {referenceSize.x, pixelSize.y/scale}
		else
		if effectiveScaleMode == FixedHeight
			scale = ratio.y; 
			size = {pixelSize.x/scale, referenceSize.y}
			
		let offsetX = anchor > TopLeft   ? pixelSize.x/2 : 0
		let offsetY = anchor > TopCenter ? pixelSize.y/2 : 0
		baseMatrix = {scale,0,0,scale,offsetX-(statisticsMargin.x/2)*scale,offsetY-(statisticsMargin.y/2)*scale}

	Vector2 getPixelPos: float x, float y
		return {x*pixelRatio, y*pixelRatio}.getRelativeTo(baseMatrix)
		
	internal js void startFrame
		graphics.reset()
		// In headless mode (node.js), there is no canvas context: items are recorded but nothing is painted
		if(!system.fastForward && !system.waitingForInitialData && graphics.context) {
			if(!graphics.backgroundColor || graphics.backgroundColor.hex == "#000000") {
				graphics.context.clearRect(0, 0, graphics.pixelSize.x, graphics.pixelSize.y)
			} else {
				graphics.context.fillStyle = graphics.backgroundColor.hex
				graphics.context.fillRect(0, 0, graphics.pixelSize.x, graphics.pixelSize.y)
			}
			graphics.context.textBaseline = "top"
		}

	internal clearDebugInfo
		graphics.debugInfoItems.clear

	internal add: DisplayItem item
		if isDrawingDebugInfo then	debugInfoItems.add item
		else	items.add item
			
	internal reset
		totalMatrix = baseMatrix
		localMatrix.clear
		isTransforming = false
		currentlyVisibleFor = null
		isDrawingDebugInfo = false
		items.clear

	internal finishFrame
		if(system.fastForward) return
		// In headless mode (node.js), there is no canvas context: items are recorded but nothing is painted
		if not graphics.context then return

		// Draw pointers
		ShowPointersMode showPointersMode
		// if core.frame < core.frames or core.runningTest then	showPointersMode = input.showPointersDuringPlayback
		// else if system.isDebug then	showPointersMode = input.showPointersModeInEditor
		// else	showPointersMode = input.showPointersMode
		switch
			core.frame < core.frames or core.runningTest	then showPointersMode = input.showPointersDuringPlayback
			system.isDebug	then showPointersMode = input.showPointersModeInEditor
			default	then showPointersMode = input.showPointersMode
		if showPointersMode != None then input.players.each drawPointer ., showPointersMode
		
		for input.internalUsers if .
			.videoElementIndex = 0
		finishDrawingItems items
		drawMargins
		for input.internalUsers as user if user
			for j = user.videoElementIndex to user.videoElements.length
				PeerNetwork.removeVideoElement user.videoElements[j]
			user.videoElements.setLength user.videoElementIndex
			PeerNetwork.setAudioMuted user.audioElement, muted:core.muteInvisibleUsers and user.videoElementIndex == 0

	internal finishDrawingDebugInfo
		finishDrawingItems debugInfoItems	
	
	private finishDrawingItems: DisplayItem[] items
		core.displayItems = items.length
		gizmo.tick
		if drawingOrder == FirstDrawnWillBeInFront
			items.sort b.layer - a.layer
			items.each <- .draw
		else
			items.sort a.layer - b.layer
			items.each -> .draw
		resetTransform
		
	private js void resetTransform
		graphics.context.resetTransform()
		graphics.context.globalAlpha = 1
				
	internal isVisibleFor: Player[] visibleFor
		if(system.fastForward && !isDrawingDebugInfo) return false
		// Use currentlyVisibleFor when visibleFor is null or [null]
		let effectiveVisibleFor = visibleFor and (visibleFor.length != 1 or visibleFor[0]) ? visibleFor : currentlyVisibleFor
		return effectiveVisibleFor == null or effectiveVisibleFor.any . == null or .id == input.localUser.id
		
	private Player[] getClickableBy: Player[] visibleFor, Player[] clickableBy
		if not system.isOnlineMultiplayer return input.players
		Player[] effectiveVisibleBy = visibleFor or currentlyVisibleFor
		return effectiveVisibleBy and clickableBy
		     ? effectiveVisibleBy intersectWith clickableBy 
		     : effectiveVisibleBy or clickableBy or input.players
			
	internal js void drawMargins
		if(graphics.effectiveScaleMode == 1) {
			if(graphics.topAndBottomMarginColor) {
				// Top and Bottom Letterbox
				graphics.resetTransform()
				graphics.context.fillStyle = graphics.topAndBottomMarginColor.hex
				let ratio = graphics.pixelSize.x / graphics.referenceSize.x
				let margin = (graphics.pixelSize.y-graphics.referenceSize.y*ratio)/2
				graphics.context.fillRect(0,0,graphics.pixelSize.x, margin)
				graphics.context.fillRect(0,graphics.pixelSize.y-margin,graphics.pixelSize.x, margin)
			}
		} else if(graphics.effectiveScaleMode == 2) {
			if(graphics.leftAndRightMarginColor) {
				// Left and Right Letterbox
				graphics.resetTransform()
				graphics.context.fillStyle = graphics.leftAndRightMarginColor.hex
				let ratio = graphics.pixelSize.y / graphics.referenceSize.y
				let margin = (graphics.pixelSize.x-graphics.referenceSize.x*ratio)/2
				graphics.context.fillRect(0, 0, margin, graphics.pixelSize.y)
				graphics.context.fillRect(graphics.pixelSize.x-margin, 0, margin, graphics.pixelSize.y)
			}
		}

	alignmentDescription: HorizontalAlignment align, VerticalAlignment valign
		string result

		switch align
			Left	result = " align:Left"
			Right	result = " align:Right"
			default	result = " align:Center"

		switch valign
			Top	result += " valign:Top"
			Bottom	result += " valign:Bottom"
			default	result += " valign:Middle"

		return result

	getWhatIsOnScreen
		string result = "--- This is currently on screen ---\n(screen dimensions topLeft:\{{-graphics.referenceSize.x/2},{-graphics.referenceSize.y/2}\} bottomRight:\{{graphics.referenceSize.x/2},{graphics.referenceSize.y/2}\} backgroundColor:{graphics.backgroundColor ? graphics.backgroundColor.toString() : "Black"})\n\n"
		if graphics.items
			for graphics.items
				if not .location.file.startsWith("lib/core/")
					result += .description + "\n"
		else
			result += "Nothing is on screen.\n"
		return result

	// ------------------------------------------------------- Image -------------------------------------------------------
	
	// Draw an image. Place a PNG file in the "media" folder and it will automatically be imported.
	// 
	// Example: We place an image called "Idle.png" in the "media" folder. Then, we draw this image at the position {0,0}, scale it to a width of 32 pixels. Only the current player instance will see the image.
	//     Player
	//         tick
	//             drawImage Idle, pos:{0,0}, size:32, frame:0, visibleFor:me
	// Image: drawImage0.png
		
	global js void drawImage: Image image	// The image to draw. PNG images in the "media" folder will automatically show up here
		                      Vector2 pos = {}	// By default, {0,0} is the center, {-960,-540} is the top left, {960,540} is the bottom right
		                      scale = 1.0	// Scale the image by this factor
		                      implicit Vector2 size = {}	// A float scales the image to that width keeping the aspect ratio, a vector stretches the image
		                      implicit Player[] visibleFor = null	// Only this player or list of players will see the image
		                      implicit frame = 0	// The frame to draw from a sequence of images (for example "Walk0.png", "Walk1.png", ...)
		                      implicit layer = float.minValue	// Higher layers are drawn in front of lower layers
							  alpha = 1.0	// The opacity of the image (0: fully transparent, 1: fully visible)
		                      Color color = White	// Tint the image with this color
		                      HorizontalAlignment align = Center	// The horizontal alignment of the image
		                      VerticalAlignment valign = Middle	// The vertical alignment of the image
		                      SourceCodeLocation location
		if(graphics.isVisibleFor(visibleFor)) {
			if(!image?.texture?.ensureIsAvailable()) return
			let f = image.frames[frame % image.frames.length]
			let sizeX = (size.x || f.w) * scale
			let sizeY = size.y ? size.y * scale : (sizeX/f.w)*f.h
			let factor = graphics.getScaleImagesAsPointerGetsCloserFactor(pos)
			if(factor > 1) { sizeX *= factor; sizeY *= factor }
			let halfSizeX = Math.round(sizeX*.5)
			let halfSizeY = Math.round(sizeY*.5)
			graphics.add(new DisplayImage(
				graphics.totalMatrix,
				align == 0  ? pos.x : align  == 1 ? pos.x-sizeX*.5 : pos.x-sizeX,
				valign == 0 ? pos.y : valign == 1 ? pos.y-sizeY*.5 : pos.y-sizeY,
				sizeX, sizeY,
				layer != -Number.MAX_VALUE ? layer : graphics.currentLayer, alpha * graphics.currentAlpha, graphics.currentClippingPath, null, image.file,
				`Image ${image.name} position:{${Math.round(pos.x)},${Math.round(pos.y)}} topLeft:{${Math.round(pos.x-halfSizeX)},${Math.round(pos.y-halfSizeY)}} bottomRight:{${Math.round(pos.x+halfSizeX)},${Math.round(pos.y+halfSizeY)}}`,
				location, pos.location, size.location,
				image.texture.imageOrCanvas,
				f.x1, f.y1, f.w, f.h,
				color
			))
		}
	
	// Draw an image and rotate it or flip it vertially or horizontally.
	//
	// Example: Draw the image "Idle" at the position {0,0} and rotate it by 45 degrees.
	//     Player
	//         tick
	//             drawImage Idle, pos:{0,0}, angle:45°
	// Image: drawImage1.png
	global js void drawImage: Image image	// The image to draw. PNG images in the "media" folder will automatically show up here
		                      Vector2 pos = {}	// By default, {0,0} is the center, {-960,-540} is the top left, {960,540} is the bottom right
		                      scale = 1.0	// Scale the image by this factor
		                      implicit Vector2 size = {}	// A float scales the image to that width keeping the aspect ratio, a vector stretches the image
		                      implicit Player[] visibleFor = null	// Only this player or list of players will see the image
		                      implicit frame = 0	// The frame to draw from a sequence of images (for example "Walk0.png", "Walk1.png", ...)
		                      implicit layer = float.minValue	// Higher layers are drawn in front of lower layers
		                      alpha = 1.0	// The opacity of the image (0: fully transparent, 1: fully visible)
		                      Color color = White	// Tint the image with this color
		                      angle = 0.0	// Rotate the image by this angle in radians (one full rotation is 2*pi)
		                      flipX = false	// Mirror the image horizontally
		                      flipY = false	// Mirror the image vertically
		                      SourceCodeLocation location
		if(angle == 0 && !flipX && !flipY) {
			graphics.drawImage(image, pos, scale, size, visibleFor, frame, layer, alpha, color, 1, 1, location)
		} else {
			if(graphics.isVisibleFor(visibleFor)) {
				if(!image.texture?.ensureIsAvailable()) return
				let f = image.frames[frame % image.frames.length]
				let sizeX = (size.x || f.w) * scale
				let sizeY = size.y ? size.y * scale : (sizeX/f.w)*f.h
				let factor = graphics.getScaleImagesAsPointerGetsCloserFactor(pos)
				if(factor > 1) { sizeX *= factor; sizeY *= factor }
				let matrix = graphics.totalMatrix.clone()
				matrix.move(pos)
				matrix.rotate(angle)
				if(flipX || flipY) matrix.scale(new Vector2(flipX ? -1:1, flipY ? -1:1	))
				let halfSizeX = Math.round(sizeX*.5)
				let halfSizeY = Math.round(sizeY*.5)
				graphics.add(new DisplayImage(
					matrix,
					-halfSizeX,
					-halfSizeY,
					sizeX, sizeY,
					layer != -Number.MAX_VALUE ? layer : graphics.currentLayer, alpha * graphics.currentAlpha, graphics.currentClippingPath, null, image.file,
					`Image ${image.name} position:{${Math.round(pos.x)},${Math.round(pos.y)}} topLeft:{${Math.round(pos.x-halfSizeX)},${Math.round(pos.y-halfSizeY)}} bottomRight:{${Math.round(pos.x+halfSizeX)},${Math.round(pos.y+halfSizeY)}}`,
					location, pos.location, size.location,
					image.texture.imageOrCanvas,
					f.x1, f.y1, f.w, f.h,
					color
				))
			}
		}

	// Animate of sequence of images with a given number of frames per second.
	//
	// Example: We place a sequence of images called "Walk0.png", "Walk1.png", "Walk2.png", etc... in the "media" folder. Then, we play this sequence with 10 frames per second.
	//     Player
	//         tick
	//             drawImage Walk, pos:{0,0}, framesPerSecond:10
	// Image: drawImage2.gif
	global void drawImage: Image image	// The image to draw. PNG images in the "media" folder will automatically show up here
		                   Vector2 pos = {}	// By default, {0,0} is the center, {-960,-540} is the top left, {960,540} is the bottom right
		                   scale = 1.0	// Scale the image by this factor
		                   implicit Vector2 size = {}	// A float scales the image to that width keeping the aspect ratio, a vector stretches the image
		                   implicit Player[] visibleFor = null	// Only this player or list of players will see the image
		                   framesPerSecond = 0	// Animate a sequence of images (for example "Walk0.png", "Walk1.png", "Walk2.png", ...)
						   frameOffset = 0	// Offset the animation. Use this to ensure several innstances of the animation are not in sync.
		                   frameCount = 0	// Only use this many frames from the sequence of images. A value of 0 with play all frames.
					       implicit layer = float.minValue	// Higher layers are drawn in front of lower layers
		                   alpha = 1.0	// The opacity of the image (0: fully transparent, 1: fully visible)
		                   Color color = White	// Tint the image with this color
		                   SourceCodeLocation location
		var frame = math.floor(input.rewindPlayhead * math.max(framesPerSecond, 0) / core.ticksPerSecond + frameOffset) mod (frameCount or image.frames.length);
		drawImage image, pos, scale, frame, size, visibleFor, layer, alpha, color, location
	
	// Draw an image, animate it and flip it horizontally or vertically.
	//
	// Example: We place a sequence of images called "Walk0.png", "Walk1.png", "Walk2.png", etc... in the "media" folder. Then, we play this sequence with 10 frames per second and flip each frame horizontally.
	//     Player
	//         tick
	//             drawImage Walk, pos:{0,0}, framesPerSecond:10, flipX:true
	// Image: drawImage3.gif
	global void drawImage: Image image	// The image to draw. PNG images in the "media" folder will automatically show up here
		                   Vector2 pos = {}	// By default, {0,0} is the center, {-960,-540} is the top left, {960,540} is the bottom right
		                   scale = 1.0	// Scale the image by this factor
		                   implicit Vector2 size = {}	// A float scales the image to that width keeping the aspect ratio, a vector stretches the image
		                   implicit Player[] visibleFor = null	// Only this player or list of players will see the image
		                   framesPerSecond = 0	// Animate a sequence of images (for example "Walk0.png", "Walk1.png", ...)
						   frameOffset = 0	// Offset the animation. Use this to ensure several innstances of the animation are not in sync.
		                   frameCount = 0	// Only use this many frames from the sequence of images. A value of 0 with play all frames.
		                   implicit layer = float.minValue	// Higher layers are drawn in front of lower layers
		                   alpha = 1.0	// The opacity of the image (0: fully transparent, 1: fully visible)
		                   Color color = White	// Tint the image with this color
		                   angle = 0.0	// Rotate the image by this angle in radians (one full rotation is 2*pi)
		                   flipX = false	// Mirror the image horizontally
		                   flipY = false	// Mirror the image vertically
		                   SourceCodeLocation location
		var frame = math.floor(input.rewindPlayhead * math.max(framesPerSecond, 0) / core.ticksPerSecond + frameOffset) mod (frameCount or image.frames.length);
		drawImage image, pos, scale, frame, size, angle, flipX, flipY, visibleFor, layer, alpha, color, location
	
	global importance:4 void drawImage: Image image	// The image to draw. PNG images in the "media" folder will automatically show up here
		                                Vector2 pos = {}	// By default, {0,0} is the center, {-960,-540} is the top left, {960,540} is the bottom right
		                                scale = 1.0	// Scale the image by this factor
		                                implicit Vector2 size = {}	// A float scales the image to that width keeping the aspect ratio, a vector stretches the image
		                                implicit Player[] visibleFor = null	// Only this player or list of players will see the image
		                                implicit Player[] clickableBy = null	// Only this player or list of players can touch or click the image
		                                implicit frame = 0	// The frame to draw from a sequence of images (for example "Walk0.png", "Walk1.png", ...)
		                                implicit layer = float.minValue	// Higher layers are drawn in front of lower layers
		                                alpha = 1.0	// The opacity of the image (0: fully transparent, 1: fully visible)
		                                Color color = White	// Tint the image with this color
	                                    HorizontalAlignment align = Center	// The horizontal alignment of the image
		                                VerticalAlignment valign = Middle	// The vertical alignment of the image
			                            clickableMargin = Vector2(16,16)	// The margin around the image within which it is clickable
		                                showClickableArea = false	// Highlight the clickable area for debugging
		                                hotkey = KeyCode.None	// This keyboard shortcut will execute the onClick handler
		                                void(Touch touch) onClick	// Execute this code when the user touches or clicks the image or presses the hotkey
		                                SourceCodeLocation location
		drawImage image, pos, scale, frame, size, visibleFor, layer, alpha, color, align, valign, location
			
		// Handle click (only visible buttons are clickable)
		let effectiveClickableBy = getClickableBy(visibleFor, clickableBy)
			if size.x == 0 and size.y == 0	then size = image.size; else
			if size.y == 0	then size.y = size.x * image.size.y / image.size.x
			input.onTouchDown pos, size + clickableMargin, align, valign, by:effectiveClickableBy, showClickableArea, do:onClick
			if hotkey
				input.onKeyDown hotkey, by:effectiveClickableBy
					onClick null

	// Draw an image and execute code when the player touches or clicks the image.
	//
	// Example: If the current player instance clicks the image or 16 pixels around it, we print the exact position that was clicked. If other players will click the image, nothing will happen.
	//     Player
	//         tick
	//             drawImage Idle, pos:{0,0}, clickableMargin:{16,16}, clickableBy:me
	//                 print "The image was clicked at {touch.position}"
	// Image: drawImage0.png
	global importance:4 void drawImage: Image image	// The image to draw. PNG images in the "media" folder will automatically show up here
		                                Vector2 pos = {}	// By default, {0,0} is the center, {-960,-540} is the top left, {960,540} is the bottom right
		                                scale = 1.0	// Scale the image by this factor
						                implicit Vector2 size = {}	// A float scales the image to that width keeping the aspect ratio, a vector stretches the image
		                                implicit Player[] visibleFor = null	// Only this player or list of players will see the image
		                                implicit Player[] clickableBy = null	// Only this player or list of players can touch or click the image
		                                implicit frame = 0	// The frame to draw from a sequence of images (for example "Walk0.png", "Walk1.png", ...)
		                                implicit layer = float.minValue	// Higher layers are drawn in front of lower layers
		                                alpha = 1.0	// The opacity of the image (0: fully transparent, 1: fully visible)
		                                Color color = White	// Tint the image with this color
		                                angle = 0.0	// Rotate the image by this angle in radians (one full rotation is 2*pi)
		                                flipX = false	// Mirror the image horizontally
		                                flipY = false	// Mirror the image vertically
		                                clickableMargin = Vector2(16,16)	// The margin around the image within which it is clickable
		                                showClickableArea = false	// Highlight the clickable area for debugging
		                                hotkey = KeyCode.None	// This keyboard shortcut will execute the onClick handler
		                                void(Touch touch) onClick	// Execute this code when the user touches or clicks the image or presses the hotkey
		                                SourceCodeLocation location
		drawImage image, pos, scale, frame, size, visibleFor, layer, alpha, color, angle, flipX, flipY, location
			
		// Handle click (only visible buttons are clickable)
		let effectiveClickableBy = getClickableBy(visibleFor, clickableBy)
			if size.x == 0 and size.y == 0	then size = image.size; else
			if size.y == 0	then size.y = size.x * image.size.y / image.size.x
			input.onTouchDown pos, size + clickableMargin, by:effectiveClickableBy, showClickableArea, do:onClick
			if hotkey
				input.onKeyDown hotkey, by:effectiveClickableBy
					onClick null

	global js void drawSlicedImage: Image image
		                            Vector2 pos = {}
		                            implicit Vector2 size = {}
		                            implicit Player[] visibleFor = null
								    implicit frame = 0
		                            implicit layer = float.minValue
		                            alpha = 1.0
		                            Color color = White
								    float leftSlice = 0.0
								    float rightSlice = 0.0
		                            HorizontalAlignment align = Center  // The horizontal alignment of the image
		                            VerticalAlignment valign = Middle   // The vertical alignment of the image
		                            SourceCodeLocation location
		if(graphics.isVisibleFor(visibleFor)) {
			if(!image?.texture?.ensureIsAvailable()) return
			let f = image.frames[frame % image.frames.length]
			let factor = size.y ? size.y / f.h : 1
			let scaledLeftSlice = leftSlice * factor
			let scaledRightSlice = rightSlice * factor
			let sizeX = size.x >= scaledLeftSlice + scaledRightSlice + 1 ? size.x : scaledLeftSlice + scaledRightSlice
			let sizeY = size.y || f.h
			let x = align == 0  ? pos.x : align  == 1 ? pos.x-sizeX*.5 : pos.x-sizeX
			let y = valign == 0 ? pos.y : valign == 1 ? pos.y-sizeY*.5 : pos.y-sizeY
			graphics.add(new DisplayImage(
				graphics.totalMatrix,
				x,
				y,
				scaledLeftSlice, 
				sizeY,
				layer != -Number.MAX_VALUE ? layer : graphics.currentLayer, alpha * graphics.currentAlpha, graphics.currentClippingPath, null, image.file,
				`Image ${image.name} Left Slice`,
				location, pos.location, size.location,
				image.texture.imageOrCanvas,
				f.x1, f.y1, leftSlice, f.h,
				color
			))
			graphics.add(new DisplayImage(
				graphics.totalMatrix,
				x + scaledLeftSlice,
				y,
				sizeX - scaledLeftSlice - scaledRightSlice, 
				sizeY,
				layer != -Number.MAX_VALUE ? layer : graphics.currentLayer, alpha * graphics.currentAlpha, graphics.currentClippingPath, null, image.file,
				`Image ${image.name} Middle Slice`,
				location, pos.location, size.location,
				image.texture.imageOrCanvas,
				f.x1+leftSlice, f.y1, f.w-leftSlice-rightSlice, f.h,
				color
			))
			graphics.add(new DisplayImage(
				graphics.totalMatrix,
				x + (sizeX-scaledRightSlice),
				y,
				scaledRightSlice, 
				sizeY,
				layer != -Number.MAX_VALUE ? layer : graphics.currentLayer, alpha * graphics.currentAlpha, graphics.currentClippingPath, null, image.file,
				`Image ${image.name} Right Slice`,
				location, pos.location, size.location,
				image.texture.imageOrCanvas,
				f.x1+f.w-rightSlice, f.y1, rightSlice, f.h,
				color
			))
		}
		
	global js void drawPartialImage: Image image	// The image to draw. PNG images in the "media" folder will automatically show up here
		                             Vector2 pos = {}	// By default, {0,0} is the center, {-960,-540} is the top left, {960,540} is the bottom right
		                             scale = 1.0	// Scale the image by this factor
		                             implicit Vector2 size = {}	// A float scales the image to that width keeping the aspect ratio, a vector stretches the image
		                             implicit Vector2 sourcePosition = {}	// The position of the source image to draw
							         implicit Vector2 sourceSize = {}	// The size of the source image to draw
							         implicit Player[] visibleFor = null	// Only this player or list of players will see the image
		                             implicit frame = 0	// The frame to draw from a sequence of images (for example "Walk0.png", "Walk1.png", ...)
		                             implicit layer = float.minValue	// Higher layers are drawn in front of lower layers
		                             alpha = 1.0	// The opacity of the image (0: fully transparent, 1: fully visible)
		                             Color color = White	// Tint the image with this color
		                             HorizontalAlignment align = Center	// The horizontal alignment of the image
		                             VerticalAlignment valign = Middle	// The vertical alignment of the image
		                             SourceCodeLocation location
		if(graphics.isVisibleFor(visibleFor)) {
			if(!image?.texture?.ensureIsAvailable()) return
			let f = image.frames[frame % image.frames.length]
			let sizeX = (size.x || f.w) * scale
			let sizeY = size.y ? size.y * scale : (sizeX/f.w)*f.h
			let factor = graphics.getScaleImagesAsPointerGetsCloserFactor(pos)
			if(factor > 1) { sizeX *= factor; sizeY *= factor }
			let halfSizeX = Math.round(sizeX*.5)
			let halfSizeY = Math.round(sizeY*.5)
			graphics.add(new DisplayImage(
				graphics.totalMatrix,
				align == 0  ? pos.x : align  == 1 ? pos.x-sizeX*.5 : pos.x-sizeX,
				valign == 0 ? pos.y : valign == 1 ? pos.y-sizeY*.5 : pos.y-sizeY,
				sizeX, sizeY,
				layer != -Number.MAX_VALUE ? layer : graphics.currentLayer, alpha * graphics.currentAlpha, graphics.currentClippingPath, null, image.file,
				`PartialImage ${image.name} position:{${Math.round(pos.x)},${Math.round(pos.y)}} topLeft:{${Math.round(pos.x-halfSizeX)},${Math.round(pos.y-halfSizeY)}} bottomRight:{${Math.round(pos.x+halfSizeX)},${Math.round(pos.y+halfSizeY)}}`,
				location, pos.location, size.location,
				image.texture.imageOrCanvas,
				f.x1 + sourcePosition.x, f.y1+sourcePosition.y, sourceSize.x || size.x || f.w, sourceSize.y || size.y || f.h,
				color
			))
		}
	// ------------------------------------------------------- Text -------------------------------------------------------
	
	// Draw text on the screen.
	//
	// Example: If the current player instance is the winner, we show "You've won!" to the current player instance. To use a custom font, just copy a TTF, WOFF or WOFF2 file to the "media" folder and it will automatically be imported.
	//     Player
	//         tick
	//             if winner == me
	//                 drawText "You've won!", size:100, color:Black, font:OpenSans, visibleFor:me
	// Image: drawText.png
	importance:4
	global drawText: implicit string text	// A string or anything that can be converted into a string (for example, an interger or a float)
		             Vector2 pos = {}	// By default, {0,0} is the center, {-960,-540} is the top left, {960,540} is the bottom right
		             implicit Vector2 size = {}	// The font size of the text
		             Color color = null	// The color of the text
		             HorizontalAlignment align = Center	// The horizontal alignment of the text
		             VerticalAlignment valign = Middle	// The vertical alignment of the text
		             FontStyle style = Normal	// Whether the text should be bold or normal style
		             Font font = null	// To use a custom font, just copy a TTF, WOFF or WOFF2 file to the "media" folder
		             Color outlineColor = null	// The color of the outline around the text
		             outlineWidth = 0.0	// The width of the outline around the text in pixels
		             implicit layer = float.minValue	// Higher layers are drawn in front of lower layers
		             alpha = 1.0	// The opacity of the text (0: fully transparent, 1: fully visible)
		             angle = 0.0	// Rotate the image by this angle in radians (one full rotation is 2*pi)
		             implicit Player[] visibleFor = null	// Only this player or list of players will see the text
		             implicit Player[] clickableBy = null	// Only this player or list of players can touch or click the text
		             clickableMargin = Vector2(16,16)	// The margin around the text within which it is clickable
		             showClickableArea = false	// Highlight the clickable area for debugging
		             hotkey = KeyCode.None	// This keyboard shortcut will execute the onClick handler
		             overflow = TextOverflow.Scale	// Should text that exceeds the max width be hidden or wrapped?
		             maxWidth = 0.0	// The maximum width of line when overflow is set 'Scale', 'CutOff', 'Wrap', 'WrapAndScale', 'WrapAndCutOff' or 'WrapAndEllipsis'
		             maxHeight = 0.0	// The maximum height of the text when overflow is set 'WrapAndScale', 'WrapAndCutOff' or 'WrapAndEllipsis'
		             lineHeight = 0.0	// The height of each line when overflow is set to 'Wrap'
		             void(Touch touch) onClick = null	// Execute this code when the user touches or clicks the text or presses the hotkey
		             SourceCodeLocation location
		if not text then return 0
		bool isVisible = isVisibleFor(visibleFor)
		Font effectiveFont = font || currentFont
		int fontSize = math.floor(size.y || size.x || currentFontSize)
		float sizeX, sizeY
		string[] lines = null
		float[] lineOffsets = null
		float effectiveLineHeight
		float offsetX, offsetY

		// Not drawn and not clickable (every replayed step, text visible to other players only): only the returned height matters.
		// Without maxWidth and maxHeight it doesn't depend on the text width, so skip measuring every word like the single-line
		// path below does. The layout makes one line per line break plus one for the text after the last break unless that is
		// empty or only spaces - the height must be identical to the full layout, apps may store it in synced state
		if not isVisible and onClick == null and not maxWidth and not maxHeight and text.includes("\n")
			int lineCount = text.split("\n").length - 1
			if text.substring(text.lastIndexOf("\n") + 1).replaceAll(" ", "") then lineCount++
			effectiveLineHeight = lineHeight || fontSize*1.3
			return lineCount * effectiveLineHeight - (effectiveLineHeight - fontSize * effectiveFont.actualHeightFactor)

		if ((overflow == Wrap or overflow == WrapAndScale or overflow == WrapAndCutOff or overflow == WrapAndEllipsis or overflow == Ellipsis) and maxWidth)
		or text.includes("\n")
			if maxWidth == 0	then maxWidth = float.maxValue
			if overflow == Ellipsis	then maxWidth -= getTextWidth("...", fontSize, effectiveFont, style)
			// Split text into words
			string word
			string[] words
			for text.length
				let c = text[.]
				if c == " "
					if word then words.add word
					word = ""
				else
				if c == "\n"
					words.add word + "\n"
					word = ""
				else
					word += c
			if word then words.add word
				
			float factor = -alignmentFactor[align]
			while true
				// Layout lines
				let spaceWidth = getTextWidth(" ", {x:fontSize}, effectiveFont, style)
				lines = []
				float totalWidth
				string line
				for w in words
					float wordWidth = getTextWidth(w, {x:fontSize}, effectiveFont, style)
					if totalWidth + wordWidth > maxWidth
						if overflow == Ellipsis then line = line.trimEnd + "..."

						if line
							// Finish the line and start a new line with the current word
							lines.add line.trimEnd
							line = w + " "
							totalWidth = wordWidth + spaceWidth
						else
							// A single word is already too wide for the line
							// Create a line with this word start a new empty line
							lines.add w.trimEnd
							line = ""
							totalWidth = 0

						if overflow == Ellipsis or overflow == CutOff
							line = ""
							break
					else
						line += w + " "
						totalWidth += wordWidth + spaceWidth

					if w[w.length-1] == "\n"
						lines.add line.trimEnd
						line = ""
						totalWidth = 0

				// The trailing space and line break are not drawn, so they must not be measured (canvas draws them as spaces)
				if line then lines.add line.trimEnd

				// Calculate offset for each line and find widest line
				string widestLine
				sizeX = -1
				lineOffsets = []
				for lines
					float lineSizeX = getTextWidth(. size:fontSize, effectiveFont, style)
					lineOffsets.add lineSizeX * factor
					if lineSizeX > sizeX
						sizeX = lineSizeX
						widestLine = .

				if overflow == WrapAndScale and sizeX > maxWidth
					// Scale
					fontSize = math.floor(fontSize * maxWidth/sizeX)
					sizeX = getTextWidth(widestLine, {x:fontSize}, effectiveFont, style)
					while sizeX > maxWidth
						sizeX = getTextWidth(widestLine, {x:--fontSize}, effectiveFont, style)

					for lines
						lineOffsets[i] = getTextWidth(. size:fontSize, effectiveFont, style)*factor

				effectiveLineHeight = lineHeight || fontSize*1.3
				sizeY = lines.length * effectiveLineHeight - (effectiveLineHeight - fontSize * effectiveFont.actualHeightFactor)

				if overflow == WrapAndScale and maxHeight and sizeY > maxHeight and fontSize > 1
					// Scale down to fit maxHeight (at least 1 less than before), then relayout the text and check again
					int scaledFontSize = math.ceil(fontSize * maxHeight/sizeY)
					if scaledFontSize >= fontSize then scaledFontSize = fontSize-1
					fontSize = scaledFontSize < 1 ? 1 : scaledFontSize
				else
					break

			if (overflow == WrapAndCutOff or overflow == WrapAndEllipsis) and maxHeight and sizeY > maxHeight
				// Hide the lines that don't fit
				int visibleLineCount = math.floor((maxHeight - fontSize * effectiveFont.actualHeightFactor) / effectiveLineHeight) + 1
				if visibleLineCount < 1 then visibleLineCount = 1
				if visibleLineCount < lines.length
					lines.setLength visibleLineCount
					lineOffsets.setLength visibleLineCount
					if overflow == WrapAndEllipsis
						// Display "..." at the end of the last visible line, dropping trailing words so it stays inside maxWidth
						string lastLine = lines[visibleLineCount-1].trimEnd
						float lastLineSizeX = getTextWidth(lastLine + "...", {x:fontSize}, effectiveFont, style)
						while lastLineSizeX > maxWidth
							let lastSpace = lastLine.lastIndexOf(" ")
							if lastSpace < 0 then break
							lastLine = lastLine.substring(0 to lastSpace).trimEnd
							lastLineSizeX = getTextWidth(lastLine + "...", {x:fontSize}, effectiveFont, style)
						lines[visibleLineCount-1] = lastLine + "..."
						lineOffsets[visibleLineCount-1] = lastLineSizeX * factor
						if lastLineSizeX > sizeX then sizeX = lastLineSizeX
					sizeY = visibleLineCount * effectiveLineHeight - (effectiveLineHeight - fontSize * effectiveFont.actualHeightFactor)
							
		else
			if isVisible or onClick != null
				sizeX = getTextWidth(text, {x:fontSize}, effectiveFont, style)
				
				if overflow == Scale and maxWidth
					// Scale
					if sizeX > maxWidth
						fontSize = math.floor(fontSize * maxWidth/sizeX)
						sizeX = getTextWidth(text, {x:fontSize}, effectiveFont, style)
						while sizeX > maxWidth
							sizeX = getTextWidth(text, {x:--fontSize}, effectiveFont, style)
			
			effectiveLineHeight = effectiveLineHeight || fontSize*1.5			
			sizeY = fontSize * effectiveFont.actualHeightFactor
			offsetX = -alignmentFactor[ align]*sizeX
		offsetY = -alignmentFactor[valign]*sizeY
			
		if isVisible
			Matrix2D matrix
			float x, y
			if not angle then	matrix = totalMatrix; x = pos.x; y = pos.y
			else	matrix = totalMatrix.clone().move(pos).rotate(angle); x = 0; y = 0
			let halfSizeX = math.round(sizeX*.5)
			let halfSizeY = math.round(sizeY*.5)
			let effectiveColor = color || currentColor
			items.add new DisplayText(
				matrix,
				x + offsetX,
				y + offsetY,
				sizeX, sizeY, 
				layer != float.minValue ? layer : graphics.currentLayer, (alpha * graphics.currentAlpha).clamp(0 to 1), currentClippingPath, null, text,
				"Text \"{text.replaceAll("\n", "\\n").replaceAll("\"", "\\\"")}\" pos:\{{math.round(pos.x)},{math.round(pos.y)}\} size:{math.round(sizeX)} topLeft:\{{math.round(pos.x-halfSizeX)},{math.round(pos.y-halfSizeY)}\} bottomRight:\{{math.round(pos.x+halfSizeX)},{math.round(pos.y+halfSizeY)}\} color:{effectiveColor}",
				location, pos.location, size.location,
				effectiveColor ? effectiveColor.hex : null, 
				outlineColor ? outlineColor.hex : null,
				outlineWidth || currentLineWidth,
				effectiveFont.offset.y*sizeY,
				(style ? "bold ":"")+fontSize+"px "+effectiveFont.name,
				lines,
				lineOffsets,
				effectiveLineHeight
			)
		
		if onClick != null
			// Handle click (only visible buttons are clickable)
			let effectiveClickableBy = getClickableBy(visibleFor, clickableBy)
				Vector2 effectiveSize = {sizeX + clickableMargin.x, sizeY + clickableMargin.y}
				input.onTouchDown {pos.x - alignmentFactor[align]*sizeX - clickableMargin.x/2, pos.y + offsetY - clickableMargin.y/2}, size:effectiveSize, by:effectiveClickableBy, showClickableArea, align:Left, valign:Top, do:onClick
				if hotkey
					input.onKeyDown hotkey, by:effectiveClickableBy
						onClick null
			
		return sizeY
		
	// Draw text with segments highlighted which are surrounded by given characters.
	//
	// Example:
	//     drawTextWithHighlight "Kate se «da vuelta».", pos:{0,0}, highlights:[
	//         { "«"  to: "»"  color:White, backgroundColor:app.primaryColor, padding:{12,3}, cornerRadius:12 }
	//         { "\"" to: "\"" color:White, backgroundColor:app.helpingColor, padding:{12,3}, cornerRadius:12 }
	//     ]
	global float drawTextWithHighlight: implicit string text	// A string or anything that can be converted into a string (for example, an interger or a float)
		                                Vector2 pos = {}	// By default, {0,0} is the center, {-960,-540} is the top left, {960,540} is the bottom right
		                                TextHighlight[] highlights = []	// Sepecifies which characters surround a sections and how it should be highlighted
		                                implicit Vector2 size = {}	// The font size of the text
		                                Color color = null	// The color of the text
		                                HorizontalAlignment align = Center	// The horizontal alignment of the text
		                                VerticalAlignment valign = Middle	// The vertical alignment of the text
		                                FontStyle style = Normal	// Whether the text should be bold or normal style
		                                Font font = null	// To use a custom font, just copy a TTF, WOFF or WOFF2 file to the "media" folder
		                                Color outlineColor = null	// The color of the outline around the text
		                                outlineWidth = 0.0	// The width of the outline around the text in pixels
		                                implicit layer = float.minValue	// Higher layers are drawn in front of lower layers
		                                alpha = 1.0	// The opacity of the text (0: fully transparent, 1: fully visible)
		                                angle = 0.0	// Rotate the image by this angle in radians (one full rotation is 2*pi)
		                                implicit Player[] visibleFor = null	// Only this player or list of players will see the text
		                                implicit Player[] clickableBy = null	// Only this player or list of players can touch or click the text
		                                clickableMargin = Vector2(16,16)	// The margin around the text within which it is clickable
		                                showClickableArea = false	// Highlight the clickable area for debugging
		                                hotkey = KeyCode.None	// This keyboard shortcut will execute the onClick handler
		                                overflow = TextOverflow.Scale	// Should text that exceeds the max width be hidden or wrapped?
		                                float maxWidth = float.maxValue	// The maximum width of line when overflow is set 'Scale', 'Hidden' or 'Wrap'
		                                float maxHeight = 0.0	// The maximum height of the text when overflow is set 'WrapAndScale', 'WrapAndCutOff' or 'WrapAndEllipsis'
		                                float lineHeight = 0.0	// The height of each line when overflow is set to 'Wrap'
		                                void(Touch touch) onClick = null	// Execute this code when the user touches or clicks the text or presses the hotkey
		                                SourceCodeLocation location
		bool isVisible = isVisibleFor(visibleFor)
		Font effectiveFont = font || currentFont
		int fontSize = math.floor(size.y || size.x || currentFontSize)
		float sizeX, sizeY
		float effectiveLineHeight = lineHeight or fontSize*1.3
		float offsetX, offsetY
		text = text.trim
	
		// Split text into words
		string word
		string[] words
		for text.length
			let c = text[.]
			if c == " "
				if word then words.add word
				word = ""
			else
			if c == "\n"
				words.add word + "\n"
				word = ""
			else
				word += c
		if word then words.add word
			
		// Layout lines
		TextSegment segment
		TextSegment[] segments
		TextHighlight highlight
		while true
			effectiveLineHeight = lineHeight or fontSize*1.3
			let spaceWidth = getTextWidth(" ", {x:fontSize}, effectiveFont, style)
			segment = {}
			segments = [ segment ]
			highlight = null
			
			for w in words
				string suffix, prefix
				float suffixWidth, prefixWidth
				TextHighlight startHighlight, endHighlight
				int startIndex
				float expectedSegmentWidth = segment.size.x
			
				if not highlight
					// Find highlight start character
					for highlights
						startIndex = w.indexOf .from
						if startIndex != -1
							startHighlight = .
							if startIndex > 0
								prefix = w[..startIndex]
								prefixWidth = getTextWidth(prefix size:fontSize, effectiveFont, style)
								expectedSegmentWidth += prefixWidth
							w = w[startIndex+1..]
							expectedSegmentWidth += .margin.x + .padding.x*2
							break
						
				if highlight or startHighlight
					// Find highlight end character
					for highlights
						int endIndex = w.indexOf .to, startIndex+1
						if endIndex != -1
							endHighlight = .
							if endIndex < w.length-1
								suffix = w[endIndex+1..]
								suffixWidth = getTextWidth(suffix size:fontSize, effectiveFont, style)
								expectedSegmentWidth += suffixWidth
							w = w[..endIndex]
							break
		
				// Measure current word
				float wordWidth = getTextWidth(w, size:fontSize, effectiveFont, style)
			
				// Is there something in the current line?
				if segment.text or segment.position.x > 0
					expectedSegmentWidth += spaceWidth
					if highlight then expectedSegmentWidth += highlight.margin.x
				
					// Check if the current word still fits in the line
					if segment.position.x + expectedSegmentWidth + wordWidth > maxWidth
						if highlight == null or highlight.wrap
							segments.add segment = {position:{0, segment.position.y}, highlight, size:highlight ? highlight.padding*2 : {}}
						segment.position.x = 0
						segment.position.y += effectiveLineHeight
			
				// Space between words
				if segment.text or segment.position.x > 0
					segment.text += " "
					segment.size.x += spaceWidth
		
				// Start highlight
				if startHighlight
					if prefix
						segment.text += prefix
						segment.size.x += prefixWidth
					highlight = startHighlight
					segments.add segment = { position:{segment.position.x + segment.size.x + highlight.margin.x, segment.position.y}, highlight, size:highlight.padding*2 }
				
				// Add word
				segment.text += w
				segment.size.x += wordWidth
				
				// End highlight
				if endHighlight
					segments.add segment = { position:{segment.position.x + segment.size.x + highlight.margin.x, segment.position.y} }
					highlight = null
					if suffix
						segment.text += suffix
						segment.size.x += suffixWidth
					
				if segment.text[segment.text.length-1] == "\n"
					segments.add segment = {position:{0, segment.position.y + effectiveLineHeight}, highlight, size:highlight ? highlight.padding*2 : {}}

			sizeY = segments ? segments.last.position.y + fontSize : 0

			if overflow == WrapAndScale and maxHeight and sizeY > maxHeight and fontSize > 1
				// Scale down to fit maxHeight (at least 1 less than before), then relayout the text and check again
				int scaledFontSize = math.ceil(fontSize * maxHeight/sizeY)
				if scaledFontSize >= fontSize then scaledFontSize = fontSize-1
				fontSize = scaledFontSize < 1 ? 1 : scaledFontSize
			else
				break

		if (overflow == WrapAndCutOff or overflow == WrapAndEllipsis) and maxHeight and sizeY > maxHeight
			// Hide the lines that don't fit
			int visibleLineCount = math.floor((maxHeight - fontSize) / effectiveLineHeight) + 1
			if visibleLineCount < 1 then visibleLineCount = 1
			float maxVisibleY = (visibleLineCount-1) * effectiveLineHeight + 0.5
			while segments and segments.last.position.y > maxVisibleY
				segments.removeAt segments.length-1
			if overflow == WrapAndEllipsis
				// Display "..." at the end, dropping trailing words so the dots stay inside maxWidth
				float dotsWidth = getTextWidth("...", {x:fontSize}, effectiveFont, style)
				while segments
					let lastSegment = segments.last
					bool isLineStart = segments.length == 1 or segments[segments.length-2].position.y != lastSegment.position.y
					int lastSpace = lastSegment.text.trimEnd.lastIndexOf(" ")
					if lastSegment.position.x + lastSegment.size.x + dotsWidth <= maxWidth
					or (lastSpace < 0 and isLineStart)
						// Append the dots (a single word at the start of the line that is too wide keeps them anyway)
						string withDots = lastSegment.text.trimEnd + "..."
						lastSegment.size.x += getTextWidth(withDots, {x:fontSize}, effectiveFont, style) - getTextWidth(lastSegment.text, {x:fontSize}, effectiveFont, style)
						lastSegment.text = withDots
						break
					if lastSpace >= 0
						// Drop the trailing word
						string shortened = lastSegment.text.substring(0 to lastSpace)
						lastSegment.size.x -= getTextWidth(lastSegment.text, {x:fontSize}, effectiveFont, style) - getTextWidth(shortened, {x:fontSize}, effectiveFont, style)
						lastSegment.text = shortened
					else
						// The segment ran out of words, continue with the previous segment on the same line
						segments.removeAt segments.length-1

		// Align
		float factor = alignmentFactor[align]
		int lineStartIndex
		float lineWidth
		for segments.length + 1 as index
			let s = segments[index]
			if not s or s.position.x == 0
				for i = lineStartIndex to index
					segments[i].position.x -= lineWidth * factor
				lineStartIndex = index
				lineWidth = 0
			if index < segments.length
				lineWidth += s.size.x
				
		segments.each.size.y = fontSize
		sizeY = segments ? segments.last.position.y + fontSize : 0
		offsetY = -alignmentFactor[valign]*sizeY
			
		if isVisible
			Matrix2D matrix
			float x, y
			if not angle then matrix = totalMatrix; x = pos.x; y = pos.y
			else          matrix = totalMatrix.clone().move(pos).rotate(angle); x = 0; y = 0
			items.add new DisplayTextWithHighlights(
				matrix,
				x + offsetX,
				y + offsetY,
				sizeX, sizeY, 
				layer != float.minValue ? layer : graphics.currentLayer, alpha * graphics.currentAlpha, currentClippingPath, null, text,
				"Text \"{text}\" pos:\{{math.round(pos.x)},{math.round(pos.y)}\} size:{math.round(size.x)}",
				location, pos.location, size.location,
				(color || currentColor).hex, 
				outlineColor ? outlineColor.hex : null,
				outlineWidth || currentLineWidth,
				effectiveFont.offset.y*sizeY,
				(style ? "bold ":"")+fontSize+"px "+effectiveFont.name,
				segments
			)
		
		if onClick != null
			// Handle click (only visible buttons are clickable)
			let effectiveClickableBy = getClickableBy(visibleFor, clickableBy)
				Vector2 effectiveSize = {sizeX + clickableMargin.x, sizeY + clickableMargin.y}
				input.onTouchDown pos, size:effectiveSize, by:effectiveClickableBy, showClickableArea, do:onClick
				if hotkey
					input.onKeyDown hotkey, by:effectiveClickableBy
						onClick null
						
		return sizeY
			
	// Draw text around a circle.
	// 
	// Example: Draw text around a circular video
	//     drawVideo me, pos:pos, shape:Circle, size:radius*2-40
	//     drawCircularText "Made up by", pos:pos, size:30, radius, angle:-pi
	global drawCircularText: implicit string text                 // A string or anything that can be converted into a string (for example, an interger or a float)
		                     Vector2 pos = {}                // By default, {0,0} is the center, {-960,-540} is the top left, {960,540} is the bottom right
		                     size = 0.0                           // The font size of the text
		                     Color color = null                   // The color of the text
		                     Font font = null                     // To use a custom font, just copy a TTF, WOFF or WOFF2 file to the "media" folder
		                     implicit layer = float.minValue        // Higher layers are drawn in front of lower layers
		                     radius = 100.0                       // The radius of the circle to draw the text around
		                     angle = 0.0                          // The angle of the center of the text in turn (0: top, 0.25: right, 0.5: bottom, -0.25: left)
		                     spacing = .2                         // The spacing between the letters of the text
		                     implicit Player[] visibleFor = null  // Only this player or list of players will see the text
		                     SourceCodeLocation location
		Font effectiveFont = font || currentFont
		int fontSize = math.floor(size || currentFontSize)
		float totalWidth = graphics.getTextWidth text, fontSize, effectiveFont
		float startAngle = angle - totalWidth/2*spacing/radius
		float prevWidth
		for text as letter
			float width = graphics.getTextWidth text[..i+1], fontSize, effectiveFont
			float centerOfLetter = (width+prevWidth)/2
			prevWidth = width
			float angleOfLetter = startAngle + centerOfLetter*spacing/radius
			drawText text:letter, pos+math.getVectorForAngle(angleOfLetter, radius), fontSize, color, effectiveFont, layer, angleOfLetter, visibleFor, location

	// ------------------------------------------------------- Button -------------------------------------------------------
	
	// Draw a button made up of an image and a text and execute code when its touched or clicked.
	//
	// Example: If the current player instance touches or clicks the image or 16 pixels around it, we print the exact position that was touched. If other players will touch the image, nothing will happen.
	//     Player
	//         bool done
	//         tick
	//             if not done
	//                 drawButton "I'm done", image:Button, visibleFor:me
	//                     done = true
	// Image: drawButton.png
	global void drawButton: Image image = null                   // The image of the button. PNG images in the "media" folder will automatically show up here
		                    text = ""                            // The text of the button
		                    Vector2 pos = {}                // By default, {0,0} is the center, {-960,-540} is the top left, {960,540} is the bottom right
		                    implicit Vector2 size = {}           // A float scales the image to that width keeping the aspect ratio, a vector stretches the image
		                    frame = -1                           // The frame from a sequence of images (for example "Button0.png", "Button1.png", ...)
		                    Color textColor = null               // The color of the text
		                    textSize = 24.0                      // The font size in pixels   
		                    textOffset = Vector2(0,0)            // Draw the text at this offset to the image
		                    clickableMargin = Vector2(16,16)     // The margin around the button within which it is clickable
		                    showClickableArea = false            // Highlight the clickable area for debugging
		                    scaleOnHover = 1.0                   // Scale the button by this factor when the mouse hovers over the button
		                    frameOnHover = 1                     // Draw this frame when the mouse hovers over the button
		                    Color textColorOnHover = null        // Draw the text in this color when the mouse hovers over the button
		                    Image accentImage = null             // Draw this image tited with the accent color on top of the button
		                    Color accentColor = null             // Tint the accent image with this color, defaults to the color of the local player
		                    implicit Player[] visibleFor = null  // Only this player or list of players will see the button
		                    implicit Player[] clickableBy = null // Only this player or list of players can touch or click the button
		                    hotkey = KeyCode.None                    // This keyboard shortcut will execute the onClick handler
		                    implicit layer = float.minValue        // Higher layers are drawn in front of lower layers
		                    alpha = 1.0                          // The opacity of the button (0: fully transparent, 1: fully visible)
		                    enabled = true                       // When not enabled, the button isn't clickable and is drawn transparently (50% by default)
		                    alphaWhenDisabled = .5               // The opacity of the button will be multiplied with this factor when its disabled
		                    markAsHandled = true                 // Mark the touch as handled so it won't trigger more touch events. Buttons that only exist on SOME clients (drawn behind a client-local condition) must pass false: touch.handled is rolled-back state, and marking it on one client forks the checksums
		                    void(Touch touch) onClick = null     // Execute this code when the user touches or clicks the button or presses the hotkey
	                        SourceCodeLocation location
		float scale = 1.0
		Vector2 effectiveSize = image ? getEffectiveSize(image.size, size) : {getTextWidth(text, size:textSize), textSize}
		let effectiveClickableBy = getClickableBy(visibleFor, clickableBy)
		if enabled and effectiveClickableBy and onClick != null
			// Handle click (only visible buttons are clickable)
			Vector2 sizeWithMargin = effectiveSize + clickableMargin
			bool switchFrameOnHover = frameOnHover != -1 and frame == -1 and (image?.frames.length > frameOnHover or accentImage?.frames.length > frameOnHover)
			if switchFrameOnHover or scaleOnHover != 1.0 or textColorOnHover
				input.onTouchOver pos, sizeWithMargin, by:effectiveClickableBy
					if textColorOnHover	then textColor = textColorOnHover
					if switchFrameOnHover	then frame = frameOnHover
					if scaleOnHover != 1.0	then scale = scaleOnHover
			input.onTouchDown pos, sizeWithMargin, by:effectiveClickableBy, showClickableArea, markAsHandled, do:onClick
			if hotkey
				input.onKeyDown hotkey, by:effectiveClickableBy
					onClick null
					
		if isVisibleFor(visibleFor)
			if frame == -1	then frame = 0
			if scale != 1.0	then textSize = math.round(textSize * scale); effectiveSize *= scale
			let effectiveLayer = layer != float.minValue ? layer : math.floor(graphics.currentLayer)
			let effectiveAlpha = enabled ? alpha : alpha * alphaWhenDisabled
			if text then drawText text, pos+textOffset, textSize, textColor, visibleFor, layer:effectiveLayer+2, alpha:effectiveAlpha, location
			if accentImage
				if not accentColor
					if effectiveClickableBy and effectiveClickableBy[0] then	accentColor = effectiveClickableBy[0].playerColor
					else	accentColor = input.localPlayer.playerColor
				drawImage accentImage, pos, frame, effectiveSize, visibleFor, layer:effectiveLayer+1, alpha:effectiveAlpha, location, color:accentColor
			if image then drawImage image, pos, frame, effectiveSize, visibleFor, layer:effectiveLayer, alpha:effectiveAlpha, location
			
			
	// ------------------------------------------------------- Rectangle -------------------------------------------------------
	
	// Draw a rectangle on the screen.
	//
	// Example: Draw a white rectangle with a black outline that is 8 pixels wide.
	//     app
	//         tick
	//             drawRectangle size:{500,100}, color:White, outlineColor:Black, outlineWidth:8
	// Image: drawRectangle.png
	global importance:4 js void drawRectangle: pos = Vector2()                // By default, {0,0} is the center, {-960,-540} is the top left, {960,540} is the bottom right
		                          implicit size = Vector2(256,256)    // The size of the rectangle, use a float to draw a square, use a vector to draw a rectangle
		                          Color color = null                  // The color of the area within the rectangle
		                          Color outlineColor = null           // The color of the outline around the rectangle
		                          outlineWidth = 0.0                    // The width of the outline around the rectangle in pixels
		                          implicit Player[] visibleFor = null // Only this player or list of players will see the rectangle
		                          implicit layer = float.minValue       // Higher layers are drawn in front of lower layers
		                          alpha = 1.0                         // The opacity of the rectangle (0: fully transparent, 1: fully visible)
		                          HorizontalAlignment align = Center  // The horizontal alignment of the rectangle
		                          VerticalAlignment valign = Middle   // The vertical alignment of the rectangle
		                          DisplayShadow shadow = null
								  SourceCodeLocation location
		if(graphics.isVisibleFor(visibleFor)) {
			let sizeX = size.x
			let sizeY = size.y || size.x
			let halfSizeX = Math.round(sizeX*.5)
			let halfSizeY = Math.round(sizeY*.5)
			graphics.add(new DisplayRectangle(
				graphics.totalMatrix,
				align == 0  ? pos.x : align  == 1 ? pos.x-sizeX*.5 : pos.x-sizeX,
				valign == 0 ? pos.y : valign == 1 ? pos.y-sizeY*.5 : pos.y-sizeY,
				sizeX, sizeY,
				layer != -Number.MAX_VALUE ? layer : graphics.currentLayer, alpha * graphics.currentAlpha, graphics.currentClippingPath, shadow, "Rectangle",
				`Rectangle position:{${Math.round(pos.x)},${Math.round(pos.y)}} size:{${Math.round(sizeX)},${Math.round(sizeY)}} topLeft:{${Math.round(pos.x-halfSizeX)},${Math.round(pos.y-halfSizeY)}} bottomRight:{${Math.round(pos.x+halfSizeX)},${Math.round(pos.y+halfSizeY)}} color:${color?.hex}`,
				location, pos.location, size.location,
				color || !outlineColor ? (color || graphics.currentColor).hex : null,
				outlineColor ? outlineColor.hex : null,
				outlineWidth || graphics.currentLineWidth
			))
		}
		
	// Draw a rectangle with rounded corners on the screen.
	//
	// Example: Draw a rounded rectangle at {500,100} with a black outline that is 8 pixels wide and has a corner radius of 20 pixels.
	//     app
	//         tick
	//             drawRoundedRectangle size:{500,100}, outlineColor:Black, outlineWidth:8, radius:20
	// Image: drawRoundedRectangle.png
	global importance:4 js void drawRoundedRectangle: pos = Vector2()	// By default, {0,0} is the center, {-960,-540} is the top left, {960,540} is the bottom right
		                                 implicit size = Vector2(256,256)	// The size of the rectangle, use a float to draw a square, use a vector to draw a rectangle
		                                 radius = 32.0	// The radius of the rounded corners
		                                 Color color = null	// The color of the area within the rectangle
		                                 Color outlineColor = null           // The color of the outline around the rectangle
		                                 outlineWidth = 0.0                    // The width of the outline around the rectangle in pixels
		                                 implicit Player[] visibleFor = null // Only this player or list of players will see the rectangle
		                                 implicit layer = float.minValue   // Higher layers are drawn in front of lower layers
		                                 alpha = 1.0                         // The opacity of the rectangle (0: fully transparent, 1: fully visible)
		                                 HorizontalAlignment align = Center  // The horizontal alignment of the rectangle
		                                 VerticalAlignment valign = Middle   // The vertical alignment of the rectangle
		                                 SourceCodeLocation location
		if(graphics.isVisibleFor(visibleFor)) {
			let sizeX = size.x
			let sizeY = size.y || size.x
			graphics.add(new DisplayRoundedRectangle(
				graphics.totalMatrix,
				align == 0  ? pos.x : align  == 1 ? pos.x-sizeX*.5 : pos.x-sizeX,
				valign == 0 ? pos.y : valign == 1 ? pos.y-sizeY*.5 : pos.y-sizeY,
				sizeX, sizeY,
				layer != -Number.MAX_VALUE ? layer : graphics.currentLayer, alpha * graphics.currentAlpha, graphics.currentClippingPath, null, "RoundedRectangle", 
				`RoundedRectangle position:${Math.round(pos.x)},${Math.round(pos.y)} size:${Math.round(size.x)},${Math.round(size.y)}${graphics.alignmentDescription(align, valign)}`,
				location, pos.location, size.location,
				radius,
				color || !outlineColor ? (color || graphics.currentColor).hex : null,
				outlineColor ? outlineColor.hex : null,
				outlineWidth || graphics.currentLineWidth
			))
		}
		
	// ------------------------------------------------------- Circle -------------------------------------------------------
	
	// Draw a circle on the screen.
	//
	// Example: Draw a white circle with a blue outline and a diameter of 150 pixels.
	//     app
	//         tick
	//             drawCircle color:White, outlineColor:#118ab2, outlineWidth:12, size:150
	// Image: drawCircle0.png
	// 
	// Example: Draw a white circle with a blue outline and a width of 200 pixels and a height of 100 pixels.
	//     app
	//         tick
	//             drawCircle color:White, outlineColor:#118ab2, outlineWidth:12, size:{200, 100}
	// Image: drawCircle1.png
	//
	// Example: Draw an arc of 180 degrees (half a circle) starting at an angle of 0 degrees.
	//     app
	//         tick
	//             drawCircle outlineColor:#118ab2, outlineWidth:24, size:100, startAngle:0°, angle:180°
	// Image: drawCircle2.png
	global importance:4 js void drawCircle: pos = Vector2()                    // By default, {0,0} is the center, {-960,-540} is the top left, {960,540} is the bottom right
		                       implicit Vector2 size = {256,256}       // The size of the circle, use a float to draw a circle, use a vector draw an ellipse
		                       Color color = null                      // The color of the area within the circle
		                       Color outlineColor = null               // The color of the outline around the circle
		                       outlineWidth = 0.0                        // The width of the outline around the circle in pixels
		                       startAngle = 0.0                        // Draw an arc with this start angle in radians, measured from the positive x-axis
		                       angle = math.twoPi                 // Draw an arc with this angle in radians (one full rotation is 2*pi)
		                       RotationDirection direction = Clockwise // The circle is drawn in this direction
		                       implicit Player[] visibleFor = null     // Only this player or list of players will see the circle
		                       implicit layer = float.minValue           // Higher layers are drawn in front of lower layers
		                       alpha = 1.0                             // The opacity of the circle (0: fully transparent, 1: fully visible)
		                       SourceCodeLocation location
		if(graphics.isVisibleFor(visibleFor)) {
			let sizeX = size.x, sizeY = size.y || size.x
			let effectiveColor = color || !outlineColor ? color || graphics.currentColor : null
			graphics.add(new DisplayCircle(
				graphics.totalMatrix, 
				pos.x - sizeX/2, 
				pos.y - sizeY/2, 
				sizeX, sizeY,
				layer != -Number.MAX_VALUE ? layer : graphics.currentLayer, alpha * graphics.currentAlpha, graphics.currentClippingPath, null, "Circle", 
				`Circle position:{${Math.round(pos.x)},${Math.round(pos.y)}} size:${Math.round(sizeX)} topLeft:{${Math.round(pos.x-sizeX/2)},${Math.round(pos.y-sizeY/2)}} bottomRight:{${Math.round(pos.x+sizeX/2)},${Math.round(pos.y+sizeY/2)}} color:${effectiveColor} outlineColor:${outlineColor} outlineWidth:${outlineWidth}`,
				location, pos.location, size.location,
				startAngle, angle,
				direction == 1,
				effectiveColor ? effectiveColor.hex : null,
				outlineColor ? outlineColor.hex : null,
				outlineWidth || graphics.currentLineWidth
			))
		}
		
	// ------------------------------------------------------- Line -------------------------------------------------------
	
	// Draw a line on the screen.
	//
	// Example: Draw a blue line from {-100,0} to {100,0}
	//     app
	//         tick
	//             drawLine {-100,0} to {100,0} color:Blue
	// Image: drawLine.png
	global importance:4 js void drawLine: Vector2 from	// The point to start the line from
		                     nocolon Vector2 to	// The point to draw the line to
		                     Color color = null	// The color of the line
		                     width = 0.0	// The width of the line in pixels
		                     implicit Player[] visibleFor = null // Only this player or list of players will see the line
		                     implicit layer = float.minValue   // Higher layers are drawn in front of lower layers
		                     alpha = 1.0                         // The opacity of the line (0: fully transparent, 1: fully visible)
		                     SourceCodeLocation location
		if(graphics.isVisibleFor(visibleFor)) {
			graphics.add(new DisplayLine(
				graphics.totalMatrix,
				from.x, from.y,
				to.x - from.x, to.y - from.y,
				layer != -Number.MAX_VALUE ? layer : graphics.currentLayer, alpha * graphics.currentAlpha, graphics.currentClippingPath, null, "Line", 
				`Line from:{${Math.round(from.x)},${Math.round(from.y)}} to:{${Math.round(to.x)},${Math.round(to.y)}}`,
				location, from.location, null,
				to,
				(color || graphics.currentColor).hex,
				width || graphics.currentLineWidth
			))
		}
		
	// Draw a continuous stroke of lines on the screen.
	//
	// Example: Draw a blue stroke of lines through {-50,0}, {0,50} and {100,-50} with a width of 32 pixels
	//     app
	//         tick
	//             drawLines [{-50,0}, {0,50}, {100,-50}] color:Blue width:32
	// Image: drawLines.png
	global importance:4 js void drawLines: Vector2[] points                    // A list of points for the line
		                      Vector2 pos = {}               // The position all points are relative to 
		                      Color color = null                  // The color of the line
		                      width = 0                           // The width of the line in pixels
		                      smooth = false                      // Smooth the corners of the line
		                      implicit Player[] visibleFor = null // Only this player or list of players will see the line
		                      implicit layer = float.minValue   // Higher layers are drawn in front of lower layers
		                      alpha = 1.0                         // The opacity of the lines (0: fully transparent, 1: fully visible)
		                      SourceCodeLocation location
		if(graphics.isVisibleFor(visibleFor)) {
			graphics.add(new DisplayPolygon(
				graphics.totalMatrix,
				pos.x, pos.y,
				0, 0,
				layer != -Number.MAX_VALUE ? layer : graphics.currentLayer, alpha * graphics.currentAlpha, graphics.currentClippingPath, null, "Line", 
				`Line ${points.mapAndJoin(a => "{"+Math.round(a.x)+","+Math.round(a.y)+"}",",")}`,
				location, pos.location, null,
				points,
				null, // no fill color, because we want to draw a line instead of a polygon
				(color || graphics.currentColor).hex,
				width || graphics.currentLineWidth,
				smooth, /*close*/false
			))
		}
		
	// ------------------------------------------------------- Arrow -------------------------------------------------------
	
	// Draw an arrow on the screen.
	global importance:4 drawArrow: Vector2 from	// The point to start the arrow from
	                               nocolon Vector2 to	// The point to draw the arrow to
								   float width = 18.0	// The width of the arrow line
								   float arrowHeadWidth = 0.0	// The width of the arrow head
								   float arrowHeadLength = 0.0	// The length of the arrow head
		                           Color color = null	// The color of the arrow
		                           Color outlineColor = null	// The color of the outline around the arrow
		                           outlineWidth = 0.0	// The width of the outline around the arrow
		                           implicit Player[] visibleFor = null	// Only this player or list of players will see the arrow
		                           implicit layer = float.minValue	// Higher layers are drawn in front of lower layers
		                           alpha = 1.0	// The opacity of the arrow (0: fully transparent, 1: fully visible)
		if width <= 0 then width = graphics.currentLineWidth
		let delta = to - from
		let length = delta.length
		if length <= 0 then return

		if arrowHeadLength <= 0	then arrowHeadLength	= math.min width * 4, delta.length * 0.5
		if arrowHeadWidth <= 0	then arrowHeadWidth	= math.max arrowHeadLength * .8, width * 2.5

		let dir = delta / length
		let normal = {-dir.y, dir.x}
		let halfLineWidth = width / 2
		let halfHeadWidth = arrowHeadWidth / 2
		let headBase = to - dir * arrowHeadLength

		Vector2[] points = [
			from + normal * halfLineWidth
			headBase + normal * halfLineWidth
			headBase + normal * halfHeadWidth
			to
			headBase - normal * halfHeadWidth
			headBase - normal * halfLineWidth
			from - normal * halfLineWidth
		]
		drawPolygon points, color:color, outlineColor, outlineWidth, visibleFor:visibleFor, layer:layer, alpha:alpha
	
	
	// ------------------------------------------------------- Polygon -------------------------------------------------------
	
	// Draw a polygon on the screen.
	//
	// Example: Draw a white polygon with the corners {-50,50}, {0,-50} and {50,50} and a blue outline
	//     app
	//         tick
	//             drawPolygon [{-50,50}, {0,-50}, {50,50}] color:White outlineColor:Blue
	// Image: drawPolygon.png
	global importance:4 js void drawPolygon: Vector2[] points	// A list of points for the polygon
		                        Vector2 pos = {0,0}	// The position all polygon points are relative to
		                        Color color = null	// The color of the area within the polygon
		                        Color outlineColor = null	// The color of the outline around the polygon
		                        outlineWidth = 0.0	// The width of the outline around the polygon in pixels
		                        smooth = false	// Smooth the corners of the polygon
		                        implicit Player[] visibleFor = null	// Only this player or list of players will see the polygon
		                        implicit layer = float.minValue	// Higher layers are drawn in front of lower layers
		                        alpha = 1.0	// The opacity of the polygon (0: fully transparent, 1: fully visible)
								DisplayShadow shadow = null
		                        SourceCodeLocation location
		if(graphics.isVisibleFor(visibleFor)) {
			graphics.add(new DisplayPolygon(
				graphics.totalMatrix,
				pos.x, pos.y,
				0, 0,
				layer != -Number.MAX_VALUE ? layer : graphics.currentLayer, alpha * graphics.currentAlpha, graphics.currentClippingPath, shadow, "Polygon",
				`Polygon ${points.mapAndJoin(a => "{"+Math.round(a.x)+","+Math.round(a.y)+"}",",")}`,
				location, pos.location, null,
				points,
				color || !outlineColor ? (color || graphics.currentColor).hex : null,
				outlineColor ? outlineColor.hex : null,
				outlineWidth || graphics.currentLineWidth,
				smooth, /*close*/true
			))
		}
		
	// ------------------------------------------------------- Video -------------------------------------------------------
	
	// Draw the video feed showing the given player on the screen.
	//
	// Example: Draw the video feed for the current player instance with a width of 200 pixels
	//     Player
	//         tick
	//             drawVideo me, size:200
	// Image: drawVideo.png
	global importance:4 drawVideo: Player player          // Draw the video showing this player
		              Vector2 pos = {}               // By default, {0,0} is the center, {-960,-540} is the top left, {960,540} is the bottom right
		              implicit Vector2 size = {440}       // A float scales the image to that width keeping the aspect ratio, a vector stretches the video
		              VideoShape shape = Rectangle        // Choose whether the video should be drawn as a rectangle, a square or a circle
		              implicit Player[] visibleFor = null // Only this player or list of players will see the video
		              SourceCodeLocation location
		if isVisibleFor(visibleFor)
			if not size.y then size.y = shape == Rectangle ? size.x * 3/4 : size.x
			if core.mode == Local or !PeerNetwork.enableVideo
				drawImage VideoScreen, pos, size, frame:shape == Circle ? 1:0, layer:1000000, location
			else
				items.add DisplayVideo(
					m: totalMatrix,
					x: pos.x, y: pos.y,
					w: size.x,     h: size.y,
					1000000, alpha:1.0, currentClippingPath, null, "Video",
					player.id, shape
				)
				
	// ------------------------------------------------------- Pointer -------------------------------------------------------
	
	// Draw a pointer at the mouse position of the given player on the screen.
	//
	// Example: Draw a pointer at the mouce position of the current player instance
	//     Player
	//         tick
	//             drawPointer me
	// Image: drawPointer.png
	global drawPointer: Player player                  // Show the mouse position of this player
		                ShowPointersMode mode = Remote // Choose whether you want to draw the pointers for local players, remote players or both
		                Color color = null             // The color of the pointer. If this is left out, the player color is used
		if mode == LocalAndRemote or mode == WhenDown
		or (player.id == input.localUser.id and mode == Local)
		or (player.id != input.localUser.id and mode == Remote)
			if not color then color = player.playerColor
			for player.touches
				if mode != WhenDown or .isDown
					drawImage finger, .smoothPosition+{11,32}, frame:.isDown ? 1 : 0, layer:int.maxValue
					if color
						if color == Black
							drawRectangle .smoothPosition+{16,80}, size:{26,10}, color, layer:int.maxValue, outlineColor:{"#a0a0a0"}, outlineWidth:2
						else
							drawRectangle .smoothPosition+{16,78}, size:{26,10}, color, layer:int.maxValue

	// ------------------------------------------------------- Texture -------------------------------------------------------
	
	// Draw a texture which you can dynamically load from anywhere
	//
	// Example: Dynamically load the file "Character.png" from the assets folder and draw it on the screen with a width of 100 pixels.
	//     app
	//         Texture character = {"Character.png"}
	//         tick
	//             drawTexture character, size:100
	// Image: drawTexture0.png
	global js void drawTexture: Texture texture                     // The texture to draw
		                        Vector2 pos = {}               // By default, {0,0} is the center, {-960,-540} is the top left, {960,540} is the bottom right
		                        implicit Vector2 size = {}          // A float scales the image to that width keeping the aspect ratio, a vector stretches the image
		                        implicit Player[] visibleFor = null // Only this player or list of players will see the texture
		                        implicit layer = float.minValue   // Higher layers are drawn in front of lower layers
		                        alpha = 1.0                         // The opacity of the texture (0: fully transparent, 1: fully visible)
		                        Color color = White                 // Tint the texture with this color
		                        SourceCodeLocation location
		if(graphics.isVisibleFor(visibleFor)) {
			if(!texture?.ensureIsAvailable()) return
			let sizeX = size.x || texture.size.x
			let sizeY = size.y || (sizeX/texture.size.x)*texture.size.y
			graphics.add(new DisplayImage(
				graphics.totalMatrix,
				pos.x - sizeX/2,
				pos.y - sizeY/2,
				sizeX, sizeY,
				layer != -Number.MAX_VALUE ? layer : graphics.currentLayer, alpha * graphics.currentAlpha, graphics.currentClippingPath, null, texture.file,
				`Texture "${texture.file}" position:{${pos.x},${pos.y}} topLeft:{${pos.x-sizeX/2},${pos.y-sizeY/2}} bottomRight:{${pos.x+sizeX/2},${pos.y+sizeY/2}}`,
				location, pos.location, size.location,
				texture.imageOrCanvas,
				0, 0, texture.size.x, texture.size.y,
				color
			))
		}

	// Draw part of a texture which you can dynamically load from anywhere.
	// 
	// Example: Dynamically load the file "Character.png" from the assets folder, take a part of this texture with a size of {16,32} centered around {8,0} and draw it on the screen with a size of {100,200}. 
	//     app
	//         Texture character = {"Character.png"}
	//         tick
	//             drawTexture character, sourcePosition:{8,0}, sourceSize:{16,32}, size:{100,200}
	// Image: drawTexture1.png
	global js void drawTexture: Texture texture                     // The texture to draw
		                        Vector2 pos = {}               // The target position to draw to
		                        Vector2 size = {}                   // The size of the target area to draw to
		                        Vector2 sourcePosition = {}         // The center of the area of the source texture to draw from
		                        Vector2 sourceSize = {}             // The size of the area of the source texture to draw from
		                        implicit Player[] visibleFor = null // Only this player or list of players will see the texture
		                        implicit layer = float.minValue   // Higher layers are drawn in front of lower layers
		                        alpha = 1.0                         // The opacity of the texture (0: fully transparent, 1: fully visible)
		                        Color color = White                 // Tint the texture with this color
		                        SourceCodeLocation location
		if(graphics.isVisibleFor(visibleFor)) {
			if(!texture?.ensureIsAvailable()) return
			let sizeX = size.x || texture.size.x
			let sizeY = size.y || (sizeX/texture.size.x)*texture.size.y
			graphics.add(new DisplayImage(
				graphics.totalMatrix,
				pos.x - sizeX/2,
				pos.y - sizeY/2,
				sizeX, sizeY,
				layer != -Number.MAX_VALUE ? layer : graphics.currentLayer, alpha * graphics.currentAlpha, graphics.currentClippingPath, null, texture.file, 
				`Texture "${texture.file}" position:{${Math.round(pos.x)},${Math.round(pos.y)}} topLeft:{${Math.round(pos.x-sizeX/2)},${Math.round(pos.y-sizeY/2)}} bottomRight:{${Math.round(pos.x+sizeX/2)},${Math.round(pos.y+sizeY/2)}}`,
				location, pos.location, size.location,
				texture.imageOrCanvas,
				sourcePosition.x+texture.size.x/2-sourceSize.x/2,
				sourcePosition.y+texture.size.y/2-sourceSize.y/2,
				sourceSize.x, 
				sourceSize.y,
				color
			))
		}

	Texture[string] imagesFromUrl = null
		
	global js void drawImageFromUrl: string url                          // The texture to draw
		                             Vector2 pos = {}               // The target position to draw to
		                             string fallbackUrl = ""             // Drawn instead when the image at url can't be loaded (a blocked favicon service, a dead link)
		                             Vector2 size = {}                   // The size of the target area to draw to
		                             Vector2 sourcePosition = {}         // The center of the area of the source texture to draw from
		                             Vector2 sourceSize = {}             // The size of the area of the source texture to draw from
		                             implicit Player[] visibleFor = null // Only this player or list of players will see the texture
		                             implicit layer = float.minValue   // Higher layers are drawn in front of lower layers
		                             alpha = 1.0                         // The opacity of the texture (0: fully transparent, 1: fully visible)
		                             Color color = White                 // Tint the texture with this color
		                             SourceCodeLocation location
		if(graphics.isVisibleFor(visibleFor)) {
			if(!graphics.imagesFromUrl) graphics.imagesFromUrl = new Map()
			let texture = graphics.imagesFromUrl.get(url)
			if(!texture) {
				texture = new Texture(url)
				graphics.imagesFromUrl.set(url, texture)
			}
			if(texture.loadFailed && fallbackUrl) {
				texture = graphics.imagesFromUrl.get(fallbackUrl)
				if(!texture) {
					texture = new Texture(fallbackUrl)
					graphics.imagesFromUrl.set(fallbackUrl, texture)
				}
			}
			if(texture?.isAvailable()) {
				// In headless mode the image is never loaded, so the texture has no size: the given size (or nothing) is recorded
				let textureSize = texture.size || size
				let sizeX = size.x || textureSize.x
				let sizeY = size.y || (textureSize.x ? (sizeX/textureSize.x)*textureSize.y : 0)
				graphics.add(new DisplayImage(
					graphics.totalMatrix,
					pos.x - sizeX/2,
					pos.y - sizeY/2,
					sizeX, sizeY,
					layer != -Number.MAX_VALUE ? layer : graphics.currentLayer, alpha * graphics.currentAlpha, graphics.currentClippingPath, null, texture.file,
					`ImageFromUrl "${texture.file}" position:{${Math.round(pos.x)},${Math.round(pos.y)}} topLeft:{${Math.round(pos.x-sizeX/2)},${Math.round(pos.y-sizeY/2)}} bottomRight:{${Math.round(pos.x+sizeX/2)},${Math.round(pos.y+sizeY/2)}}`,
					location, pos.location, size.location,
					texture.imageOrCanvas,
					0, 0, textureSize.x, textureSize.y,
					color
				))
			}
		}

	// ------------------------------------------------------- Clear -------------------------------------------------------
	
	// Clear all pixels within a rectangle.
	//
	// Example: Clear all pixels within a rectangle with a width of 100 pixels and a height of 100 pixels
	//     app
	//         tick
	//             clearRectangle pos:{0,0} size:{100,100}
	// Image: clearRectangle.png
	global js void clearRectangle: pos = Vector2()                // By default, {0,0} is the center, {-960,-540} is the top left, {960,540} is the bottom right
		                           implicit size = Vector2(256,256)    // The size of the rectangle, use a float to clear a square, use a vector to clear a rectangle
		                           implicit Player[] visibleFor = null // Only clear the rectangle for this player or list of players
		                           implicit layer = 0                  // Higher layers are drawn in front of lower layers
                                   HorizontalAlignment align = Center  // The horizontal alignment of the rectangle
                                   VerticalAlignment valign = Middle   // The vertical alignment of the rectangle
                                   SourceCodeLocation location
		if(graphics.isVisibleFor(visibleFor)) {
			let sizeX = size.x
			let sizeY = size.y || size.x
			graphics.add(new DisplayRectangle(
				graphics.totalMatrix,
				align == 0  ? pos.x : align  == 1 ? pos.x-sizeX*.5 : pos.x-sizeX,
				valign == 0 ? pos.y : valign == 1 ? pos.y-sizeY*.5 : pos.y-sizeY,
				sizeX, sizeY,
				layer != -Number.MAX_VALUE ? layer : graphics.currentLayer, 1, graphics.currentClippingPath, null, "Clear", 
				`ClearRectangle position:{${Math.round(pos.x)},${Math.round(pos.y)}} topLeft:{${Math.round(pos.x-sizeX*.5)},${Math.round(pos.y-sizeY*.5)}} bottomRight:{${Math.round(pos.x+sizeX*.5)},${Math.round(pos.y+sizeY*.5)}}`,
				location, pos.location, size.location,
				"clear", null, 0
			))
		}
		
	// ------------------------------------------------------- Transform -------------------------------------------------------

	// Move all drawing operations in a block of code by a given vector.
	//
	// Example: Move an image and a text 500 pixels to the right
	//     app
	//         tick
	//             graphics.move {500,0}
	//                 drawText "OK"
	//                 drawImage Button
	// Image: graphicsMove.png
	move: Vector2 distance // The distance to move
		  void() code      // All drawing operations within this block will be moved
		if distance.x == 0 and distance.y == 0 then code; return
		
		// Save matrix
		let a0 = localMatrix.m0, a1 = localMatrix.m1, a2 = localMatrix.m2, a3 = localMatrix.m3, a4 = localMatrix.m4, a5 = localMatrix.m5
		let b0 = totalMatrix.m0, b1 = totalMatrix.m1, b2 = totalMatrix.m2, b3 = totalMatrix.m3, b4 = totalMatrix.m4, b5 = totalMatrix.m5
		let prevIsTransforming = isTransforming
		isTransforming = true
		
		// Move matrix
		localMatrix.move distance
		totalMatrix.move distance
		code
		
		// Restore matrix
		localMatrix.m0 = a0; localMatrix.m1 = a1; localMatrix.m2 = a2; localMatrix.m3 = a3; localMatrix.m4 = a4; localMatrix.m5 = a5 
		totalMatrix.m0 = b0; totalMatrix.m1 = b1; totalMatrix.m2 = b2; totalMatrix.m3 = b3; totalMatrix.m4 = b4; totalMatrix.m5 = b5 
		isTransforming = prevIsTransforming
							
	// Rotate all drawing operations in a block of code by a given angle
	//			
	// Example: Rotate an image and a text by 20 degrees.
	//     app
	//         tick
	//             graphics.rotate 20°
	//                 drawText "OK"
	//                 drawImage Button
	// Image: graphicsRotate.png
	rotate: float angle  // The angle in radians (one full rotation is 2*pi)
		    void() code  // All drawing operations within this block of code will be rotated
		if angle == 0 then code; return
			
		// Save matrix
		let a0 = localMatrix.m0, a1 = localMatrix.m1, a2 = localMatrix.m2, a3 = localMatrix.m3, a4 = localMatrix.m4, a5 = localMatrix.m5
		let b0 = totalMatrix.m0, b1 = totalMatrix.m1, b2 = totalMatrix.m2, b3 = totalMatrix.m3, b4 = totalMatrix.m4, b5 = totalMatrix.m5
		let prevIsTransforming = isTransforming
		isTransforming = true
		
		// Rotate matrix
		localMatrix.rotate angle
		totalMatrix.rotate angle
		code
		
		// Restore matrix
		localMatrix.m0 = a0; localMatrix.m1 = a1; localMatrix.m2 = a2; localMatrix.m3 = a3; localMatrix.m4 = a4; localMatrix.m5 = a5 
		totalMatrix.m0 = b0; totalMatrix.m1 = b1; totalMatrix.m2 = b2; totalMatrix.m3 = b3; totalMatrix.m4 = b4; totalMatrix.m5 = b5 
		isTransforming = prevIsTransforming
	
	// Scale all drawing operations in a block of code by a given factor.
	//
	// Example: Scale an image and a text by to twice their original size.
	//     app
	//         tick
	//             graphics.scale 2
	//                 drawText "OK"
	//                 drawImage Button
	// Image: graphicsScale.png
	scale: float factor // The factor to scale by
		   void() code  // All drawing operations within this block of code will be scaled
		if factor == 1 then code; return
			
		// Save matrix
		let a0 = localMatrix.m0, a1 = localMatrix.m1, a2 = localMatrix.m2, a3 = localMatrix.m3, a4 = localMatrix.m4, a5 = localMatrix.m5
		let b0 = totalMatrix.m0, b1 = totalMatrix.m1, b2 = totalMatrix.m2, b3 = totalMatrix.m3, b4 = totalMatrix.m4, b5 = totalMatrix.m5
		let prevIsTransforming = isTransforming
		isTransforming = true
		
		// Scale matrix
		localMatrix.scale {factor, factor}
		totalMatrix.scale {factor, factor}
		code
		
		// Restore matrix
		localMatrix.m0 = a0; localMatrix.m1 = a1; localMatrix.m2 = a2; localMatrix.m3 = a3; localMatrix.m4 = a4; localMatrix.m5 = a5 
		totalMatrix.m0 = b0; totalMatrix.m1 = b1; totalMatrix.m2 = b2; totalMatrix.m3 = b3; totalMatrix.m4 = b4; totalMatrix.m5 = b5 
		isTransforming = prevIsTransforming
	
	// Move, rotate and scale all drawing operations in a block of code.
	//
	// Example: Move an image an a text 500 pixels to the right, rotate them by 90 degrees and scale them to half their original size.
	//     app
	//         tick
	//             graphics.transform move:{500,0} rotate:90° scale:.5
	//                 drawText "OK"
	//                 drawImage Button
	// Image: graphicsTransform.png
	transform: Vector2 move = Vector2.none  // The distance to move
		       rotate = 0.0                 // The angle in radians (one full rotation is 2*pi)
		       scale = 1.0                  // The factor to scale by
		       void() code                  // All drawing operations within this block of code will be moved, rotated and scaled
		
		// Save matrix
		let a0 = localMatrix.m0, a1 = localMatrix.m1, a2 = localMatrix.m2, a3 = localMatrix.m3, a4 = localMatrix.m4, a5 = localMatrix.m5
		let b0 = totalMatrix.m0, b1 = totalMatrix.m1, b2 = totalMatrix.m2, b3 = totalMatrix.m3, b4 = totalMatrix.m4, b5 = totalMatrix.m5
		let prevIsTransforming = isTransforming
		isTransforming = true
		
		// Move, rotate and scale matrix
		if move
			localMatrix.move move
			totalMatrix.move move
		if scale != 1
			localMatrix.scale {scale, scale}
			totalMatrix.scale {scale, scale}
		if rotate
			localMatrix.rotate rotate
			totalMatrix.rotate rotate
		code
		
		// Restore matrix
		localMatrix.m0 = a0; localMatrix.m1 = a1; localMatrix.m2 = a2; localMatrix.m3 = a3; localMatrix.m4 = a4; localMatrix.m5 = a5 
		totalMatrix.m0 = b0; totalMatrix.m1 = b1; totalMatrix.m2 = b2; totalMatrix.m3 = b3; totalMatrix.m4 = b4; totalMatrix.m5 = b5 
		isTransforming = prevIsTransforming
	
	// Apply a matrix to all drawing operations in a block of code.
	//
	// Example: Apply the matrix {1 .3 .7 1 0 0} to a text and an image
	//     app
	//         tick
	//             graphics.applyMatrix {1 .3 .7 1 0 0}
	//                 drawText "OK"
	//                 drawImage Button
	// Image: graphicsApplyMatrix.png
	applyMatrix: Matrix2D matrix // The matrix to apply
		         void() code     // The matrix will be applied to all drawing operation within this block of code
		
		// Save matrix
		let a0 = localMatrix.m0, a1 = localMatrix.m1, a2 = localMatrix.m2, a3 = localMatrix.m3, a4 = localMatrix.m4, a5 = localMatrix.m5
		let b0 = totalMatrix.m0, b1 = totalMatrix.m1, b2 = totalMatrix.m2, b3 = totalMatrix.m3, b4 = totalMatrix.m4, b5 = totalMatrix.m5
		let prevIsTransforming = isTransforming
		isTransforming = true
		
		// Apply matrix
		this.localMatrix.multiplyLeft matrix
		this.totalMatrix.multiplyLeft matrix
		code
		
		// Restore matrix
		localMatrix.m0 = a0; localMatrix.m1 = a1; localMatrix.m2 = a2; localMatrix.m3 = a3; localMatrix.m4 = a4; localMatrix.m5 = a5 
		totalMatrix.m0 = b0; totalMatrix.m1 = b1; totalMatrix.m2 = b2; totalMatrix.m3 = b3; totalMatrix.m4 = b4; totalMatrix.m5 = b5
		isTransforming = prevIsTransforming
	
	// ------------------------------------------------------- Clip -------------------------------------------------------
	
	// For all drawing operations in a block of code, only pixels inside a given polygon are drawn.
	//
	// Example: Draw three circles and clip all of them within the polygon with the corners {0,-80}, {-100,80}, {100,80}
	//     app
	//         tick
	//             graphics.clip points:[{0,-80}, {-100,80}, {100,80}]
	//                 drawCircle {   0, -80}, size:150, color:Blue
	//                 drawCircle {-100,  80}, size:150, color:Blue
	//                 drawCircle { 100,  80}, size:150, color:Blue
	// Image: graphicsClip0.png
	//
	// Example: Draw three circles and clip two of them within the polygon with the corners {0,-80}, {-100,80}, {100,80}
	//     app
	//         tick
	//             graphics.clip points:[{0,-80}, {-100,80}, {100,80}]
	//                 drawCircle {   0, -80}, size:150, color:Blue
	//                 drawCircle {-100,  80}, size:150, color:Blue
	//             drawCircle { 100,  80}, size:150, color:Blue
	// Image: graphicsClip1.png
	clip: Vector2[] points      // A list of points that define the clipping area
		  Vector2 pos = {} // The position all points are relative to 
		  bool show = false     // Show the clipping area for debugging
		  void() code           // All drawing operations within this block of code will be clipped
		let prev = currentClippingPath
		Vector2[] absolutePoints = points.map . + pos
		currentClippingPath = ClippingPath(show, absolutePoints, totalMatrix)
		code()
		currentClippingPath = prev
		
	private ClippingPath currentClippingPath
		
	// ------------------------------------------------------- Visibility -------------------------------------------------------
	
	// All drawing operations in a block of code will only be visible to certain players.
	//
	// Example: Draw a button that is only visible to the current player instance
	//     Player
	//         tick
	//             visibleFor me
	//                 drawText "OK"
	//                 drawImage Button
	// Image: graphicsVisibleFor.png
	visibleFor: implicit Player[] player // Only this player or list of players will see the drawing operations
		        void() code              // All drawing operations in this block of code will only be visible to the given players
		let prev = currentlyVisibleFor
		currentlyVisibleFor = player
		code()
		currentlyVisibleFor = prev
		return currentlyVisibleFor
		
	private Player[] currentlyVisibleFor = null
		
	// ------------------------------------------------------- Color -------------------------------------------------------
	
	// The default background color for all drawing operations
	const Color backgroundColor = Black
	
	// Teh default player colors
	const Color[] defaultColors = [{"#398CA9", "Blue"}, {"#C01352", "Red"}, {"#16C66E", "Green"}, {"#FFD166", "Yellow"}]
	const Color[] darkDefaultColors = [{"#193742", "Dark Blue"}, {"#470B21", "Dark Red"}, {"#0A3620", "Dark Green"}, {"#4B3F21", "Dark Yellow"}]

	// The default color for all drawing operations
	color
		return currentColor
	color: Color color
		currentColor = color
		return currentColor
	color: Color color
		   void() code
		let prev = currentColor
		currentColor = color
		code()
		currentColor = prev
		return currentColor
	private Color currentColor = {"#ffffff", name:"White"}
	
	// ------------------------------------------------------- Font -------------------------------------------------------
	
	// The default font for all drawing operations
	font
		return currentFont
	font: Font font
		currentFont = font
		return currentFont
	font: Font font
		  void() code
		let prev = currentFont
		currentFont = font
		code()
		currentFont = prev
		return currentFont
	private Font currentFont = OpenSans
	
	// The default font size for all drawing operations
	fontSize
		return currentFontSize
	fontSize: int fontSize
		currentFontSize = fontSize
		return currentFontSize
	fontSize: int fontSize
		      void() code
		let prev = currentFontSize
		currentFontSize = fontSize
		code()
		currentFontSize = prev
		return currentFontSize
	private currentFontSize = 64
	
	// ------------------------------------------------------- Line Width -------------------------------------------------------
	
	// The default line width for all drawing operations
	lineWidth
		return currentLineWidth
	lineWidth: int lineWidth
		currentLineWidth = lineWidth
		return currentLineWidth
	lineWidth: int lineWidth
		      void() code
		let prev = currentLineWidth
		currentLineWidth = lineWidth
		code()
		currentLineWidth = prev
		return currentLineWidth
	private currentLineWidth = 8
	
	// ------------------------------------------------------- Alpha -------------------------------------------------------
	
	// The default line width for all drawing operations
	alpha
		return currentAlpha
	alpha: float alpha
		currentAlpha = alpha
		return currentAlpha
	alpha: float alpha
		   void() code
		let prev = currentAlpha
		currentAlpha = alpha
		code()
		currentAlpha = prev
		return currentAlpha
	private float currentAlpha = 1.0

	// ------------------------------------------------------- Layer -------------------------------------------------------
	
	int currentLayer = 0
	
	// ------------------------------------------------------- Measure text -------------------------------------------------------
	
	// Measures the width of a string in pixels
	global js int getTextWidth: string text                 // The text to get the width of
		                        implicit Vector2 size = {}  // The font size of the text
		                        Font font = null            // The font of the text
		                        FontStyle style = Normal    // Whether the text should be bold or normal style
		if(!text) return 0
		let effectiveFont = font || graphics.currentFont
		let fontSize = size.y || size.x || graphics.currentFontSize
		// In headless mode (node.js), there is no canvas context, so we return an estimate
		if(!graphics.context) return text.length * fontSize * (style ? 0.6 : 0.55)
		graphics.context.font =  (style ? "bold ":"")+fontSize+"px "+effectiveFont.name;
		let textSize = graphics.context.measureText(text)
		return textSize.width
		
	// ------------------------------------------------------- Position -------------------------------------------------------
	
	getAbsolutPosition: Vector2 pos
		return pos.transformed(localMatrix)
		
	getRelativePosition: Vector2 pos
		return pos.getRelativeTo(localMatrix)
		
	getPixelPosition: Vector2 pos
		return pos.transformed(totalMatrix) / pixelRatio
		
	getPixelSize: Vector2 size
		return size * {totalMatrix.m0, totalMatrix.m3} / pixelRatio
		
	private Vector2 getEffectiveSize: Vector2 imageSize, Vector2 size
		let sizeX = size.x || imageSize.x
		let sizeY = size.y || (sizeX/imageSize.x)*imageSize.y
		return {sizeX, sizeY}
		
	
	// -------------------------------------------- Scale Image as Pointer Get Closer  -------------------------------------------------------
	
	private Player scaleAsPointerGetsCloserBy = null
	private float scaleAsPointerGetsCloserFactor = 1
	private float scaleAsPointerGetsCloserRadius = 0
	
	scaleImagesAsPointerGetsCloser: Player by = null
		                            factor = 2.0
		                            radius = 200.0
		                            void() do
		let prevBy = scaleAsPointerGetsCloserBy
		let prevFactor = scaleAsPointerGetsCloserFactor
		let prevRadius = scaleAsPointerGetsCloserRadius
		scaleAsPointerGetsCloserBy = by
		scaleAsPointerGetsCloserFactor = factor
		scaleAsPointerGetsCloserRadius = radius
		do
		scaleAsPointerGetsCloserBy = prevBy
		scaleAsPointerGetsCloserFactor = prevFactor
		scaleAsPointerGetsCloserRadius = prevRadius
		
	private getScaleImagesAsPointerGetsCloserFactor: Vector2 pos
		if not scaleAsPointerGetsCloserRadius then return 1.0
		let distance = scaleAsPointerGetsCloserBy ? scaleAsPointerGetsCloserBy.pointerPosition.distanceTo(pos) : input.players.min.pointerPosition.distanceTo(pos)
		// return math.map distance, 0, scaleAsPointerGetsCloserRadius, scaleAsPointerGetsCloserFactor, 1
		return scaleAsPointerGetsCloserFactor interpolateTo 1 progress:distance 0..scaleAsPointerGetsCloserRadius
		
	// --------------------------------------------- Create and Manipulate Images ---------------------------------------------
	
	// Create an image to draw to
	js void createImage: Vector2 size     // The size of the image
		                 string file = "" // Save the image to a file with this filename
		                 void() code      // This block of code will draw on the created image instead of drawing on the screen
		let prevContext = graphics.context
		let prevPixelSizeX = graphics.pixelSize.x
		let prevPixelSizeY = graphics.pixelSize.y
		let prevItems = graphics.items
		graphics.items = []
		let canvas = document.createElement("canvas")
		canvas.width = size.x
		canvas.height = size.y
		graphics.context = canvas.getContext("2d")
		graphics.pixelSize.x = size.x
		graphics.pixelSize.y = size.y
		let a = graphics.localMatrix.matrix, b = graphics.totalMatrix.matrix
		let a0 = graphics.localMatrix.m0, a1 = graphics.localMatrix.m1, a2 = graphics.localMatrix.m2, a3 = graphics.localMatrix.m3, a4 = graphics.localMatrix.m4, a5 = graphics.localMatrix.m5
		let b0 = graphics.totalMatrix.m0, b1 = graphics.totalMatrix.m1, b2 = graphics.totalMatrix.m2, b3 = graphics.totalMatrix.m3, b4 = graphics.totalMatrix.m4, b5 = graphics.totalMatrix.m5
		graphics.localMatrix.set(1, 0, 0, 1, -size.x/2, -size.y/2)
		graphics.totalMatrix.set(1, 0, 0, 1, size.x/2, size.y/2)
		code()
		graphics.drawItems()
		var dataUrl = canvas.toDataURL("image/png");
		if(file) file.saveImage(dataUrl, file);
		graphics.localMatrix.m0 = a0; graphics.localMatrix.m1 = a1; graphics.localMatrix.m2 = a2; graphics.localMatrix.m3 = a3; graphics.localMatrix.m4 = a4; graphics.localMatrix.m5 = a5
		graphics.totalMatrix.m0 = b0; graphics.totalMatrix.m1 = b1; graphics.totalMatrix.m2 = b2; graphics.totalMatrix.m3 = b3; graphics.totalMatrix.m4 = b4; graphics.totalMatrix.m5 = b5
		graphics.context = prevContext
		graphics.pixelSize.x = prevPixelSizeX
		graphics.pixelSize.y = prevPixelSizeY
		graphics.items = prevItems
		return dataUrl
		
	js void copyScreenshotToClipboard
		graphics.canvas.toBlob((blob) => {
			const item = new ClipboardItem({ 'image/png': blob });
			navigator.clipboard.write([item]);
			console.log("Copied screenshot to clipboard");
		});
	
	// Directly manipulate the pixels on the screen or an image
	js int[] accessPixel: void(int[] pixels) code // This code can manipulate the pixels
		let imageData = graphics.context.getImageData(0,0,graphics.pixelSize.x, graphics.pixelSize.y)
		code(imageData.data)
		graphics.context.putImageData(imageData, 0, 0)
		
	// --------------------------------------------- Timer ---------------------------------------------
	
	drawTimer: float startTime, float duration, Sound completionSound = null, float timeBeforeCompletionToPlaySound = 4000, void() onComplete = null
		const width = 8
		const margin1 = 8
		const margin2 = margin1 - width/2
		let completion = (Time.now - startTime) / duration
		let time = (1 - completion) * 6000
		
		drawLine {   0        , -540+margin1} to {math.map(time, 0..960, 0, -960+margin2), -540+margin1}, width
		drawLine {-960+margin1, -540+margin2} to {-960+margin1, math.map(time, 960..960+1080, -540+margin2, 540-margin2)}, width
		drawLine {-960+margin2,  540-margin1} to {math.map(time, 960+1080..960+1080+1920, -960+margin2, 960-margin2), 540-margin1}, width
		drawLine { 960-margin1,  540-margin2} to { 960-margin1, math.map(time, 960+1080+1920..960+1080+1920+1080, 540-margin2, -540+margin2)}, width
		drawLine { 960-margin2, -540+margin1} to {math.map(time, 960+1080+1920+1080..960+1080+1920+1080+960, 960-margin2, 0), -540+margin1}, width
		
		if completionSound and Time.now > startTime + duration - timeBeforeCompletionToPlaySound and not completionSound.isPlaying then playSound completionSound
		if onComplete != null and completion >= 1 then onComplete

// --------------------------------------------- Gizmo ---------------------------------------------
	
internal transient immutable struct GizomInfluence
	string file
	int start
	int end
	ImmutableList<float> deltas
	ImmutableList<float> initialValues
	string label

internal transient immutable struct GizmoOverItem
	DisplayItem item
	SourceCodeLocation location
	
internal skipInit transient unit gizmo
	private DisplayItem[] items
	private Vector2 min, max
	private SourceCodeLocation cursorLocation
	private DisplayItem cursorItem
	private float handleSize
	
	private inline js bool isCursorSet() window._cursorFile
	private inline js string cursorFile() _cursorFile
	private inline js int cursorPos() _cursorPos
	private inline js int codeId() _codeId
	
	// Where the editor's cursor is (findInfluencedItems finds the item there in each replay): a click sets it at once, so the replay that
	// follows keeps the new selection before the editor sets its cursor there
	private js void selectInCode: string file, int pos
		window._cursorFile = file
		window._cursorPos = pos
	
	private findInfluencedItems
		items.clear
		cursorLocation = null
		if !isCursorSet then return
		
		// Find the item and location at the cursor position
		for graphics.items
			if .positionLocation and (cursorLocation = .positionLocation.find(cursorFile, cursorPos))
				cursorItem = .
				break
			if .location and .location.file == cursorFile and cursorPos >= .location.start and cursorPos <= .location.end
				cursorLocation = .positionLocation?.leaf or .location
				cursorItem = .
				break
			
		// Find all items that are influenced by this location
		// and calculate the min and max of the influenced items
		min.x = float.maxValue; max.x = float.minValue
		min.y = float.maxValue; max.y = float.minValue
		if cursorLocation != null
			for graphics.items
				if .location == cursorLocation or .positionLocation?.find(cursorLocation) != null
					items.add .
					if .x < min.x	then min.x = .x
					if .y < min.y	then min.y = .y
					if .x + .w > max.x	then max.x = .x + .w
					if .y + .h > max.y	then max.y = .y + .h
		// handleSize = math.map math.min(max.x-min.x, max.y-min.y) 64..256 start:16 target:32
		handleSize = 16 interpolateTo 32 progress:math.min(max.x-min.x, max.y-min.y) 64..256
	
	internal tick
		if system.playMode != Manipulator then return
		findInfluencedItems
		
		if items and showSelection
			// Draw handles
			let size = max - min
			let center = (max + min)/2 
			for IntVector2.allDirections
				drawImage ResizeHandle, center + size/2 * ., size:handleSize, location:null, layer:int.maxValue
				
			// Draw selection
			drawRectangle center, size:max-min, outlineColor:{"#437FDF"}, outlineWidth:4, location:null, layer:int.maxValue
			
	private IntVector2 overHandleDirection
	private Vector2 touchDownPos = Vector2.none
	private bool touchDownInsideGizmo
	private int locationIndex
	private int waitingForCodeId
	private float aspectRatio
	private bool isManipulating
	private bool showSelection = false
	
	clear
		overHandleDirection = IntVector2.none
		touchDownPos = Vector2.none
		touchDownInsideGizmo = false
		locationIndex = 0
		waitingForCodeId = 0
		aspectRatio = 1
		items.clear
		min = Vector2.none
		max = Vector2.none
	
	internal onTouch: InputEventType inputType, int id, Vector2 pixelPos, Vector2 referencePos, shift = false, alt = false, cmdOrCtrl = false	
		if system.playMode != Manipulator then return
		let movedSinceTouchDown = (referencePos manhattanDistanceTo touchDownPos) > 8
		let insideGizmo = referencePos >= gizmo.min and referencePos <= gizmo.max
		if inputType == TouchDown then touchDownPos = referencePos; touchDownInsideGizmo = insideGizmo
			
		// Which handle are we currently hovering over?
		if items and touchDownPos == Vector2.none
			let center = (min + max)/2

			switch referencePos
				.manhattanDistanceTo(max) < handleSize	then overHandleDirection = IntVector2.DownRight
				.manhattanDistanceTo(min) < handleSize	then overHandleDirection = IntVector2.UpLeft
				.manhattanDistanceTo({max.x, min.y}) < handleSize	then overHandleDirection = IntVector2.UpRight
				.manhattanDistanceTo({min.x, max.y}) < handleSize	then overHandleDirection = IntVector2.DownLeft
				.manhattanDistanceTo({max.x, center.y}) < handleSize	then overHandleDirection = IntVector2.Right
				.manhattanDistanceTo({min.x, center.y}) < handleSize	then overHandleDirection = IntVector2.Left
				.manhattanDistanceTo({center.x, min.y}) < handleSize	then overHandleDirection = IntVector2.Up
				.manhattanDistanceTo({center.x, max.y}) < handleSize	then overHandleDirection = IntVector2.Down
				default 	then overHandleDirection = IntVector2.none
				
		// If we touch down outside the selection, we select an item immediately, so we can directly move it
		// If we touch up inside the selection without moving, we cycle through all items the pointer is over
		if overHandleDirection == IntVector2.none and codeId >= waitingForCodeId
			if (inputType == TouchDown and !insideGizmo) 
			or (inputType == TouchUp and touchDownInsideGizmo and !movedSinceTouchDown)
				// Collect all items and locations the mouse pointer is over
				GizmoOverItem[] overItems
				let graphicsItems = graphics.drawingOrder == LastDrawnWillBeInFront ? graphics.items : graphics.items.clone.reverse
				for graphicsItems as item backwards
					if pixelPos.insidePolygon item.poly
						if item.positionLocation
							flattenLocations overItems, item, item.positionLocation
						else
						if item.location != null
							overItems.add {item, item.location}

				if overItems.length
					// Select next item cycling through all items the mouse pointer is over
					if inputType == TouchDown then locationIndex = 0
					let selectedStackItem = overItems[locationIndex++ mod overItems.length]
					cursorLocation = selectedStackItem.location
					cursorItem = selectedStackItem.item
					selectInCode cursorLocation.file, cursorLocation.start
					system.sendToEditor({type:"select", cursorFile:cursorLocation.file, cursorPos:cursorLocation.start})
					showSelection = true
					system.replay updateMedia:false
				else
					// Deselect, so that dragging the empty space doesn't move the item that was selected
					cursorLocation = null
					locationIndex = 0
					showSelection = false
					selectInCode null, -1
					system.sendToEditor({type:"deselect"})
					system.replay updateMedia:false
		
		if cursorLocation
			GizomInfluence[] influences
			if overHandleDirection != IntVector2.none
				// Resize the item (we are over a handle)
				let handle = overHandleDirection
				let isOrthogonal = handle.x == 0 or handle.y == 0
				let dx = (referencePos.x - touchDownPos.x) * handle.x
				let dy = (referencePos.y - touchDownPos.y) * handle.y
				let deltas = shift or isOrthogonal ? [dx,dy] : aspectRatio < 1 ? [dx,dx*aspectRatio] : [dy/aspectRatio, dy]
				
				// Set cursor
				setCursor isOrthogonal ? (handle.y == 0 ? "ew-resize" : "ns-resize")
				                       : (handle.x == handle.y ? "nwse-resize" : "nesw-resize")
						
				// Adjust size
				for items
					if .sizeLocation
						// Change existing size
						influences.add {.sizeLocation.file, .sizeLocation.start, .sizeLocation.end, deltas}
					else
						// Add new size
						influences.add {cursorLocation.file, cursorLocation.start, cursorLocation.end, deltas, initialValues:[.w,.h], label:"size"}
				
				// Adjust position		
				if not cmdOrCtrl
					if cursorItem.location != cursorLocation
						// Change existing position
						influences.add {cursorLocation.file, cursorLocation.start, cursorLocation.end, deltas:[.5*deltas[0]*handle.x, .5*deltas[1]*handle.y]}
					else
						// Add new position
						influences.add {cursorLocation.file, cursorLocation.end, cursorLocation.end, deltas:[.5*deltas[0]*handle.x, .5*deltas[1]*handle.y], initialValues:[0,0], label:"pos"}
				else
				if cursorItem.location != cursorLocation
					// Change existing position
					influences.add {cursorLocation.file, cursorLocation.start, cursorLocation.end, deltas:[0,0]}
					
			else
				// Move the item (we are inside the selection)
				setCursor "auto"
				if cursorItem.location != cursorLocation
					// Change existing position
					influences.add {cursorLocation.file, cursorLocation.start, cursorLocation.end, deltas:[referencePos.x - touchDownPos.x, referencePos.y - touchDownPos.y]}
				else
					// Add new position
					influences.add {cursorLocation.file, cursorLocation.end, cursorLocation.end, deltas:[referencePos.x - touchDownPos.x, referencePos.y - touchDownPos.y], initialValues:[0,0], label:"pos"}
				
			// Send manipulation to editor, a move only once the editor's code of the previous one arrived (codeId)
			if inputType == TouchMove and touchDownPos and codeId >= waitingForCodeId
				if not isManipulating and movedSinceTouchDown
					// Start manipulation as soon as we dragged more than a certain threshold
					isManipulating = true
					aspectRatio = (max.y - min.y) / (max.x - min.x)
					system.sendToEditor {type:"startManipulation", influences}
					showSelection = true
					
				if isManipulating
					// Move manipulation
					system.sendToEditor {type:"moveManipulation", influences, codeId:++waitingForCodeId}

			if inputType == TouchUp && isManipulating
				// End manipulation with the deltas of where the pointer was released
				isManipulating = false
				system.sendToEditor {type:"endManipulation",  influences}
		
		// Only now: the influences of a touch up need the position of the touch down. The editor may show the selected code now, a
		// layout change while the pointer is down would move the app under it
		if inputType == TouchUp
			touchDownPos = Vector2.none
			system.sendToEditor({type:"release"})
			
	private js void setCursor: string cursor
		document.body.style.cursor = cursor
		
	private void flattenLocations: GizmoOverItem[] stack, DisplayItem item, SourceCodeLocation location
		if location.file	then stack.add {item, location}
		if location.right	then flattenLocations stack, item, location.right
		if location.left	then flattenLocations stack, item, location.left

media
	inline js dynamic get: string name => media[name]
			
// --------------------------------------------- Award Screen ---------------------------------------------

awardScreen
	bool active
	tick
		onKeyDown Alt W
			active = not active
		if active
			let size = {720, 540}
			forPositions input.players, grid:{2,2}, delta:size
				drawVideo . pos:pos, size
				drawText .playerScore, pos * {2.13, 1.8}, font:ByTheWay
				
// --------------------------------------------- Display Item ---------------------------------------------

immutable class DisplayShadow
	float x = 8
	float y = 8
	float blur = 48
	Color color = #00000060

internal transient immutable DisplayItem
	float x, y, w, h
	float layer
	float alpha
	ClippingPath clippingPath
	DisplayShadow shadow
	string name
	string description
	SourceCodeLocation location
	SourceCodeLocation positionLocation
	SourceCodeLocation sizeLocation
		
	visible float m0, m1, m2, m3, m4, m5
	visible ImmutableList<Vector2> poly

	DisplayItem: Matrix2D m
		m0 = m.m0; m1 = m.m1; m2 = m.m2; m3 = m.m3; m4 = m.m4; m5 = m.m5
		if system.isDebug and (w or h)
			poly = [
				{ x,   y   }.transform(m),
				{ x+w, y   }.transform(m),
				{ x+w, y+h }.transform(m),
				{ x,   y+h }.transform(m),
			]
	draw
		
	js void startClipping
		let clippingPath = this.clippingPath, points = clippingPath.points
		if(points.length >= 2) {
			let path = clippingPath.path
			if(!path) {
				path = clippingPath.path = new Path2D()
				let lastPos = points[points.length-1]
				path.moveTo(lastPos.x, lastPos.y)
				for(let p of points) path.lineTo(p.x, p.y)
			}
			let m = clippingPath.matrix
			let hasOwnMatrix = m.m0 != this.m0 || m.m1 != this.m1 || m.m2 != this.m2 || m.m3 != this.m3 || m.m4 != this.m4 || m.m5 != this.m5
			if(hasOwnMatrix) graphics.context.setTransform(m.m0, m.m1, m.m2, m.m3, m.m4, m.m5)
			if(clippingPath.show) {
				graphics.context.fillStyle = "#ff000080"
				graphics.context.fill(path)
			}
			graphics.context.save()
			graphics.context.clip(path)
			if(hasOwnMatrix) graphics.context.setTransform(this.m0, this.m1, this.m2, this.m3, this.m4, this.m5)
		}
		
	js void endClipping
		if(this.clippingPath.points.length >= 2)
			graphics.context.restore()
			
	js void startShadow
		graphics.context.shadowOffsetX = this.shadow.x
		graphics.context.shadowOffsetY = this.shadow.y
		graphics.context.shadowBlur = this.shadow.blur
		graphics.context.shadowColor = this.shadow.color.hex
		
	js void endShadow
		graphics.context.shadowColor = "transparent"
			
internal transient immutable DisplayItem DisplayImage
	object htmlImage
	float sx, sy, sw, sh
	Color color
	js void draw
		if(this.alpha == 0) return
		graphics.context.setTransform(this.m0, this.m1, this.m2, this.m3, this.m4, this.m5)
		graphics.context.globalAlpha = this.alpha
		if(this.clippingPath) this.startClipping()
		graphics.context.imageSmoothingEnabled = false;
			
		if(this.color == null || this.color.hex == "#ffffff" || this.color.hex == "#ffffffff") {
			try{ graphics.context.drawImage(this.htmlImage, this.sx, this.sy, this.sw, this.sh, this.x, this.y, this.w, this.h) }
			catch(e) { log("DisplayImage: "+e.message) }
		} else {
			// Create offscreen buffer
	        let offscreenCanvas = document.createElement("canvas");
	        offscreenCanvas.width = this.sw;
	        offscreenCanvas.height = this.sh;
	        let offscreenContext = offscreenCanvas.getContext("2d");
			
			// Draw image
			offscreenContext.drawImage(this.htmlImage, this.sx, this.sy, this.sw, this.sh, 0, 0, this.sw, this.sh)
			
			// Multiply tint color
			offscreenContext.fillStyle = this.color.hex;
			offscreenContext.globalCompositeOperation = "multiply";
			offscreenContext.fillRect(0, 0, offscreenCanvas.width, offscreenCanvas.height);
			
			// Apply alpha
			offscreenContext.globalAlpha = 1;
			offscreenContext.globalCompositeOperation = "destination-in";
			offscreenContext.drawImage(this.htmlImage, this.sx, this.sy, this.sw, this.sh, 0, 0, this.sw, this.sh)
				
			// Draw tinted image
	        graphics.context.drawImage(offscreenCanvas, this.x, this.y, this.w, this.h);		
		}
		
		if(this.clippingPath) this.endClipping()

internal transient immutable DisplayItem DisplayText
	string fillStyle, outlineColor
	float outlineWidth
	float offsetY
	string font
	ImmutableList<string> lines = null
	ImmutableList<float> lineOffsets = null
	float lineHeight
	
	js void draw
		if(this.alpha == 0) return
		graphics.context.setTransform(this.m0, this.m1, this.m2, this.m3, this.m4, this.m5)
		graphics.context.globalAlpha = this.alpha
		if(this.clippingPath) this.startClipping()
		graphics.context.font = this.font
		if(!this.lines) {
			// Single line
			if(this.outlineColor) {
				graphics.context.lineWidth = this.outlineWidth
				graphics.context.strokeStyle = this.outlineColor
				graphics.context.strokeText(this.name, this.x, this.y)
			}
			graphics.context.fillStyle = this.fillStyle
			graphics.context.fillText(this.name, this.x, this.y - this.offsetY)
		} else {
			// Multiple lines
			let y = this.y
			for(let i=0; i<this.lines.length; i++) {
				let line = this.lines[i];
				let offset = this.lineOffsets[i];
				if(this.outlineColor) {
					graphics.context.lineWidth = this.outlineWidth
					graphics.context.strokeStyle = this.outlineColor
					graphics.context.strokeText(line, this.x + offset, y)
				}
				graphics.context.fillStyle = this.fillStyle
				graphics.context.fillText(line, this.x + offset, y)
				y += this.lineHeight
			}
		}
		
		if(this.clippingPath) this.endClipping()

internal TextSegment
	string text
	TextHighlight highlight
	Vector2 position
	Vector2 size
		
internal transient immutable DisplayItem DisplayTextWithHighlights
	string fillStyle, outlineColor
	float outlineWidth
	float offsetY
	string font
	ImmutableList<TextSegment> segments = null
	
	js void draw
		if(this.alpha == 0) return
		graphics.context.setTransform(this.m0, this.m1, this.m2, this.m3, this.m4, this.m5)
		graphics.context.globalAlpha = this.alpha
		if(this.clippingPath) this.startClipping()
		graphics.context.font = this.font
		let y = this.y
		for(let i=0; i<this.segments.length; i++) {
			let segment = this.segments[i];
			if(this.outlineColor) {
				graphics.context.lineWidth = this.outlineWidth
				graphics.context.strokeStyle = this.outlineColor
				graphics.context.strokeText(line, this.x + offset, y)
			}
			let highlight = segment.highlight
			if(highlight) {
				if(highlight.backgroundColor) {
					// Background rectangle
					graphics.context.fillStyle = highlight.backgroundColor.hex
					
					let x = this.x + segment.position.x
					let y = this.y + segment.position.y - highlight.padding.y
					let width = segment.size.x
					let height = segment.size.y + highlight.padding.y*2
					let radius = highlight.cornerRadius
					
					if(radius) {
						// Rounded corners
						graphics.context.beginPath();
						graphics.context.moveTo(x + radius, y);
						graphics.context.lineTo(x + width - radius, y);
						graphics.context.quadraticCurveTo(x + width, y, x + width, y + radius);
						graphics.context.lineTo(x + width, y + height - radius);
						graphics.context.quadraticCurveTo(x + width, y + height, x + width - radius, y + height);
						graphics.context.lineTo(x + radius, y + height);
						graphics.context.quadraticCurveTo(x, y + height, x, y + height - radius);
						graphics.context.lineTo(x, y + radius);
						graphics.context.quadraticCurveTo(x, y, x + radius, y);
						graphics.context.closePath();
						graphics.context.fill();
					} else {
						graphics.context.fillRect(x, y, width, height)
					}
				}
			}
			if(highlight) {
				graphics.context.fillStyle = highlight.color ? highlight.color.hex : this.fillStyle
				graphics.context.fillText(segment.text, this.x + segment.position.x + highlight.padding.x, this.y + segment.position.y)
			} else {
				graphics.context.fillStyle = this.fillStyle
				graphics.context.fillText(segment.text, this.x + segment.position.x, this.y + segment.position.y)
			}
		}
		
		if(this.clippingPath) this.endClipping()

internal transient immutable DisplayItem DisplayRectangle
	string color, outlineColor
	float outlineWidth
	js void draw
		if(this.alpha == 0) return
		graphics.context.setTransform(this.m0, this.m1, this.m2, this.m3, this.m4, this.m5)
		graphics.context.globalAlpha = this.alpha
		if(this.clippingPath) this.startClipping()
		if(this.shadow) this.startShadow()
		if(this.color == "clear") {
			graphics.context.clearRect(this.x, this.y, this.w, this.h)
		}
		else
		if(this.color) {
			graphics.context.fillStyle = this.color
			graphics.context.fillRect(this.x, this.y, this.w, this.h)
		}
		if(this.outlineColor) {
			graphics.context.lineWidth = this.outlineWidth
			graphics.context.strokeStyle = this.outlineColor
			graphics.context.strokeRect(this.x, this.y, this.w, this.h)
		}
		if(this.shadow) this.endShadow()
		if(this.clippingPath) this.endClipping()
		
internal transient immutable DisplayItem DisplayRoundedRectangle
	float radius
	string color, outlineColor
	float outlineWidth
	js void draw
		if(this.alpha == 0) return
		graphics.context.setTransform(this.m0, this.m1, this.m2, this.m3, this.m4, this.m5)
		graphics.context.globalAlpha = this.alpha
		if(this.clippingPath) this.startClipping()
		let sizeX = this.w, sizeY = this.h, x = this.x, y = this.y, radius = this.radius
		
		// Arcs
		graphics.context.beginPath();
		graphics.context.moveTo(x + radius, y);
		graphics.context.lineTo(x + sizeX - radius, y);
		graphics.context.arcTo(x + sizeX, y, x + sizeX, y + radius, radius);
		graphics.context.lineTo(x + sizeX, y + sizeY - radius);
		graphics.context.arcTo(x + sizeX, y + sizeY, x + sizeX - radius, y + sizeY, radius);
		graphics.context.lineTo(x + radius, y + sizeY);
		graphics.context.arcTo(x, y + sizeY, x, y + sizeY - radius, radius);
		graphics.context.lineTo(x, y + radius);
		graphics.context.arcTo(x, y, x + radius, y, radius);
		graphics.context.closePath();
		
		// Quadratic Curves
		// graphics.context.beginPath();
		// graphics.context.moveTo(x + radius, y);
		// graphics.context.lineTo(x + sizeX - radius, y);
		// graphics.context.quadraticCurveTo(x + sizeX, y, x + sizeX, y + radius);
		// graphics.context.lineTo(x + sizeX, y + sizeY - radius);
		// graphics.context.quadraticCurveTo(x + sizeX, y + sizeY, x + sizeX - radius, y + sizeY);
		// graphics.context.lineTo(x + radius, y + sizeY);
		// graphics.context.quadraticCurveTo(x, y + sizeY, x, y + sizeY - radius);
		// graphics.context.lineTo(x, y + radius);
		// graphics.context.quadraticCurveTo(x, y, x + radius, y);
		// graphics.context.closePath();
		
		if(this.color) {
			graphics.context.fillStyle = this.color
			graphics.context.fill()
		}
		if(this.outlineColor) {
			graphics.context.lineWidth = this.outlineWidth
			graphics.context.strokeStyle = this.outlineColor
			graphics.context.stroke()
		}
		if(this.clippingPath) this.endClipping()
		
internal transient immutable DisplayItem DisplayPolygon
	ImmutableList<Vector2> points
	string color, outlineColor
	float outlineWidth
	bool smooth, close
	js void draw
		if(this.points.length < 2 || this.alpha == 0) return
		graphics.context.setTransform(this.m0, this.m1, this.m2, this.m3, this.m4, this.m5)
		graphics.context.globalAlpha = this.alpha
		if(this.clippingPath) this.startClipping()
		if(this.shadow) this.startShadow()
		let x = this.x, y = this.y
		let points = this.points, startPoint = points[0]
		
		graphics.context.beginPath();
		graphics.context.moveTo(x + startPoint.x, y + startPoint.y)
		
		if(!this.smooth || points.length < 3) {
			for(let i=1, len = points.length; i<len; ++i) {
				let p = points[i]
				graphics.context.lineTo(x + p.x, y + p.y)
			}
		} else {
			for(var i = 1, len = points.length - 2; i<len; i++)
			{
				let p1 = points[i], p2 = points[i + 1]
				graphics.context.quadraticCurveTo(p1.x, p1.y, (p1.x + p2.x) / 2, (p1.y + p2.y) / 2);
			}
			let p1 = points[i], p2 = points[i + 1]
			graphics.context.quadraticCurveTo(p1.x, p1.y, p2.x,p2.y);
		}
		if(this.close || this.color) {
			graphics.context.closePath()
		}
		if(this.color) {
			// Close the polygon and fill it
			graphics.context.fillStyle = this.color
			graphics.context.fill()
		}
		if(this.outlineColor) {
			// Draw outline
			graphics.context.lineWidth = this.outlineWidth
			graphics.context.strokeStyle = this.outlineColor
			graphics.context.stroke()
		}
		if(this.shadow) this.endShadow()
		if(this.clippingPath) this.endClipping()
		
internal transient immutable DisplayItem DisplayCircle
	float startAngle, angle
	RotationDirection direction
	string color, outlineColor
	float outlineWidth
	js void draw
		if(this.alpha == 0) return
		graphics.context.setTransform(this.m0, this.m1, this.m2, this.m3, this.m4, this.m5)
		graphics.context.globalAlpha = this.alpha
		if(this.clippingPath) this.startClipping()
			
		graphics.context.beginPath();
		if(this.w == this.h) {
			let radius = this.w/2
			if(this.angle == math.twoPi) {
				graphics.context.arc(this.x+radius, this.y+radius, radius, 0, math.twoPi, this.direction);
			} else {
				graphics.context.arc(this.x+radius, this.y+radius, radius, this.startAngle, this.startAngle + (this.direction ? -this.angle : this.angle), this.direction);
			}
		} else {
			let radiusX = this.w/2
			let radiusY = this.h/2
			graphics.context.ellipse(this.x+radiusX, this.y+radiusY, radiusX, radiusY, 0, math.twoPi, this.direction);
		}
		if(this.color) {
			graphics.context.fillStyle = this.color
			graphics.context.fill()
		}
		if(this.outlineColor) {
			graphics.context.lineWidth = this.outlineWidth
			graphics.context.strokeStyle = this.outlineColor
			graphics.context.stroke()
		}
		if(this.clippingPath) this.endClipping()
		
internal transient immutable DisplayItem DisplayLine
	Vector2 end
	string outlineColor
	float outlineWidth
	js void draw
		if(this.alpha == 0) return
		graphics.context.setTransform(this.m0, this.m1, this.m2, this.m3, this.m4, this.m5)
		graphics.context.globalAlpha = this.alpha
		if(this.clippingPath) this.startClipping()
		
		graphics.context.beginPath();
		graphics.context.moveTo(this.x,this.y)
		graphics.context.lineTo(this.end.x, this.end.y)
		graphics.context.lineWidth = this.outlineWidth
		graphics.context.strokeStyle = this.outlineColor
		graphics.context.stroke()
		
		if(this.clippingPath) this.endClipping()
			
internal transient immutable DisplayItem DisplayVideo
	int userId
	VideoShape shape
	draw
		InternalUser user = input.internalUsers[userId]
			let videoElement = user.videoElements[user.videoElementIndex]
			               or (user.videoElements[user.videoElementIndex] = PeerNetwork.createVideoElement(user.mediaStream, user.local))
			
			let px = (m0 * x + m2 * y + m4) / graphics.pixelRatio
			let py = (m1 * x + m3 * y + m5) / graphics.pixelRatio
			let sizeX = w*m0 / graphics.pixelRatio
			let sizeY = h*m3 / graphics.pixelRatio
			PeerNetwork.updateVideoElement videoElement, px, py, sizeX, sizeY, radius:shape == Circle ? 10000 : 0
			user.videoElementIndex++

