class_name MenuPage
extends Control
## The chrome of a main-menu page (owner designs play.png, online.png, host-game.png, join-game.png,
## 6 Dec 2026): the menu painting under an even veil and a centred vignette (GiltBackdrop "menu_page"),
## the small LEGION wordmark at the top left with the back crumb under it ("< MAIN MENU", "< PLAY",
## "< ONLINE"), the gilded page title with a Gilt Rule centred at the top, and the identity foot at the
## bottom left ("Logged in as Fergus · v0.9.4"). The page's own content goes into `content` (full rect, positioned in design pixels).
##
##   var p := MenuPage.new("Online", "Play")
##   p.back_pressed.connect(menu.step_back)
##   p.content.add_child(banners)

## The crumb was pressed.
signal back_pressed

const LOGO_POS := Vector2(56, 44)
const LOGO_PX := 34
const CRUMB_POS := Vector2(56, 112)
## Title block: 800 px wide from x 400, top 52 (online.png, host-game.png, join-game.png; play.png draws
## its title at 75, taken at 52 for every page so the title holds still between pages).
const TITLE_RECT := Rect2(400, 52, 800, 0)
const TITLE_PX := 40
const TITLE_GRAD := [Color("fbebc0"), Color("d9b26a"), Color("a87b3e")]
const RULE_W := 420.0
const FOOT_POS := Vector2(56, 956)

var page_title := ""
var crumb: GiltButton
var title: GiltLogo
var content: Control
var foot: VBoxContainer


func _init(p_title: String, back_to: String = "Main menu") -> void:
	page_title = p_title
	name = "Page_" + p_title.replace(" ", "")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := GiltBackdrop.new("menu_page")
	bg.name = "Backdrop"
	add_child(bg)
	var logo := GiltLogo.new(LOGO_PX, 6.0)
	logo.name = "Logo"
	logo.position = LOGO_POS
	add_child(logo)
	crumb = GiltButton.new(back_to, "ghost", "chevron-left", 14)
	crumb.name = "Crumb"
	crumb.caps = true
	crumb.track = 4.0
	crumb.text_color = Gilt.PARCH
	crumb.position = CRUMB_POS - Vector2(0, 7)
	crumb.set_meta(Sfx.BUTTON_META, "back")
	crumb.pressed.connect(func(): back_pressed.emit())
	add_child(crumb)
	var head := VBoxContainer.new()
	head.name = "Header"
	head.add_theme_constant_override("separation", 10)
	head.alignment = BoxContainer.ALIGNMENT_BEGIN
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.position = TITLE_RECT.position
	head.size = Vector2(TITLE_RECT.size.x, 0)
	title = GiltLogo.new(TITLE_PX, 8.0, p_title.to_upper(), 600, TITLE_GRAD)
	title.name = "Title"
	# The design's line box (CSS line-height normal) keeps the rule 10 px under it.
	title.custom_minimum_size.y = Gilt.heading_font(8.0, 600).get_height(TITLE_PX)
	title.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# Centre on the inked letters: the tracking after the last letter is not part of the word.
	var tw := MarginContainer.new()
	tw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tw.add_theme_constant_override("margin_left", 8)
	tw.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tw.add_child(title)
	head.add_child(tw)
	var r := GiltRule.new(true, true)
	r.name = "Rule"
	r.custom_minimum_size = Vector2(RULE_W, 10)
	r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	head.add_child(r)
	content = Control.new()
	content.name = "Content"
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(content)
	add_child(head)
	foot = MainMenu.identity_block()
	add_child(foot)
	_seat_foot.call_deferred()
	_seat_foot()


## The foot's last line sits at FOOT_POS (a Steam-off notice stacks above it).
func _seat_foot() -> void:
	if not is_instance_valid(foot):
		return
	var h := foot.get_combined_minimum_size().y
	var last := (foot.get_child(foot.get_child_count() - 1) as Control).get_combined_minimum_size().y
	foot.position = Vector2(FOOT_POS.x, FOOT_POS.y - (h - last))
