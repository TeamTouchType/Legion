class_name UiProbe
extends RefCounted
## What suites read of the main scene and the main menu that the product keeps private (the fade in progress, the open
## section). One place to change when those move; the product gets no public member only for a test.


## True while the main scene fades from one screen to the next.
static func fading(main: Main) -> bool:
	return main._fader.busy


## True while the fade in progress is the quick one (a Back out of a screen the player was just in).
static func fading_quick(main: Main) -> bool:
	return main._fader.busy and main._fader.quick


## The id of the section open in the main menu ("" for none).
static func menu_leaf(mm: MainMenu) -> String:
	return mm._menu_leaf


## The control the main menu's sections are shown in.
static func menu_center(mm: MainMenu) -> Control:
	return mm._menu_center


## A fresh panel for section `id`, not yet in the menu (the caller frees it).
static func leaf_panel(mm: MainMenu, id: String) -> Control:
	return mm._leaf_panel(id)
