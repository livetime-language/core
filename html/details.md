	js void navigateTo: string url	// Use js keyword to write function body in JavaScript for low-level interop. Return type is required.
		location.href = url;	// JavaScript code. Do not use nested functions.

# HTML Framework
Elements that are grouped together visually should be in the same function.

# Improve core library if needed
Avoid JavaScript function bodies in application code if possible. If the core library (lib/core/) is missing a feature you need, that might be useful in other projects, implement it in a way, that enables the simplest, most elegant application code. The core library is used in many projects. Be careful not to break other projects. Don't change the behavior of the library, unless you are fixing a bug. Don't put application-specific code in the library.
# HTML pitfalls
- `refresh` draws the whole app at once (5 to 20 ms). Code that runs many times in a row (handlers of streams, processes and realtime updates, the progress of a loop) calls `refreshSoon`.
- An element reuses the one drawn at the same position by the same code, keeping its text but getting the new item's handlers, so a field being edited saves to another item when items move before it. Key lists with fields (`key:`, `keyOf:` of `forDraggable`).
- A focused element removed by a refresh gets a blur event with the locals of its old draw: check member variables there, not captured locals.
- A field (`input`, `field`, `textarea`) with the focus keeps what the user types (`html.showValue`): the first draw after typing doesn't change its text, later draws only with another value. Enter, Escape, Tab, the up and down arrows of a single-line field and a click elsewhere that keeps the focus end the typing. So what the app makes of the typed text (digits only, thousands separators, a field cleared because a typed comma added a tag) shows only then, unless the field has `showValueWhileTyping:true`.
- `state` variables belong to the call's location and its position in the order of calls of a draw, so calls must not change their order while the state matters.
- `refresh` keeps only the `html.style` rules its `draw` adds (it removes the others at its end): add them in every `draw`.
- `row` and `column` have no `styleWhenHovering`: use `div display:flex`.
- `lineHeight` is a factor of the font size, not a length.
- `forDraggable` drags elements with computed `cursor:move`.
- A touch held still for `html.longPressTime` is a right-click: `onRightClick` and `contextmenu` listeners get it (`ev.isLongPress`, `html.initLongPress`), also on iOS. A handler that opens a menu must `preventDefault`, so the release doesn't click. Code with its own touch handling (a canvas) must not treat that release as a tap.
- Register keys that aren't commands with `html.onKeyDown` once in `app.start`, with `whileEditingText:false` for keys text fields need.
- Work after a draw (measuring its elements, a refresh, showing panels) goes into `html.afterRefresh`, not `delay 0`: a delay can run after another refresh or a replay (`system.replay`).
- Shift-clicks extend the page's selection: `onPointerDown:if ev.shiftKey then ev.preventDefault`.
- A drag of your own (`capturePointer` in `onPointerDown`) must `preventDefault` the press: a mouse drag selects text otherwise, and a later press on selected text starts the browser's drag and drop, which cancels the pointer after a few pixels (`pointercancel`).
- Don't use `userSelect:"none"` on ancestors of inputs: Safari can't type into them.
- Windows narrower than 1000px get a 500px layout (`system.referenceSizes`).
- `tabIndex:0` sets no `tabindex` (0 counts as none): a button the keyboard reaches is `div tag:"button"` (Enter and Space click it).