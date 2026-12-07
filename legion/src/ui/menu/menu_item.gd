class_name MenuItem
extends GiltNavItem
## One entry of the main menu's top level (main-menu.png): the Gilt nav item at 22 px (Cinzel, 3 px
## tracking, 24 px inset) with an italic sub line only where it carries real data ("Best of 3 ·
## Custom decks", "3 saved decks", "148 / 235 cards"). Hover and the shown item: the gold wash fading
## right with the 2 px gold bar (GiltNavItem); owner B13: the wash grows from the left edge to full width
## in 0.3 s and shrinks back on exit. Its click is the gold click_primary (Sfx's button
## hook knows MenuItem by `label_text`); a muted item labelled Back plays the back sound.

const DEFAULT_SIZE := 22

## The item's label as given (Sfx reads it to pick the click; drivers find items by it).
var label_text := ""
## Drawn dimmed (a quiet item, e.g. a Back).
var muted := false


func _init(t: String = "", size_px: int = DEFAULT_SIZE, is_muted: bool = false, p_sub: String = "") -> void:
	super(t, p_sub, false, size_px)
	label_text = t
	muted = is_muted
	pad_left = 24.0
	pad_y = 10.0   # main-menu.png: 80 px from item to item (74 + 6)
	title_track = 3.0
	name = "Item_" + t.replace(" ", "")
	grow_wash = true   # B13: the hover wash grows from the left edge
	Sfx.install_button_sounds()
	_refit()


func _draw() -> void:
	if not muted:
		super()
		return
	# Muted: the title in MUTED until hovered.
	var hf := Gilt.heading_font(title_track)
	var col := Gilt.MUTED.lerp(Gilt.GOLD_L, _hover_k)
	GiltDraw.text(self, hf, Vector2(pad_left, pad_y + hf.get_ascent(title_px)), title, title_px, col, 0.5)
