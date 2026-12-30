global static class html
	// Render a html element within the draw function. It renders a div by default, but you can specify a different tag.
	// In addition to the listed parameters, you can also specify html attributes and css styles. 
	// You can use all members of the Styles class as parameters to apply css styles to the element. 
	// You can use all members of the Attributes class as parameters to apply html attributes to the element. 
	// You can render the children of the element in an indented block of code underneath the div.
	// Example:
	//     app
	//         draw
	//             column gap:30, fontSize:60, margin:{top:80 left:80}, width:100%
	//                 div tag:"h1", text:"Todo List"
	//                 for items as item
	//     		           div text:item.text, fontStyle:italic
	importance:5
	global div: string text = null                // The text content of the element 
		        string tag = "div"                // The tag of element, defaults to "div"
		        expand Attributes attributes = {} // The attributes of the element
		        expand Style style = null         // Apply this css style to the element
		        dynamic data = {}                 // The data attributes of the element
		        Style styleWhenHovering = null    // The css style that should be applied to the element when the user moves their pointer over the element
		        Style styleWhenFocused = null     // The css style that should be applied to the element when it is focused
				bool focusInitially = false       // Focus the element when its first created. It will not be focused again when the page is refreshed.
		        void() children = null            // A block of code that renders the children of the element
		        SourceCodeLocation location
		HTMLElement element, nextNode
		string sourceLocation = location?.toString
		string key = attributes?.key
		
		if key
			// If a key is specified, we store all nodes in a dictionary on the parent object
			if not parentNode.childrenByKey then parentNode.childrenByKey = {}
			element = parentNode.childrenByKey[key]
			if element
				nodesUpdated++
			else
				element = HTMLElement.create tag
				element.key = key
				parentNode.childrenByKey[key] = element
				if focusInitially
					system.delay 0
						element.focus
				nodesCreated++
				
			// Move the element to the current position unless it is already there
			if element == currentNode
				nextNode = currentNode.nextSibling
			else if element.parentNode == parentNode and element.contains(html.activeElement)
				// The element follows the current position (the nodes before it were drawn already): the nodes in between move behind it,
				// so a text in it that is being edited keeps its caret
				moveNodesBehind currentNode, element
				nextNode = currentNode
			else
				nextNode = currentNode
				parentNode.moveOrInsertBefore element, nextNode
			
		else	
			element = findNodeToReuse(currentNode, tag, sourceLocation)
			if element
				// The nodes before it weren't drawn this time
				while currentNode != element
					let next = currentNode.nextSibling
					currentNode.remove
					currentNode = next
				nextNode = currentNode.nextSibling
				nodesUpdated++
			else
				element = HTMLElement.create tag
				element.sourceLocation = sourceLocation
				nextNode = currentNode
				parentNode.insertBefore element, nextNode
				if focusInitially
					system.delay 0
						element.focus
				nodesCreated++
		
		setStyle element, style
		setDataAttributes element, data

		// The classes of styleWhenHovering and styleWhenFocused follow attributes.class. An empty class that is given removes the one the
		// reused element had
		string className = attributes?.class
		string stateClasses = (styleWhenHovering != null ? getClassOfStateStyle(styleWhenHovering, "hover") : "") + (styleWhenFocused != null ? getClassOfStateStyle(styleWhenFocused, "focus") : "")
		if stateClasses or element.hasStateStyleClasses
			className = className ? className + stateClasses : stateClasses.trim
			element.hasStateStyleClasses = stateClasses != ""
		if className != null and className != element.class then element.class = className

		if attributes != null
			// An empty value that is given removes the one the reused element had
			if attributes.id != null and attributes.id != element.id then	element.id = attributes.id
			if attributes.title != null and attributes.title != element.title then	element.title = attributes.title
			if attributes.tabIndex then	element.set("tabindex", attributes.tabIndex.toString)
			
			if attributes.onClick != null then 	element.onclick = attributes.onClick
			if attributes.onDoubleClick != null then	element.ondblclick = attributes.onDoubleClick
			if attributes.onRightClick != null then	element.oncontextmenu = attributes.onRightClick
			if attributes.onPointerDown != null then	element.onpointerdown = attributes.onPointerDown
			if attributes.onMouseDown != null then	element.onmousedown = attributes.onMouseDown
			if attributes.onPointerOver != null then	element.onpointerover = attributes.onPointerOver
			if attributes.onPointerOut != null then 	element.onpointerout  = attributes.onPointerOut
			if attributes.onPointerMove != null then	element.onpointermove = attributes.onPointerMove
			if attributes.onPointerLeave != null then	element.onpointerleave = attributes.onPointerLeave
			if attributes.onPointerUp != null then	element.onpointerup = attributes.onPointerUp
			if attributes.onPointerCancel != null then	element.onpointercancel = attributes.onPointerCancel
			if attributes.onWheel != null then	element.onwheel = attributes.onWheel

			if attributes.onKeyDown != null then	element.onkeydown = attributes.onKeyDown
			if attributes.onKeyUp != null then	element.onkeyup = attributes.onKeyUp
			if attributes.onVisible != null then	html.observeVisibility element, attributes.onVisible

			if attributes.draggable then	element.set("draggable", "true")
			if attributes.onDragStart != null then	element.ondragstart = attributes.onDragStart
			if attributes.onDragOver != null then	element.ondragover = attributes.onDragOver
			if attributes.onDragLeave != null then	element.ondragleave = attributes.onDragLeave
			if attributes.onDrop != null then	element.ondrop = attributes.onDrop
			if attributes.onDragEnd != null then	element.ondragend = attributes.onDragEnd

			if attributes.onBlur != null then	element.onblur = attributes.onBlur
			if attributes.onFocus != null then	element.onfocus = attributes.onFocus

		// The window moves where the user drags an element with movesWindow, except where the elements in it are that the user interacts with.
		// The system takes these drags before the page gets the events (CSS app-region)
		bool movesWindow = attributes?.movesWindow == true
		if movesWindow or insideWindowMover
			bool interactive = styleWhenHovering != null or ["input", "textarea", "select", "button", "a"].includes(tag) or (attributes != null and (attributes.onClick != null or attributes.onDoubleClick != null or attributes.onRightClick != null or attributes.onPointerDown != null or attributes.onMouseDown != null or attributes.title))
			setAppRegion element, movesWindow ? "drag" : interactive ? "no-drag" : ""
			if movesWindow then windowMoverDrawn = true

		if text != null
			if element.shadowInnerHtml != text
				element.innerHTML = text
				element.shadowInnerHtml = text
		// Children or nothing: the text or children it had before are removed
		else if children != null or element.hasChildren or element.shadowInnerHtml != null
			element.shadowInnerHtml = null
			let prevParentNode = parentNode
			bool wasInsideWindowMover = insideWindowMover
			parentNode = element
			currentNode = element.firstChild
			insideWindowMover = wasInsideWindowMover or movesWindow
			children()
			insideWindowMover = wasInsideWindowMover
			
			// Every child drawn above (reused, created or keyed) is now before currentNode, so the remaining nodes are no longer used
			while currentNode
				let next = currentNode.nextSibling
				if currentNode.key then parentNode.childrenByKey.remove currentNode.key
				currentNode.remove
				currentNode = next
			parentNode = prevParentNode

		if attributes?.scrollIntoView
			// In a refresh at its end, when the layout is final: e.g. forDraggable gives the wrapper of an item display:contents only after
			// drawing the item, so a list drawn in this refresh isn't as high as it will be yet and doesn't scroll
			if not element.scrolledIntoView
				if refreshInProgress then elementsToScrollIntoView.add element
				else element.scrollIntoView {block:"nearest"}
			element.scrolledIntoView = true
		else if element.scrolledIntoView
			element.scrolledIntoView = false

		if attributes?.scrollToTop then element.scrollTop = 0
		if attributes?.scrollToBottom then element.scrollTop = element.scrollHeight

		element.hasChildren = children != null
		currentNode = nextNode
		return element

	private bool insideWindowMover	// Whether the elements being drawn are in an element with movesWindow
	private bool windowMoverDrawn	// Whether an element with movesWindow was drawn, so overlays keep the drags of the user that start on them from moving the window

	// The CSS app-region of the element: "drag" moves the window, "no-drag" leaves the events to the page where an element that moves the window is
	private js void setAppRegion: HTMLElement element, string region
		if(element.appRegion !== region) element.style.appRegion = element.appRegion = region

	// The first node from startNode on that the same code drew (source location and tag), null if there is none before the next keyed
	// node. Reusing it instead of the node at the current position keeps the nodes after a node that isn't drawn anymore (a dropdown that
	// closed) with their focus and state.
	// The current position stays at startNode while new nodes are inserted before it, so a source location that wasn't found isn't
	// searched again from there in this refresh (a long list replaced by another one)
	private HTMLElement findNodeToReuse: HTMLElement startNode, string tag, string sourceLocation
		if not startNode or (startNode.sourceLocationsNotFoundInRefresh == refreshCount and startNode.sourceLocationsNotFound[sourceLocation]) then return null
		let candidate = startNode
		while candidate and not candidate.key and (candidate.sourceLocation != sourceLocation or candidate.tagName?.toLowerCase != tag)
			candidate = candidate.nextSibling
		if candidate and not candidate.key then return candidate
		if startNode.sourceLocationsNotFoundInRefresh != refreshCount
			startNode.sourceLocationsNotFoundInRefresh = refreshCount
			startNode.sourceLocationsNotFound = {}
		startNode.sourceLocationsNotFound[sourceLocation] = true
		return null

	// New code moved the code that drew the page's elements (system.replay): their source locations move with it, so the next refresh reuses
	// them instead of drawing them anew (their images and filters would load again, their animations start over). A move is {file, start,
	// end, by}: the text from start to end of the last code changed, the locations from end on (up to the next change) move by "by", those
	// in the changed text match no code any more. The moves of a file are ordered from the last to the first
	js void moveSourceLocations: dynamic[] codeMoves
		const walker = document.createTreeWalker(document.documentElement, NodeFilter.SHOW_ELEMENT)
		for(let element = walker.nextNode(); element; element = walker.nextNode()) {
			const location = element.sourceLocation
			if(!location) continue
			const colon = location.lastIndexOf(":"), file = location.slice(0, colon), offset = +location.slice(colon + 1)
			const move = codeMoves.find(move => move.file == file && offset >= move.start)
			if(move) element.sourceLocation = offset >= move.end ? file + ":" + (offset + move.by) : null
		}

	// Set the children of a html element with a given id within the draw function.
	// Useful for filling a placeholder of a template
	// Example:
	//     		div app.getText("contractTemplate")
	//          html.setChildrenOf "goodProfile"
	//              div text:"Good Profile"
	setChildrenOf: string id	// The id of the element to set the children of
		           void() children	// A block of code that renders the children of the element
		           SourceCodeLocation location
		let prevParentNode = parentNode
		let prevCurrentNode = currentNode
		parentNode = getElementById id
		currentNode = parentNode.firstChild
		children()
		parentNode = prevParentNode
		currentNode = prevCurrentNode

	// Adds a css style rule
	// Example:
	//    app
	//        draw
	//            html.style "h1" color:primaryColor
	importance:4
	global js void style: string selector
	                      expand Style style
		let rule = selector + " { "
		for(let key in style) {
			rule += html.camelToKebabCase(key) + ": " + style[key].toString() + "; ";
		}
		rule += " }";
		html.addStyleRule(rule);

	// Adds a css style rule string
	// Example:
	//    app
	//        draw
	//            html.style "h1", "color:primaryColor"
	importance:1
	global js void style: string selector
	                      string ruleString
		html.addStyleRule(selector + " { " + ruleString + " }");

	// A new rule applies at once, so the draw can measure the elements it styles. The stylesheet gets the rules of a refresh at its end
	// (applyStyleRules)
	private js void addStyleRule: string rule
		if(html.refreshInProgress) html.styleRules.push(rule)
		if(html.refreshInProgress && html.appliedStyleRules?.has(rule)) return
		html.currentStyleSheet.insertRule(rule)
		html.styleSheetText = null

	// Convert a camelCase string to a kebab-case string, for example "backgroundColor" becomes "background-color"
	string camelToKebabCase(string str)
		let result = ""
		for str as char
			if char >= "A" and char <= "Z"
				if result.length > 0 then result += "-"
				result += char.toLowerCase()
			else
				result += char
		return result

	// Close all open details elements on the page
	js void closeDetails
		document.querySelectorAll("details[open]").forEach((detail) => {
			detail.removeAttribute("open");
		});
	
	// Render an image html element within the draw function. 
	// Place an image in the folder "dist/pb_public/media" and it will automatically show up in the auto completions (without the file extension).
	// 
	// Example: We place the image "OkButton.png" in "dist/pb_public/media".
	//     app
	//         int clicks = 0
	//         draw
	//             div "You clicked {clicks} times."
	//             img OkButton, onClick:clicks++; refresh
	// Example: We place the images "On.png" and "Off.png" in "dist/pb_public/media".
	//     app
	//         bool isOn = true
	//         draw
	//             img isOn ? On : Off, onClick:isOn = not isOn; refresh
	importance:5
	global img: Image image                       // The image to display
		        void(HtmlEvent ev) onClick = null // Called when the user clicks the image
		        expand Attributes attributes = {} // The attributes of the HTML element
		        expand Style style = null         // The css style of the HTML element
		        dynamic data = null               // The data attributes of the element
		        bool visible = true
		        SourceCodeLocation location
		if not visible then return
		if data == null then data = {}
		data.src = system.basePath + image.src
		let element = div tag:"img", attributes, style, data, location
		element.onclick = onClick
		return element

	// Render an external image html element within the draw function. 
	// Example:
	//     User
	//         string name
	//         string profilePicture
	//         drawProfile
	//             div name
	//             img profilePicture
	//     app
	//         User user
	//         draw
	//             user.drawProfile		
	global img: string src                        // The file of the image to display
		        expand Attributes attributes = {} // The attributes of the HTML element
		        expand Style style = null         // The css style of the HTML element
		        dynamic data = null               // The data attributes of the element
		        SourceCodeLocation location
		if data == null then data = {}
		data.src = src.startsWith("http") or src.startsWith("data:") or src.startsWith("blob:") or src.startsWith("file:") ? src : system.basePath + src
		return div tag:"img", attributes, style, data, location

	// Render a html button element within the draw function.
	// You can specify the onClick handler in an indented block of code underneath the button.
	// Example:
	//     app
	//         int clicks = 0
	//         draw
	//             button "You clicked {clicks} times."
	//                 clicks++
	//                 refresh
	importance:5
	global button: string text = null                // The text to display on the button
		           void() onClick = null // Called when the user clicks the button
		           expand Attributes attributes = {} // The attributes of the HTML element
		           expand Style style = null         // The css style of the HTML element
				   bool triggerWithEnterKey = false  // Make this the default button that triggers the onClick handler when the user presses the enter key
		           SourceCodeLocation location
		let element = div text, tag:"button", attributes, style, location
		if triggerWithEnterKey then html.defaultButtonToTriggerWithEnterKey = onClick
		element.onpointerdown = onClick
		return element
		
	importance:5
	global button: string text = null                // The text to display on the button
		           bool(HtmlEvent ev) onClick = null // Called when the user clicks the button
		           expand Attributes attributes = {} // The attributes of the HTML element
		           expand Style style = null         // The css style of the HTML element
		           bool disableAfterClick = false    // Disable the button after the user clicks it
		           SourceCodeLocation location
		let element = div text, tag:"button", attributes, style, location
		if disableAfterClick
			element.disabled = false
			element.onpointerdown = let success = onClick(.); if not object.isEqualAndSameType(success, false) then element.disabled = true
		else
			element.onpointerdown = onClick(.)
		return element

	// Render a html div element with a flex layout and a flex direction of row
	// Convenience shortcut for: div display:flex, flexDirection:row
	// Example:
	//     app
	//         drawToolbar
	//             row gap:8, alignItems:center, justifyContent:spaceBetween, width:100%
	//                 img OpenIcon, size:{32,32}
	//                 img SaveIcon, size:{32,32}
	importance:5
	global row: expand Attributes attributes = null // The attributes of the HTML element
		        expand Style style = {}             // The css style of the HTML element
		        void() children = null              // The children of the HTML element
		        SourceCodeLocation location
		style.display = flex
		style.flexDirection = row
		return div attributes, style, children, location

	// Render a html div element with a flex layout and a flex direction of column. 
	// Convenience shortcut for: div display:flex, flexDirection:column
	// Example:
	//     app
	//         drawSidebar
	//             column gap:8, alignItems:end, justifyContent:start, width:100%
	//                 for sidebarItems as item
	//                     div item.text, color:#808080
	importance:5
	global column: expand Attributes attributes = null // The attributes of the HTML element
		           expand Style style = {}             // The css style of the HTML element
		           void() children = null              // The children of the HTML element
		           SourceCodeLocation location
		style.display = flex
		style.flexDirection = column
		return div attributes, style, children, location

	// Render a html div element with a grid layout
	importance:4
	global grid: expand Attributes attributes = null	// The attributes of the HTML element
				 string mobileGridTemplateColumns = null	// The sizes of the columns to use on mobile, for example: "1fr"
		         expand Style style = {}	// The css style of the HTML element
		         void() children = null	// The children of the HTML element
		         SourceCodeLocation location
		style.display = grid
		if system.isMobile and mobileGridTemplateColumns then style.gridTemplateColumns = mobileGridTemplateColumns
		return div attributes, style, children, location

	// Render a html div element with a grid layout
	importance:4
	global grid: expand Attributes attributes = null	// The attributes of the HTML element
				 string mobileGridTemplate = null	// The grid template to use on mobile, for example: "'header' 'main' 'sidebar' 'footer'"
		         expand Style style = {}	// The css style of the HTML element
		         void() children = null	// The children of the HTML element
		         SourceCodeLocation location
		style.display = grid
		if system.isMobile and mobileGridTemplate then style.gridTemplate = mobileGridTemplate
		return div attributes, style, children, location

	global gridArea: string gridArea
	                 expand Attributes attributes = null	// The attributes of the HTML element
		             expand Style style = {}	// The css style of the HTML element
		             void() children = null	// The children of the HTML element
		             SourceCodeLocation location
		style.gridArea = gridArea
		return div attributes, style, children, location

	// Render a html anchor element to link to a url
	importance:5
	global link: string text = null
		         string to = "#"
		         expand Attributes attributes = {} // The attributes of the HTML element
		         expand Style style = null         // The css style of the HTML element
		         SourceCodeLocation location
		let element = div text, tag:"a", attributes, style, location
		element.href = to
		return element

	// Render a html span element to display text
	importance:5
	global span: string text = null                // The text to display within the span
		         expand Attributes attributes = {} // The attributes of the HTML element
		         expand Style style = null         // The css style of the HTML element
		         SourceCodeLocation location
		return div text, tag:"span", attributes, style, location

	// Render a html input element in the draw function
	importance:5
	global HTMLElement input: string value = ""                 // The value to display in the field
		                      string placeholder = ""           // The placeholder text to display in the field
							  bool readOnly = false             // Whether the field should be read only
							  int rows = 1                      // The number of rows to display in the field
							  void(string value) onInput = null // Called immediately after every keystroke
		                      expand Attributes attributes = {} // The attributes of the HTML element
		                      expand Style style = null         // The css style of the HTML element
		                      dynamic data = {}                 // The data attributes of the element
							  bool focusInitially = false       // Focus the element when its first created. It will not be focused again when the page is refreshed.
							  Style styleWhenFocused = null         // The css style to apply when the element is focused
							  bool showValueWhileTyping = false // Every draw shows the value, also while the user types: what onInput makes of the typed text shows at once (digits only, a field cleared after a typed comma)
		                      SourceCodeLocation location
		let element = div tag:rows > 1 ? "textarea" : "input", attributes, style, data, focusInitially, styleWhenFocused, location
		element.rows = rows
		showValue element, value, whileTyping:showValueWhileTyping
		element.placeholder = placeholder
		element.readOnly = readOnly
		element.oninput = onInput(element.value)
		return element

	// Shows the value of a draw in a field (input, textarea) without undoing what the user types. While the field has the focus, it keeps
	// its text: the first draw after the user typed has the app's value for the text (1.0 for 1, the old value while the text isn't valid
	// yet), later draws keep it while they have the same value. Another value is the app's change (it cleared the field), which the field
	// shows. When the user ends the typing (trackTypingInFields), the field shows the value if it differs from its text.
	// whileTyping: every draw shows the value, what the app makes of the typed text at once.
	// The field keeps the app's value for its text (valueOfText) and whether the user typed since its last draw (typedSinceDraw)
	js void showValue: HTMLElement field, string value, bool whileTyping = false
		value = String(value ?? "")
		const keepsText = !whileTyping && field == document.activeElement && (field.typedSinceDraw || value === field.valueOfText)
		field.typedSinceDraw = false
		field.valueOfText = value
		if(!keepsText && field.value !== value) field.value = value

	// Before the app's handlers: the user typed into a field (showValue), or ended the typing by doing something the app may act on: Enter,
	// Escape, Tab, the up and down arrows of a single-line field (they move the caret in a textarea), a click elsewhere that keeps the focus
	// in the field. Not Enter that ends a composition
	private js void trackTypingInFields
		const endTyping = field => { field.typedSinceDraw = false; field.valueOfText = field.value }
		addEventListener("input", ev => { if("valueOfText" in ev.target) ev.target.typedSinceDraw = true }, true)
		addEventListener("keydown", ev => {
			const field = ev.target, keys = field.tagName == "TEXTAREA" ? /^(Enter|Escape|Tab)$/ : /^(Enter|Escape|Tab|ArrowUp|ArrowDown)$/
			if("valueOfText" in field && !ev.isComposing && keys.test(ev.key)) endTyping(field)
		}, true)
		addEventListener("pointerdown", ev => {
			const field = document.activeElement
			if(field && "valueOfText" in field && ev.target != field) endTyping(field)
		}, true)

	// ---------------------------------------- Radio & Toggle ----------------------------------------
	
	// Render a html radio buttom element in the draw function.
	// The model variable you pass in will be updated when the user clicks the radio button.
	importance:4
	global inline void radio: int model                         // The variable that holds the value. This will be updated when the user clicks the radio button
		                      int value                         // The value of this state of the radio button
		                      Image image                       // The image to display
		                      expand Attributes attributes = {} // The attributes of the HTML element
		                      expand Style style = null         // The css style of the HTML element
		                      dynamic data = null               // The data attributes of the element
		                      SourceCodeLocation location
		stored void() changeHandler = currentChangeHandler
		let element = div tag:"img", attributes, style, data, location
		element.style.opacity = model == value ? 1 : .3
		element.src = system.basePath + image.src
		element.onclick = model = value; changeHandler; refresh

	// Render a html radio buttom element in the draw function.
	// The model variable you pass in will be updated when the user clicks the radio button.
	importance:4
	global inline void radio: int model                         // The variable that holds the value. This will be updated when the user clicks the radio button
		                      int value                         // The value of this state of the radio button
		                      Image image                       // The image to display
		                      inline void() onInput             // Called when the user clicks the radio button
		                      expand Attributes attributes = {} // The attributes of the HTML element
		                      expand Style style = null         // The css style of the HTML element
		                      dynamic data = null               // The data attributes of the element
		                      SourceCodeLocation location
		stored void() changeHandler = currentChangeHandler
		let element = div tag:"img", attributes, style, data, location
		element.style.opacity = model == value ? 1 : .3
		element.src = system.basePath + image.src
		element.onclick = model = value; onInput; changeHandler; refresh

	// Render a html element in the draw function that toggles between two images when the user click it.
	// The model variable you pass in will be updated when the user clicks the toggle button.
	importance:4
	global inline void toggle: bool model                        // The variable that holds the value. This will be updated when the user clicks the toggle button
		                       Image[] images                    // A list with one image per state of the toggle
		                       expand Attributes attributes = {} // The attributes of the HTML element
		                       expand Style style = null         // The css style of the HTML element
		                       dynamic data = null               // The data attributes of the element
		                       SourceCodeLocation location
		stored void() changeHandler = currentChangeHandler
		let element = div tag:"img", attributes, style, data, location
		element.src = system.basePath + images[model ? 1 : 0].src
		element.onclick = model = !model; changeHandler; refresh

	// Render a html element in the draw function that toggles between two images when the user click it.
	// The model variable you pass in will be updated when the user clicks the toggle button.
	importance:4
	global inline void toggle: bool model                        // The variable that holds the value. This will be updated when the user clicks the toggle button
		                       Image[] images                    // A list with one image per state of the toggle
		                       inline void() onInput             // Called when the user clicks the toggle button
		                       expand Attributes attributes = {} // The attributes of the HTML element
		                       expand Style style = null         // The css style of the HTML element
		                       dynamic data = null               // The data attributes of the element
		                       SourceCodeLocation location
		stored void() changeHandler = currentChangeHandler
		let element = div tag:"img", attributes, style, data, location
		element.src = system.basePath + images[model ? 1 : 0].src
		element.onclick = model = !model; onInput; changeHandler; refresh

	// Render a html element in the draw function that toggles between two images when the user clicks it, with a text next to the image.
	// The model variable you pass in will be updated when the user clicks the image or the text.
	// Example: We place the images "On.png" and "Off.png" in "dist/pb_public/media".
	//     app
	//         bool notify
	//         draw
	//             toggle model:notify, images:[Off, On], text:"Notify me"
	importance:4
	global inline void toggle: bool model                        // The variable that holds the value. This will be updated when the user clicks the toggle button
		                       Image[] images                    // A list with one image per state of the toggle
		                       string text                       // The text next to the image
		                       Dimension imageWidth = 32px       // The width of the image
		                       expand Attributes attributes = {} // The attributes of the HTML element
		                       expand Style style = null         // The css style of the HTML element, a row with the image and the text
		                       dynamic data = null               // The data attributes of the element
		                       SourceCodeLocation location
		stored void() changeHandler = currentChangeHandler
		let element = div attributes, style, data, location
			img images[model ? 1 : 0], width:imageWidth, flexShrink:0
			div text
		element.style.display = "flex"
		element.style.alignItems = "center"
		element.style.gap = "8px"
		element.style.cursor = "pointer"
		element.onclick = model = !model; changeHandler; refresh

	// ---------------------------------------- Input & TextArea ----------------------------------------
	
	int focusTabIndex = 0
	
	// Render a html input element in the draw function.
	// The model variable you pass in will be updated automatically after every keystroke.
	importance:4
	global inline void field: string model = ""                 // The variable that holds the value. This will be updated when the user changed the text
		                      string placeholder = ""           // The placeholder text to display in the field
		                      InputEventType type = text            // The type of the input field
		                      bool focused = false              // Whether the cursor should be placed in the field
		                      expand Attributes attributes = {} // The attributes of the HTML element
		                      expand Style style = null         // The css style of the HTML element
		                      dynamic data = {}                 // The data attributes of the element
		                      SourceCodeLocation location
		stored void() changeHandler = currentChangeHandler
		let element = div tag:"input", attributes, style, data, location
		showValue element, model
		element.placeholder = placeholder
		element.type = type
		element.oninput = model = element.value; changeHandler
		if focused then element.focus
	
	// Render a html input element in the draw function.
	// The model variable you pass in will be updated automatically after every keystroke.
	importance:4
	global inline void field: string model = ""                 // The variable that holds the value. This will be updated when the user changed the text
		                      string placeholder = ""           // The placeholder text to display in the field
		                      bool focused = false              // Whether the cursor should be placed in the field
		                      inline void() onEnter = null      // Called when the user presses the enter key
		                      expand Attributes attributes = {} // The attributes of the HTML element
		                      expand Style style = null         // The css style of the HTML element
		                      dynamic data = null               // The data attributes of the element
		                      SourceCodeLocation location
		stored void() changeHandler = currentChangeHandler
		let element = div tag:"input", attributes, style, data, location
		showValue element, model
		element.placeholder = placeholder
		element.oninput = model = element.value; changeHandler
		element.onkeydown = if(ev.keyCode == Enter) onEnter()
		if focused or focusTabIndex == attributes.tabIndex then element.focus
		
	// Render a manual html input element in the draw function. 
	// If you specify a onChange handler, the model won't be updated automatically.
	importance:4
	global inline void field: string text = ""                     // The variable that holds the value. This will be updated when the user changed the text
		                      string placeholder = ""           // The placeholder text to display in the field
		                      bool focused = false                 // Whether the cursor should be placed in the field
		                      inline void(string value) onChange   // If you specify a onChange handler, the model won't be updated automatically
		                      expand Attributes attributes = {}    // The attributes of the HTML element
		                      expand Style style = null            // The css style of the HTML element
		                      bool updateWithEveryKeystroke = true // Should onChange be called with every keystroke?
		                      bool showValueWhileTyping = false    // Every draw shows the text, also while the user types: what onChange makes of the typed text shows at once
		                      dynamic data = null                  // The data attributes of the element
		                      SourceCodeLocation location
		stored void() changeHandler = currentChangeHandler
		let element = div tag:"input", attributes, style, data, location
		showValue element, text, whileTyping:showValueWhileTyping
		element.placeholder = placeholder
		if updateWithEveryKeystroke then element.oninput = onChange(element.value); changeHandler
		else         element.onchange = onChange(element.value); changeHandler
		if focused or focusTabIndex == attributes.tabIndex then element.focus
			
	// Render a html element to upload files. The children will determine the look of the element. 
	// The native html input element itself is hidden. 
	// Clicking the any of the children will show the file selector dialog.
	importance:4
	HTMLElement fileInput: string accept = "image/*"	// The file extension or mime types that are accepted, separated by commas, e.g. ".jpg,.jpeg,.png"
	                       FileInputCaptureMode capture = none	// user: capture an image with the front-facing camera,  environment: capture an image with the backwards-facing camera, none: do not capture an image with the camera
		                   bool multiple = false	// Allow selecting and uploading multiple images at once
			               void() children = null	// Determines the look of the element, as the native html input element is hidden
		                   void(HTMLElement element) onChange = null	// Called when the user selected a file
		                   SourceCodeLocation location
		dynamic data = {type:"file" accept}
		if capture != none then data.capture = capture
		if multiple then data.multiple = true
		let element = div tag:"input", data, display:none, location
		element.onchange = onChange(element)
		// This causes the change event not to fire in Nomand's Guide to the Galaxy on mobile
		if children != null then div children, onClick: element.click
		return element
		
	// Render a html editable text element in the draw function.
	// The model variable you pass in will be updated automatically.
	importance:4
	global void editableText: Reference<string> model	// The variable that holds the value. This will be updated when the user changed the text
		                      void(string value) onChanged = null	// Called after the model changed
							  void() onClick = null	// Called when the user clicks the text
		                      int tabIndex = -1	// Focus input if focusTabIndex == tabIndex
							  bool focusInitially = false	// Focus the element when its first created. It will not be focused again when the page is refreshed.
		                      expand Attributes attributes = {}	// The attributes of the HTML element
		                      expand Style style = null	// The css style of the HTML element
		                      dynamic data = {}	// The data attributes of the element
		                      bool editable = true	// Sets contentEditable
							  bool updateWithEveryKeystroke = false	// Should onChange be called with every keystroke?
							  bool selectOnFocus = false	// Select all text when the element gets focus, so typing replaces it
							  bool trimOnBlur = true	// Remove leading and trailing whitespace when the element loses focus
		                      SourceCodeLocation location
		stored void() changeHandler = currentChangeHandler
		let element = div attributes, style, data, focusInitially, location
		if element.style.outline.toString() == "" then element.style.outline = none
		if html.activeElement != element then element.innerText = model
		if selectOnFocus
			// A click places the cursor after the focus event, so the click that focused the element selects again
			element.onfocus = element.selectContents; attributes.onFocus(.)
			element.onpointerdown = element.focusedBeforeClick = html.activeElement == element
			element.onclick = if onClick != null {onClick()}; if not element.focusedBeforeClick then element.selectContents
		else
		if onClick != null
			element.onclick = onClick()
			
		if editable
			element.contentEditable = "plaintext-only"
			string prevModel = model
			if updateWithEveryKeystroke
				element.oninput = model = element.innerText; onChanged(model); changeHandler
			else         
				// The caller's onBlur, which this replaces, runs after the model changed
				element.onblur = model = trimOnBlur ? element.innerText.trim : element.innerText; element.innerText = model; if model == prevModel then attributes.onBlur(.) else onChanged(model); changeHandler; attributes.onBlur(.)
		else
			element.contentEditable = "false"
			element.oninput = null
			element.onblur = null
			
		if focusTabIndex == tabIndex
			system.delay 100
				element.focus
				
	global void editableFloat: Reference<float> model	// The variable that holds the value. This will be updated when the user changed the text
							   int minFractionDigits = 0	// Min fraction digits to display
							   int maxFractionDigits = 2	// Max fraction digits to display
							   bool showZero = true	// If false, the field will be empty if the model is zero
							   void(float value) onChanged = null	// Called after the model changed
							   void(float value) onEnter = null	// Called when the user presses enter
							   void() onClick = null	// Called when the float is clicked
							   int tabIndex = -1	// Focus input if focusTabIndex == tabIndex
							   bool focusInitially = false	// Focus the element when its first created. It will not be focused again when the page is refreshed.
							   expand Attributes attributes = {}	// The attributes of the HTML element
							   expand Style style = null	// The css style of the HTML element
							   dynamic data = {}	// The data attributes of the element
							   bool editable = true	// Can the float be edited?
							   bool updateWithEveryKeystroke = false	// Should onChange be called with every keystroke?
							   bool selectOnFocus = true	// Select all text when the element gets focus, so typing replaces it
							   SourceCodeLocation location
		stored void() changeHandler = currentChangeHandler
		let element = div attributes, style, data, focusInitially, location
		if element.style.outline.toString() == "" then element.style.outline = none
		if html.activeElement != element then element.innerText = model.value != 0 or showZero ? model.value.format(minFractionDigits, maxFractionDigits) : ""
		element.onclick = onClick(); if selectOnFocus and not element.focusedBeforeClick then element.selectContents
		if selectOnFocus
			// A click places the cursor after the focus event, so the click that focused the element selects again
			element.onfocus = element.selectContents; attributes.onFocus(.)
			element.onpointerdown = element.focusedBeforeClick = html.activeElement == element
		if editable
			element.contentEditable = "plaintext-only"
			// Number keyboard on mobile, whose decimal separator is a comma in some locales. Its action key sends Enter
			// (Android shows "Next" and moves the focus to the next editable element without one)
			element.inputMode = "decimal"
			element.enterKeyHint = "done"
			let prevModel = model.value
			if updateWithEveryKeystroke
				element.oninput = model = element.innerText.replaceAll(",", ".").toFloat or 0; onChanged(model.value); changeHandler; refresh
			element.onblur = model = element.innerText.replaceAll(",", ".").toFloat or 0; element.innerText = model.value != 0 or showZero ? model.value.format(minFractionDigits, maxFractionDigits) : ""; if model.value != prevModel then onChanged(model.value); changeHandler; refresh
			element.onkeydown = if ev.keyCode == 13 then ev.preventDefault(); element.blur(); if onEnter != null then onEnter(model.value)
		else
			element.contentEditable = "false"
			element.oninput = null
			element.onblur = null
		
		if focusTabIndex == tabIndex
			system.delay 100
				element.focus


	// Render a html textarea element in the draw function.
	// The model variable you pass in will be updated automatically after every keystroke.
	importance:4
	global inline void textarea: string model = ""                 // The variable that holds the value. This will be updated when the user changed the text
		                         bool focused = false              // Whether the cursor should be placed in the field
		                         expand Attributes attributes = {} // The attributes of the HTML element
		                         expand Style style = null         // The css style of the HTML element
		                         SourceCodeLocation location
		stored void() changeHandler = currentChangeHandler
		let element = div tag:"textarea", attributes, style, location
		showValue element, model
		element.style.minHeight = 16px
		element.style.overflow = scroll; element.style.height = 1px; element.style.height = element.scrollHeight px; element.style.overflow = hidden
		element.oninput = model = element.value; element.style.overflow = scroll; element.style.height = 1px; element.style.height = element.scrollHeight px; element.style.overflow = hidden; changeHandler
		if focused or focusTabIndex == attributes.tabIndex then element.focus

	// Render a date and time picker (day, month, year, hour, minute) in the draw function.
	// It shows the model in the user's locale, or the placeholder if the model is null. Clicking it opens the native
	// picker of the platform: a popup in Chrome and Electron, a dialog on Android, wheels on iOS.
	// The model variable you pass in will be updated when the user picks a date and time, and set to null when the user clears it.
	importance:4
	global inline void dateTimeField: Date model                      // The variable that holds the value. This will be updated when the user picks a date and time
		                              string placeholder = ""           // Shown while the model is null
		                              expand Attributes attributes = {} // The attributes of the HTML element
		                              expand Style style = null         // The css style of the HTML element
		                              SourceCodeLocation location
		stored void() changeHandler = currentChangeHandler
		let element = div attributes, style, location
			div model ? "{model.dayMonthYearString} {model.hourMinuteString}" : placeholder, whiteSpace:noWrap, opacity:model ? 1 : 0.5
			// An invisible native input on top, because iOS opens the picker only for a tap on the input itself
			let input = div tag:"input", data:{type:"datetime-local"}, position:absolute, inset:{0,0,0,0}, width:100%, height:100%, margin:0, padding:0, border:none, opacity:0, appearance:"none", fontSize:16, cursor:pointer
			string value = model ? "{model.year}-{model.twoDigitMonth}-{model.twoDigitDay}T{model.twoDigitHour}:{model.twoDigitMinute}" : ""
			if input.value != value then input.value = value
			input.oninput = model = input.value ? Date.fromString(input.value) : null; changeHandler; refresh
			input.onclick = showPickerForMouse input
		element.style.position = relative

	// With a mouse, a click on a date input only focuses one of its fields, while a tap opens the picker
	private js void showPickerForMouse: HTMLElement input
		if(matchMedia("(pointer: fine)").matches) input.showPicker?.();

	// ---------------------------------------- Canvas ----------------------------------------
	
	// Render a html canvas element in the draw function. The Canvas object lives as long as the element and keeps its backing store at the element's size.
	// You can draw on the canvas in an indented block of code underneath the canvas.
	// Example:
	//     app
	//         draw
	//             html.canvas width:200, height:100
	//                 canvas.drawRectangle pos:{0,0}, size:{100,100}, color:red
	canvas: expand Attributes attributes = {} // The attributes of the HTML element
		    expand Style style = null         // The css style of the HTML element
		    void(Canvas canvas) draw = null
		    SourceCodeLocation location
		let element = div tag:"canvas", attributes, style, location
		if not element.canvas then element.canvas = Canvas(element)
		if draw != null then draw(element.canvas)
		return element.canvas

	// ---------------------------------------- Markdown ----------------------------------------

	global markdown: string text, expand Style style
		div style
			let lines = text.split("\n")
			for lines as line
				if line.startsWith("# ")
					div tag:"h1", text:line.substring(2), fontSize:28, fontWeight:bold, margin:{top:0 bottom:8}
				else if line.startsWith("## ")
					div tag:"h2", text:line.substring(3), fontSize:24, fontWeight:bold, margin:{top:0 bottom:8}
				else if line.startsWith("- ")
					div display:flex, gap:8, margin:{left:8 bottom:4}
						div "•", color:#4b5563
						parseInline line.substring(2)
				else
					div margin:{bottom:4} minHeight:12px
						parseInline line

	private void parseInline: string text
		if text == "" then return

		// Image: ![Alt](Url)
		let imageStart = text.indexOf("![")
		if imageStart >= 0
			let altEnd = text.indexOf("](", imageStart)
			let urlEnd = text.indexOf(")", altEnd)
			if altEnd > imageStart and urlEnd > altEnd
				parseInline text.substring(0, imageStart)
				let url = text.substring(altEnd + 2, urlEnd)
				let alt = text.substring(imageStart + 2, altEnd)
				// img url, title:alt, maxWidth:100%, borderRadius:4
				img url, title:alt, style:{maxWidth:100%, borderRadius:4}
				parseInline text.substring(urlEnd + 1)
				return

		// Link: [Text](Url)
		let linkStart = text.indexOf("[")
		if linkStart >= 0
			let textEnd = text.indexOf("](", linkStart)
			let urlEnd = text.indexOf(")", textEnd)
			if textEnd > linkStart and urlEnd > textEnd
				parseInline text.substring(0, linkStart)
				let url = text.substring(textEnd + 2, urlEnd)
				let label = text.substring(linkStart + 1, textEnd)
				link label, to:url, textDecoration:underline
				parseInline text.substring(urlEnd + 1)
				return

		// Bold: **Text**
		let boldStart = text.indexOf("**")
		if boldStart >= 0
			let boldEnd = text.indexOf("**", boldStart + 2)
			if boldEnd > boldStart
				parseInline text.substring(0, boldStart)
				span text.substring(boldStart + 2, boldEnd), fontWeight:bold
				parseInline text.substring(boldEnd + 2)
				return

		// Italic: *Text*
		let italicStart = text.indexOf("*")
		if italicStart >= 0
			let italicEnd = text.indexOf("*", italicStart + 1)
			if italicEnd > italicStart
				parseInline text.substring(0, italicStart)
				span text.substring(italicStart + 1, italicEnd), fontStyle:italic
				parseInline text.substring(italicEnd + 1)
				return

		span text

	// ---------------------------------------- Misc ----------------------------------------

	// Render a html script element
	importance:4 script: string src
			dynamic data = {}
		let element = div tag:"script", data
		if !element.src.endsWith(src) then element.src = src
		element.onload = refresh
		
	// Render a html link element to include a css stylesheet file
	importance:4 css: string src
		dynamic element = cast div tag:"link"
		element.rel = "stylesheet" 
		if !element.href.endsWith(src) then element.href = system.basePath + src
		
		
	// Render a html video element to display a video
	video: string src	// The file of the video to display 
		   bool muted = false	// Whether the audio should be muted
		   bool autoplay = false	// Whether the video should start playing automatically
		   expand Attributes attributes = {}	// The attributes of the HTML element 
		   expand Style style = {}	// The css style of the HTML element 
		   SourceCodeLocation location
		src = src.startsWith("http") || src.startsWith("data:") || src.startsWith("blob:") ? src : system.basePath + src
		let element = div tag:"video", attributes, style, location, data:{src}
		element.muted = muted
		element.autoplay = autoplay
		return element
		
	// Render a html iframe element to display a web page
	iframe: string src                        // The url of the content to display
		           expand Attributes attributes = {} // The attributes of the HTML element
		           expand Style style = null         // The css style of the HTML element
		           dynamic data = {}                 // The data attributes of the element
		           int frameborder = 0
		           string allow = ""
		           string referrerpolicy = ""
		           bool allowfullscreen = true
		           SourceCodeLocation location
		data.frameborder = frameborder
		data.allow = allow
		data.referrerpolicy = referrerpolicy
		data.allowfullscreen = allowfullscreen
		let element = div tag:"iframe", attributes, style, data, location
		if element.src != src then element.src = src
		return element

	// Render a electron webview element to display a web page
	webview: string initialUrl = ""              // The url of the content to display
		            expand Attributes attributes = {} // The attributes of the HTML element
		            expand Style style = null         // The css style of the HTML element
		            dynamic data = null               // The data attributes of the element
		            void(string url) onNavigate = null    // Called before the user navigates the page to a new url
		            void(string url) onUrlChanged = null  // Called after the url of the page changed (including in-page navigations)
		            void() onLoaded = null                // Called when a page finished loading (also after a reload)
		            void(string error, bool showsErrorPage) onLoadFailed = null // Called when a page could not be loaded, e.g. "ERR_CONNECTION_REFUSED" (not when another navigation replaced it). showsErrorPage: Chromium's error page shows instead, otherwise (a url of WebView.load it can't navigate to, e.g. an unknown scheme) the page stays as it was
		            void(string channel, dynamic message) onMessage = null // Called with what the page sends with require("electron").ipcRenderer.sendToHost(channel, message)
		            void(dynamic params) onContextMenu = null // Called when the user right-clicks the page, with Electron's ContextMenuParams: x and y in the window, linkURL, selectionText, isEditable, …
		            void() onNewPage = null // Called when another page starts (a navigation or reload, not a navigation within the page), before its scripts run
		            void(string url, bool inBackground) onOpenInNewTab = null // Called instead of opening a window for a link the page opens in a new tab: Ctrl/Cmd+click and middle-click (inBackground), Ctrl/Cmd+Shift+click and target=_blank. Popups (window.open with a size or without a url, Shift+click) and pages with Node.js (data nodeintegration, like Electron apps) keep windows (with data allowpopups)
		            void(int level, string message, int line, string source) onConsoleMessage = null // Called for each message of the page's console: level 0 to 3 (verbose, info, warning, error), the source's url and line
		            bool cache = true                     // false: the pages of the partition (data.partition) never come from the HTTP cache, e.g. apps in development. The partition must not be used yet
		            SourceCodeLocation location
		WebView element = cast div tag:"webview", attributes, style, data, location
		element.onWillNavigate = onNavigate
		element.onUrlChanged = onUrlChanged
		element.onLoaded = onLoaded
		element.onLoadFailed = onLoadFailed
		element.onMessage = onMessage
		element.onContextMenu = onContextMenu
		element.onNewPage = onNewPage
		element.onOpenInNewTab = onOpenInNewTab
		element.onConsoleMessage = onConsoleMessage
		if not element.src and initialUrl
			if not cache then WebView.disableCache data.partition
			element.url = initialUrl
			element.src = initialUrl
		if !element.hasHandlers
			element.hasHandlers = true
			element.on "will-navigate"
				if element.onWillNavigate != null
					element.onWillNavigate(event.url)
			element.on "did-navigate"
				element.url = event.url
				if element.onNewPage != null
					element.onNewPage()
				if element.onUrlChanged != null
					element.onUrlChanged(event.url)
			element.on "did-navigate-in-page"
				if not event.isMainFrame then return
				element.url = event.url
				if element.onUrlChanged != null
					element.onUrlChanged(event.url)
			element.on "did-finish-load"
				if element.onLoaded != null
					element.onLoaded()
			// -3 (ERR_ABORTED): another navigation replaced it
			element.on "did-fail-load"
				if not event.isMainFrame then return
				element.hasReportedLoadFailure = true
				if event.errorCode != -3 and element.onLoadFailed != null
					element.onLoadFailed(event.errorDescription, true)
			// A first url (src) Chromium can't navigate to at all (an unknown scheme) reports nothing else: the page stays empty. Later ones reject (WebView.load)
			element.on "did-stop-loading"
				if element.hasReportedLoadFailure or element.getURL != "" then return
				element.hasReportedLoadFailure = true
				if element.onLoadFailed != null
					element.onLoadFailed("ERR_FAILED", false)
			element.on "ipc-message"
				if element.onMessage != null
					element.onMessage(event.channel, event.args[0])
			element.on "context-menu"
				if element.onContextMenu != null
					element.onContextMenu(event.params)
			element.on "dom-ready"
				if element.onOpenInNewTab != null then element.routeNewTabsToElement
			element.on "open-in-new-tab"
				if element.onOpenInNewTab != null
					element.onOpenInNewTab(event.url, event.inBackground)
			element.on "console-message"
				if element.onConsoleMessage != null
					element.onConsoleMessage(event.level, event.message, event.line, event.sourceId)
		return element

	global body: expand Attributes attributes = {} // The attributes of the element
		         expand Style style = null         // Apply this css style to the element
		         void() children
		         nocolon void() header
		         SourceCodeLocation location
		let element = div attributes, style, children, location
		let prevParentNode = parentNode
		let prevCurrentNode = currentNode
		parentNode = element
		currentNode = element.firstChild
		header
		parentNode = prevParentNode
		currentNode = prevCurrentNode

	// The bar at the top of a window that has no title bar of the system (system.hasNativeTitleBar: an Electron window with titleBarStyle
	// "hidden" or "hiddenInset"): a row that moves the window where the user drags it (movesWindow), except where its elements are that the
	// user interacts with. On macOS it starts with room for the buttons the system draws at the top left (the traffic lights), on Windows
	// and Linux it ends with the buttons Minimize, Maximize and Close. In full screen, in a window with the system's title bar and outside
	// Electron it is only a row. On macOS, titleBarOverlay of boot.js with the height of the row centers the traffic lights in it
	// Example:
	//     app
	//         draw
	//             titleBar height:40, alignItems:center
	//                 div "My App", padding:{left:12}
	//                 div flex:1
	importance:4
	global titleBar: expand Attributes attributes = {}	// The attributes of the HTML element
	                 expand Style style = {}	// The css style of the HTML element
	                 void() children = null	// The children of the HTML element
	                 void() windowButtons = null	// Draws the buttons Minimize, Maximize and Close in the app's style instead of the default ones
	                 bool hasWindowControls = true	// false: the title bar's second row, which only moves the window, below a titleBar with the buttons
	                 SourceCodeLocation location
		bool drawsWindowControls = hasWindowControls and system.isElectron and not system.isWebview and not system.hasNativeTitleBar and not system.isFullScreen
		attributes.movesWindow = true
		style.display = flex
		style.flexDirection = row
		return div attributes, style, location
			// Where the traffic lights end: the window controls overlay of Electron tells it (titleBarOverlay of boot.js), 84 is where they end without it (titleBarStyle "hiddenInset")
			if drawsWindowControls and system.os == "macOS" then div width:"env(titlebar-area-x, 84px)", flexShrink:0
			children()
			// At the right end, also when the children don't fill the bar
			if drawsWindowControls and system.os != "macOS"
				div display:flex, alignItems:center, alignSelf:stretch, flexShrink:0, marginLeft:auto
					if windowButtons != null then windowButtons()
					else
						for icon in [minimizeWindowIcon, system.isMaximized ? restoreWindowIcon : maximizeWindowIcon, closeWindowIcon]
							div text:icon, title:icon == minimizeWindowIcon ? "Minimize" : icon == closeWindowIcon ? "Close" : system.isMaximized ? "Restore" : "Maximize", width:46, alignSelf:stretch,
								display:flex, alignItems:center, justifyContent:center, transition:"background-color 100ms",
								styleWhenHovering:icon == closeWindowIcon ? {backgroundColor:#e81123, color:white} : {backgroundColor:#80808028},
								onClick:
									if icon == minimizeWindowIcon then system.minimizeWindow
									else if icon == closeWindowIcon then system.closeWindow
									else system.toggleMaximizedWindow

	const minimizeWindowIcon = "<svg width=\"10\" height=\"10\" viewBox=\"0 0 10 10\"><path d=\"M0 5.5h10\" stroke=\"currentColor\"/></svg>"
	const maximizeWindowIcon = "<svg width=\"10\" height=\"10\" viewBox=\"0 0 10 10\"><rect x=\".5\" y=\".5\" width=\"9\" height=\"9\" fill=\"none\" stroke=\"currentColor\"/></svg>"
	const restoreWindowIcon = "<svg width=\"10\" height=\"10\" viewBox=\"0 0 10 10\"><path d=\"M2.5 2.5V.5h7v7h-2M.5 2.5h7v7h-7z\" fill=\"none\" stroke=\"currentColor\"/></svg>"
	const closeWindowIcon = "<svg width=\"10\" height=\"10\" viewBox=\"0 0 10 10\"><path d=\"M.5.5l9 9M9.5.5l-9 9\" stroke=\"currentColor\"/></svg>"

	// Whether an overlay (a dialog or the menu of a dropdown) is shown: refresh keeps only the overlays it draws after the body.
	// Keys that act on the page behind the overlays can ignore themselves meanwhile
	bool isOverlayShown
		return documentBody.nextSibling != null
		
	global overlay: void() children = null            // The children of the element
	                void() onClickOutside = null
		            expand Attributes attributes = {} // The attributes of the element
		            expand Style style = null         // Apply this css style to the element
		            SourceCodeLocation location
		HTMLElement element, nextNode
		string sourceLocation = location?.toString
		
		element = findNodeToReuse(currentOverlay, "div", sourceLocation)
		if element
			while currentOverlay != element
				let next = currentOverlay.nextSibling
				currentOverlay.remove
				currentOverlay = next
			nextNode = currentOverlay.nextSibling
		else
			element = HTMLElement.create "div"
			element.sourceLocation = sourceLocation
			nextNode = currentOverlay
			documentBody.parentNode.insertBefore element, nextNode
		
		if style == null then style = {}	
		if not style.inset then           style.inset = {0,0,0,0}
		if not style.position then        style.position = fixed
		if not style.backgroundColor then style.backgroundColor = #00000080
		if not style.display then         style.display = flex
		if not style.alignItems then      style.alignItems = center
		if not style.justifyContent then  style.justifyContent = center
		setStyle element, style
		
		if attributes != null
			if attributes.id != null then           element.id = attributes.id
			if attributes.class != null then        element.class = attributes.class
			if attributes.onClick != null then      element.onclick = attributes.onClick
			if attributes.onRightClick != null then element.oncontextmenu = attributes.onRightClick
		
		if onClickOutside != null
			// Only a click that also started on the overlay: a drag that starts in a dialog (selecting text) and ends outside it clicks the
			// overlay too, the closest element that has both ends
			dynamic overlayElement = element
			element.onpointerdown = overlayElement.pressStartedOutside = ev.target == element
			element.onclick = if .target == element and overlayElement.pressStartedOutside then onClickOutside()
		// The window doesn't move where the overlay covers an element that moves it
		if windowMoverDrawn then setAppRegion element, "no-drag"

		let prevParentNode = parentNode
		let prevCurrentNode = currentNode
		bool wasInsideWindowMover = insideWindowMover
		parentNode = element
		currentNode = element.firstChild
		insideWindowMover = false
		children()
		while currentNode
			let next = currentNode.nextSibling
			currentNode.remove
			currentNode = next
		parentNode = prevParentNode
		currentNode = prevCurrentNode
		insideWindowMover = wasInsideWindowMover
		
		currentOverlay = nextNode
		return element
		
	// Render a dropdown in the draw function. The elements in the first block are always shown, a click on them opens a menu with
	// the elements of the whenOpen block below them. A click outside of the menu closes it. The menu starts at the left edge of the
	// always shown elements, moves to the left if it would leave the window on the right and opens above them if it would leave
	// it at the bottom.
	// Whether a dropdown is open is kept per call in the source code and its position among these calls during a draw (state). Dropdowns
	// drawn in a loop get a key, e.g. the id of their item: a menu that is drawn for another key (an item before it was added or
	// removed) closes instead of belonging to another item.
	// With keepFocus the menu doesn't take the focus, like a native menu: a text the user is editing keeps its caret while the user
	// chooses and when a click outside closes the menu. Only a text field of the menu takes the focus when it is clicked, and loses
	// it to a click elsewhere in the menu. The always shown elements keep the focus where it is too if a click on them opens the
	// menu (openOnClick). Otherwise they take it like any element, and the one that calls openDropdown has to prevent that itself
	// (onMouseDown: ev.preventDefault).
	// Example: Choose one of several options, which closes the menu
	//     app
	//         string[] sizes = ["Small", "Medium", "Large"]
	//         string size = "Medium"
	//         draw
	//             dropdown
	//                 div "Size: {size}", padding:8, cursor:pointer
	//             whenOpen:
	//                 for option in sizes
	//                     div option, padding:8, cursor:pointer
	//                         onClick:
	//                             size = option
	//                             closeDropdown
	// Example: Only the arrow opens the menu, which stays open while the user toggles its options
	//     app
	//         string[] toppings = ["Cheese", "Ham", "Olives"]
	//         string[] chosen
	//         draw
	//             dropdown openOnClick:false
	//                 row gap:8
	//                     div chosen ? chosen.join(", ") : "No toppings"
	//                     div "▾", cursor:pointer, onClick:openDropdown
	//             whenOpen:
	//                 for topping in toppings
	//                     div "{chosen.includes(topping) ? "☑" : "☐"} {topping}", padding:8, cursor:pointer
	//                         onClick:
	//                             chosen.toggle topping
	//                             refresh
	global dropdown: bool openOnClick = true	// Whether a click on the always shown elements opens the menu. If false, call openDropdown where it should open
		             bool keepFocus = false	// Whether the element that has the focus keeps it while the user uses the dropdown
		             Border border = {1px solid #e4e4e7}	// The border of the menu
		             BoxShadow boxShadow = {offsetX:4 offsetY:4 blur:8 color:#00000010}	// The shadow of the menu
					 Color backgroundColor = white	// The background color of the menu
					 Color overlayColor = #00000000	// The color that covers the page behind the menu while it is open, transparent by default
		             int zIndex = 100	// Of the menu: a dropdown in a dialog needs one above the dialog's
		             string key = ""	// What the dropdown belongs to, e.g. the id of its item in a loop. The menu closes when it is drawn with another key
		             void(void() openDropdown) alwaysShown	// The elements that are always shown. They can call openDropdown to open the menu
		             void(void() closeDropdown) whenOpen	// The elements of the menu. They can call closeDropdown to close it
		state bool isOpen = false
		state Rect anchor	// Where the always shown elements were when the menu opened
		state string openKey	// The key the menu was opened with
		HTMLElement alwaysShownElement
		
		if openKey != key then isOpen = false
		alwaysShownElement = row
			alwaysShown openDropdown:
				isOpen = not isOpen
				if isOpen
					anchor = alwaysShownElement.getBoundingClientRect()
					openKey = key
				refresh
		onClick:
			if not openOnClick then return
			isOpen = not isOpen
			if isOpen
				anchor = alwaysShownElement.getBoundingClientRect()
				openKey = key
			refresh
		onMouseDown:
			// By default, the mouse button going down moves the focus to what it hits, and with Shift it selects the page's text up to
			// there. Not prevented in text fields, where Shift extends their selection. Also the handler of the menu's overlay
			if ev.target.closest("input, textarea, select, [contenteditable]") then return
			if ev.shiftKey or (keepFocus and (openOnClick or ev.currentTarget != alwaysShownElement) and not ev.currentTarget.contains(html.activeElement)) then ev.preventDefault
			
		if isOpen	
			overlay backgroundColor:overlayColor, display:block, zIndex:zIndex
				menu := column position:absolute, left:anchor.left, top:anchor.bottom,
						padding:4, borderRadius:10, border, boxShadow, backgroundColor
					whenOpen(closeDropdown:isOpen = false; refresh)
				// A menu that would leave the window (the overlay covers it) on the right moves to the left, at the bottom it opens above
				rect := menu.getBoundingClientRect()
				overlayElement := menu.parentNode
				overlayElement.onmousedown = alwaysShownElement.onmousedown
				if rect.right + 4 > overlayElement.clientWidth then menu.style.left = "{overlayElement.clientWidth - 4 - (rect.right - rect.left) atLeast 4}px"
				if rect.bottom + 4 > overlayElement.clientHeight then menu.style.top = "{anchor.top - (rect.bottom - rect.top) atLeast 4}px"
			onClickOutside:
				isOpen = false
				refresh