class_name GiltRibbonHeader
extends HBoxContainer
## A rules section's title on a ribbon, as on the card's rules back (owner, 10 Dec 2026: "the details pane and inspect
## modal should both follow the same design as the card back"): the section's solid colour edge at the left, its
## ribbon fading out to the right, the section icon in the edge colour and the title in spaced italic capitals. The
## colours, icons and the ribbon drawing are CardRulesBack's (style_of, draw_band), so the three places stay one design.
## Built by GiltRulesBlock (the match's details pane, the Card Details modal); sized from the body text size `fs`.

## Ribbon height, edge width, the icon's left pad (after the edge), icon size and title size, as shares of `fs`
## (the rules back's proportions to its 39-unit body: 54 / 7 / 16 / 28 / 33; the icon and title as large as the
## panes' old headers, 0.95, so they read at panel sizes).
const H_K := 1.6
const BAR_K := 0.2
const PAD_K := 0.45
const ICON_K := 0.95
const GAP_K := 0.4
const TITLE_K := 0.95
## Letter tracking of the title (share of `fs`).
const TRACK_K := 0.2

## The section's title as written ("Once Per Turn · 1 AP"); the ribbon shows it in capitals.
var title := ""
## Edge and ribbon colours (CardRulesBack.style_of).
var edge := Color.WHITE
var ribbon := Color.WHITE
## The edge bar's width (px).
var bar_w := 2.0
## The title label (its text is the title in capitals).
var label: Label
## How far the ribbon runs past the end of its title before it has faded out (share of the title size). Owner, 11 Dec
## 2026, on the Card Details modal: "the background ... doesn't need to fill the width, it should just fill the effect
## text length ... as in the title": the ribbon covers the icon and title, not the whole column.
const TAIL_K := 5.5


func _init(p_title: String = "", fs: float = 13.5, stamp: bool = false) -> void:
	title = p_title
	var st := CardRulesBack.style_of(title, stamp)
	edge = st["edge"]
	ribbon = st["ribbon"]
	bar_w = maxf(2.0, roundf(fs * BAR_K))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.y = roundf(fs * H_K)
	var sep := roundf(fs * GAP_K)
	add_theme_constant_override("separation", int(sep))
	var pad := Control.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.custom_minimum_size.x = maxf(0.0, bar_w + roundf(fs * PAD_K) - sep)
	add_child(pad)
	var ic := Gilt.icon_rect(String(st["icon"]), roundf(fs * ICON_K), edge)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(ic)
	label = Gilt.eyebrow(title.to_upper(), int(round(fs * TITLE_K)), CardRulesBack.TITLE_INK, fs * TRACK_K)
	label.add_theme_font_override("font", Gilt.font("l", 600, fs * TRACK_K))
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Gilt.text_shadow(label, 0.55, 1)
	add_child(label)


## The ribbon's drawn width: the edge, icon and title plus a short fade (TAIL_K), at most the header's own width.
func band_width() -> float:
	if label == null:
		return size.x
	return minf(size.x, label.position.x + label.size.x + float(label.get_theme_font_size("font_size")) * TAIL_K)


func _draw() -> void:
	CardRulesBack.draw_band(self, Rect2(Vector2.ZERO, Vector2(band_width(), size.y)), bar_w, edge, ribbon)
