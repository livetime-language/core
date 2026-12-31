global static class html
	Dragging dragging	// The item the user pressed or drags (null if there is none)
	private DropZone[] dropZones	// The lists forDraggable drew during the last refresh
	private AreaDropZone[] dropAreas	// The elements dropArea made drop targets during the last refresh
	private bool dragEnded	// Suppresses the click that follows the drop
	const Style defaultDropPreview = {backgroundColor:#000000, opacity:0.05, borderRadius:4}	// The look of a drop preview (forDraggable, drawDropPreview)
	private dynamic dragStyleSheet	// Enabled while an item is dragged

	// Draw a list of items that the user can reorder and move into other lists of the same group by dragging them.
	// Dragging starts when the user presses an element with cursor:move (on touch screens: presses and holds it) and moves the pointer.
	// The parent element (a column, or a row that doesn't wrap) is the drop zone. A preview with the size of the dragged item shows where it will be dropped.
	// A hint at the pointer can tell what dropping the item on a list does, for example while the user holds CmdOrCtrl (Cmd on Apple
	// devices, Ctrl everywhere else), Alt (Option on Apple devices) or Shift. canDrop can allow an item only at some positions of a list, or in none of them (then the item
	// goes back where it was while it is near that list).
	// Pressing a selected item (isSelected) drags the selected items of all lists of the group along: they leave their lists and follow it as a
	// stack with their number, the drop preview has the size of the pressed item. They are dropped together and in their order (that of the
	// lists, then of their items): onDrop is called for each of them, the first one goes between prev and next, each following one after the one before.
	// Elements that aren't lists can take the items too, e.g. text that goes where a caret is (dropArea).
	// A list where dropping copies an item (copies) shows that while the item is over it: the item is also drawn where it was. onDrop
	// makes the copy. The badge at the top right of the pressed item can tell what dropping it on a list does (badge), and onDragOver
	// tells where the item is, so the app can draw what a drop there would change.
	// The callbacks of the list the item is over (copies, badge) may be those of its previous draw: the source list can be drawn before it.
	// Example:
	//     column
	//         forDraggable stack.cards, angleWhileDragging:10
	//             drawCard .
	//         onDrop:
	//             order := prev and next ? (prev.order + next.order)/2 : next ? next.order - 1024 : prev ? prev.order + 1024 : 0
	//             app.cards.update ., {stack:stack.id, order}
	importance:4
	global forDraggable: T[] items	// The items to draw
		                 float angleWhileDragging = 0	// Rotate the dragged item by this angle in degrees
		                 Style dropPreview = defaultDropPreview	// The style of the drop preview, which has the size of the dragged item unless you specify width or height
		                 string group = null	// Items can be moved between lists of the same group (by default, lists drawn by the same line of code)
		                 void(T it, int i) do	// Draw the item
		                 string(T it) keyOf = null	// A unique key of the item (by default its index): its elements follow it when items are added, removed or moved before it, so a field that is being edited keeps its item and the focus
		                 stored void(T it) onDrag = null	// The user started to drag the item
		                 stored void(T it, T prev, T next, bool cmdOrCtrl, bool alt, bool shift) onDrop = null	// The user dropped the item between prev and next (its neighbors in this list without the dragged items, null at the start or end; for each further dragged item prev is the one before it), cmdOrCtrl, alt and shift tell whether CmdOrCtrl, Alt and Shift were held
		                 stored bool(T it, int index) canDrop = null	// Whether the item can be dropped at index of this list (not counting the dragged items; everywhere if null). Dragged items are dropped where all of them can be, or put back where the pressed one was
		                 stored bool(T it) isSelected = null	// Whether the item is selected: pressing a selected item drags all selected items of the group
		                 stored string(T it, bool cmdOrCtrl, bool alt, bool shift) hint = null	// The html shown at the pointer while the item is dragged over this list (none if empty), cmdOrCtrl, alt and shift tell whether CmdOrCtrl, Alt and Shift are held
		                 stored void(T it, int index) onDragOver = null	// The item was dragged to index of this list (not counting the dragged items), also when dragging starts in its own list
		                 stored bool(T it, int index) copies = null	// Whether dropping the item at index of this list copies it: while it is dragged there, it is also drawn where it was
		                 stored string(T it, int index) badge = null	// The text at the top right of the pressed item while it is over index of this list (none if empty), by default the number of dragged items if there are several
		                 Style hintStyle = {padding:{topAndBottom:2 leftAndRight:6}, borderRadius:4, fontSize:12, color:#ffffff, backgroundColor:#303030}	// The style of the hint
		                 SourceCodeLocation location
		ItemDropZone<T> zone = {element:parentNode, before:currentNode ? currentNode.previousSibling : parentNode.lastChild, group:group ? group : location.toString, items, onDrag, onDrop, canDrop, onDragOver, copies, badge}
		dropZones.add zone
		// Every refresh creates new lists, so the drag switches to them, to its source already while the item is only pressed: dragging starts
		// with the items of the lists of the last refresh (collectDraggedItems). The pressed item may be at another index now. If it left its
		// list, the press or the drag ends after this refresh, which draws it with the source it had
		if dragging and dragging.source.element == zone.element
			int pressedIndex = items.indexOf((T)dragging.pressedItem)
			if pressedIndex >= 0
				dragging.source = zone
				dragging.sourceIndex = pressedIndex
			else
				Dragging endedDrag = dragging
				afterRefresh
					if dragging == endedDrag then endDrag false
		Dragging d = dragging?.started ? dragging : null
		if d and d.zone.element == zone.element then d.zone = zone
		// Back where it was, the item isn't copied
		bool returns = d and d.zone.element == d.source.element and d.index == d.returnIndex
		int index = 0
		for item in items
			bool selected = isSelected != null and isSelected(item)
			zone.selected.add selected
			isPressed := d?.source == zone and d.sourceIndex == i
			isDraggedAlong := not isPressed and selected and d?.dragsSelection and d.source.group == zone.group
			string key = keyOf != null ? keyOf(item) : "{i}"
			if not isPressed and not isDraggedAlong
				if d?.zone == zone and d.index == index then d.preview = div key:"dropPreview", style:withDraggedSize(dropPreview)
				index++
			// A dragged item that a drop there copies stays where it was too, without reacting to the pointer
			else if not returns and d.zone.copiesItem(item, d.index)
				zone.copiedElements.add div key:"{key}:copy", display:"contents", pointerEvents:none
					do item, i
			wrapper := div key:key, onPointerDown:startDrag ., zone, i, pressedItem:item, angle:angleWhileDragging
				do item, i
				// The badge at the top right of the pressed item: what a drop there does, otherwise the number of dragged items
				string badgeText = isPressed ? d.zone.badgeOf(item, d.index) : ""
				if isPressed and not badgeText and d.items.length > 1 then badgeText = "{d.items.length}"
				if badgeText
					div badgeText, key:"dragCount", position:absolute, top:-8, right:-8, minWidth:20, height:20, boxSizing:"border-box", padding:{topAndBottom:0 leftAndRight:6}, borderRadius:10,
						display:flex, alignItems:center, justifyContent:center, zIndex:1000, fontSize:11, fontWeight:600, color:#ffffff, backgroundColor:#303030
			zone.wrappers.add wrapper
			if isDraggedAlong
				zone.draggedAlong.add wrapper
				placeDragged wrapper, countDraggedAlong(zone.group)
			else if not isPressed then setContentsOnly wrapper
		if d?.zone == zone and d.index == index then d.preview = div key:"dropPreview", style:withDraggedSize(dropPreview)
		if d?.zone == zone
			// Only lists of the same group exchange items, so the source has the same item type
			ItemDropZone<T> source = cast d.source
			string text = hint != null ? hint(source.items[d.sourceIndex], d.cmdOrCtrl, d.alt, d.shift) : ""
			if text then d.hint = div text, key:"dragHint", style:hintStyle
			else         d.hint = null
			moveHint

	// Lets the parent element take the items of a group that are dragged over it, wherever in it the pointer is (e.g. text that goes where a
	// caret is), instead of the lists of the group (forDraggable). While the pointer is over it, the items are dropped there if canDrop allows
	// them (otherwise they go back where they were), and are also drawn where they were: dropping them here doesn't move them. at is where
	// they go, relative to the element: just above the dragged item at the pointer's x, so the item doesn't hide what is there.
	// Returns whether the dragged items are over it and can be dropped, e.g. to draw a drop preview (drawDropPreview)
	importance:4
	global bool dropArea: string group	// The group of the lists whose items can be dropped here
		              stored bool(dynamic it) canDrop = null	// Whether the item can be dropped here (if null, every item can)
		              stored void(Vector2 at) onDragOver = null	// The items were dragged to at (on every move of the pointer)
		              stored void(dynamic[] items, Vector2 at, bool cmdOrCtrl, bool alt, bool shift) onDrop = null	// The user dropped the items (in the order of the lists and of their items) at at, cmdOrCtrl, alt and shift tell whether CmdOrCtrl, Alt and Shift were held
		AreaDropZone area = {element:parentNode, group, canDrop, onDragOver, onDrop}
		dropAreas.add area
		Dragging d = dragging?.started ? dragging : null
		if not d or d.zone.element != area.element then return false
		// Every refresh creates new areas, so the drag switches to this one
		AreaDropZone previous = cast d.zone
		area.position = previous.position
		d.zone = area
		d.hint = null
		return true

	// The drop preview of the dragged items where a drop on a dropArea puts them, drawn by the app while dropArea returns true
	global drawDropPreview: Style style = {}	// Added to the style of the drop preview (defaultDropPreview), which has the size of the dragged item unless you specify width or height
		dragging.preview = div key:"dropPreview", style:withDraggedSize(defaultDropPreview, style)

	// The wrapper of an item doesn't generate a box, unless the item is dragged
	private js void setContentsOnly: HTMLElement wrapper
		if(wrapper.style.cssText != "display: contents;") wrapper.style.cssText = "display:contents"

	// The style of the drop preview with the size and margins of the dragged item, unless the styles specify them
	private js Style withDraggedSize: Style style, Style more = null
		return {...html.dragging.previewStyle, ...style, ...more}

	// The pressed item follows the pointer, the items dragged along are stacked behind it (rank 1, 2, ...), up to three of them visible
	private js void placeDragged: HTMLElement element, int rank
		const d = html.dragging, s = system.scale, offset = 4*Math.min(rank, 3)
		element.style.cssText = `position:fixed;left:${(d.x - d.offsetX)/s + offset}px;top:${(d.y - d.offsetY)/s + offset}px;width:${(d.itemWidth + d.marginX)/s}px;rotate:${d.angle}deg;pointer-events:none;z-index:${1000 - rank}${rank > 3 ? ";visibility:hidden" : ""}`

	private js int countDraggedAlong: string group
		return html.dropZones.reduce((count, z) => z.group == group ? count + z.draggedAlong.length : count, 0)

	// The items the user drags, in the order of the lists and of their items
	private dynamic[] collectDraggedItems: Dragging d
		dynamic[] dragged
		for z in dropZones
			if z.group == d.source.group then z.addDraggedItems d, dragged
		return dragged

	// The hint follows the pointer
	private js void moveHint
		const d = html.dragging, s = system.scale
		if(d.hint) Object.assign(d.hint.style, {position:"fixed", left:(d.x + 24)/s + "px", top:(d.y + 16)/s + "px", zIndex:"1001", pointerEvents:"none", whiteSpace:"nowrap"})

	private startDrag: PointerEvent event, DropZone zone, int index, dynamic pressedItem, float angle
		if event.button != 0 or dragging or getCursor(event.target) != "move" then return
		// Nested draggables: the innermost item is dragged
		event.stopPropagation
		dragging = {source:zone, sourceIndex:index, pressedItem, element:event.currentTarget, angle, pointerId:event.pointerId, x:event.clientX, y:event.clientY, startX:event.clientX, startY:event.clientY}
		if event.pointerType == Touch
			dragging.timer = delay 300
				beginDrag

	private inline js string getCursor(HTMLElement element) getComputedStyle(element).cursor

	private js void beginDrag
		// An item may draw several elements (the wrapper generates no box): their bounds, the margins of the first one at the top and left
		// and of the last one at the bottom and right
		const d = html.dragging, s = system.scale, range = document.createRange(), first = d.element.firstElementChild || d.element, last = d.element.lastElementChild || d.element
		range.selectNodeContents(d.element)
		const r = range.getBoundingClientRect(), cs = getComputedStyle(first), ce = getComputedStyle(last), ml = parseFloat(cs.marginLeft), mt = parseFloat(cs.marginTop)
		clearTimeout(d.timer)
		d.started = true
		// The user holds the item where it was pressed, not where the pointer is now: a busy main thread handles the first move late, when the
		// pointer may be far away. The dragged wrapper includes the margins of the item, the preview gets them too
		d.offsetX = d.startX - r.left + ml*s
		d.offsetY = d.startY - r.top + mt*s
		d.toCenterX = r.left + r.width/2 - d.startX
		d.toCenterY = r.top + r.height/2 - d.startY
		d.itemWidth = r.width
		d.itemHeight = r.height
		d.marginX = (ml + parseFloat(ce.marginRight))*s
		d.marginY = (mt + parseFloat(ce.marginBottom))*s
		d.previewStyle = {width:r.width/s + "px", height:r.height/s + "px", margin:cs.marginTop + " " + ce.marginRight + " " + ce.marginBottom + " " + cs.marginLeft, flexShrink:"0"}
		d.dragsSelection = d.source.selected[d.sourceIndex]
		d.items = html.collectDraggedItems(d)
		d.returnIndex = d.dragsSelection ? d.source.selected.slice(0, d.sourceIndex).filter(selected => !selected).length : d.sourceIndex
		d.zone = d.source
		d.index = d.returnIndex
		// Not a caret: the text that is being edited keeps it if the press didn't take its focus
		if(!getSelection().isCollapsed) getSelection().removeAllRanges()
		document.documentElement.style.userSelect = "none"
		html.dragStyleSheet.disabled = false
		// The pointer passes over other elements, which aren't what the user points at
		html.hoverStyleSheet.disabled = true
		d.source.drag(d)
		d.zone.dragOver(d)
		// The items dragged along leave their lists before the positions are measured
		html.refresh()
		html.moveDragged()
		html.autoScroll(d)

	// Move the dragged item to the pointer and find where it would be dropped: in the list and at the position where the center of the drop
	// preview would be closest to the center of the item (wherever the user holds it), among the lists and positions the user can see. The
	// positions are measured with the preview hidden, so where the preview is doesn't change where it goes: it moves what follows it, also
	// other lists (by less than its size if one of them has room to spare), and measured with it the preview would jump back and forth
	// between two lists underneath each other
	private js void moveDragged
		const d = html.dragging, s = system.scale, group = html.dropZones.filter(z => z.group == d.source.group), dragged = [d.element, ...group.flatMap(z => z.draggedAlong)]
		dragged.forEach((element, rank) => html.placeDragged(element, rank))
		html.moveHint()
		// An area under the pointer (dropArea) takes the items, the lists don't: they go there or, if it doesn't accept them, back where they were
		const hit = document.elementFromPoint(d.x, d.y), area = html.dropAreas.findLast(a => a.group == d.source.group && a.element.contains(hit))
		if(area) {
			const r = area.element.getBoundingClientRect()
			area.position = new Vector2((d.x - r.left)/s, (d.y - d.offsetY - r.top)/s - 4)
			const [zone, index] = area.accepts(d, 0) ? [area, 0] : [d.source, d.returnIndex]
			if(zone == area) area.dragOver(d)
			if(zone != d.zone || index != d.index) {
				d.zone = zone
				d.index = index
				if(zone != area) zone.dragOver(d)
				html.refresh()
			}
			return
		}
		const centerX = d.x + d.toCenterX, centerY = d.y + d.toCenterY
		// Measured without the preview and the copies of the dragged items (copies of forDraggable), which stand where the item would
		// go back to. Without them their scrolling ancestors may be too short for their scroll positions (scrolled to the end): the browser
		// scrolls them back, so what they contain is measured where it is at the scroll positions they had, which they get back afterwards
		const hidden = [d.preview, ...group.flatMap(z => z.copiedElements)].filter(element => element?.isConnected), displays = hidden.map(element => element.style.display), scrolled = new Map()
		for(const element of hidden) for(let el = element.parentElement; el && !scrolled.has(el); el = el.parentElement) scrolled.set(el, [el.scrollLeft, el.scrollTop])
		for(const element of hidden) element.style.display = "none"
		const clamped = [...scrolled].filter(([el, [left, top]]) => el.scrollLeft != left || el.scrollTop != top), range = document.createRange()
		const findScrollPosition = element => scrolled.get(element) ?? [element.scrollLeft, element.scrollTop]
		// The bounds of an element, of the contents of an item's wrapper (which generates no box)
		const measure = (element, isWrapper) => {
			if(isWrapper) range.selectNodeContents(element)
			const r = (isWrapper ? range : element).getBoundingClientRect()
			for(const [el, [left, top]] of clamped) if(el != element && el.contains(element)) { r.x += (el.scrollLeft - left)*s; r.y += (el.scrollTop - top)*s }
			return r
		}
		// The part of the window where the contents of an element can be seen: the element and its ancestors that hide some of their
		// contents (that scroll), not those of a fixed element, of an absolute one only its positioned ancestors and theirs. Elements
		// whose contents fit hide nothing, those sized by their contents grow with the preview. The overflow of the root and of the body is the window's
		const areas = new Map(), viewport = {left:0, top:0, right:innerWidth, bottom:innerHeight}
		const findVisibleArea = element => {
			if(element == document.body || element == document.documentElement) return viewport
			if(areas.has(element)) return areas.get(element)
			const style = getComputedStyle(element), [left, top] = findScrollPosition(element)
			let ancestor = style.position == "fixed" ? null : element.parentElement
			if(style.position == "absolute") while(ancestor && getComputedStyle(ancestor).position == "static") ancestor = ancestor.parentElement
			const area = {...(ancestor ? findVisibleArea(ancestor) : viewport)}, r = measure(element)
			if(style.overflowX != "visible" && (left || element.scrollWidth > element.clientWidth)) { area.left = Math.max(area.left, r.left); area.right = Math.min(area.right, r.right) }
			if(style.overflowY != "visible" && (top || element.scrollHeight > element.clientHeight)) { area.top = Math.max(area.top, r.top); area.bottom = Math.min(area.bottom, r.bottom) }
			areas.set(element, area)
			return area
		}
		// The lists the user can see, with the part of them that is visible (v)
		const zones = group.filter(z => z.element.getClientRects().length && !dragged.some(element => element.contains(z.element))).map(z => {
			const style = getComputedStyle(z.element), r = measure(z.element), area = findVisibleArea(z.element)
			const v = {left:Math.max(r.left, area.left), top:Math.max(r.top, area.top), right:Math.min(r.right, area.right), bottom:Math.min(r.bottom, area.bottom)}
			return {z, style, r, area, v, horizontal:style.display.includes("flex") && style.flexDirection.startsWith("row")}
		}).filter(({v}) => v.left <= v.right && v.top <= v.bottom)
		// Whether a starts right of b (horizontal) or below b
		const follows = (a, b, horizontal) => horizontal ? a.left >= b.right - 1 && a.top < b.bottom && a.bottom > b.top : a.top >= b.bottom - 1 && a.left < b.right && a.right > b.left
		let [zone, index] = d.zone.isArea() ? [d.source, d.returnIndex] : [d.zone, d.index], best = Infinity
		for(const {z, style, r, area, v, horizontal} of zones) {
			const start = horizontal ? "left" : "top", end = horizontal ? "right" : "bottom", center = horizontal ? centerX : centerY
			const across = horizontal ? Math.max(v.top - centerY, 0, centerY - v.bottom) : Math.max(v.left - centerX, 0, centerX - v.right)
			const half = (horizontal ? d.itemWidth : d.itemHeight)/2
			// A list extends from its last position in its direction, so items can be dropped below (or right of) short and empty lists. Not if
			// another list follows it there: between them the closer position wins
			const isFollowed = zones.some(o => o.z != z && follows(o.v, v, horizontal))
			const items = z.wrappers.filter(w => !dragged.includes(w)).map(w => measure(w, true))
			// The positions where the item can be dropped. Near a list where it can't be dropped at all, it goes back where it was
			const all = [...items.keys(), items.length], accepted = all.filter(i => z.accepts(d, i)), positions = accepted.length ? accepted : all
			for(const i of positions) {
				// The preview at i would start where item i starts or follow item i-1. In an empty list it follows the element drawn before the
				// items or starts at the start of the list's contents (where they are at the scroll position the list had)
				const previewCenter = half + (
					i < items.length ? items[i][start] :
					i ? items[i - 1][end] + (horizontal ? d.marginX : d.marginY) + (parseFloat(horizontal ? style.columnGap : style.rowGap) || 0)*s :
					z.before?.parentNode == z.element ? measure(z.before)[end] :
					r[start] + (parseFloat(horizontal ? style.paddingLeft : style.paddingTop) - findScrollPosition(z.element)[horizontal ? 0 : 1])*s)
				// A preview the list would show out of sight doesn't count
				if(previewCenter + half <= area[start] || previewCenter - half >= area[end]) continue
				const along = i == positions.at(-1) && !isFollowed && center > previewCenter ? 0 : Math.abs(previewCenter - center)
				const distance = Math.hypot(across, along)
				// Lists are drawn from outside to inside and from start to end: on a tie the innermost and the later list wins, in a list the first position
				if(distance < best || distance == best && z != zone) { best = distance; [zone, index] = accepted.length ? [z, i] : [d.source, d.returnIndex] }
			}
		}
		if(hidden.length) {
			hidden.forEach((element, i) => element.style.display = displays[i])
			for(const [el, [left, top]] of clamped) el.scrollTo({left, top, behavior:"instant"})
		}
		if(zone != d.zone || index != d.index) {
			d.zone = zone
			d.index = index
			zone.dragOver(d)
			html.refresh()
		}

	// Scroll the elements under the pointer while it is near their edges
	private js void autoScroll: Dragging d
		if(html.dragging != d) return
		let scrolled = false
		for(let el = document.elementFromPoint(d.x, d.y); el; el = el.parentElement) {
			const cs = getComputedStyle(el), r = el.getBoundingClientRect()
			const dx = /auto|scroll/.test(cs.overflowX) ? Math.max(0, 40 - (r.right - d.x)) - Math.max(0, 40 - (d.x - r.left)) : 0
			const dy = /auto|scroll/.test(cs.overflowY) ? Math.max(0, 40 - (r.bottom - d.y)) - Math.max(0, 40 - (d.y - r.top)) : 0
			if(dx || dy) {
				const left = el.scrollLeft, top = el.scrollTop
				el.scrollBy(dx/3, dy/3)
				scrolled ||= el.scrollLeft != left || el.scrollTop != top
			}
		}
		if(scrolled) html.moveDragged()
		requestAnimationFrame(() => html.autoScroll(d))

	private endDrag: bool drop
		Dragging d = dragging
		dragging = null
		if not d.started
			clearDelay d.timer
			return
		dragEnded = true
		delay 0
			dragEnded = false
		removeDragStyles
		// A list that changed since the pointer last moved may no longer accept the items where the preview is: they go back
		if drop and d.zone.accepts(d, d.index) then d.zone.drop d, collectDraggedItems(d)
		refresh

	private js void removeDragStyles
		document.documentElement.style.userSelect = ""
		html.dragStyleSheet.disabled = true
		html.hoverStyleSheet.disabled = false

	private js void initDragAndDrop
		// When the drop preview moves above the visible items of a scrolling list (while it scrolls up), the browser would scroll back to keep
		// them in place (scroll anchoring)
		html.dragStyleSheet = new CSSStyleSheet({disabled:true})
		html.dragStyleSheet.replaceSync("* { overflow-anchor: none }")
		// A replay (new code) replaces the sheet of the last init
		const previous = window._htmlDragStyleSheet
		window._htmlDragStyleSheet = html.dragStyleSheet
		document.adoptedStyleSheets = [...document.adoptedStyleSheets.filter(sheet => sheet != previous), html.dragStyleSheet]
		for(const type of ["pointermove", "pointerup", "pointercancel"]) addEventListener(type, ev => {
			const d = html.dragging
			if(!d || ev.pointerId != d.pointerId) return
			d.x = ev.clientX
			d.y = ev.clientY
			if(type != "pointermove") html.endDrag(type == "pointerup")
			else if(d.started) html.moveDragged()
			// Touches that move before they were held long enough scroll instead
			else if(Math.hypot(d.x - d.startX, d.y - d.startY) > 4) d.timer ? html.endDrag(false) : html.beginDrag()
		})
		// Hints and drops can depend on CmdOrCtrl, Alt and Shift. Capturing, so a drop knows the keys of its pointerup
		for(const type of ["pointermove", "pointerup", "keydown", "keyup"]) addEventListener(type, ev => {
			const d = html.dragging, cmdOrCtrl = html.isAppleDevice() ? ev.metaKey : ev.ctrlKey
			if(!d || d.cmdOrCtrl == cmdOrCtrl && d.alt == ev.altKey && d.shift == ev.shiftKey) return
			d.cmdOrCtrl = cmdOrCtrl
			d.alt = ev.altKey
			d.shift = ev.shiftKey
			if(d.started) html.refresh()
		}, true)
		addEventListener("keydown", ev => { if(ev.key == "Escape" && html.dragging?.started) { ev.stopPropagation(); html.endDrag(false) } }, true)
		addEventListener("touchmove", ev => { if(html.dragging?.started) ev.preventDefault() }, {passive:false})
		// The browser's menu would end the drag. A long press (html.initLongPress) may open the app's menu, which ends it
		addEventListener("contextmenu", ev => { if(html.dragging && !ev.isLongPress) ev.preventDefault() }, true)
		addEventListener("click", ev => { if(html.dragEnded) ev.stopPropagation() }, true)

// The item the user pressed or drags with forDraggable
class Dragging
	DropZone source	// The list the item comes from
	int sourceIndex	// The index of the item in the source list
	dynamic pressedItem	// The item (its index changes when items before it are added or removed)
	int returnIndex	// Where the item goes back to in the source list, not counting the dragged items
	bool dragsSelection	// The item is selected (isSelected of forDraggable): the selected items of the group are dragged along
	dynamic[] items	// The dragged items, in the order of the lists and of their items
	HTMLElement element	// The wrapper of the item
	float angle	// Rotate the item by this angle in degrees
	int pointerId
	float x, y	// The position of the pointer
	float startX, startY	// The position where the user pressed the item
	int timer	// On touch screens, this timer starts dragging when the user held the touch long enough
	bool started	// The pointer moved far enough or the touch was held long enough
	float offsetX, offsetY	// The position where the user pressed the item relative to the wrapper
	float toCenterX, toCenterY	// The center of the item relative to where the user pressed it
	float itemWidth, itemHeight	// The size of the item without margins
	float marginX, marginY	// The sum of the horizontal and the vertical margins of the item
	Style previewStyle	// The size and margins of the item
	DropZone zone	// The list or area (dropArea) the item will be dropped into
	HTMLElement preview	// The drop preview in that list
	int index	// The position in that list, not counting the dragged items
	bool cmdOrCtrl	// The user holds Cmd (Apple devices) or Ctrl (everywhere else)
	bool alt	// The user holds Alt (Option on Apple devices)
	bool shift	// The user holds Shift
	HTMLElement hint	// The hint at the pointer (null if there is none)

// A list that forDraggable drew into an element
class DropZone
	HTMLElement element
	HTMLElement before	// The element drawn before the items (null if they come first): an empty list shows the drop preview after it
	string group	// Items can be moved between lists of the same group
	HTMLElement[] wrappers	// The wrappers of the items
	bool[] selected	// Whether each item is selected
	HTMLElement[] draggedAlong	// The wrappers of the items that are dragged along with the pressed item
	HTMLElement[] copiedElements	// The dragged items of this list drawn where they were, because dropping them where they are copies them
	drag: Dragging d
	dragOver: Dragging d	// The item was dragged to this list or to another position in it
	drop: Dragging d, dynamic[] dragged
	bool accepts: Dragging d, int index	// Whether the dragged items can be dropped at index
		return true
	addDraggedItems: Dragging d, dynamic[] dragged	// Adds the items of this list that are dragged
	bool isArea => false	// An element of dropArea, not a list
	bool copiesItem: dynamic item, int index => false	// Whether dropping the item at index copies it: while it is dragged there, it is also drawn where it was
	string badgeOf: dynamic item, int index => ""	// The text at the top right of the pressed item while it is over index (none if empty)

DropZone ItemDropZone<T>
	T[] items
	stored void(T it) onDrag = null
	stored void(T it, T prev, T next, bool cmdOrCtrl, bool alt, bool shift) onDrop = null
	stored bool(T it, int index) canDrop = null
	stored void(T it, int index) onDragOver = null
	stored bool(T it, int index) copies = null
	stored string(T it, int index) badge = null

	override bool copiesItem: dynamic item, int index => copies != null and copies(item, index)
	override string badgeOf: dynamic item, int index => badge != null ? badge(item, index) : ""

	// Call canDrop with each dragged item, unless they go back where the pressed one was. Without dragged items (lists that weren't drawn
	// again) nothing is accepted
	bool accepts: Dragging d, int index
		if canDrop == null or (d.source == this and index == d.returnIndex) then return true
		T[] draggedItems = cast d.items
		for item in draggedItems
			if not canDrop(item, index) then return false
		return draggedItems.length > 0

	addDraggedItems: Dragging d, dynamic[] dragged
		for items
			if (this == d.source and i == d.sourceIndex) or (d.dragsSelection and selected[i]) then dragged.add .

	// Call onDrag with the item the user started to drag
	drag: Dragging d
		onDrag items[d.sourceIndex]

	// Call onDragOver with the pressed item (lists of the same group have the same item type)
	dragOver: Dragging d
		ItemDropZone<T> source = cast d.source
		onDragOver source.items[d.sourceIndex], d.index

	// Call onDrop with each dragged item and its new neighbors: the dragged item before it, the first one follows the item before the drop
	// preview (only lists of the same group exchange items, so the dragged items have the same type)
	drop: Dragging d, dynamic[] dragged
		T[] droppedItems = cast dragged
		rest := items.filter not droppedItems.includes(.)
		T prev = rest[d.index - 1]
		for item in droppedItems
			onDrop item, prev, rest[d.index], d.cmdOrCtrl, d.alt, d.shift
			prev = item

// An element that dropArea made a drop target: it takes the dragged items wherever the pointer is in it
DropZone AreaDropZone
	Vector2 position	// Where the items go, relative to the element
	stored bool(dynamic it) canDrop = null
	stored void(Vector2 at) onDragOver = null
	stored void(dynamic[] items, Vector2 at, bool cmdOrCtrl, bool alt, bool shift) onDrop = null

	override bool accepts: Dragging d, int index
		if canDrop == null then return true
		for item in d.items
			if not canDrop(item) then return false
		return true

	dragOver: Dragging d
		if onDragOver != null then onDragOver position

	drop: Dragging d, dynamic[] dragged
		if onDrop != null then onDrop dragged, position, d.cmdOrCtrl, d.alt, d.shift

	override bool isArea => true

	// Dropping here doesn't move the items
	override bool copiesItem: dynamic item, int index => true
