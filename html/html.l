js HTMLElement
dynamic HTMLElement
	string id // A unique string to indentify a specic element, often used to style a single element
	
	// A string to assign a class to one or more elements, often used to style several elements
	inline js string class() this.className
	
	// A string to assign a class to one or more elements, often used to style several elements
	inline js string class(string value) this.className = value
	
	string tagName
	string title
	Style style
	string innerHTML
	string innerText
	string shadowInnerHtml
	string value
	int rows
	string placeholder
	InputEventType type
	bool readOnly
	string src
	dynamic srcObject
	HTMLElement firstChild
	HTMLElement lastChild
	HTMLElement nextSibling
	HTMLElement previousSibling
	HTMLElement parentNode
	string href

	// Width and height
	float width
	float height
	
	float clientWidth
	float clientHeight
	
	float scrollWidth
	float scrollHeight

	float scrollLeft
	float scrollTop

	bool muted
	bool autoplay
	bool disabled
	int tabindex
	string contentEditable
	dynamic context
	Canvas canvas // The Canvas of a canvas element created with html.canvas
	
	string sourceLocation
	bool hasChildren
	bool hasStateStyleClasses	// Its class has those of styleWhenHovering or styleWhenFocused
	File[] files
	bool complete // Is the resouce completely loaded?
	
	HTMLElement[string] childrenByKey
	string key
	bool used
	bool[string] sourceLocationsNotFound	// The source locations that html.findNodeToReuse didn't find from this node on
	int sourceLocationsNotFoundInRefresh	// The refresh that sourceLocationsNotFound belongs to
	bool scrolledIntoView
	bool focusedBeforeClick
		
	inline js HTMLElement remove() this.remove()
	inline js void appendChild(HTMLElement element) this.appendChild(element)
	inline js void insertBefore(HTMLElement newNode, HTMLElement referenceNode) this.insertBefore(newNode, referenceNode) // Appends newNode if referenceNode is null
	// Moves a node of the document without taking its focus or reloading its iframes (moveBefore, where the browser has it), inserts other nodes
	inline js void moveOrInsertBefore(HTMLElement node, HTMLElement referenceNode) (this.moveBefore && node.isConnected && this.isConnected ? this.moveBefore(node, referenceNode) : this.insertBefore(node, referenceNode))
	inline js void setSelectionRange(int from, int to) this.setSelectionRange(from, to)
	inline js void select() this.select()
	inline js void selectContents() getSelection().selectAllChildren(this)
	inline js void setCursorPosition(int index) html.setCursorPosition(this, index)
	inline js void moveCaretToEnd() getSelection().collapse(this, this.childNodes.length) // Puts the caret behind the contents of an element with contentEditable
	inline js void focus() this.focus()
	inline js void focusWithoutScrolling() this.focus({preventScroll:true})
	inline js void blur() this.blur()
	inline js void scrollToBottom() this.scrollTo(0, this.scrollHeight)
	inline js void scrollTo(dynamic options) this.scrollTo(options) // e.g. {top:0, behavior:"instant"}
	inline js void scrollIntoView(dynamic options = {}) this.scrollIntoView(options)
	inline js void on(string eventName, void(dynamic event) listener) this.addEventListener(eventName, listener)
	inline js dynamic getContext(string type) this.getContext(type)
	inline js void setAttribute(string name, string value) this.setAttribute(name, value)
	inline js HTMLElement querySelector(string selector) this.querySelector(selector)
	inline js HTMLElement[] querySelectorAll(string selector) this.querySelectorAll(selector)
	inline js HTMLElement closest(string selector) this.closest(selector) // The element itself or its nearest ancestor that matches the selector, null if there is none
	inline js bool contains(HTMLElement element) this.contains(element) // Whether the element is this element or inside of it
	inline js Rect getBoundingClientRect() this.getBoundingClientRect()
		
	native void(HtmlEvent ev) onclick
	native void(HtmlEvent ev) ondblclick
	native void(HtmlEvent ev) oncontextmenu
	native void(PointerEvent ev) onpointerdown
	native void(PointerEvent ev) onmousedown
	native void(PointerEvent ev) onpointermove
	native void(PointerEvent ev) onpointerup
	native void(PointerEvent ev) onpointerover
	native void(PointerEvent ev) onpointerout
	native void(PointerEvent ev) onpointerleave
	native void(PointerEvent ev) onpointercancel
	native void(WheelEvent ev) onwheel
	
	native void(HtmlKeyboardEvent ev) onkeydown
	native void(HtmlKeyboardEvent ev) onkeyup

	native void(HtmlEvent ev) oninput
	native void(HtmlEvent ev) onchange
	native void(HtmlEvent ev) onload

	native void(FocusEvent ev) onblur
	native void(FocusEvent ev) onfocus

	native void(DragEvent ev) ondragstart
	native void(DragEvent ev) ondragover
	native void(DragEvent ev) ondragleave
	native void(DragEvent ev) ondrop
	native void(DragEvent ev) ondragend
	
	inline js void set(string name, string value) this.setAttribute(name, value)
	inline js void get(string name) this.getAttribute(name)
	
	static inline js HTMLElement create(string tagName = "div") document.createElement(tagName);
	inline js void click() this.click()
	
	inline js void animate: Style from
		                    Style to
		                    float duration = 1 seconds
		                    AnimationFill fill = forwards
		                    easing = "linear"
		this.animate([html.expandStyle(from), html.expandStyle(to)], {@duration:duration, @fill:fill, @easing:easing})
		
	Touch[] touches
	
	onTouchDown: void(Touch touch, Touch[] touches, HTMLElement element, PointerEvent event) do
		this.onpointerdown = {
			if this.touches == null then this.touches = []
			TouchType type
			// if ev.pointerType == Mouse then type = cast ev.button.clamp(0 to 2); else
			// if ev.pointerType == Touch then type = Touch; else
			// 	                               type = Pen
			switch ev.pointerType
				Mouse	then type = cast ev.button.clamp(0 to 2)
				Touch	then type = Touch
				default	then type = Pen
			Touch touch = {phase:Down, id:ev.pointerId, type, position:new Vector2(ev.pageX/system.scale, ev.pageY/system.scale, pixels)}
			touch.shiftKey = ev.shiftKey
			touch.ctrlKey = ev.ctrlKey
			touch.altKey = ev.altKey
			touch.metaKey = ev.metaKey
			this.touches.add touch
			do(touch, touches, this, ev)
		}
	
	onTouchMove: void(Touch touch, Touch[] touches, HTMLElement element, PointerEvent event) do
		this.onpointermove = {
			if this.touches == null then this.touches = []
			Touch touch = this.touches.find.id == ev.pointerId
			if touch
				touch.phase = Move
				touch.position.x = ev.pageX/system.scale
				touch.position.y = ev.pageY/system.scale
				do(touch, touches, this, ev)
		}
	
	onTouchUp: void(Touch touch, Touch[] touches, HTMLElement element, PointerEvent event) do
		this.onpointerup = {
			if this.touches == null then this.touches = []
			int index = this.touches.indexWhere.id == ev.pointerId
			if index != -1
				let touch = this.touches[index]
				touch.phase = Up
				touch.position.x = ev.pageX/system.scale
				touch.position.y = ev.pageY/system.scale
				touch.shiftKey = ev.shiftKey
				touch.ctrlKey = ev.ctrlKey
				touch.altKey = ev.altKey
				touch.metaKey = ev.metaKey
				HTMLElement touchedNode = html.getElementAt(ev.pageX, ev.pageY)
				touch.touchedId = touchedNode ? touchedNode.id : ""
				this.touches.removeAt(index)
				do(touch, touches, this, ev)
		}
		
	onTouchCancel: void(Touch touch, Touch[] touches, HTMLElement element, PointerEvent event) do
		this.onpointercancel = {
			if this.touches == null then this.touches = []
			int index = this.touches.indexWhere.id == ev.pointerId
			if index != -1
				let touch = this.touches[index]
				touch.phase = Canceled
				this.touches.removeAt(index)
				do(touch, touches, this, ev)
		}
		
	js void onScroll: void(Vector2 pos, Vector2 delta, bool isPinch) do
		this.onwheel = ev => {
			ev.preventDefault();
			ev.stopPropagation();
			let isPinch = ev.ctrlKey || ev.deltaX === -0		
			do(new Vector2(ev.clientX/system.scale, ev.clientY/system.scale, "px"), new Vector2(-ev.deltaX, ev.deltaY, "px"), isPinch);
		}
		
	inline js void captureTouch(Touch touch) this.setPointerCapture(touch.id)
	// The element gets the pointer's events until it is released, also where the pointer moves outside of it
	inline js void capturePointer(int pointerId) this.setPointerCapture(pointerId)

interface FocusEvent
	HTMLElement target        // The element that triggered the event
	HTMLElement currentTarget // The element to the event handler is attached to
	HTMLElement relatedTarget // The element that the focus moved to

importance:5 dynamic Attributes
	string id    // A unique string to indentify a specic element, often used to style a single element
	string class // A string to assign a class to one or more elements, often used to style several elements
	string key   // A unique identifier used to find the html element that should be reused
	string title
	bool scrollIntoView // Scroll the element just enough to make it fully visible, whenever this changes to true (at the end of the refresh, when the layout is final)
	bool scrollToTop // Scroll the content of the element to the very top on every draw where this is true
	bool scrollToBottom // Scroll the content of the element to the very bottom on every draw where this is true
	bool movesWindow // Dragging the element moves the window (Electron windows without the system's title bar, see html.titleBar), except where the elements in it are that the user interacts with: those with a pointer handler, a tooltip or a hover style, fields, buttons and links

	native void(HtmlEvent ev) onClick = null	// Execute this code when the user releases the left mouse button on the HTML element
	native void(HtmlEvent ev) onDoubleClick = null	// Execute this code when the user clicks the HTML element twice in quick succession (after the onClick of both clicks)
	native void(HtmlEvent ev) onRightClick = null	// Execute this code when the user releases the right mouse button on the HTML element
	native void(PointerEvent ev) onPointerDown = null	// Execute this code when the user presses down the left mouse button on the HTML element
	native void(PointerEvent ev) onMouseDown = null	// Execute this code when the user presses down a mouse button on the HTML element (also after a touch). Its preventDefault keeps the focus and the caret where they are
	native void(PointerEvent ev) onPointerOver = null	// Execute this code when the pointer hovers over the element
	native void(PointerEvent ev) onPointerOut = null	// Execute this code when the pointer stops hovering over the element
	native void(PointerEvent ev) onPointerMove = null	// Execute this code when the pointer moves over the element or its children
	native void(PointerEvent ev) onPointerLeave = null	// Execute this code when the pointer leaves the element and its children (unlike onPointerOut, not when it moves onto a child)
	native void(PointerEvent ev) onPointerUp = null	// Execute this code when the pointer is released over the element or its children (anywhere after element.capturePointer)
	native void(PointerEvent ev) onPointerCancel = null	// Execute this code when the browser takes the pointer over (a touch that scrolls the page, see touchAction)
	native void(WheelEvent ev) onWheel = null	// Execute this code when the mouse wheel turns or two fingers swipe or pinch on a trackpad (ctrlKey) over the element. Its preventDefault keeps the page from scrolling or zooming
	native void(HtmlKeyboardEvent ev) onKeyDown = null	// Execute this code when the user presses a key on the keyboard
	native void(HtmlKeyboardEvent ev) onKeyUp = null	// Execute this code when the user releases a key on the keyboard
	native void(FocusEvent ev) onBlur = null	// Execute this code when the element loses focus
	native void(FocusEvent ev) onFocus = null	// Execute this code when the element gains focus
	native void(HtmlEvent ev) onVisible = null	// Execute this code when the element comes within one screen of the visible area of its scroll container, e.g. to fetch more items (DatabaseTable.fetchMore). Async code is awaited, followed by a refresh and executed again while the element stays within reach (see callOnVisible)

	// The browser's drag and drop, which also takes and gives files of the system (a list that the user reorders: forDraggable)
	bool draggable	// The user can drag the element (onDragStart tells what is dragged)
	native void(DragEvent ev) onDragStart = null	// The user started to drag the element: set what is dragged (ev.dataTransfer)
	native void(DragEvent ev) onDragOver = null	// Something is dragged over the element, repeatedly while it is: ev.preventDefault lets it be dropped there
	native void(DragEvent ev) onDragLeave = null	// What is dragged left the element or one of its children (ev.relatedTarget is where it went)
	native void(DragEvent ev) onDrop = null	// Something was dropped on the element (onDragOver allowed it)
	native void(DragEvent ev) onDragEnd = null	// The drag of the element ended, dropped or cancelled

	int tabIndex = 0

enum lowercase string PointerType: Mouse, Pen, Touch
	
HtmlEvent PointerEvent
	HTMLElement target        // The element that triggered the event
	HTMLElement currentTarget // The element to the event handler is attached to
	int pointerId             // A unique identifier for the pointer causing the event (for example, a finger)
	PointerType pointerType   // Mouse, Pen, or Touch
	bool isPrimary            // Is it the first finger that touches the screen? Always true for a mouse
	int button                // The mouse button that was pressed to trigger the event
	stopPropagation           // Mark the event as handled and prevent its parent elements from receiving the event
	preventDefault            // Prevent the default action (for example, showing the context menu on a right click)
	int pageX                 // The X coordinate of the pointer relative to the whole document
	int pageY                 // The Y coordinate of the pointer relative to the whole document
	int clientX               // The X coordinate of the pointer relative to the viewport
	int clientY               // The Y coordinate of the pointer relative to the viewport
	
	// The position of the pointer relative to the whole document
	inline js Vector2 position() new Vector2(this.pageX/system.scale, this.pageY/system.scale)

HtmlEvent
	HTMLElement target        // The element that triggered the event
	HTMLElement currentTarget // The element to the event handler is attached to
	int button                // The mouse button that was pressed to trigger the event
	stopPropagation           // Mark the event as handled and prevent its parent elements from receiving the event
	preventDefault            // Prevent the default action (for example, showing the context menu on a right click)
	bool shiftKey             // Is the shift key down?
	bool altKey               // Is the alt key down?
	bool ctrlKey              // Is the control key down?
	bool metaKey              // Is the meta key ("Command" on Mac, "Windows" on Windows) down?
	int clientX               // The X coordinate of the pointer relative to the viewport (pointer and mouse events)
	int clientY               // The Y coordinate of the pointer relative to the viewport

	// Is CmdOrCtrl down (Cmd on Apple devices, Ctrl everywhere else)?
	inline js bool isCmdOrCtrl() (html.isAppleDevice() ? this.metaKey : this.ctrlKey)

	// Is CtrlOrAlt down (Ctrl on Apple devices, Alt everywhere else)? On a Mac, Ctrl+click is a right-click: it sends contextmenu, no click
	inline js bool isCtrlOrAlt() (html.isAppleDevice() ? this.ctrlKey : this.altKey)

	// Did the event happen on the element the handler is attached to, not on one of its children?
	inline js bool isOnElementItself() (this.target == this.currentTarget)

	// Is it the contextmenu event of a long press on a touch screen (html.initLongPress), not a right-click?
	inline js bool isLongPress() (this.isLongPress == true)
		
	inline Vector2 relativeTouchPosition() html.getRelativeMousePosition(this, this.currentTarget)
	inline js Vector2 touchPosition() new Vector2(this.clientX/system.scale, this.clientY/system.scale)

// The browser's DragEvent (an interface: a class would hide the browser's)
interface DragEvent
	HTMLElement target
	HTMLElement currentTarget
	HTMLElement relatedTarget	// onDragLeave: the element the pointer went to
	dynamic dataTransfer	// What is dragged (DataTransfer: setData, getData, types, files, dropEffect, effectAllowed)
	int clientX	// The position of the pointer relative to the viewport
	int clientY
	bool shiftKey
	bool altKey
	bool ctrlKey
	bool metaKey
	// Inline: methods declared in an interface would replace the browser's
	inline js void stopPropagation() this.stopPropagation()
	inline js void preventDefault() this.preventDefault()

// The browser's WheelEvent (an interface: a class would hide the browser's)
interface WheelEvent
	HTMLElement target
	HTMLElement currentTarget
	float deltaX	// Scrolled to the right
	float deltaY	// Scrolled down (a pinch: zoomed out)
	int deltaMode	// The unit of the deltas: 0 pixels, 1 lines, 2 pages
	int clientX	// The position of the pointer relative to the viewport
	int clientY
	bool shiftKey
	bool altKey
	bool ctrlKey	// Also of a pinch on a trackpad
	bool metaKey
	// Inline: methods declared in an interface would replace the browser's
	inline js void stopPropagation() this.stopPropagation()
	inline js void preventDefault() this.preventDefault()

HtmlKeyboardEvent
	KeyCode keyCode               // A system and implementation dependent numerical code identifying the unmodified pressed key
	string key                    // The character the key types with the modifiers (e.g. "+"), or the name of the key (e.g. "Enter")
	bool isComposing              // Is the key part of a composition by an input method editor (IME)?
	bool shiftKey
	bool ctrlKey
	bool metaKey
	bool altKey
	bool defaultPrevented         // Did an element (a field inside the element of the handler) handle the key with preventDefault?
	HTMLElement target        // The element that triggered the event
	HTMLElement currentTarget // The element to the event handler is attached to
	stopPropagation           // Mark the event as handled and prevent its parent elements from receiving the event
	preventDefault            // Prevent the default action (for example, showing the context menu on a right click)

	// Is CtrlOrAlt down (Ctrl on Apple devices, Alt everywhere else)?
	inline js bool isCtrlOrAlt() (html.isAppleDevice() ? this.ctrlKey : this.altKey)

skipInit class Image
	string previewSrc
	string src
	string basePath = system.basePath
	
	toString => "url('{basePath}{src}')"
	
skipInit class Font
	string name
	string src
	
HTMLElement WebView
	// The url of the page as its last navigation reported it (set before onUrlChanged), or the url it was last told to load. Compare
	// with it, not with src, before loading a url: src follows a navigation only after did-navigate-in-page, and setting src loads the
	// page again, so a page that redirects (e.g. #/login to #/collections) would be sent back and forth
	string url
	
	native void(string url) onWillNavigate
	native void(string url) onUrlChanged
	native void() onLoaded
	native void(string error, bool showsErrorPage) onLoadFailed
	native void(string channel, dynamic message) onMessage
	native void(dynamic params) onContextMenu
	native void() onNewPage
	native void(string url, bool inBackground) onOpenInNewTab
	native void(int level, string message, int line, string source) onConsoleMessage
	bool hasHandlers
	bool hasReportedLoadFailure	// A failure of the page was reported since load was called (did-fail-load, did-stop-loading): its rejection of loadURL isn't reported again

	// Loads another url into a page: setting src would too, but Electron logs each such load that doesn't finish ("Unexpected error while
	// loading URL": another navigation or reload replaced it, the server didn't answer). Chromium's error page shows most failures and
	// did-fail-load reports them, before loadURL rejects. A url Chromium can't navigate to at all (an unknown scheme) only rejects: the
	// page stays as it was, onLoadFailed gets the error without an error page. src then follows only the pages that load (a webview put
	// into the page again shows the last one). The first page loads through src (no guest yet: loadURL throws)
	inline js void load(string url) ((webview, address) => { try { webview.hasReportedLoadFailure = false; webview.loadURL(address).catch(error => { const code = /(ERR_\w+) \((-?\d+)\)/.exec(error.message); if(webview.hasReportedLoadFailure || code?.[2] == "-3") return; webview.hasReportedLoadFailure = true; webview.onLoadFailed?.(code ? code[1] : error.message, false) }) } catch { webview.src = address } })(this, url)
	// The url of the page, "" before one loaded. Only while it is in the page (with a guest)
	inline js string getURL() this.getURL()
	inline js void downloadURL(string url) this.downloadURL(url)
	inline js void goBack() this.goBack()
	inline js void goForward() this.goForward()
	inline js void reload() this.reload()
	// Also loads the scripts and images of the page again: a reload takes them from the cache while it considers them fresh, which
	// it does for a tenth of their age if the server sends no Cache-Control header
	inline js void reloadIgnoringCache() this.reloadIgnoringCache()
	inline js void openDevTools() this.openDevTools()
	// Links the page opens in a new tab come to the element as the event "open-in-new-tab" (url, inBackground) instead of opening a window
	// (boot.js), except in a page with Node.js (nodeintegration): it behaves like an Electron app, whose windows are Electron's. Only once it
	// is ready (dom-ready), asked once per guest: each time it is put into the page it gets a guest of its own. One listener of the window
	// finds the element of the guest
	inline js void routeNewTabsToElement() (this.hasAttribute("nodeintegration") || this.guestIdRoutingNewTabs == this.getWebContentsId() || (window.isListeningToNewTabsOfWebviews ||= (require("electron").ipcRenderer.on("webview.openInNewTab", (_, guestId, url, inBackground) => [...document.querySelectorAll("webview")].find(w => { try { return w.getWebContentsId() == guestId } catch { return false } })?.dispatchEvent(Object.assign(new Event("open-in-new-tab"), {url, inBackground}))), true), require("electron").ipcRenderer.send("webview.routeNewTabsToHost", this.guestIdRoutingNewTabs = this.getWebContentsId())))
	// 1 is 100%. Chromium keeps the zoom of each host of a session
	inline js float getZoomFactor() this.getZoomFactor()
	inline js void setZoomFactor(float factor) this.setZoomFactor(factor)
	// Whether its methods can be called: they throw until it is in the page and has its page, which it gets anew each time it is put
	// into the page (a draw that shows it again), so parentNode isn't enough. Such a webview loads src itself
	inline js bool isReady() (() => { try { return !!this.getWebContentsId() } catch { return false } })()
	// The session of the partition loads without the HTTP cache. Only before the first webview of the partition is created: a session
	// keeps the options it was created with
	static inline js void disableCache(string partition) require("\x40electron/remote").session.fromPartition(partition, {cache:false})
	// Deletes everything the pages of the partition stored: cookies, storage, caches
	static inline js async void clearStorage(string partition) (session => Promise.all([session.clearStorageData(), session.clearCache()]))(require("\x40electron/remote").session.fromPartition(partition))

struct float
	inline Dimension toDimension
		Dimension(this, html.defaultUnit)
		
	// Pixels
	inline Dimension px
		Dimension(this, pixels)
		
	// Makes the value relative to its parent's value
	inline Dimension %
		Dimension(this, percent)
		
	// A fraction of the available space
	inline Dimension fr
		Dimension(this, fraction)
		
	// Font size of the parent (for font-size), font size of the element itself (for other properties)
	inline Dimension em
		Dimension(this, em)
		
	// Font size of the root element
	inline Dimension rem
		Dimension(this, rem)
		
	// Percentage of the viewport's width
	inline Dimension vw
		Dimension(this, viewportWidth)
		
	// Percentage of the viewport's height
	inline Dimension vh
		Dimension(this, viewportHeigh)
		
	// Percentage of the small viewport's width (without the address bar on mobile)
	inline Dimension svw
		Dimension(this, smallViewportWidth)
		
	// Percentage of the small viewport's height (without the address bar on mobile)
	inline Dimension svh
		Dimension(this, smallViewportHeight)
		
immutable priority low struct float
	inline Dimension toAngle() Angle(this, radians)

	inline Angle ° => Angle(this, degrees)
	
	// Turns: One full rotation is 1
	inline Angle turn => Angle(this, turns)
	
	// Radians: One full rotation is 2π (about 6.2832)
	inline Angle rad => Angle(this, radians)
		
	// Degrees: One full rotation is 360
	inline Angle deg => Angle(this, degrees)
		
	// Gradians: One full rotation is 400
	inline Angle grad => Angle(this, gradians)
		
global skipInit unit math
	// Returns the arctangent of the quotient of the given values
	Angle getAngleForVector: Vector2 vector
		return Angle(math.atan2(vector.y, vector.x), radians)
		
	Vector2 getVectorForAngle: Angle angle      // The angle in radians (-pi/2: left, 0: up, pi/2: right, pi: down)
		                       float radius = 1.0
		return new Vector2(math.sin(angle.value)*radius, -math.cos(angle.value)*radius)

struct Angle
	float value         // The value in the specified unit
	Unit unit = radians // The unit of the value (turn, degrees, gradians, or radians)
	
	float toFloat()   return this.value
	string toString() return "{this.value}{this.unit}"
	
	// Returns true if the angle is not zero
	inline js bool toBool => this.value
	
	Angle assign Angle other: value = other.value; unit = other.unit; return this
	Angle assign float other: value = other; return this

	Angle + Angle other:   return {value + other.value, unit}
	Angle - Angle other:   return {value - other.value, unit}
	Angle * Angle other:   return {value * other.value, unit}
	Angle / Angle other:   return {value / other.value, unit}
	
	Angle + float other:   return {value + other, unit}
	Angle - float other:   return {value - other, unit}
	Angle * float other:   return {value * other, unit}
	Angle / float other:   return {value / other, unit}

	Angle += Angle other:  value += other.value; return this
	Angle -= Angle other:  value -= other.value; return this
		
	Angle += float other:  value += other; return this
	Angle -= float other:  value -= other; return this
		
	bool >  Angle other:   return value >  other.value
	bool >= Angle other:   return value >= other.value
	bool <  Angle other:   return value <  other.value
	bool <= Angle other:   return value <= other.value
	
	Angle -
		return Angle(-this.value, this.unit)

// In LiveTime, the term "time" always means the number of milliseconds since 1 January 1970
static class Time
	// The number of milliseconds elapsed since 1 January 1970
	importance:5 static inline js float now() Date.now()
	static inline js float realtime() Date.now()
	
Date
	static inline js Date now => new Date()
	
global priority low skipInit static class html
	Overflow overflow = scroll
	Unit defaultUnit = pixels
	private HTMLElement parentNode
	private HTMLElement currentNode
	private HTMLElement currentOverlay
	private dynamic currentStyleSheet
	private string[] styleRules	// The rules html.style adds during a refresh, the stylesheet has exactly these at its end (applyStyleRules)
	private dynamic appliedStyleRules	// The rules of the last refresh (a Set), unless the stylesheet changed since
	private string styleSheetText	// Their text, null if the stylesheet changed since
	private dynamic hoverStyleSheet	// The rules of styleWhenHovering (getClassOfStateStyle), disabled while an item is dragged
	private dynamic focusStyleSheet	// The rules of styleWhenFocused
	private dynamic stateStyleClasses	// The class of each of their styles (a Map)
	private bool refreshInProgress = false
	private HTMLElement[] elementsToScrollIntoView	// The elements whose scrollIntoView became true during a refresh: they scroll at its end
	private int refreshCount	// The number of the refresh that draws now, which the caches of findNodeToReuse belong to
	// Counts on in the page, not in the class: new code (a replay) keeps the elements and their caches
	private inline js int countRefreshInPage => (window._htmlRefreshCount = (window._htmlRefreshCount || 0) + 1)
	private float lastRefresh // When the last refresh ended (Time.preciseTime)
	private int refreshTimer  // The delay of the refresh that refreshSoon waits for, 0 if it doesn't wait
	private void()[] callbacksAfterRefresh	// Of afterRefresh, called at the end of the refresh that draws now

	// Call refresh to re-render the html after you changed any data. It re-renders at once: in code that runs during other work (an
	// event handler in the middle of an edit, a draw), call refreshSoon.
	global void refresh
		if not system.isInitialized then return
		if refreshInProgress 
			// This might hapapen because removing a node in div triggers its onBlur, which calls refresh
			print "Skipping refresh because another refresh is already in progress"
			return
		// It shows what refreshSoon was called for until now; a call during it re-renders again
		clearDelay refreshTimer
		refreshTimer = 0
		try
			refreshInProgress = true
			refreshCount = countRefreshInPage
			system.resetStateIndex
			styleRules.clear
			elementsToScrollIntoView.clear
			nodesCreated = nodesUpdated = 0
			parentNode = documentBody
			currentNode = parentNode.firstChild
			currentOverlay = documentBody.nextSibling
			insideWindowMover = false
			dropZones.clear
			dropAreas.clear
			app.draw
			applyStyleRules
			while currentNode
				let next = currentNode.nextSibling
				if currentNode.key then parentNode.childrenByKey.remove currentNode.key
				currentNode.remove
				currentNode = next
			while currentOverlay
				let next = currentOverlay.nextSibling
				currentOverlay.remove
				currentOverlay = next
			// Those that the draw removed again don't scroll
			for element in elementsToScrollIntoView
				element.scrollIntoView {block:"nearest"}
			focusTabIndex = int.minValue
			defaultButtonToTriggerWithEnterKey = null
			// if not overlayNode
			// 	overlayNode = div style:{position:Fixed top:0 left:0 right:0 bottom:0, backgroundColor:Black, opacity:.5}
			// 	body.parentNode.appendChild overlayNode
		catch
			system.onError .
		finally
			refreshInProgress = false
			lastRefresh = Time.preciseTime
		// After refreshInProgress: they may refresh, which calls those they add at its own end
		callbacks := callbacksAfterRefresh
		callbacksAfterRefresh = []
		for callback in callbacks
			try
				callback()
			catch
				system.onError .

	// Calls do at the end of the refresh that draws now, once its elements are in the page: for work after a draw, e.g. that measures its
	// elements or refreshes (refresh does nothing during a draw). Unlike delay, nothing comes in between: no event, other refresh or replay
	// of the app (system.replay) can change what the draw computed. Outside a refresh it calls do at once
	afterRefresh: stored void() do
		if refreshInProgress then callbacksAfterRefresh.add do
		else do()
		
	// Call refreshSoon instead of refresh for changes that can arrive in bursts, like realtime updates of a database or the progress
	// of a download, and in code that runs during other work (an event handler in the middle of an edit, a draw). It never re-renders
	// right away: it re-renders once after the code that runs now, and at least the given interval after the last re-render, however
	// often it is called until then.
	// Example:
	//     app
	//         start
	//             backend.onDataChange = refreshSoon
	global void refreshSoon: float interval = 50 // The time in milliseconds the page rests between two re-renders
		if refreshTimer then return
		refreshTimer = delay (lastRefresh + interval - Time.preciseTime) atLeast 0, refresh

	// Executes onVisible (see Attributes) when the element comes within one screen of the visible area of its scroll
	// container (the nearest ancestor with overflow auto or scroll, else the page)
	js void observeVisibility: HTMLElement element, void(HtmlEvent ev) onVisible
		if(!element.onVisible) {
			let root = element
			while((root = root.parentElement) && !/auto|scroll/.test(getComputedStyle(root).overflowY));
			const owner = root ?? html
			owner.visibilityObserver ??= new IntersectionObserver(entries => {
				for(const entry of entries) if(entry.isIntersecting) html.callOnVisible(entry.target, owner.visibilityObserver)
			}, {root, rootMargin:"100% 0px"})
			owner.visibilityObserver.observe(element)
		}
		element.onVisible = onVisible

	// Executes onVisible of the element. Async code (e.g. fetching more items) is awaited and followed by a refresh. If the
	// element is in the upper half of its scroll container, the content below it stays in place, so content that appears
	// above it (like older items at the top of a list) does not push the view down. Observing the element again executes
	// onVisible again if the element is still within reach, so draw it only while there is more to load.
	js async void callOnVisible: HTMLElement element, dynamic observer
		if(element.isAwaitingOnVisible) return
		const result = element.onVisible({target:element})
		if(!(result instanceof Promise)) return
		element.isAwaitingOnVisible = true
		try { await result } finally { element.isAwaitingOnVisible = false }
		const scroller = observer.root ?? document.scrollingElement, box = scroller.getBoundingClientRect()
		const keepsContentBelow = element.getBoundingClientRect().top < box.top + box.height / 2
		const distanceFromBottom = scroller.scrollHeight - scroller.scrollTop
		html.refresh()
		if(keepsContentBelow) scroller.scrollTop = scroller.scrollHeight - distanceFromBottom
		observer.unobserve(element)
		if(element.isConnected) observer.observe(element)

	// Wheel events over a floating element (a popup that follows what it points at, which can move under a resting pointer) scroll what
	// is below it, as if it weren't there, while it stays clickable. Zooming (Ctrl+wheel, pinches) stays with it. An Electron webview
	// gets them as input. Other elements get a copy (handlers like those of a canvas scroll): if no handler prevented its default, the
	// first element there that scrolls that way scrolls, like the browser would (copies don't scroll)
	js void passWheelEventsThrough: HTMLElement overlay
		overlay.onwheel = event => {
			if(event.ctrlKey) return
			event.preventDefault()
			event.stopPropagation()
			// The first element painted below its elements (a popup above it passes the event on to it), the top one if it isn't there: a
			// scroll gesture sends all its events where it began, also after it moved away
			const elementsAtPointer = document.elementsFromPoint(event.clientX, event.clientY)
			const elementBelow = elementsAtPointer[elementsAtPointer.findLastIndex(element => overlay.contains(element)) + 1]
			if(!elementBelow) return
			// Shift turns a vertical wheel sideways (macOS does that itself)
			const turnsSideways = event.shiftKey && !event.deltaX, deltaX = turnsSideways ? event.deltaY : event.deltaX, deltaY = turnsSideways ? 0 : event.deltaY
			if(elementBelow.tagName == "WEBVIEW") {
				const {left, top} = elementBelow.getBoundingClientRect()
				// It throws until its page is ready
				try { elementBelow.sendInputEvent({type:"mouseWheel", x:Math.round(event.clientX - left), y:Math.round(event.clientY - top), deltaX:-deltaX, deltaY:-deltaY, hasPreciseScrollingDeltas:true, canScroll:true}) } catch {}
				return
			}
			if(!elementBelow.dispatchEvent(new WheelEvent("wheel", event))) return
			for(let element = elementBelow; element; element = element.parentElement) {
				// The page scrolls also with overflow visible, with the overflow of body if html's is visible
				const isPage = element == document.scrollingElement, scrollableOverflow = isPage ? /visible|auto|scroll/ : /auto|scroll/
				let style = getComputedStyle(element)
				if(isPage && style.overflow == "visible") style = getComputedStyle(document.body)
				const left = scrollableOverflow.test(style.overflowX) ? deltaX * [1, 16, element.clientWidth][event.deltaMode] : 0
				const top = scrollableOverflow.test(style.overflowY) ? deltaY * [1, 16, element.clientHeight][event.deltaMode] : 0
				if(!left && !top) continue
				// Scrolled if its position changed: it may be at its end (also right-to-left, where scrollLeft is negative)
				const {scrollLeft, scrollTop} = element
				element.scrollBy({left, top, behavior:"instant"})
				if(element.scrollLeft != scrollLeft || element.scrollTop != scrollTop) return
			}
		}
		
	inline js Vector2 scrollPosition() new Vector2(window.pageXOffset, window.pageYOffset/system.scale)
	inline js void scrollToTop() window.scrollTo(0,0)
	inline js void scrollTo(float x = 0, float y = 0) window.scrollTo(x,y)
	inline js HTMLElement getElementById(string id) document.getElementById(id)
	inline js HTMLElement documentBody() document.body
	inline js HTMLElement activeElement() document.activeElement
	inline js void setTitle(string title) (document.@title = title)
	inline js HTMLElement querySelector(string selector) document.querySelector(selector)
	inline js HTMLElement[] querySelectorAll(string selector) document.querySelectorAll(selector)
	
	js HTMLElement getElementAt(float x, float y) 
		let element = document.elementFromPoint(x, y)
		while(element && !element.id && element.parentElement)
			element = element.parentElement
		return element
	
	init
		initHandlers
		initStyleSheet
		initGlobalEventHandlers
		initDragAndDrop
		trackTypingInFields
		initLongPress

	int longPressTime = 500	// Milliseconds a touch is held still until it opens the context menu (initLongPress)

	// Touch screens open context menus with a long press: a touch held still for longPressTime gets a contextmenu event at its point, like a
	// right-click (event.isLongPress), so onRightClick works everywhere (iOS sends none). The browser's own contextmenu of a touch (Android)
	// is dropped, except in text fields, where it opens the browser's text menu: then the long press sends none. When a handler opened a
	// menu (preventDefault), the drag the press started ends (forDraggable) and its release doesn't click, so the menu under the finger
	// stays open
	private js void initLongPress
		let press = null, suppressesClick = false
		addEventListener("pointerdown", event => {
			clearTimeout(press?.timer)
			press = null
			suppressesClick = false
			if(event.pointerType != "touch" || !event.isPrimary) return
			const p = press = {x:event.clientX, y:event.clientY, down:true}
			p.timer = setTimeout(() => {
				p.sent = true
				const contextMenu = new MouseEvent("contextmenu", {bubbles:true, cancelable:true, composed:true, view:window, clientX:p.x, clientY:p.y, screenX:event.screenX, screenY:event.screenY, button:2})
				contextMenu.isLongPress = true
				;(document.elementFromPoint(p.x, p.y) ?? event.target).dispatchEvent(contextMenu)
				if(!contextMenu.defaultPrevented) return
				p.shown = suppressesClick = true
				if(html.dragging) html.endDrag(false)
				navigator.vibrate?.(10)
			}, html.longPressTime)
		}, true)
		addEventListener("pointermove", event => {
			if(press?.down && !press.sent && event.isPrimary && Math.hypot(event.clientX - press.x, event.clientY - press.y) > 10) clearTimeout(press.timer)
		}, true)
		for(const type of ["pointerup", "pointercancel"]) addEventListener(type, event => {
			if(!press || !event.isPrimary) return
			clearTimeout(press.timer)
			press.down = false
			// A click without a pointerdown (Enter on a button) isn't the release's
			if(press.shown) setTimeout(() => suppressesClick = false, 400)
		}, true)
		addEventListener("contextmenu", event => {
			if(event.isLongPress || !press?.down) return
			const inTextField = event.target.isContentEditable || event.target.matches?.("input, textarea, select")
			if(inTextField && !press.shown) clearTimeout(press.timer)
			else {
				event.preventDefault()
				event.stopImmediatePropagation()
			}
		}, true)
		// The release of a long press that opened a menu makes no click and no mouse events
		addEventListener("touchend", event => { if(press?.shown && event.cancelable) event.preventDefault() }, {capture:true, passive:false})
		addEventListener("click", event => {
			if(!suppressesClick) return
			suppressesClick = false
			event.preventDefault()
			event.stopImmediatePropagation()
		}, true)

	private js void initHandlers
		window.onresize = e => {
			html.resize();
			html.refresh();
		}

	// Rules that are no longer added are removed only at the end of a refresh: without them, a layout during the draw (an element's size
	// is read) would give the elements other sizes for a moment, which moves scroll positions (they are clamped to the shorter content)
	private js void applyStyleRules
		// A rule that is inserted later comes first (insertRule inserts at the start)
		const text = this.styleRules.slice().reverse().join("\n")
		if(text == this.styleSheetText) return
		this.currentStyleSheet.replaceSync(text)
		this.styleSheetText = text
		this.appliedStyleRules = new Set(this.styleRules)

	// A replay (new code) replaces the sheets of the last init, which would keep their rules
	private js void initStyleSheet
		this.currentStyleSheet = new CSSStyleSheet()
		this.hoverStyleSheet = new CSSStyleSheet()
		this.focusStyleSheet = new CSSStyleSheet()
		this.stateStyleClasses = new Map
		const previous = window._htmlStyleSheets ?? []
		window._htmlStyleSheets = [this.currentStyleSheet, this.hoverStyleSheet, this.focusStyleSheet]
		document.adoptedStyleSheets = [...document.adoptedStyleSheets.filter(sheet => !previous.includes(sheet)), ...window._htmlStyleSheets]

	internal js void reset
		while(document.body.nextSibling) 
			document.body.nextSibling.remove();
		document.body.innerHTML = "";
		html.clearGlobalEventHandlers();
	
	internal js void resize
		let body = document.body
		body.style = "background-color: white; color: black; font:16px/1.7 OpenSans; overflow: "+html.overflow
		let screenWidth = localStorage.getItem("isMobile") == "true" ? 0 : window.innerWidth
		system.nativeSize = new Vector2(window.innerWidth, window.innerHeight)

		let referenceWidth = 0
		if(system.referenceSizes) {
			let isPortrait = window.innerWidth < window.innerHeight
			for(let entry of system.referenceSizes) {
				if(screenWidth < entry.forWidthBelow && (!entry.forPortrait || isPortrait)) {
					referenceWidth = entry.referenceWidth
					system.isMobile = entry.isMobile
					break;
				}
			}
		}
		
		if(referenceWidth) {
			system.scale = window.innerWidth / referenceWidth
			system.size = new Vector2(referenceWidth, referenceWidth * window.innerHeight/window.innerWidth)
			body.style.transform = 'none !important'
			body.style.marginRight = '0 !important'
			body.style.marginBottom = '0 !important'
			body.style.width = system.size.x+"px"
			// The transformed body is the containing block of fixed elements: as tall as the window, a fixed "inset: 0" fills it
			body.style.minHeight = system.size.y+"px"
			const width = body.clientWidth
			const height = body.clientHeight
			body.style.transform = `scale(${system.scale})`
			body.style.transformOrigin = '0 0'
			const pullUp = height - height * system.scale
			const pullLeft = width - width * system.scale
			body.style.marginBottom = `${-pullUp}px`
			body.style.marginRight = `${-pullLeft}px`
		} else {
			system.scale = 1
			system.isMobile = localStorage.getItem("isMobile") == "true"
			system.size = new Vector2(window.innerWidth, window.innerHeight)
			body.style.zoom = system.scale
		}
		body.className = system.isMobile ? "mobile" : ""
		system.readWindowState()
		html.resizeInProgress = false
	
	enableScrolling: bool value
		let style = documentBody.style
		if value
			style.overflow = visible
			style.position = static
		else
			style.overflow = hidden
			style.position = fixed
			style.top = {0}
			style.bottom = {0}

	// The width of a text in a CSS font, e.g. "bold 14px OpenSans", without drawing it
	js float measureTextWidth: string text, string font
		const context = html.textMeasuringContext ||= new OffscreenCanvas(1, 1).getContext("2d")
		context.font = font
		return context.measureText(text).width

	private js void setDataAttributes: HTMLElement element, dynamic attributes
		if(attributes) {
			let shadowAttributes = element.shadowAttributes || (element.shadowAttributes = new Map)
			// null: the element doesn't have the attribute
			for(let key in attributes) {
				let value = attributes[key]?.toString() ?? null;
				if(shadowAttributes.get(key) != value) {
					if(value == null) element.removeAttribute(key)
					else element.setAttribute(key, value);
					shadowAttributes.set(key, value);
				}
			}
		}
		
	static private js Style expandStyle: Style style
		if(style.size) { 
			style.width  = style.size.x+"px"; 
			style.height = style.size.y+"px";
		}
		if(style.overlay) {
			let rect = document.body.getBoundingClientRect()
			style.position = "fixed"; style.top = 0; style.left = 0; style.width = (window.innerWidth/system.scale)+"px"; style.height = (document.body.scrollHeight)+"px"  
		}
		return style 

	js async dynamic getUserMedia
		let userMedia = await navigator.mediaDevices.getUserMedia({
			video:{
				facingMode: "environment"
			}
		})
		let log = ""
		let devices = await navigator.mediaDevices.enumerateDevices()
		for(let device of devices) {
			log += device.label + " " + device.deviceId + "\n"
		}
		alert(log)

		return userMedia

	// An image as a data url of a type, scaled down to fit into maxSize x maxSize (e.g. to send it to an AI model). Other origins have
	// to allow it (CORS). Throws if the image can't be loaded
	// Example:
	//     string dataUrl = await html.imageDataUrl(url, 2000)
	importance:3
	async js string imageDataUrl: string url
		                          int maxSize
		                          string type = "image/webp"	// Browsers that can't encode it use image/png
		                          float quality = 0.9
		                          string background = ""	// A css color behind transparent parts (e.g. "white" for an AI model), "" keeps them transparent
		const image = document.createElement("img")
		image.crossOrigin = "anonymous"
		image.src = url
		await image.decode()
		const scale = Math.min(1, maxSize / Math.max(image.naturalWidth, image.naturalHeight))
		const canvas = document.createElement("canvas")
		canvas.width = Math.max(1, Math.round(image.naturalWidth * scale))
		canvas.height = Math.max(1, Math.round(image.naturalHeight * scale))
		const context = canvas.getContext("2d")
		if(background) { context.fillStyle = background; context.fillRect(0, 0, canvas.width, canvas.height) }
		context.drawImage(image, 0, 0, canvas.width, canvas.height)
		return canvas.toDataURL(type, quality)

	// The pixels of a rectangle of an image (in its pixels), encoded as a type: what of the rectangle is outside the image is transparent
	// (black in types without transparency). Browsers that can't encode the type use image/png. Other origins have to allow it (CORS).
	// Throws if the image can't be loaded
	// Example:
	//     Bytes png = await html.croppedImage(url, 10, 10, 200, 100)
	importance:3
	async js Bytes croppedImage: string url
		                         float left
		                         float top
		                         float width
		                         float height
		                         string type = "image/png"
		                         float quality = 0.92
		const image = document.createElement("img")
		image.crossOrigin = "anonymous"
		image.src = url
		await image.decode()
		const canvas = document.createElement("canvas")
		canvas.width = Math.max(1, Math.round(width))
		canvas.height = Math.max(1, Math.round(height))
		canvas.getContext("2d").drawImage(image, -Math.round(left), -Math.round(top))
		const blob = await new Promise(resolve => canvas.toBlob(resolve, type, quality))
		return new Uint8Array(await blob.arrayBuffer())

	private js void setStyle: HTMLElement element, dynamic style
		// We shouldn't need this because the same line of code can't output less styles than previously
		// A code change always triggers a complete refresh
		// element.style = ""
		if(style) {
			// Always set style (slowest)
			// for(let key in html.expandStyle(style))
			// 	element.style[key] = style[key]
				
			// Set style if it changed (slow)
			// for(let key in html.expandStyle(style)) {
			// 	let value = style[key].toString();
			// 	if(element.style[key] != value) {
			// 		element.style[key] = value
			// 	}
			// }
			
			// Check if style has changed using a shadow copy (fastest)
			let shadowStyle = element.shadowStyle || (element.shadowStyle = new Map)
			for(let key in html.expandStyle(style)) {
				let value = style[key]?.toString();
				if(shadowStyle.get(key) != value) {
					element.style[key] = value;
					shadowStyle.set(key, value);
				}
			}
				
			// Temporary Backfill. Starting from Chrome 104, Safari 14.1 this is no longer needed.
			// let translate = style.translate
			// if(translate) element.style.transform += "translate("+translate+") "
			// let rotate = style.rotate
			// if(rotate) element.style.transform += "rotate("+rotate+"turn) "
				
			// if(style.targetTranslate || style.targetSize) {
			// 	setTimeout(() => {
			// 		element.style.transform = "translate("+style.targetTranslate+") "
			// 	}, 1000)
			// }
		} else {
			element.shadowStyle = null
		}
		
	// The class (with a space before it, "" for an empty style) whose rule gives elements a style while the pointer is over them (pseudoClass
	// "hover") or while they have the focus ("focus"). The browser applies it, so a refresh that sets the element's style again keeps it.
	// Each style gets its rule once and keeps it. Hover styles need a pointer that hovers: a touch screen would keep them on the element
	// that was tapped last
	private js string getClassOfStateStyle: Style style, string pseudoClass
		let key = pseudoClass
		for(let property in style) if(style[property] != null) key += ";" + property + ":" + style[property]
		let className = html.stateStyleClasses.get(key)
		if(className === undefined) {
			className = ""
			if(key != pseudoClass) {
				const name = pseudoClass + "Style" + html.stateStyleClasses.size, selector = "." + name + ":" + pseudoClass + " {}"
				const sheet = pseudoClass == "hover" ? html.hoverStyleSheet : html.focusStyleSheet
				const rule = pseudoClass == "hover" ? sheet.cssRules[sheet.insertRule("\x40media (hover: hover) { " + selector + " }")].cssRules[0] : sheet.cssRules[sheet.insertRule(selector)]
				// !important to win over the element's own style. Invalid values are left out, like those of the element's own style
				for(let property in style) if(style[property] != null) {
					const cssName = property == "cssFloat" ? "float" : property.replace(/[A-Z]/g, "-$&").toLowerCase().replace(/^(webkit|moz)-/, "-$1-")
					rule.style.setProperty(cssName, style[property], "important")
				}
				className = " " + name
			}
			html.stateStyleClasses.set(key, className)
		}
		return className
				
	js Vector2 getRelativeMousePosition: HtmlEvent event, HTMLElement element
		let rect = element.getBoundingClientRect()
		return new Vector2((event.clientX - rect.left)/system.scale, (event.clientY - rect.top)/system.scale)

	// The center of the element relative to the viewport
	js Vector2 getCenter: HTMLElement element
		let rect = element.getBoundingClientRect()
		return new Vector2((rect.left + rect.width/2)/system.scale, (rect.top + rect.height/2)/system.scale)

	// Moves firstNode and its next siblings up to node (a later sibling) behind node, in their order. Unlike moving node before them, this
	// keeps the caret of a text in node that is being edited (moveBefore keeps the focus, not the selection)
	js void moveNodesBehind: HTMLElement firstNode, HTMLElement node
		const parent = firstNode.parentNode, reference = node.nextSibling
		for(let n = firstNode; n && n != node;) {
			const next = n.nextSibling
			parent.moveBefore ? parent.moveBefore(n, reference) : parent.insertBefore(n, reference)
			n = next
		}

	js void setCursorPosition: HTMLElement element, int pos
		const range = document.createRange();
		const selection = window.getSelection();
		range.setStart(element.childNodes[0], pos);
		range.collapse(true);
		selection.removeAllRanges();
		selection.addRange(range);
	
	int nodesCreated
	int nodesUpdated
	void() currentChangeHandler
	
	global void onChange: stored void() onChange
		                  void() do
		stored void() prevChangeHandler = currentChangeHandler
		currentChangeHandler = onChange
		do
		currentChangeHandler = prevChangeHandler