class_name MenuPage
extends Control
## The chrome of a main-menu page (owner designs play.png, online.png, host-game.png, join-game.png,
## 6 Dec 2026): the menu painting under an even veil and a centred vignette (GiltBackdrop "menu_page"),
## the small LEGION wordmark at the top left with the back crumb under it ("< MAIN MENU", "< PLAY",
## "< ONLINE"), the gilded page title with a Gilt Rule centred at the top, the identity foot at the
## bottom left ("Logged in as Fergus") and the build version at the bottom right (#36, owner 10 Dec 2026 (b)). The page's own content goes into `content` (the 1600 px design frame, positioned in design pixels).
## Owner, 18 Dec 2026 (#17): the title and `content` stay centred in a wider window (_seat_frame); the backdrop, the
## logo, the account and the feet reach its edges.
## Owner MM2 (7 Dec 2026): the gem count and the menu button (#38: the burger, was the cog) sit at the top right exactly where the main
## menu's top bar has them (`cog`; the main menu sets its handler so a section opens over the page).
## Owner, 9 Dec 2026, batch 4: the crumb's label is a bit bigger (GiltTopBar.BACK_PX) and the count is the
## player's gems (GiltTopBar.gems()).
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
## Width of the design the title and `content` are placed in.
const FRAME_W := 1600.0
const TITLE_GRAD := [Color("fbebc0"), Color("d9b26a"), Color("a87b3e")]
const RULE_W := 420.0
const FOOT_POS := Vector2(56, 956)
## Extra click area around the back crumb (owner B11): it looks the same, takes clicks from further out.
const CRUMB_HIT := Vector2(20, 14)

var page_title := ""
var crumb: GiltButton
var title: GiltLogo
var content: Control
var _head: VBoxContainer
var foot: VBoxContainer
## The gem count and the cog at the top right (MM2).
var account: HBoxContainer
var cog: MenuCog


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
	crumb = GiltButton.new(back_to, "ghost", "chevron-left", GiltTopBar.BACK_PX)
	crumb.icon_px = GiltTopBar.BACK_ICON_PX
	crumb.name = "Crumb"
	crumb.caps = true
	crumb.track = GiltTopBar.BACK_TRACK
	crumb.text_color = Gilt.PARCH
	crumb.position = CRUMB_POS - Vector2(0, 7)
	crumb.set_meta(Sfx.BUTTON_META, "back")
	crumb.hit_margin = CRUMB_HIT
	crumb.pressed.connect(func(): back_pressed.emit())
	add_child(crumb)
	var head := VBoxContainer.new()
	head.name = "Header"
	head.add_theme_constant_override("separation", 10)
	head.alignment = BoxContainer.ALIGNMENT_BEGIN
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.position = TITLE_RECT.position
	head.size = Vector2(TITLE_RECT.size.x, 0)
	_head = head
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
	content.anchor_bottom = 1.0
	content.offset_right = FRAME_W
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(content)
	add_child(head)
	account = HBoxContainer.new()
	account.name = "Account"
	account.add_theme_constant_override("separation", 20)
	account.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gems := GiltTopBar.gems()
	gems.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	account.add_child(gems)
	cog = MenuCog.new()
	account.add_child(cog)
	add_child(account)
	account.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	account.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	account.minimum_size_changed.connect(_seat_account)
	_seat_account()
	foot = MainMenu.identity_block()
	add_child(foot)
	add_child(MainMenu.version_label(FOOT_POS.y))   # #36: the version at the bottom right
	_seat_foot.call_deferred()
	_seat_foot()
	resized.connect(_seat_frame)
	_seat_frame()


## #17: the title and the content frame, centred in a window wider than the design.
func _seat_frame() -> void:
	var dx := roundf(maxf(0.0, size.x - FRAME_W) / 2.0)
	content.offset_left = dx
	content.offset_right = dx + FRAME_W
	_head.position.x = TITLE_RECT.position.x + dx


## The gem count and cog: right edge 48 px in, centred on the top bar's 72 px (GiltTopBar's right slot).
func _seat_account() -> void:
	var m := account.get_combined_minimum_size()
	account.offset_left = -48.0 - m.x
	account.offset_right = -48.0
	account.offset_top = roundf((GiltTopBar.H - m.y) / 2.0)
	account.offset_bottom = account.offset_top + m.y


## The foot's last line sits at FOOT_POS (a Steam-off notice stacks above it).
func _seat_foot() -> void:
	if not is_instance_valid(foot):
		return
	var h := foot.get_combined_minimum_size().y
	var last := (foot.get_child(foot.get_child_count() - 1) as Control).get_combined_minimum_size().y
	foot.position = Vector2(FOOT_POS.x, FOOT_POS.y - (h - last))
