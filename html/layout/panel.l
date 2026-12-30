// Content that a Layout arranges: in a PanelSwitcher, which shows a tab for each of its panels and one of them, or in a place of its own
// (fixed). A panel can also be drawn anywhere without a Layout: it fills the space its parent (a row or column) gives it and starts with
// its first draw
Panel
	string	title	// The text of its tab
	string	place	// Its place in a Layout, its title if empty. Panels with the same place take turns there, e.g. the panel "Agent" of each task when the layout shows the panels of the selected task
	string	placeBefore	// The place it gets in front of when the Layout has no place for it yet, if that place is in a switcher
	bool	fixed	// It has no tab and can't be dragged, other panels can be dropped beside it
	bool	autoWidth	// As wide as its content needs, the user can't change its width
	bool	hidden	// The Layout leaves it out as if it didn't have it, setCommands still runs
	bool	tabHidden	// Has no tab in its switcher, which still shows it if it is the panel shown last
	bool	closeable	// While its switcher shows it, the cross at the right end of the switcher's header calls close (Layout.dismissShownPanel)
	bool	tabTogglesVisibility	// A click on its tab while its switcher shows it, or the switcher's cross, hides the switcher (Layout.hideSwitcher), e.g. the panels of a sidebar
	bool	keepsElementsWhileNotShown	// Once started, its switcher also draws it while it shows another panel, invisibly and with the same size, so its elements stay as they are, e.g. the page of a webview, which would load again
	bool	isPanelStarted

	// The key of its place in a Layout
	string placeKey => place or title

	// What kind of panel it is, the most general name first: names the app's toolbars and context menu in the header of its switcher
	// (Layout.drawToolbar, Layout.showHeaderContextMenu), so panels of a kind share them whatever their titles are (the names of files)
	string[] commandNames => [title]

	start
	// It became visible
	show
	// It is no longer visible
	hide
	draw
		if not isPanelStarted
			isPanelStarted = true
			start
	// Draws items of the panel into the header of its switcher while the switcher shows it: at the right, after the buttons of
	// Layout.drawToolbar, e.g. arrows to the other pages of the panel
	drawHeaderItems
	// Tells what the commands of the panel do right now. A Layout calls it before each draw for each of its panels, shown tells whether
	// the panel is visible: the others can offer commands too
	setCommands: bool shown
	// Tells what the commands of its context menu do when the user right-clicks the header of the switcher that shows it: they act on the
	// panel, not on an item in it
	setHeaderContextMenuCommands
		setCommands true
	// Gives the panel the keyboard focus (Layout.show with focus)
	focus
	// The user closes the panel with the cross of its switcher (closeable): remove it from the panels of the Layout and call Layout.close
	close
