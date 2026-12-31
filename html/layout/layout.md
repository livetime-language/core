# Layout (lib/core/html/layout)
Panels in tabbed switchers that the user resizes and rearranges by dragging, like the editors of VS Code. Needs the tag `layout` in `.livetime/targets.lc`.

## Use
```
Panel NotesPanel
	title = "Notes"
	draw	// extends Panel.draw, which starts the panel on its first draw
		div "Notes", flex:1

app
	Panel board = Board(fixed:true, autoWidth:true)
	NotesPanel notes = {}
	Layout layout = {panels:[board, notes], onChange:saveLayout}
	start
		layout.root = loadedLayout or {}	// a saved PanelSplit, restored as it was
	draw
		column position:fixed, inset:0
			layout.draw
```
- `panels` is a function, evaluated whenever needed: return what is shown now (e.g. the panels of the selected item).
- Call `layout.setCommands shown` before each draw if panels use `setCommands`.

## Panel
- `title`: tab text. `place`: key of its spot in the layout (default: title). Keep it stable: a panel whose title changes needs a `place`. Panels of different items with the same place take turns there.
- `placeBefore`: the place a panel without a spot yet goes in front of, e.g. a tab that only some items have, also in saved arrangements.
- `fixed`: no tab, not draggable, others can be dropped beside it. `autoWidth`: as wide as its content, not resizable. What is above or below it gets the same width, whatever its own content needs (at least `minimumSize`).
- `hidden`: left out (e.g. a hidden sidebar). `tabHidden`: no tab, still shown if it was shown last.
- `closeable`: its switcher's cross calls `close`, which the panel implements (remove it from `panels`, call `layout.close`).
- `keepsElementsWhileNotShown`: once started, its switcher also draws it while another tab is shown (invisible, same size), so its elements keep their state, e.g. a webview its page. Its `draw` runs then too, before the shown panel's.
- `tabTogglesVisibility`: its switcher is a sidebar while it shows the panel. A click on its tab while it is shown, or the switcher's cross, hides the switcher (`layout.hideSwitcher`, without it the switcher's panels get `hidden`).
- `commandNames`: what kind of panel it is (default: the title), to name the toolbars and the context menu the app draws in its switcher's header. Override it where titles vary (files) or panels share them.
- `setHeaderContextMenuCommands`: binds the commands of that context menu (default: `setCommands true`), for the panel itself, not an item in it.
- Lifecycle: `start` (first time visible), `show` (became visible), `hide` (no longer visible), `focus`, `setCommands: bool shown`.
- `drawHeaderItems`: draws into its switcher's header while shown, at the right after `drawToolbar`'s buttons (e.g. a pager).

## Layout
- `root: PanelSplit`: the arrangement, plain data (`PanelSplit{vertical, children}`, `PanelSwitcher{keys, history}`, `FixedPanelPlace{key}`, each with `size` in px). Changed in place; save it in `onChange` (e.g. `object.toYaml`, restore with `object.fromYaml`). Never put panels or elements into it.
- `show panel, focus`: makes it the shown tab of its switcher. Ignores panels that `panels` doesn't return.
- `open panel, focus`: like `show`, for a panel the user opens (a file): first moves its place to `activeSwitcher`, also from another switcher, where panels of other items may share it.
- `close panel, keepPlace`: its switcher shows the previous panel. Remove the panel from `panels` yourself. Without `keepPlace`, its spot is forgotten and an emptied switcher disappears.
- `dismissShownPanel switcher`: what the cross at the right end of a switcher's header does. It hides a sidebar, closes a closeable panel, and moves any other panel to the end of the tabs of the largest other switcher that isn't a sidebar's (only then does the switcher have a cross). The focus goes to the panel the switcher shows next, otherwise to the one the other switcher shows: then the switcher's remaining places (kept by `close` with `keepPlace`, or of other items' panels, not of sidebar panels) go there too, so they don't bring the split back.
- `itemHistory: () => string[]`, `setItemHistory: (history)`: for panels of a selected item: each item shows its own panels again. Return the places the item showed (the current ones last, `[]` at first: then each switcher shows its first tab), save the list `setItemHistory` gets with the item. Without them all items show the same places. Switchers with only sidebar panels (`tabTogglesVisibility`) don't use it.
- `isShown panel`, `findShownPanel(switcher, findPanels)`, `findSwitcher(placeKey)`.
- `setCommands` sets the commands of `activeSwitcher`'s panel last, so a command that several visible panels offer acts on that one.
- `drawToolbar: (switcher, left)`: draws header buttons after the tabs (left) or at the right end.
- `hideSwitcher: (switcher)`: hides a sidebar: the shown tab with `tabTogglesVisibility` or the cross was clicked. `drawDismissButton: (switcher, tooltip)`: draws the cross that calls `dismissShownPanel`, otherwise the layout draws `closeIcon`.
- `activeSwitcher`: the switcher that has the keyboard focus or was clicked last, skipping sidebars (shown panel has `tabTogglesVisibility`); panels without a spot go there. `mainSwitcher`: the largest switcher that isn't a sidebar's, used if there's no active switcher; measured after each draw, which is repeated at once when it changes. `tabColor`, `dividerColor`, `minimumSize`.
- Default arrangement: build a `PanelSplit` with `FixedPanelPlace(key:…)` and `PanelSwitcher(size:…, keys:[…])`. Panels missing from it are added automatically.

## Pitfalls
- `list.includes(null)` throws: check panels for null before passing them.
- The largest node of a split fills the remaining space, the others keep their `size`.
