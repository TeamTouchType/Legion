class_name PromptPlate
extends HousePanel
## Plate of the input-required prompt (F04-13; Gilt field, owner 5 Dec 2026): the Gilt house plate
## (HousePanel) with the prompt's margins. The header row carries the "YOUR DECISION" eyebrow; `attend()` is
## its attention loop and `fit()` sizes it to exactly its content for a given width.

## D3 (owner, 7 Dec 2026): size (px) of the header's expand button and of its icon.
const EXPAND_PX := 22.0
const EXPAND_ICON_PX := 13.0

## D3: the header's expand button (a Lucide maximize icon, no text): opens the choice's card list in a big
## modal. Shown only while the pane lists cards (GamePromptBanner._render_tray).
var expand_button: GiltRoundButton


func _init() -> void:
	super("", "", Vector2(18, 16), 10)
	expand_button = GiltChips.square_button("maximize", EXPAND_PX, EXPAND_ICON_PX)
	expand_button.name = "ExpandButton"
	expand_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	expand_button.visible = false
	head_row.add_child(expand_button)
	head_row.move_child(expand_button, tag_label.get_index() + 1)   # before the flourish room at the end


## L6 (owner feedback 2026-11-05): the prompt's Cancel, a real button as wide as the panel under the
## answers; in the Gilt look a quiet secondary box with a Lucide x before the label (L30: no keyboard hints
## are shown; Esc still cancels). Its sound is the selection's cancel (no second click).
class CancelButton extends JuicyButton:
	const LABEL := "Cancel"
	const TIP := "Cancel this choice"
	## Height (px), the label size, and the side room.
	const HEIGHT := 32.0
	const LABEL_PX := 12
	const SIDE_PAD := 16.0

	func _init() -> void:
		super()
		text = LABEL
		name = "CancelButton"
		tooltip_text = ""   # O5 (7 Dec 2026): no tooltips on the prompt's buttons
		FieldButton.style(self, "secondary", LABEL_PX)
		add_theme_color_override("font_color", Gilt.MUTED)
		icon = Gilt.icon_tex("x", 13, Color.WHITE)
		add_theme_color_override("icon_normal_color", Gilt.MUTED)
		add_theme_color_override("icon_hover_color", Gilt.GOLD_L)
		add_theme_color_override("icon_pressed_color", Gilt.GOLD_L)
		add_theme_constant_override("h_separation", 8)
		custom_minimum_size = Vector2(120, HEIGHT)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		focus_mode = Control.FOCUS_NONE
		set_meta(Sfx.BUTTON_META, "none")   # GameSelection.cancel plays "cancel"
