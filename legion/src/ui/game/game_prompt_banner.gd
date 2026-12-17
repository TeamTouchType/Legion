class_name GamePromptBanner
extends RefCounted
## My pending choice and the notices over the board: the F02-07 context banner (what is being
## chosen, non-card options, Confirm / Cancel), the F02-10 pile tray, the opponent-is-deciding
## notice and the short toast.

const TRAY_GAP := 10.0
## Padding inside the tray's house plate (clears the corner flourishes).
const TRAY_PAD := 20.0
const TRAY_MAX_COLS := 8
const TRAY_MIN_W := 280.0
const BANNER_MIN_W := 300.0
const BANNER_MAX_W := 380.0
## Narrowest free column beside the board the banner may sit in (F03-25), and its margin to the zones.
const BANNER_SIDE_MIN_W := 170.0
## Below this width the side column is "narrow": the card strip stacks the card above its text and
## shows fewer rules lines, so the panel stays in the free column instead of covering the board.
const BANNER_NARROW_W := 240.0
## Rules lines of the card strip in the narrow side column and in the top-centre fallback.
const SUBJECT_LINES_NARROW := 3
const BANNER_SIDE_MAX_W := 300.0
## (Gilt field: the column is the plates' 270 px, up to the Power zones beside it.)
## Headline size of the panel, and its size in the narrow side column (keeps titles to a few lines).
## Owner (5 Dec 2026): the decision prompt's title is small: Cinzel 15 (13 in the narrow column).
const HEADLINE_PX := 15
const HEADLINE_NARROW_PX := 14
## G04: the headline of an exact-payment (Spirit) choice is a step smaller; with the cost circles
## it is the whole instruction (no status line between them).
const HEADLINE_PAY_PX := 15
const HEADLINE_PAY_NARROW_PX := 14
## Design review #33 (P1): a long title never runs past this many lines; it steps down to
## HEADLINE_MIN_PX first (and only wraps further at that size).
const HEADLINE_MAX_LINES := 3
const HEADLINE_MIN_PX := 12
const BANNER_GAP := 12.0
## Breathing border period (s).
const BANNER_BREATH := 1.4
const OPTION_H := 34
## F05: size of the card image in the input panel, and the most rules-text lines shown there
## (the full text is its tooltip and the right-click inspection).
## The source card's image beside the question (owner, 5 Dec 2026: the card itself, no name, no rules text):
## the compact Gilt field token. E2 (owner, 7 Dec 2026): cards a bit taller, 2:3 (72 x 101.8 before).
const SUBJECT_CARD := Vector2(72, 108)
const SUBJECT_LINES := 6
## The card strip in a short side column (compact): a smaller card and fewer rules lines.
const SUBJECT_CARD_COMPACT := Vector2(56, 84)
const SUBJECT_LINES_COMPACT := 2
## Type-choice buttons (F03): the icon box's left inset and its largest side (the left content
## margin of 42 px holds it with a gap before the label).
const TYPE_ICON_X := 9.0
const TYPE_ICON_MAX := 28.0
## Type-button label size, and the compact label size and left margin (still clears the icon box).
const TYPE_PX := 15
## Gap between Type-grid columns, and the most columns.
const TYPE_GRID_SEP := 10   # design review #37: 10 px between the Type buttons
const TYPE_GRID_MAX_COLS := 3
const TYPE_COMPACT_PX := 13
const TYPE_COMPACT_LEFT := 38
## G03: largest and smallest card of the response strip (attacker -> target, the responding card),
## and the card size in the compact top-strip panel.
const MENTION_CARD_MAX := 56.0
const MENTION_CARD_MIN := 38.0
const MENTION_CARD_TOP := Vector2(36, 54)
## Card width of the strip in a short side column (compact).
const MENTION_CARD_COMPACT := 42.0
## Name size under a strip card, and the smallest it shrinks to so a long word fits.
const MENTION_NAME_PX := 12
const MENTION_NAME_MIN_PX := 9
## Width of the arrow between an attacker and its target in the response strip.
const MENTION_ARROW_W := 22.0
## Option labels that decline a choice: always the last button, below the accepting ones (G03).
const DECLINE_LABELS := ["Pass", "No", "Skip"]
## The start of an option that activates a card ("Activate <card>"). #1 (16 Dec 2026): a Trap's is its choice tile.
const ACTIVATE_LABEL := "Activate"
## F11 / O6 (owner, 7 Dec 2026): a declining answer is a full-width Gilt box on its own line, the
## plain Skip a bigger one (SKIP_H, SKIP_PX) than "Skip for the rest of this turn" (PASS_TURN_H).
const SKIP_H := 40.0
const SKIP_PX := 14
const PASS_TURN_H := 34.0
const PASS_TURN_PX := 15
## O16 (owner, 7 Dec 2026): a multi-pick's Confirm (materials, costs) is a full-width gold banner. Owner, 10 Dec 2026
## ("This transform button and any others like it should be taller, it's too squished"): every gold answer of a prompt
## (Confirm, Transform, Yes, Activate, Sacrifice) takes the height the Trap Activate had (batch 4, 9 Dec 2026).
const CONFIRM_H := 52.0
const CONFIRM_PX := 15
## O19 (owner, 7 Dec 2026): long choices (a card list from a pile, a declared card name, many option
## buttons) sit in the prompt pane and scroll there; the scroll never gets shorter than this.
const SCROLL_MIN_H := 150.0
## O19: the card well's gap and the largest / smallest width of its cards. D3 (owner, 7 Dec 2026; was B22's
## one card wide): the list is WELL_COLS cards wide, the cards sharing the pane's width (WELL_CARD_MAX caps
## them in a wide window; the expand button shows them big in PromptOptionsModal).
const WELL_GAP := 12.0
const WELL_COLS := 2
const WELL_CARD_MAX := 236.0
const WELL_CARD_MIN := 56.0
## D3: the big modal of the list's cards (no class_name: preloaded).
const OptionsModal := preload("res://src/ui/game/prompt_options_modal.gd")
## B21: room (px) kept clear on each side of a well card for its pulsing selection corners and the
## hover grow (the scroll clips anything wider).
const WELL_EDGE := 12.0
## B18 / B22: a hovered well card grows by this factor (WELL_HOVER_S seconds); its details show in the
## right pane. Static under Reduce motion.
const WELL_HOVER_SCALE := 1.035
const WELL_HOVER_S := 0.16
## B22: the list's section header of each source when an effect picks from more than one, in this
## order. A card's zone -> its source key; the opponent's sources are prefixed (THEIR_PREFIX).
const SOURCE_ZONES := {"hand": "Hand", "unit": "Field", "backrow": "Field", "power": "Field", "spent": "Spent",
	"draw": "Draw", "extra": "Extra", "exhaust": "Exhaust"}
const SOURCE_ORDER := ["Hand", "Field", "Spent", "Draw", "Extra", "Exhaust"]
const THEIR_PREFIX := "Opponent's "
const SOURCE_HEAD_PX := 12
## Owner, 16 Dec 2026 (#1: "I don't like how this modal goes over the field ... we could have three traps possible,
## let's make a better choice modal here that can accommodate up to three traps"): the Trap prompt's own layout. It
## always stays in the left column (how many Traps may answer never sends it to the top strip over the board): the
## triggering card as one compact row, a small gold chevron pointing down, one choice tile per responding Trap (its
## card, its name and its effect; the tile itself is the Activate), then the Skips. It replaces B23's cards side by
## side under role captions and B24's separate Activate button.
## The triggering card's width in its row, and in a compact or tight column; its name's size.
const TRIGGER_CARD := 40.0
const TRIGGER_CARD_SMALL := 34.0
const TRIGGER_NAME_PX := 14
## #1: the height of the chevron between the triggering card and the tiles.
const TRAP_CHEVRON_H := 16.0
## #1: a tile's inner padding, the gap between its card and its text, and the gap between two tiles.
const TILE_PAD := Vector2(12, 7)   # 12: the tile cards line up with the triggering card in its well
const TILE_GAP := 10.0
const TILE_SEP := 8
## #1: a tile card's largest and smallest height (its width follows the card's aspect). Tiles shrink to fit the
## column, the card first and their effect lines with it (the full text is the hover peek and right-click inspection).
const TILE_CARD_MAX_H := 108.0
const TILE_CARD_MIN_H := 40.0   # #2 (17 Dec 2026): 5 triggered effects still fit, each its name and one line
## #1: the least and the most height one tile may be given (the most lets a lone Trap's effect read in full).
const TILE_MIN_ROOM := TILE_CARD_MIN_H + 2.0 * TILE_PAD.y
const TILE_MAX_ROOM := 240.0
## #1: a tile's name size (it steps down to TILE_NAME_MIN_PX so its longest word fits; two lines at most), its effect
## text size (a step smaller beside a small card, under TILE_SMALL_CARD_H) and the most effect lines it shows.
const TILE_NAME_PX := 14
const TILE_NAME_MIN_PX := 11
const TILE_EFFECT_PX := 13
const TILE_SMALL_CARD_H := 72.0
const TILE_EFFECT_LINES := 9
## #1: the effect text's line spacing in a tile (a step tighter than the body text's, so a small tile keeps two lines).
const TILE_EFFECT_SPACING := 0
## #1: the panel's height apart from its tiles, guessed before it is first measured (the first share of the column a
## tile gets; _refit_trap then sizes the tiles to the column exactly).
const TRAP_REST_GUESS := 330.0
## B23: the role caption of a responding card in the response strip (no longer shown by the Trap prompt, #1).
const RESPONSE_ROLE := "Your response"
## B23: the cards' entrance (s): each fades and settles from TRAP_INTRO_SCALE, one after the other.
const TRAP_INTRO_S := 0.22
const TRAP_INTRO_STAGGER := 0.09
const TRAP_INTRO_SCALE := 0.9
## Prompt kinds whose options are a vertical list (accept first, decline last) rather than a flow.
const LIST_KINDS := ["trap_response", "confirm", "order", "transform"]
## L23: the Transform prompt's explanation line.
const TRANSFORM_HOW := "Free, no AP. It keeps its zone, stance, statuses and stat changes. Not a Summon."
## Final review #10: the Transform prompt lists its two forms as rows (card, role, name, stats) joined
## by a Transform arrow, instead of two ~40 px thumbnails; hovering them opens TransformCompare. The row
## card's size, its compact (short column) size, the name's start and floor sizes, the arrow's height.
const TRANSFORM_ROW_CARD := Vector2(52, 78)
const TRANSFORM_ROW_CARD_MIN := Vector2(44, 66)
const TRANSFORM_NAME_PX := 15
const TRANSFORM_NAME_MIN_PX := 11
const TRANSFORM_ARROW_H := 20.0
## Stance answers (#34): full-width 44 px plates with the card's own stat badge (the grey-and-gold ATK
## sword-diamond or DEF shield, owner 10 Dec 2026: "not blue/red, just yellow/grey like on the card").
const STANCE_H := 44.0
## G09: gap between a card and the toast about it, the toast pointer's length, its fade-in (s), and
## how long after a command a refusal is still taken to be about that command's card (ms).
const TOAST_GAP := 10.0   # clears the ready badge over a board card
const TOAST_POINTER := 7.0
const TOAST_FADE := 0.12
const STATUS_ANCHOR_MS := 1500
## G03: caption under each card of the response strip, by role.
const ROLE_CAPTIONS := {"attacker": "Attacker", "target": "Target", "summoned": "Summoned",
	"activated": "Activated", "destroyed": "Destroyed", "revealed": "Revealed", "direct": "Direct attack",
	"transform_from": "Now", "transform_to": "Transforms into",   # L23: the Transform prompt
	"response": RESPONSE_ROLE}                                    # B23: my responding Trap

## The host screen this component works on.
var gs: GameScreen
## Banner explaining the pending choice.
var ctx_banner: PanelContainer
## Banner headline.
var banner_title: Label
## #33: the card a title names, on its own line in GOLD_HI under the instruction (hidden otherwise).
var banner_name: Label
## Banner explanatory text.
var banner_sub: RichTextLabel
## The answers that stay under the choice area: a multi-pick's Confirm (O16), a pick's non-card options.
var banner_btns: VBoxContainer
## Row under the buttons holding the Cancel button (L6, owner 2026-11-05: a real Secondary-family
## button as wide as the panel, quieter than the gold answers; it replaced design review #34's link).
var cancel_row: HBoxContainer
## Banner flow of option buttons.
var banner_flow: HFlowContainer
## Grid of a Type choice's buttons (a direct child of the panel body, hidden otherwise). Its column
## count follows the panel width, so every row is even (review F03).
var type_grid: GridContainer
## F08: circles of an exact material cost (shown only for exact-total choices).
var cost_pips: CostPips
## F05: the card the choice is about (image, name and rules text), hidden when there is none.
var subject_box: PanelContainer
var _has_subject := false
## G04: the current choice pays an exact total (the cost circles replace the status line).
var _exact_pay := false
## True while the panel sits in the top strip (the side column cannot hold it): it is then a
## compact bar over the opponent's hand, without the card strip, so it never hides their zones.
var _in_top_strip := false
var subject_card: CardWidget
var subject_name: Label
var subject_text: Label
## G03: the cards a response prompt mentions: what it responds to (attacker -> target, or the card
## summoned / activated / destroyed) and each of my cards that may respond. Hidden otherwise.
var mention_box: PanelContainer
## Row of the cards responded to, and the column of my responding cards.
var mention_row: HBoxContainer
var respond_col: VBoxContainer
var _has_mentions := false
## #1 (owner, 16 Dec 2026): the Trap prompt's choices under the triggering card's well: the chevron, then the column of
## choice tiles (AnswerTile, one per responding Trap). Hidden for any other prompt.
var trap_box: VBoxContainer
var trap_chevron: TrapChevron
var trap_tiles: VBoxContainer
## #1: the height one tile may take, first guessed from the column then measured (_refit_trap), for the prompt and
## column of `_tile_key`.
var _tile_room: float = TILE_MAX_ROOM
var _tile_key: int = 0
## #1: the rooms already given the tiles for `_tile_key` (never tried twice, so the fit cannot swing back and forth).
var _tile_tries: Array = []
## #1: my set Trap on the Field, lit while its tile is hovered (null when none is).
var _lit_trap: CardWidget = null
## #2: the option indices the choice tiles answer (no answer button is made for them).
var _tile_opts: Dictionary = {}
## Final review #10: the Transform prompt's hover comparison of its two forms (beside the panel).
var transform_compare: TransformCompare
## Whether the strip was built for the top strip (one row) or the side column.
var _mentions_top := false
## G03: option buttons of a response, yes / no or ordering prompt, one per row, the declining
## option (Pass, No, Skip) always last, below the accepting ones.
var banner_list: VBoxContainer
## Kept for callers: the old side-by-side Skip pair (O6: each declining answer now has its own line).
var decline_pair: BoxContainer
## F11 / O6: the declining answers (Skip, No, Skip for the rest of this turn), one per line under the
## choice area, never scrolled away. B24 (owner, 7 Dec 2026): a Trap prompt's Activate heads this column,
## directly above Skip (outside the dark card well).
var decline_col: VBoxContainer
## O19: the scrolling choice area of the pane (option buttons, the Type grid, the card well) and its
## column; `_scroll_avail` is the most height the whole pane may take where it stands.
var choice_area: ScrollArea
var choice_col: VBoxContainer
var _scroll_avail: float = 100000.0
## O19: the card well of a choice among cards that are on no board zone or Hand (a pile, a declared
## card name): an engraved well in the pane's choice area (it was a separate box over the board).
var tray: PanelContainer
## Container of the well's cards (a lead spacer, then the card grid).
var tray_box: VBoxContainer
## D3: the big modal of the list's cards while it is open (null / freed when not), and the options the
## list last showed ([{"i", "card"}]).
var options_modal: OptionsModal = null
var _well_opts: Array = []
## B22: what the card list was last built from (the choice and its offered cards); a re-render of the
## same list (a pick in a multi-choice) updates the marks in place, so hover and scroll stay put.
var _tray_key: int = 0
## B23: the Trap prompt whose cards last played their entrance (it plays once per prompt).
var _trap_intro_pid: int = -2
## B18 (owner, 7 Dec 2026): the pane card whose details the right pane shows while it is hovered, and the
## selection and log card it stands in for (restored when the hover ends).
var _peek_w: CardWidget = null
var _peeking := false
var _peek_sel: int = -1
var _peek_log: Dictionary = {}
## Notice that the opponent is responding (WaitNotice, L16).
var wait_chip: Control
## Text of the wait notice (its dots animate: WaitingDots).
var wait_label: Label
## Short toast message over the board.
var toast: Label
## uid -> card view shown only for the current choice (tray cards).
var tray_cards: Dictionary = {}
## Hash of the prompt last rendered (0 forces a re-render).
var prompt_sig: int = 0
## Last log seq checked for toast entries (-1: none yet; set on attach).
var seen_toast_seq: int = -1

var _banner_how: String = ""
## Who must act and that input is needed (the header strip title of the plate).
var banner_tag: Label
var _banner_pid: int = -2
## L1: a new choice this soon after the player's own command is part of that action (no prompt_alert).
const PROMPT_ALERT_QUIET_MS := 1500
var _toast_game: int = -99
## G09: the card of the last command sent and when (a refusal of it shows over that card).
var _sent_uid: int = -1
var _sent_ms: int = 0
## Full actor tag ("BEN · YOUR DECISION"); the narrow panel shows only "YOUR DECISION".
var _tag_full: String = ""
## Prompt + column for which the side column proved too short (the panel then uses the top strip).
var _side_overflow_key: int = 0
## Prompt + column for which the side column needed the compact layout (smaller headline, shorter
## option buttons, fewer rules lines) to fit; tried before giving the column up.
var _compact_key: int = 0
## #16 (owner, 14 Dec 2026: "the prompt for energy dispel is appearing in the middle of the field not on the left"):
## prompt + column for which even the compact layout overran the column: the tight layout (the response's cards at the
## top strip's small size, fewer rules lines) is tried next, so a Trap prompt with a long headline and effect (Energy
## Dispel against a Spell) stays in the left column; only a column too short for that gives way to the top strip.
var _tight_key: int = 0
## #16: true while the side column shows the tight layout.
var _tight := false


func _init(screen: GameScreen) -> void:
	gs = screen


## Builds the context banner and the pile tray (hidden).
func build() -> void:
	# F02-07 / F03-25 context banner: a tall, narrow card with a gold pulse. It sits in the free
	# column beside the board (or the top strip when there is none) so it never covers a target.
	var plate := PromptPlate.new()
	ctx_banner = plate
	ctx_banner.visible = false
	ctx_banner.z_index = UiLayers.BANNER
	ctx_banner.add_to_group(GameHoverController.MODAL_GROUP)   # FB-13: nothing behind it hovers
	gs.add_child(ctx_banner)
	var bcol := plate.body
	banner_tag = plate.title_label
	banner_title = plate.add_headline("", HEADLINE_PX, false, 8.0, true)
	StatusHelp.watch_label(banner_title)
	# Owner (5 Dec 2026): no card name in the prompt; the label stays for callers and is never shown.
	banner_name = Gilt.heading("", HEADLINE_PX, Gilt.GOLD_L, 1.0)
	banner_name.name = "TitleCard"
	banner_name.custom_minimum_size = Vector2(40, 0)
	banner_name.visible = false
	bcol.add_child(banner_name)
	bcol.move_child(banner_name, banner_title.get_index() + 1)
	_build_subject(bcol)
	_build_mentions(bcol)
	banner_sub = RichTextLabel.new()
	banner_sub.bbcode_enabled = true
	banner_sub.fit_content = true
	banner_sub.custom_minimum_size = Vector2(40, 21)
	banner_sub.scroll_active = false
	banner_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	banner_sub.mouse_filter = Control.MOUSE_FILTER_PASS
	StatusHelp.watch_rich(banner_sub)
	banner_sub.add_theme_font_size_override("normal_font_size", 14)
	banner_sub.add_theme_font_size_override("bold_font_size", 14)
	banner_sub.add_theme_font_override("normal_font", Gilt.body_font())
	banner_sub.add_theme_font_override("bold_font", Gilt.body_font(600))
	bcol.add_child(banner_sub)
	cost_pips = CostPips.new()
	cost_pips.visible = false
	bcol.add_child(cost_pips)
	# O19: the choice area scrolls inside the pane when its content is taller than the room left.
	choice_area = ScrollArea.new()
	choice_area.name = "ChoiceArea"
	choice_area.visible = false
	choice_area.mouse_filter = Control.MOUSE_FILTER_PASS
	for f in [choice_area._top, choice_area._bot]:
		f.tint = Color(Gilt.MODAL_FILL, 0.97)
	bcol.add_child(choice_area)
	choice_col = VBoxContainer.new()
	choice_col.name = "ChoiceColumn"
	choice_col.add_theme_constant_override("separation", 6)
	choice_area.set_content(choice_col)
	choice_col.minimum_size_changed.connect(_update_scroll_min)
	banner_flow = HFlowContainer.new()
	banner_flow.add_theme_constant_override("h_separation", 6)
	banner_flow.add_theme_constant_override("v_separation", 6)
	choice_col.add_child(banner_flow)
	type_grid = GridContainer.new()
	type_grid.add_theme_constant_override("h_separation", TYPE_GRID_SEP)
	type_grid.add_theme_constant_override("v_separation", 6)
	type_grid.visible = false
	choice_col.add_child(type_grid)
	banner_list = VBoxContainer.new()
	banner_list.add_theme_constant_override("separation", 6)
	banner_list.visible = false
	choice_col.add_child(banner_list)
	# F02-10 / O19: the card well: cards offered only for this choice; click a card to choose it.
	tray = PanelContainer.new()
	tray.name = "CardWell"
	# A recessed Gilt well: darker than the plate, a faint gold hairline.
	var wsb := StyleBoxFlat.new()
	wsb.bg_color = Color(0.02, 0.016, 0.013, 0.62)
	wsb.border_color = Gilt.LINE_FAINT
	wsb.set_border_width_all(1)
	wsb.set_corner_radius_all(3)
	wsb.anti_aliasing = true
	wsb.content_margin_left = 9
	wsb.content_margin_right = 9
	wsb.content_margin_top = 6
	wsb.content_margin_bottom = 10
	tray.add_theme_stylebox_override("panel", wsb)
	tray.visible = false
	tray.mouse_filter = Control.MOUSE_FILTER_PASS
	tray.add_to_group(GameHoverController.MODAL_GROUP)   # FB-13: nothing behind it hovers
	choice_col.add_child(tray)
	tray_box = VBoxContainer.new()
	tray_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tray_box.add_theme_constant_override("separation", 0)
	tray_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tray.add_child(tray_box)
	plate.expand_button.pressed.connect(open_options)   # D3: the list's cards in a big modal
	banner_btns = VBoxContainer.new()
	banner_btns.name = "AnswerColumn"
	banner_btns.add_theme_constant_override("separation", 6)
	bcol.add_child(banner_btns)
	decline_col = VBoxContainer.new()
	decline_col.name = "DeclineColumn"
	decline_col.add_theme_constant_override("separation", 6)
	decline_col.visible = false
	bcol.add_child(decline_col)
	cancel_row = HBoxContainer.new()
	cancel_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cancel_row.visible = false
	bcol.add_child(cancel_row)
	transform_compare = TransformCompare.new()
	gs.add_child(transform_compare)


## F05: the card-context strip of the input panel: the card on the left, its name and rules
## text beside it. Right-click the card to inspect it in full.
func _build_subject(col: VBoxContainer) -> void:
	# Owner (5 Dec 2026): the source card shows as its image only (the compact Gilt token: art, cost,
	# stats), beside the question; no name and no rules text (the Card Details panel has them).
	subject_box = PanelContainer.new()
	subject_box.name = "SubjectCard"
	subject_box.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	subject_box.visible = false
	subject_box.mouse_filter = Control.MOUSE_FILTER_PASS
	subject_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var h := BoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subject_box.add_child(h)
	subject_card = CardWidget.new().setup(null, "board")
	GameUi.resize_card(subject_card, SUBJECT_CARD)
	subject_card.auto_hover = false
	subject_card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	subject_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	subject_card.right_pressed.connect(func(w): gs.inspect.inspect_widget(w))
	subject_card.mouse_entered.connect(func(): _peek_subject(true))
	subject_card.mouse_exited.connect(func(): _peek_subject(false))
	h.add_child(subject_card)
	CardShadow.attach(subject_card, 10.0, 4.0, Color(0, 0, 0, 0.7))
	# Kept for callers; never shown (owner: no name, no description in the prompt).
	subject_name = Gilt.heading("", 14, Gilt.GOLD_L, 1.0)
	subject_name.visible = false
	h.add_child(subject_name)
	subject_text = Gilt.body("", 13, Gilt.PARCH, true)
	subject_text.visible = false
	h.add_child(subject_text)
	# The lead row: the card at the left, the question beside it.
	lead_row = HBoxContainer.new()
	lead_row.name = "LeadRow"
	lead_row.add_theme_constant_override("separation", 12)
	lead_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(lead_row)
	col.move_child(lead_row, banner_title.get_index())
	banner_title.reparent(lead_row)
	banner_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	banner_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lead_row.add_child(subject_box)
	lead_row.move_child(subject_box, 0)


## The row holding the source card and the question.
var lead_row: HBoxContainer


## Hovering the source card shows it in the Card details panel (B18: as every card of the pane does).
func _peek_subject(on: bool) -> void:
	peek_card(subject_card, on)


## B18 (owner, 7 Dec 2026): hovering a card of the prompt pane (the source card, the Trap prompt's cards,
## the card list) shows it in the right pane's Card details, the tab coming forward as for a hovered
## board card. A pane card outranks the selected card while hovered (the acting card stays selected
## through its own prompt, and would otherwise hold the panel); the selection and any log card come back
## when the hover ends. An open pile list keeps the panel, and a hidden card shows nothing.
func peek_card(w: CardWidget, on: bool) -> void:
	if gs == null or gs.details == null:
		return
	if not on:
		if _peeking and w == _peek_w:
			end_peek()
		return
	if not is_instance_valid(w) or not can_peek(w.view) or gs.details.pile_zone != "":
		return
	if not _peeking:
		_peeking = true
		_peek_sel = gs.selected_uid
		_peek_log = gs.details.log_card
	_peek_w = w
	gs.selected_uid = -1
	gs.details.log_card = w.view.duplicate()
	gs.details.render()


## B18: ends the pane card's peek: the selected card (when still in play) or the log card shows again.
func end_peek() -> void:
	if not _peeking:
		return
	_peeking = false
	_peek_w = null
	if gs.selected_uid == -1 and _peek_sel != -1 and not gs.details.find_card(_peek_sel).is_empty():
		gs.selected_uid = _peek_sel
	gs.details.log_card = _peek_log
	_peek_sel = -1
	_peek_log = {}
	gs.details.render()


## B18: the pane card hovered right now (its details show), or null.
func peeked() -> CardWidget:
	return _peek_w if _peeking and is_instance_valid(_peek_w) else null


## B18: whether a pane card of view `v` shows its details on hover: a card this seat may see.
static func can_peek(v: Dictionary) -> bool:
	return not v.is_empty() and not bool(v.get("hidden", false)) and v.has("name")


## B18: a pane card that was rebuilt under a still pointer (a pick in a multi-choice re-renders the pane)
## takes the peek over, so the right pane keeps showing it; a peek whose card is gone ends.
func _repeek() -> void:
	if not is_instance_valid(gs) or not gs.is_inside_tree() or not ctx_banner.visible:
		return
	if _peeking and is_instance_valid(_peek_w) and _peek_w.is_inside_tree():
		return
	var mouse := ctx_banner.get_global_mouse_position()
	for w in ctx_banner.find_children("*", "CardWidget", true, false):
		var cw := w as CardWidget
		if cw.is_visible_in_tree() and cw.get_global_rect().has_point(mouse) and can_peek(cw.view):
			peek_card(cw, true)
			return
	end_peek()


## F05: the visible card my choice `pd` is about, or {}: the card a placement prompt names (a
## Fusion unit), else the choice's source. Only cards this seat may see are ever used: the source
## is given only when visible (MatchView._add_source) and the name is matched among my own visible
## cards; a Trap response names no card (which face-down card may respond stays hidden).
func subject_for(pd: Dictionary) -> Dictionary:
	if pd.is_empty() or not bool(pd.get("mine", false)) or String(pd.get("kind", "")) in ["trap_response", "transform"] \
			or bool(pd.get("reaction", false)):   # #2: a reaction shows its card on its tile
		return {}
	# G08: a zone choice is about the card it places (e.g. a unit summoned from Spent).
	var placing := gs.details.find_card(int(pd.get("placing_uid", -1)))
	if not placing.is_empty():
		return placing
	var src := gs.details.find_card(int(pd.get("source_uid", -1)))
	var sc: Variant = pd.get("source_card", {})
	if src.is_empty() and sc is Dictionary and (sc as Dictionary).has("uid") and not (sc as Dictionary).get("hidden", false):
		src = sc   # e.g. a resolving Spell, which no pile of the view lists
	var prompt := String(pd.get("prompt", ""))
	if not src.is_empty() and prompt.contains(String(src.get("name", "~"))):
		return src
	# The prompt names another card of mine (the Fusion unit being summoned with a Spell's
	# materials, zone and stance): show that one. Longest name wins ("Dragon" vs "Ultimate Dragon").
	# G03: also a unit or set card on either side of the Field the prompt names ("Move X to which
	# zone?"); hidden cards never match (they carry no name).
	var best := {}
	for p in 2:
		var pv := gs.pv(p)
		var zones := ["extra", "hand", "units", "backrow", "powers"] if p == gs.me() else ["units", "backrow", "powers"]
		for z in zones:
			for c in pv.get(z, []):
				if c == null or c.get("hidden", false):
					continue
				var nm := String(c.get("name", ""))
				if nm != "" and prompt.contains(nm) and nm.length() > String(best.get("name", "")).length():
					best = c
	return best if not best.is_empty() else src


## D11: a card shown in this pane is never drawn face down to its owner. A card this seat may see
## (redaction gives it a name; an opponent's hidden card arrives as {"hidden": true}) is drawn face up,
## so my face-down Traps read as the cards they are; an opponent's hidden card stays hidden.
static func pane_view(c: Dictionary) -> Dictionary:
	if c.is_empty() or bool(c.get("hidden", false)) or not c.has("name"):
		return c
	var v := c.duplicate()
	v["face_up"] = true
	return v


func _render_subject(pd: Dictionary) -> void:
	var c := subject_for(pd)
	_has_subject = not c.is_empty()
	subject_box.visible = _has_subject and not _in_top_strip
	if c.is_empty():
		return
	subject_card.setup(pane_view(c), "board")      # D11: shown face up
	GameUi.resize_card(subject_card, SUBJECT_CARD)
	subject_name.text = String(c.get("name", ""))
	subject_text.text = String(c.get("text", "")).strip_edges()


## G03: the response strip, in the card strip's style: a row of the cards responded to over a
## column of my responding cards.
func _build_mentions(col: VBoxContainer) -> void:
	mention_box = PanelContainer.new()
	# D5 check: the same engraved F3 well as the card strip (#36: 12 px sides, 8 px top / bottom);
	# a flat box with 6 px padding put the YOUR RESPONSE caption 5 px from its rim.
	var sb := UIStyle.inset_style(Color(0.045, 0.035, 0.025, 0.92), 8, 0.2)
	UIStyle.pad(sb, "md", "sm")
	mention_box.add_theme_stylebox_override("panel", sb)
	mention_box.visible = false
	mention_box.mouse_filter = Control.MOUSE_FILTER_PASS
	col.add_child(mention_box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mention_box.add_child(v)
	mention_row = HBoxContainer.new()
	mention_row.alignment = BoxContainer.ALIGNMENT_CENTER
	mention_row.add_theme_constant_override("separation", 4)
	mention_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(mention_row)
	respond_col = VBoxContainer.new()
	respond_col.add_theme_constant_override("separation", 6)
	respond_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(respond_col)
	# #1: the Trap prompt's choices, on the plate under the well: the chevron down to them, then one tile per Trap.
	trap_box = VBoxContainer.new()
	trap_box.name = "TrapChoices"
	trap_box.add_theme_constant_override("separation", 2)
	trap_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trap_box.visible = false
	col.add_child(trap_box)
	trap_chevron = TrapChevron.new()
	trap_chevron.down = true
	trap_chevron.custom_minimum_size = Vector2(0, TRAP_CHEVRON_H)
	trap_box.add_child(trap_chevron)
	trap_tiles = VBoxContainer.new()
	trap_tiles.name = "AnswerTiles"
	trap_tiles.add_theme_constant_override("separation", TILE_SEP)
	trap_tiles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trap_box.add_child(trap_tiles)


## G03: the cards a response prompt `pd` mentions, in reading order: [{"role", "card"}] of what it
## responds to (MatchView.event_cards, already redacted for this seat), then {"role": "response"}
## for each card of mine that may respond (an "Activate" option; its option index is "i"). #2 (owner, 17 Dec 2026):
## also for effects reacting to an event (`reaction`): each triggered effect of an order (its option), or the card
## whose triggered effect asks to be used (a Yes / No: Yes is its option; an optional pick: no option, `passive`, the
## pick is made on the board), with the text it reacts with ("effect"). [] for any other prompt.
static func mentions_for(pd: Dictionary) -> Array:
	if pd.is_empty() or not bool(pd.get("mine", false)):
		return []
	var kind := String(pd.get("kind", ""))
	var reaction := bool(pd.get("reaction", false))
	if not (kind in ["trap_response", "transform"] or reaction):
		return []
	var out: Array = []
	for e in pd.get("mentions", []):
		out.append(e)
	if reaction:
		if kind == "order":
			for o in pd.get("options", []):
				if o.has("card"):
					out.append({"role": "response", "card": o["card"], "label": String(o["label"]), "i": int(o["i"]),
						"effect": String(o.get("effect", ""))})
		elif pd.get("reactor") is Dictionary and not (pd["reactor"] as Dictionary).is_empty():
			var e := {"role": "response", "card": pd["reactor"], "effect": String(pd.get("reactor_effect", ""))}
			for o in pd.get("options", []):
				if kind == "confirm" and not is_decline(String(o.get("label", ""))):
					e["i"] = int(o["i"])          # the Yes
					e["label"] = String(o["label"])
					break
			if not e.has("i"):
				e["passive"] = true               # an optional pick: the target is chosen on the board
			out.append(e)
		return out
	for o in pd.get("options", []):
		if o.has("card") and not is_decline(String(o.get("label", ""))):
			out.append({"role": "response", "card": o["card"], "label": String(o["label"]), "i": int(o["i"])})
	return out


## True for an option that declines the choice (Skip, Skip (no Trap can respond), Skip for the rest
## of this turn, No).
static func is_decline(label: String) -> bool:
	return label in DECLINE_LABELS or label.begins_with("Pass ") or label.begins_with("Skip ")


func _render_mentions(pd: Dictionary) -> void:
	var ms := mentions_for(pd)
	_has_mentions = not ms.is_empty()
	_mentions_top = _in_top_strip
	mention_box.visible = _has_mentions
	GameUi.clear(mention_row)
	GameUi.clear(respond_col)
	GameUi.clear(trap_tiles)
	trap_box.visible = false
	_tile_opts = {}
	if not _has_mentions:
		if transform_compare != null:
			transform_compare.disarm()
		return
	var cause := ms.filter(func(e): return String(e.get("role", "")) != "response")
	var resp := ms.filter(func(e): return String(e.get("role", "")) == "response")
	_arm_transform_compare(pd, cause)
	if String(pd.get("kind", "")) == "transform" and not _in_top_strip:
		# Final review #10: the two forms as readable rows, "Now" over "Transforms into".
		for i in cause.size():
			if i > 0:
				respond_col.add_child(_transform_arrow())
			respond_col.add_child(_transform_row(cause[i]))
		mention_row.visible = false
		respond_col.visible = true
		return
	if String(pd.get("kind", "")) == "trap_response" or bool(pd.get("reaction", false)):
		_render_choices(pd, cause, resp)
		return
	for i in cause.size():
		var e: Dictionary = cause[i]
		if i > 0:
			var arrow := MentionArrow.new()
			arrow.attack = String(e.get("role", "")) in ["target", "direct"]
			if String(e.get("role", "")) == "transform_to":
				arrow.tint = TransformGlyph.COLOR   # L23
			arrow.custom_minimum_size = Vector2(MENTION_ARROW_W, 0)
			arrow.size_flags_vertical = Control.SIZE_FILL
			arrow.tooltip_text = "attacks" if arrow.attack else ""
			mention_row.add_child(arrow)
		mention_row.add_child(_mention_figure(e))
	mention_row.visible = mention_row.get_child_count() > 0
	respond_col.visible = false


## B23: the cause entry a Trap prompt shows as its triggering card: the attacker of an attack, else the
## card summoned, activated or destroyed (the first cause the event lists); {} when there is none.
static func trap_trigger(cause: Array) -> Dictionary:
	for e in cause:
		if not String(e.get("role", "")) in ["target", "direct"]:
			return e
	return {}


## #1 (owner, 16 Dec 2026): the Trap prompt's own layout. The card that set the Traps off (the attacker, or the card
## summoned, activated or destroyed) is one compact row in the well; a small gold chevron points down to one choice tile
## per Trap of mine that may answer, stacked (AnswerTile: its card, name and effect; pressing it is that Trap's
## "Activate <card>"). The Skips follow in the answer column. No role captions, no separate Activate buttons (show,
## don't tell). A response card the prompt names with no option of its own shows as a tile that cannot be pressed.
## #2 (owner, 17 Dec 2026: "any time an effect is reacting to something ... we should use a similar prompt like this"):
## the same layout for effects reacting to an event: the card the event is about (the unit that moved...), then a tile
## per reacting effect (an order: pressing one resolves it next; a lone Yes / No: the tile is the Yes, No below; an
## optional pick: a tile to read, the pick made on the board). A lone reaction to its own card's event (its own
## Summon) shows no trigger row: it would show the same card twice.
func _render_choices(pd: Dictionary, cause: Array, resp: Array) -> void:
	var trig := trap_trigger(cause)
	if resp.size() == 1 and not trig.is_empty() and int((trig.get("card", {}) as Dictionary).get("uid", -1)) != -1 \
			and int((trig.get("card", {}) as Dictionary).get("uid", -1)) == int((resp[0].get("card", {}) as Dictionary).get("uid", -2)):
		trig = {}
	var figs: Array = []
	if not trig.is_empty():
		var row := _trigger_row(trig)
		mention_row.add_child(row)
		figs.append(row)
	mention_row.visible = not trig.is_empty()
	mention_box.visible = mention_row.visible
	respond_col.visible = false
	var answers := resp.filter(func(e): return (e as Dictionary).has("i")).size()
	for e in resp:
		trap_tiles.add_child(_choice_tile(pd, e, answers))
	trap_chevron.visible = mention_row.visible and not resp.is_empty()
	if trap_chevron.visible:
		figs.append(trap_chevron)
	figs.append_array(trap_tiles.get_children())
	trap_box.visible = not resp.is_empty()
	var pid := int(pd.get("id", -1))
	if pid != _trap_intro_pid:
		_trap_intro_pid = pid
		_trap_intro(figs)


## #1: the triggering card's row: the card (hover shows it in Card details, B18; right-click inspects it) and its name
## beside it. An opponent's hidden card stays hidden: its back, named only "Set Spell/Trap" or "Hidden card".
func _trigger_row(e: Dictionary) -> Control:
	var role := String(e.get("role", ""))
	var c: Dictionary = e.get("card", {})
	var row := HBoxContainer.new()
	row.name = "TrapTrigger"
	row.add_theme_constant_override("separation", int(TILE_GAP))
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_meta("role", role)
	var w := CardWidget.new().setup(pane_view(c), "mini")   # D11: my cards face up, a hidden one stays hidden
	w.auto_hover = false
	w.show_tooltip = false
	w.tooltip_text = ""
	w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	w.set_meta("mention", true)
	w.right_pressed.connect(func(cw): gs.inspect.inspect_widget(cw))
	w.mouse_entered.connect(func(): peek_card(w, true))
	w.mouse_exited.connect(func(): peek_card(w, false))
	row.add_child(w)
	CardShadow.attach(w, 8.0, 3.0, Color(0, 0, 0, 0.7))
	var hidden := bool(c.get("hidden", false)) or not c.has("name")
	var nm := ("Set Spell/Trap" if String(c.get("zone", "")) == "backrow" else "Hidden card") if hidden else String(c.get("name", ""))
	var l := Gilt.heading(nm, TRIGGER_NAME_PX, Gilt.GOLD_L, 1.0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD   # between words only
	l.max_lines_visible = 2
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.custom_minimum_size = Vector2(40, 0)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_meta("name", true)
	row.add_child(l)
	return row


## #1 / #2: the choice tile of responding entry `e` (mentions_for) of my prompt `pd`, `answers` entries having an
## option. Its text is the reacting effect's ("effect"), else a Trap's effect (response_effect_text). Pressing it picks
## its option (a Trap's "Activate <card>", a triggered effect to resolve next, the Yes of a reaction); it is Enter's
## main answer when it is the prompt's only main answer (#10: a lone Trap, a lone reaction's Yes). An entry with no
## option is a passive tile (read and peeked, never pressed).
func _choice_tile(pd: Dictionary, e: Dictionary, answers: int) -> AnswerTile:
	var c: Dictionary = e.get("card", {})
	var label := String(e.get("label", ""))
	var text := String(e["effect"]) if e.has("effect") else response_effect_text(c)
	var t := AnswerTile.new(pane_view(c), String(c.get("name", "")), text, label)
	t.inspect.connect(func(): gs.inspect.inspect_widget(t.card))
	t.mouse_entered.connect(_tile_hover.bind(t, c, true))
	t.mouse_exited.connect(_tile_hover.bind(t, c, false))
	if not e.has("i"):
		t.set_passive()
		return t
	var idx := int(e["i"])
	t.set_meta("option", idx)
	t.set_meta("activate", true)
	_tile_opts[idx] = true
	var o := {"label": label, "card": c}
	for x in pd.get("options", []):
		if int(x["i"]) == idx:
			o = x
	if is_main_answer(pd, o, answers, false):
		t.set_meta(MAIN_META, true)   # #10: Enter answers with it
	t.pressed.connect(gs.selection.pick_option.bind(idx))
	return t


## #1: hovering a tile shows its Trap in Card details (B18), lights its set card on the Field and makes it the option
## under the pointer (as an answer button does); leaving undoes all three.
func _tile_hover(t: AnswerTile, c: Dictionary, on: bool) -> void:
	if not is_instance_valid(t):
		return
	peek_card(t.card, on)
	_light_trap(c, on)
	if t.has_meta("option"):
		var idx := int(t.get_meta("option"))
		if on:
			gs.targeting.hover_opt = idx
		elif gs.targeting.hover_opt == idx:
			gs.targeting.hover_opt = -1


## #1: lights (or stops lighting) my set Trap `c` on the Field with a gold glow while its tile is hovered. #2: any
## reacting card of the Field (a unit, a Power) likewise.
func _light_trap(c: Dictionary, on: bool) -> void:
	_unlight_trap()
	var zone := String(c.get("zone", ""))
	if not on or gs == null or gs.board == null or not (zone in ["backrow", "unit", "power"]):
		return
	var it := gs.fx_slot_item(int(c.get("ctl", gs.me())), zone, int(c.get("slot", -1)))
	var w := it.get("widget") as CardWidget
	if w == null or not w.is_visible_in_tree() or int(w.view.get("uid", -1)) != int(c.get("uid", -2)):
		return
	_lit_trap = w
	var tw := UIStyle.restart_tween(w, &"trap_tile_glow_tw")
	tw.tween_property(w, "fx_glow", Color(Gilt.GOLD_HI, 0.9), UIStyle.motion("hover"))


## #1: the lit Field Trap (if any) fades back.
func _unlight_trap() -> void:
	if _lit_trap != null and is_instance_valid(_lit_trap) and _lit_trap.is_inside_tree():
		var tw := UIStyle.restart_tween(_lit_trap, &"trap_tile_glow_tw")
		tw.tween_property(_lit_trap, "fx_glow", Color(Gilt.GOLD_HI, 0.0), UIStyle.motion("hover_out"))
	_lit_trap = null


## B23, adapted for #1: the Trap prompt comes in one part after another (the triggering card, the chevron, each tile), a
## fade with each card settling from TRAP_INTRO_SCALE. Nothing moves under Reduce motion.
func _trap_intro(figs: Array) -> void:
	if UIStyle.reduce_motion:
		return
	for i in figs.size():
		var f := figs[i] as Control
		f.modulate.a = 0.0
		var tw := f.create_tween()
		tw.tween_interval(TRAP_INTRO_STAGGER * i)
		tw.tween_property(f, "modulate:a", 1.0, TRAP_INTRO_S).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		for n in f.find_children("*", "CardWidget", true, false):
			var cw := n as CardWidget
			cw.scale = Vector2.ONE * TRAP_INTRO_SCALE
			var st := cw.create_tween()
			st.tween_interval(TRAP_INTRO_STAGGER * i)
			st.tween_property(cw, "scale", Vector2.ONE, TRAP_INTRO_S + 0.06).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## B23: the effect text of a responding card `c` as the Trap prompt shows it: its rules without the
## Condition (the prompt is that condition met) and without the "On Activation" caption; any other section
## keeps its caption. "" when the card has no effect text.
static func response_effect_text(c: Dictionary) -> String:
	var parts: Array = c.get("text_parts", [])
	var lines := []
	if parts.is_empty():
		for ln in String(c.get("text", "")).split("\n", false):
			var t := String(ln).strip_edges()
			if t.begins_with(MatchView.PART_CONDITION + ":"):
				continue
			lines.append(t.trim_prefix(MatchView.PART_ACTIVATION + ":").strip_edges())
	else:
		for p in parts:
			var k := String(p.get("k", ""))
			var t := String(p.get("t", "")).strip_edges()
			if k == MatchView.PART_CONDITION or t == "":
				continue
			lines.append(t if k == MatchView.PART_ACTIVATION else "%s: %s" % [k, t])
	return "\n".join(lines).strip_edges()


## A card of the response strip with its role and name beneath (a direct attack is a plain token
## for the defending player). Right-click a visible card to inspect it. `peek` (B18, the Trap prompt's
## cards): hovering the card shows it in the right pane instead of a tooltip.
func _mention_figure(e: Dictionary, peek: bool = false) -> Control:
	var role := String(e.get("role", ""))
	var fig := VBoxContainer.new()
	fig.add_theme_constant_override("separation", 1)
	fig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fig.set_meta("role", role)
	var c: Dictionary = e.get("card", {})
	var nm := ""
	if role == "direct":
		var tok := DirectToken.new()
		var p := int(e.get("p", gs.me()))
		tok.who = "YOU" if p == gs.me() else String(gs.pv(p).get("name", "")).to_upper()
		tok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		tok.tooltip_text = "A direct attack on %s" % ("you" if p == gs.me() else String(gs.pv(p).get("name", "")))
		fig.add_child(tok)
		nm = "Direct attack"
	else:
		var w := CardWidget.new().setup(pane_view(c), "mini")
		w.auto_hover = false
		w.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		w.set_meta("mention", true)
		if role == "response":
			w.set_meta("response", true)
		w.right_pressed.connect(func(cw): gs.inspect.inspect_widget(cw))
		if role in ["transform_from", "transform_to"]:
			# Final review #10: the forms open their inspector on a click too; the hover comparison
			# (TransformCompare) replaces the tooltip.
			w.pressed.connect(func(cw): gs.inspect.inspect_widget(cw))
			w.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			w.show_tooltip = false
		var hidden := bool(c.get("hidden", false)) or not c.has("name")
		nm = ("Set Spell/Trap" if String(c.get("zone", "")) == "backrow" else "Hidden card") if hidden else String(c.get("name", ""))
		if peek:
			# B18: the right pane shows the card while it is hovered (no tooltip).
			w.show_tooltip = false
			w.tooltip_text = ""
			w.mouse_entered.connect(func(): peek_card(w, true))
			w.mouse_exited.connect(func(): peek_card(w, false))
			CardShadow.attach(w, 10.0, 4.0, Color(0, 0, 0, 0.7))
		else:
			# D11: the card's effect (the rich tooltip), headed by its role; a hidden card names only its role.
			w.tooltip_text = ("%s: %s" % [ROLE_CAPTIONS.get(role, role.capitalize()), nm]) if hidden \
				else "%s\n%s" % [ROLE_CAPTIONS.get(role, role.capitalize()), CardWidget.tooltip_for(c)]
		fig.add_child(w)
	if peek:
		var gap := Control.new()   # B23: a little air between the card and its caption
		gap.custom_minimum_size = Vector2(0, 5)
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fig.add_child(gap)
	var cap := "TARGET" if role == "direct" else String(ROLE_CAPTIONS.get(role, role.capitalize())).to_upper()
	# B23: the Trap prompt's captions in the Gilt eyebrow (the pane's own "YOUR DECISION" face), my Trap's in
	# gold. Only one label is ever made (a replaced one would be left unparented).
	var role_l: Label = Gilt.eyebrow(cap, 11, Gilt.GOLD if role == "response" else Gilt.MUTED, 2.0) if peek \
		else UIStyle.label(cap, 10, UIStyle.MUTED)
	role_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	role_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	role_l.set_meta("role_caption", true)
	fig.add_child(role_l)
	# The name wraps onto a second line before it is cut (the full name is its tooltip).
	var name_l: Label = Gilt.heading(nm, MENTION_NAME_PX + 1, Gilt.GOLD_L, 1.0) if peek \
		else UIStyle.label(nm, MENTION_NAME_PX, UIStyle.GOLD_HI, true, true)
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD     # between words only ("Radablast" never splits)
	name_l.set_meta("name", true)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.max_lines_visible = 2
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.tooltip_text = nm
	name_l.mouse_filter = Control.MOUSE_FILTER_PASS
	fig.add_child(name_l)
	return fig


## Final review #10: arms the hover comparison for a Transform prompt `pd` (its "Now" and "Transforms
## into" cards from `cause`), or disarms it for any other prompt.
func _arm_transform_compare(pd: Dictionary, cause: Array) -> void:
	if transform_compare == null:
		return
	var from := {}
	var to := {}
	for e in cause:
		match String(e.get("role", "")):
			"transform_from": from = e.get("card", {})
			"transform_to": to = e.get("card", {})
	if String(pd.get("kind", "")) != "transform" or from.is_empty() or to.is_empty():
		transform_compare.disarm()
		return
	transform_compare.arm(pane_view(from), pane_view(to), mention_box, ctx_banner)


## Final review #10: one form of the Transform prompt: its card (click or right-click to inspect it,
## hover to compare both forms large), its role ("Now" / "Transforms into"), its name and its stats.
func _transform_row(e: Dictionary) -> Control:
	var role := String(e.get("role", ""))
	var c: Dictionary = e.get("card", {})
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_meta("transform_row", role)
	var w := CardWidget.new().setup(pane_view(c), "mini")
	w.auto_hover = false
	w.show_tooltip = false   # TransformCompare shows both forms large on hover
	w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	w.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	w.set_meta("mention", true)
	w.pressed.connect(func(cw): gs.inspect.inspect_widget(cw))
	w.right_pressed.connect(func(cw): gs.inspect.inspect_widget(cw))
	w.mouse_entered.connect(_transform_glow.bind(w, true))
	w.mouse_exited.connect(_transform_glow.bind(w, false))
	row.add_child(w)
	GameUi.resize_card(w, TRANSFORM_ROW_CARD)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(v)
	var to := role == "transform_to"
	var cap := UIStyle.label(String(ROLE_CAPTIONS.get(role, role.capitalize())).to_upper(), 11,
		TransformGlyph.COLOR if to else UIStyle.MUTED)
	cap.add_theme_font_override("font", UIStyle.font_bold())
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(cap)
	var nm := String(c.get("name", ""))
	var name_l := UIStyle.label(nm, TRANSFORM_NAME_PX, UIStyle.GOLD_HI, true, true)
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD
	name_l.max_lines_visible = 2
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.tooltip_text = nm
	name_l.mouse_filter = Control.MOUSE_FILTER_PASS
	name_l.set_meta("ename", true)
	v.add_child(name_l)
	var st := UIStyle.label(transform_stats(c), 13, UIStyle.TEXT, true)
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st.set_meta("estats", true)
	v.add_child(st)
	return row


## Final review #10: the stats line of a Transform form: "ATK 8 · DEF 4" for a unit (its current
## values), else its kind line.
static func transform_stats(c: Dictionary) -> String:
	if c.has("atk") and c.has("def"):
		return "ATK %d · DEF %d" % [int(c["atk"]), int(c["def"])]
	return StatusHelp.tip_kind_line(c)


## The Transform arrow between the prompt's two rows, under the cards' centres.
func _transform_arrow() -> Control:
	var a := TransformCompare.TransformArrow.new()
	a.down = true
	a.custom_minimum_size = Vector2(TRANSFORM_ROW_CARD.x, TRANSFORM_ARROW_H)
	a.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	a.set_meta("transform_arrow", true)
	return a


## The hover glow of a Transform row's card (the inspector preview's look, TransformPreview._hover).
func _transform_glow(w: CardWidget, on: bool) -> void:
	if not is_instance_valid(w):
		return
	var tw := UIStyle.restart_tween(w, &"transform_glow_tw")
	tw.tween_property(w, "fx_glow", Color(TransformGlyph.COLOR, 0.85 if on else 0.0), UIStyle.motion("hover" if on else "hover_out"))


## G03: sizes the response strip for a panel `w` wide. The figures share the row (each card no
## larger than MENTION_CARD_MAX, the names wrapping in the figure's share); `compact` (a short side
## column) and the top strip use smaller cards. #1: a Trap prompt is laid out by _fit_trap.
func _fit_mentions(w: float, compact: bool = false) -> void:
	if mention_box == null or not _has_mentions:
		return
	if _tile_layout():
		_fit_trap(w, compact)
		return
	var content := w - (ctx_banner as HousePanel).chrome_size().x - 12.0
	var figs := mention_row.get_children().filter(func(n): return n.has_meta("role"))
	var arrows := mention_row.get_children().filter(func(n): return n is MentionArrow).size()
	var divs := mention_row.get_children().filter(func(n): return n.has_meta("divider")).size()
	var share := content
	if not figs.is_empty():
		share = floorf((content - arrows * (MENTION_ARROW_W + 4.0) - divs * 5.0) / figs.size()) - 4.0
	var top_c := MENTION_CARD_TOP.x if _in_top_strip else (MENTION_CARD_COMPACT if compact else MENTION_CARD_MAX)
	if _tight and not _in_top_strip:
		top_c = MENTION_CARD_TOP.x   # #16: the tight side layout
	var cw := clampf(share - 8.0, MENTION_CARD_MIN, top_c)
	var sz := Vector2(cw, roundf(cw / GiltCardFace.ASPECT))
	for a in mention_row.get_children():
		if a is MentionArrow:
			(a as MentionArrow).card_h = sz.y
			(a as Control).queue_redraw()
	for f in figs:
		var fw := maxf(sz.x + 8.0, share)
		(f as Control).custom_minimum_size.x = fw
		for n in (f as Node).get_children():
			if n is CardWidget:
				GameUi.resize_card(n, sz)
			elif n is DirectToken:
				(n as Control).custom_minimum_size = sz
			elif n is Label and n.has_meta("name"):
				_fit_name(n as Label, fw, MENTION_NAME_PX)
	var esz := TRANSFORM_ROW_CARD_MIN if compact else TRANSFORM_ROW_CARD
	for row in respond_col.get_children():
		if row.has_meta("transform_arrow"):
			(row as Control).custom_minimum_size = Vector2(esz.x, TRANSFORM_ARROW_H * (0.7 if compact else 1.0))
			continue
		if row.has_meta("transform_row"):
			for n in (row as Node).get_children():
				if n is CardWidget:
					GameUi.resize_card(n, esz)
				elif n is VBoxContainer:
					for l in (n as Node).get_children():
						if l.has_meta("ename"):
							_fit_name(l as Label, content - esz.x - 10.0, TRANSFORM_NAME_PX, TRANSFORM_NAME_MIN_PX)


## #1 / #2: true while the pane shows the choice-tile layout (the trigger row and the tiles): a Trap prompt, or
## effects reacting to an event.
func _tile_layout() -> bool:
	if not _has_mentions or trap_box == null:
		return false
	var pd := gs.pending()
	return String(pd.get("kind", "")) == "trap_response" or bool(pd.get("reaction", false))


## #1: sizes the Trap prompt for a panel `w` wide: the triggering card's row (a smaller card when the column is compact
## or tight, or in the top strip), then each tile in the room `_tile_room` gives it (the least room in the top strip).
func _fit_trap(w: float, compact: bool) -> void:
	var content := w - (ctx_banner as HousePanel).chrome_size().x
	var sb := mention_box.get_theme_stylebox("panel")
	var row_w := content - sb.get_margin(SIDE_LEFT) - sb.get_margin(SIDE_RIGHT)
	var tc := TRIGGER_CARD_SMALL if compact or _tight or _in_top_strip else TRIGGER_CARD
	for row in mention_row.get_children():
		for n in (row as Node).get_children():
			if n is CardWidget:
				GameUi.resize_card(n, Vector2(tc, roundf(tc / GiltCardFace.ASPECT)))
			elif n is Label and n.has_meta("name"):
				_fit_name(n as Label, row_w - tc - TILE_GAP, TRIGGER_NAME_PX, TILE_NAME_MIN_PX)
	var room := TILE_MIN_ROOM if _in_top_strip else _tile_room
	for t in trap_tiles.get_children():
		(t as AnswerTile).fit(content, room)


## #1: the first share of the column (`col_h` px tall) each of the Trap prompt's tiles gets, before the panel is measured.
func _tile_room_guess(col_h: float) -> float:
	var n := maxi(1, trap_tiles.get_child_count())
	return clampf(floorf((col_h - TRAP_REST_GUESS - (n - 1) * TILE_SEP) / n), TILE_MIN_ROOM, TILE_MAX_ROOM)


## #1: once the side-column panel has settled, gives each tile of the Trap prompt (shown for `key`) the share of the
## column the rest of the panel leaves it, down to `bottom`: the tiles shrink until three Traps fit, or grow back to
## show more. Returns true when the share changed (the panel is then laid out again).
func _refit_trap(key: int, bottom: float) -> bool:
	if key != _tile_key or _in_top_strip or not _tile_layout():
		return false
	var n := trap_tiles.get_child_count()
	if n == 0:
		return false
	# Measured from minimum sizes (the containers' own sizes lag while the panel settles).
	var tiles_h := (n - 1) * TILE_SEP
	for t in trap_tiles.get_children():
		tiles_h += (t as Control).custom_minimum_size.y
	var rest := ctx_banner.get_combined_minimum_size().y - tiles_h
	var room := clampf(floorf((bottom - ctx_banner.position.y - rest - (n - 1) * TILE_SEP) / n), TILE_MIN_ROOM, TILE_MAX_ROOM)
	if absf(room - _tile_room) < 1.0 or room in _tile_tries:
		return false
	_tile_room = room
	_tile_tries.append(room)
	return true


## B23: the small gold chevron between the Trap prompt's triggering card and my Trap, on the cards'
## middle. It breathes and nudges toward my Trap (still under Reduce motion). #1: `down`, it points down from the
## triggering card to the choice tiles, between two faint gold hairlines.
class TrapChevron extends Control:
	## Height of the cards beside it (the chevron sits on their middle, above the captions).
	var card_h := 0.0
	## #1: points down (the Trap prompt's tiles are under the triggering card).
	var down := false
	const PERIOD_MS := 1500.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_meta("chevron", true)

	func _ready() -> void:
		set_process(not UIStyle.reduce_motion)

	func _process(_d: float) -> void:
		if is_visible_in_tree():
			queue_redraw()

	## 0..1 phase of the breath now (0 under Reduce motion).
	func phase() -> float:
		if UIStyle.reduce_motion:
			return 0.0
		return 0.5 - 0.5 * cos(float(Time.get_ticks_msec()) / PERIOD_MS * TAU)

	func _draw() -> void:
		var t := phase()
		var h := 7.0
		var pts: PackedVector2Array
		if down:
			var cx := size.x / 2.0
			var y := size.y / 2.0 - 2.0 + 2.0 * t
			pts = PackedVector2Array([Vector2(cx - h, y - h * 0.5), Vector2(cx, y + h * 0.5), Vector2(cx + h, y - h * 0.5)])
			var ly := size.y / 2.0 - 1.0
			var gold := Color(Gilt.GOLD, 0.4)
			GiltDraw.hline(self, Vector2(size.x * 0.12, ly), Vector2(cx - 16.0, ly), Color(gold, 0.0), gold)
			GiltDraw.hline(self, Vector2(cx + 16.0, ly), Vector2(size.x * 0.88, ly), gold, Color(gold, 0.0))
		else:
			var y := card_h / 2.0 if card_h > 0.0 else size.y * 0.4
			var cx := size.x / 2.0 - 2.0 + 2.5 * t
			pts = PackedVector2Array([Vector2(cx - h * 0.55, y - h), Vector2(cx + h * 0.55, y), Vector2(cx - h * 0.55, y + h)])
		# A soft gold glow under the line, then the line itself.
		draw_polyline(pts, Color(Gilt.GOLD, 0.16 + 0.14 * t), 6.0, true)
		draw_polyline(pts, Color(Gilt.GOLD_HI, 0.7 + 0.3 * t), 2.0, true)


## #1 (owner, 16 Dec 2026): one Trap of mine that may answer, as a framed Gilt choice tile: its card on the left, its
## name and effect text on the right (clipped to the tile; the full text is the hover peek and the right-click
## inspection). The tile is that Trap's Activate: a Button (the game's click is wired to it like any button; pressing it
## picks the Trap's option), with a pointing hand and a gold frame that warms and glows on hover over GiltButton's
## ease. Nothing inside it takes the mouse: hovering anywhere on it peeks its card, a right click anywhere inspects it.
class AnswerTile extends Button:
	## A right click on the tile: inspect its card.
	signal inspect
	var card: CardWidget
	var name_label: Label
	var effect_label: Label
	var _text_col: VBoxContainer
	## 0 at rest .. 1 hovered (eased), and whether it is held down.
	var _k := 0.0
	var _down := false
	var _tw: Tween
	## #2: a tile to read, never pressed (an optional pick's reacting card: the pick is made on the board).
	var passive := false

	## A tile for the card `view` (shown face up) named `card_name` with effect `effect`; `option_label` is its option's
	## label ("Activate <card>"), the tile's accessible name.
	func _init(view: Dictionary, card_name: String, effect: String, option_label: String = "") -> void:
		name = "AnswerTile"
		text = ""
		tooltip_text = ""
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for k in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			add_theme_stylebox_override(k, StyleBoxEmpty.new())
		set_meta("trap_tile", true)
		if option_label != "" and has_method("set_accessibility_name"):
			call("set_accessibility_name", option_label)   # Godot 4.5+ screen readers (no visible text on the tile)
		var body := HBoxContainer.new()
		body.name = "TileBody"
		body.anchor_right = 1.0
		body.anchor_bottom = 1.0
		body.offset_left = GamePromptBanner.TILE_PAD.x
		body.offset_right = -GamePromptBanner.TILE_PAD.x
		body.offset_top = GamePromptBanner.TILE_PAD.y
		body.offset_bottom = -GamePromptBanner.TILE_PAD.y
		body.add_theme_constant_override("separation", int(GamePromptBanner.TILE_GAP))
		add_child(body)
		card = CardWidget.new().setup(view, "mini")
		card.auto_hover = false
		card.show_tooltip = false
		card.tooltip_text = ""
		card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		card.set_meta("mention", true)
		card.set_meta("response", true)
		body.add_child(card)
		CardShadow.attach(card, 8.0, 3.0, Color(0, 0, 0, 0.7))
		_text_col = VBoxContainer.new()
		_text_col.add_theme_constant_override("separation", 2)
		_text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_text_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		body.add_child(_text_col)
		name_label = Gilt.heading(card_name, GamePromptBanner.TILE_NAME_PX, Gilt.GOLD_L, 1.0)
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD   # between words only
		name_label.max_lines_visible = 2
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_label.custom_minimum_size = Vector2(40, 0)
		name_label.set_meta("name", true)
		_text_col.add_child(name_label)
		effect_label = Gilt.body(effect, GamePromptBanner.TILE_EFFECT_PX, Gilt.PARCH, true)
		effect_label.add_theme_constant_override("line_spacing", GamePromptBanner.TILE_EFFECT_SPACING)
		effect_label.custom_minimum_size = Vector2(40, 0)
		effect_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		effect_label.set_meta("effect_text", true)
		effect_label.visible = effect != ""
		_text_col.add_child(effect_label)
		GameUi.ignore_mouse(body)
		mouse_entered.connect(_hover.bind(true))
		mouse_exited.connect(_hover.bind(false))
		button_down.connect(func(): _down = true; queue_redraw())
		button_up.connect(func(): _down = false; queue_redraw())
		gui_input.connect(_on_gui_input)

	## Lays the tile out `w` wide in at most `room` px of height: the card as tall as the room allows
	## (TILE_CARD_MIN_H .. TILE_CARD_MAX_H), the name on two lines at most, then as many effect lines as fit beside the
	## card (or in the room, when it is taller than the card). Returns the tile's height.
	func fit(w: float, room: float) -> float:
		var inner := floorf(room - 2.0 * GamePromptBanner.TILE_PAD.y)
		var ch := clampf(inner, GamePromptBanner.TILE_CARD_MIN_H, GamePromptBanner.TILE_CARD_MAX_H)
		var cw := floorf(ch * GiltCardFace.ASPECT)
		if roundf(cw / GiltCardFace.ASPECT) > ch:
			cw -= 1.0                                # the card never outgrows the room
		ch = roundf(cw / GiltCardFace.ASPECT)
		GameUi.resize_card(card, Vector2(cw, ch))
		var tw := maxf(40.0, w - 2.0 * GamePromptBanner.TILE_PAD.x - cw - GamePromptBanner.TILE_GAP)
		var small := ch < GamePromptBanner.TILE_SMALL_CARD_H
		GamePromptBanner._fit_name(name_label, tw, GamePromptBanner.TILE_NAME_PX - (1 if small else 0), GamePromptBanner.TILE_NAME_MIN_PX)
		# Two name lines only when the card leaves room for them and a line of effect text.
		var name_lines := 2 if inner >= 2.0 * line_h(name_label) + line_h(effect_label) else 1
		name_lines = mini(name_lines, wrapped_lines(name_label, tw))
		name_label.max_lines_visible = name_lines
		var name_h := name_lines * line_h(name_label)
		effect_label.add_theme_font_size_override("font_size", GamePromptBanner.TILE_EFFECT_PX - (1 if small else 0))
		var sep := float(_text_col.get_theme_constant("separation"))
		var lh := line_h(effect_label)
		var lines := 0
		if effect_label.text != "":
			lines = floori((maxf(inner, ch) - name_h - sep) / lh)
			lines = clampi(mini(lines, wrapped_lines(effect_label, tw)), 0, GamePromptBanner.TILE_EFFECT_LINES)
		effect_label.max_lines_visible = maxi(lines, 1)
		effect_label.visible = lines > 0
		var text_h := name_h + (sep + lines * lh if lines > 0 else 0.0)
		var h := ceilf(maxf(ch, text_h) + 2.0 * GamePromptBanner.TILE_PAD.y)
		custom_minimum_size = Vector2(0, h)
		return h

	## The height of one line of label `l` at its font size (with the label's line spacing).
	static func line_h(l: Label) -> float:
		var px := l.get_theme_font_size("font_size")
		return l.get_theme_font("font").get_height(px) + float(l.get_theme_constant("line_spacing"))

	## How many lines label `l`'s text wraps to at width `w` (between words, as the label wraps it).
	static func wrapped_lines(l: Label, w: float) -> int:
		var f := l.get_theme_font("font")
		var px := l.get_theme_font_size("font_size")
		var brk := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		var sz := f.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, w, px, -1, brk)
		return maxi(1, roundi(sz.y / maxf(1.0, f.get_height(px))))

	## #2: makes this a passive tile: no pointing hand, no click or hover sound, no hover glow (still peeked on hover and
	## inspected on a right click).
	func set_passive() -> void:
		passive = true
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		button_mask = 0
		set_meta(Sfx.BUTTON_META, "none")
		set_meta(Sfx.HOVER_META, "none")
		queue_redraw()

	func _hover(on: bool) -> void:
		if passive:
			return
		if not on:
			_down = false
		if _tw != null and _tw.is_valid():
			_tw.kill()
		if not is_inside_tree():
			_k = 1.0 if on else 0.0
			queue_redraw()
			return
		_tw = create_tween()
		_tw.tween_method(_set_k, _k, 1.0 if on else 0.0, UIStyle.dur(GiltButton.HOVER_IN if on else GiltButton.HOVER_OUT)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	func _set_k(v: float) -> void:
		_k = v
		queue_redraw()

	## 0 at rest .. 1 hovered (the eased hover state the tile draws).
	func hover_k() -> float:
		return _k

	func _on_gui_input(ev: InputEvent) -> void:
		var mb := ev as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			inspect.emit()
			accept_event()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var a := 0.5 if disabled else 1.0
		var k := 0.0 if disabled or passive else _k
		if k > 0.0:
			GiltDraw.shadow(self, r, Color(Gilt.GOLD, 0.3 * k), 14.0, 0.0, 4.0)
		GiltDraw.box(self, r, Color(0.051, 0.043, 0.039, 0.92), Color.TRANSPARENT, 3.0)
		# The gold wash of the Gilt boxes, left to right, deeper on hover and while held.
		var a0 := (0.0 if passive else 0.06 + 0.12 * k + (0.06 if _down else 0.0)) * a
		var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		var c0 := Color(Gilt.GOLD, a0)
		var c1 := Color(Gilt.GOLD, 0.015 * a)
		draw_polygon(pts, PackedColorArray([c0, c1, c1, c0]))
		GiltDraw.box(self, r.grow(-3.0), Color.TRANSPARENT, Color(Gilt.LINE_FAINT, Gilt.LINE_FAINT.a * a), 2.0)
		if passive:
			# #2: a tile to read: the plain Gilt line, no gold frame or ornament (nothing to press).
			GiltDraw.box(self, r, Color.TRANSPARENT, Gilt.LINE, 3.0)
			return
		GiltDraw.box(self, r, Color.TRANSPARENT, Color(Gilt.GOLD, 0.5 * a).lerp(Color(Gilt.GOLD_HI, 1.0), k), 3.0)
		# The frame's ornament: a gold diamond on the middle of its right edge, brightening on hover.
		GiltDraw.diamond(self, Vector2(r.end.x, r.size.y / 2.0), 9.0, -1.0, (0.6 + 0.4 * k) * a)


## A strip name in the largest size (MENTION_NAME_PX down to MENTION_NAME_MIN_PX) at which its
## longest word fits the figure width `w`, so a name wraps between words instead of being cut.
static func _fit_name(l: Label, w: float, start_px: int = MENTION_NAME_PX, min_px: int = MENTION_NAME_MIN_PX) -> void:
	var font := l.get_theme_font("font")
	var px := start_px
	var longest := 0.0
	while px > min_px:
		longest = 0.0
		for word in l.text.split(" ", false):
			longest = maxf(longest, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
		if longest <= w - 2.0:
			break
		px -= 1
	l.add_theme_font_size_override("font_size", px)


## The arrow from an attacker to its target in the response strip (hostile red, like the board's
## attack arrow); between other cards a plain bronze chevron.
class MentionArrow extends Control:
	var attack := true
	## Height of the cards beside it (the arrow sits on their middle, above the captions).
	var card_h := 0.0
	## L23: the arrow's colour when set (alpha > 0), e.g. the Transform colour between the two forms.
	var tint := Color(0, 0, 0, 0)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _draw() -> void:
		var col := GameTargeting.HOSTILE_COLOR if attack else Color(UIStyle.BRONZE, 0.9)
		if tint.a > 0.0:
			col = tint
		var y := card_h / 2.0 if card_h > 0.0 else size.y * 0.38
		var x0 := 2.0
		var x1 := size.x - 2.0
		draw_line(Vector2(x0, y), Vector2(x1 - 6.0, y), col, 3.0, true)
		draw_colored_polygon(PackedVector2Array([Vector2(x1, y), Vector2(x1 - 9.0, y - 6.0), Vector2(x1 - 9.0, y + 6.0)]), col)


## The defending player of a direct attack, in the strip in place of a target card.
class DirectToken extends Control:
	var who := "YOU"

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var sb := UIStyle.flat(Color(0.12, 0.05, 0.04, 0.95), GameTargeting.HOSTILE_COLOR, 2, 6)
		draw_style_box(sb, r)
		var f := UIStyle.font_display(600)
		var fs := 12 if size.x >= 44.0 else 10
		var tw := f.get_string_size(who, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
		var txt := who if tw <= size.x - 6.0 else "YOU"
		draw_string(f, Vector2(3.0, size.y / 2.0 + fs * 0.35), txt, HORIZONTAL_ALIGNMENT_CENTER, size.x - 6.0, fs, UIStyle.TEXT)


## Builds the opponent-is-deciding notice and the toast (hidden).
func build_notices() -> void:
	# Opponent-is-deciding notice (user feedback: otherwise the game looks stuck). L16: it appears in
	# the middle of the board, then settles under the opponent's plate. Click-through.
	var wn := WaitNotice.new()
	wn.anchors = wait_anchors
	wn.wanted = wait_wanted
	wait_chip = wn
	wait_label = wn.label
	gs.add_child(wait_chip)
	var tl := ToastLabel.new()
	tl.follow = place_toast
	toast = tl
	toast.add_theme_color_override("font_color", UIStyle.BAD)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	toast.add_theme_constant_override("outline_size", 4)
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tsb := UIStyle.flat(Color(0.06, 0.05, 0.045, 0.94), Color(UIStyle.GOLD, 0.7), 1, 8)
	tsb.content_margin_left = 14
	tsb.content_margin_right = 14
	tsb.content_margin_top = 6
	tsb.content_margin_bottom = 6
	toast.add_theme_stylebox_override("normal", tsb)
	toast.add_theme_font_size_override("font_size", 17)
	toast.z_index = UiLayers.TOAST
	toast.autowrap_mode = TextServer.AUTOWRAP_OFF
	toast.visible = false
	gs.add_child(toast)


## The choice banner and the pile tray follow the pending choice (rebuilt only when it changes).
func render() -> void:
	var view := gs.view
	var mv := gs.mv
	var pd := gs.pending()
	var sig := hash([view.get("stage", ""), view.get("net", {}), pd, mv.get("active", -1), mv.get("winner", -1), mv.get("resolving", false),
		gs.multi, view.get("deck_ready", []), view.get("you", 0)])
	if sig == prompt_sig:
		return
	# F04: a Fusion started from the Extra Deck list answers its "which Fusion unit" prompt
	# with the unit the player chose there; the banner then shows the next step instead.
	if gs.details.consume_fusion_intent():
		return
	prompt_sig = sig
	gs.targeting.hover_opt = -1
	var was_peek := _peeking
	_render_banner()
	_render_tray()
	if not ctx_banner.visible:
		end_peek()              # B18: the choice is over; the right pane shows what it did before
	elif was_peek:
		_repeek.call_deferred()  # B18: a rebuilt card under the still pointer keeps the right pane


func _multi_status(pd: Dictionary) -> String:
	var ep := exact_payment(pd, gs.multi)
	if not ep.is_empty():
		return exact_status(ep)
	var total_txt := ""
	if pd.get("min_total", 0) > 0:
		var total := 0
		for i in gs.multi:
			# The option's `value` is the material's current (modified) cost, as the authority counts it.
			var o: Dictionary = pd["options"][i]
			total += maxi(int(o.get("value", o.get("card", {}).get("cost", 0))), 0)
		total_txt = "  ·  cost total %d / %s%d" % [total, "exactly " if pd.get("total_exact", false) else "", pd["min_total"]]
	var rng := "%d" % pd["min"] if pd["min"] == pd["max"] else "%d–%d" % [pd["min"], pd["max"]]
	return "Selected %d of %s%s" % [gs.multi.size(), rng, total_txt]


## F08: the exact-total payment of a material choice for picks `picks`:
## {"need", "paid", "remaining", "costs"} (costs: each pick's current cost, in pick order), or {}
## when the choice has no exact total. Values are the authority's current modified costs.
static func exact_payment(pd: Dictionary, picks: Array) -> Dictionary:
	if pd.is_empty() or not bool(pd.get("total_exact", false)) or not pd.has("total_required"):
		return {}
	var need := int(pd["total_required"])
	var costs := []
	for i in picks:
		costs.append(option_value(pd, int(i)))
	var paid := 0
	for v in costs:
		paid += int(v)
	return {"need": need, "paid": paid, "remaining": need - paid, "costs": costs}


## Current cost an option pays (its `value`, else its card's cost; never below 0).
static func option_value(pd: Dictionary, i: int) -> int:
	for o in pd.get("options", []):
		if int(o["i"]) == i:
			return maxi(int(o.get("value", o.get("card", {}).get("cost", 0))), 0)
	return 0


## F08: whether option `o` is offered at all in an exact-total choice: its cost must be above 0
## and no more than the whole total (other choices offer every option).
static func payable_option(pd: Dictionary, o: Dictionary) -> bool:
	var ep := exact_payment(pd, [])
	if ep.is_empty():
		return true
	var v := option_value(pd, int(o["i"]))
	return v > 0 and v <= int(ep["need"])


## F08: true when adding option `i` to `picks` would pay more than the exact total. A picked
## option never overpays (it can always be deselected).
static func would_overpay(pd: Dictionary, picks: Array, i: int) -> bool:
	if i in picks:
		return false
	var ep := exact_payment(pd, picks)
	if ep.is_empty():
		return false
	return option_value(pd, i) > int(ep["remaining"])


## Status line of an exact payment: what is still owed, or that it is paid exactly.
static func exact_status(ep: Dictionary) -> String:
	var need := int(ep["need"])
	var paid := int(ep["paid"])
	if paid == 0:
		return "Pay exactly %d: select materials whose costs fill the circles." % need
	if paid == need:
		return "Exact cost paid (%d of %d). Confirm to continue." % [paid, need]
	return "%d of %d paid · %d remaining." % [paid, need, need - paid]


## F02-07 context banner: what is being chosen, for which effect, how many and in what order,
## plus the non-card options (e.g. a direct attack), Confirm and Cancel. It covers only the top
## strip, never a target card.
func _render_banner() -> void:
	var pd := gs.pending()
	var on: bool = not pd.is_empty() and pd.get("mine", false) and not gs.overlays.overlay.visible and gs.view.get("stage", "") == "game"
	ctx_banner.visible = on
	if not on and transform_compare != null:
		transform_compare.disarm()
	_animate_banner(on, int(pd.get("id", -1)) if on else -1)
	GameUi.clear(banner_btns)
	GameUi.clear(cancel_row)
	cancel_row.visible = false
	GameUi.clear(banner_flow)
	banner_flow.visible = false
	GameUi.clear(banner_list)
	banner_list.visible = false
	GameUi.clear(type_grid)
	type_grid.visible = false
	GameUi.clear(decline_col)
	decline_col.visible = false
	decline_pair = null
	_exact_pay = false
	_unlight_trap()
	if not on:
		choice_area.visible = false
		return
	var parts := split_title(String(pd["prompt"]), String(subject_for(pd).get("name", "")))
	# A headline, not a sentence: no closing full stop ("Choose a Type." -> "Choose a Type").
	banner_title.text = (parts[0] if parts[1] == "" else short_question(parts[0])).strip_edges().trim_suffix(".")
	banner_name.text = parts[1]
	banner_name.visible = false   # owner (5 Dec 2026): the card's image, not its name
	_render_subject(pd)
	_render_mentions(pd)
	_tag_full = "YOUR DECISION"
	banner_tag.text = _tag_full
	var pick := gs.selection.board_targeting()
	var how := ""
	if pick:
		var what := "zone" if pd["kind"] == "slot" else "card"
		# Owner (5 Dec 2026, show don't tell): the highlighted zones and cards say where to click; only a
		# multi-pick's count (data) is written.
		if int(pd["max"]) > 1:
			how = _multi_status(pd)
		var _w := what
	elif pd["kind"] == "trap_response":
		how = ""   # the responding cards and the buttons say it
	elif pd["kind"] == "transform":
		how = ""   # N batch 16 Nov: the owner removed the hint line under the Transform prompt (was TRANSFORM_HOW)
	elif int(pd["max"]) > 1:
		how = _multi_status(pd)
	_banner_how = how
	var ep := exact_payment(pd, gs.multi)
	_exact_pay = not ep.is_empty()
	cost_pips.visible = _exact_pay
	if not ep.is_empty():
		cost_pips.set_payment(int(ep["need"]), ep["costs"])
		cost_pips.tooltip_text = exact_status(ep)
	update_banner_sub()
	# Card/zone options are picked on the board; every other option is a button here. G03: a
	# response, yes / no or ordering prompt lists its options one per row, and the declining options
	# (Pass, No, Skip) always come last, each on its own line below the choice area (F11 / O6).
	var row: Control = banner_btns if pick else banner_flow
	var type_choice := is_type_choice(pd)
	# P batch B2 (owner, 18 Nov): a choice between statuses (Heretic of the Divine Order, Courageous
	# Soldier...) gets the Type buttons' treatment in each status's own colour and badge.
	var status_choice := not type_choice and is_status_choice(pd)
	if status_choice and not pick:
		type_choice = true
	# O19: a declared card name (An Auspicious Premonition) is chosen among the cards themselves, in the
	# pane's card well (_render_tray), not as a wall of name buttons.
	var declare := {} if pick else declare_cards(pd)
	if type_choice and not pick:
		row = type_grid
	elif not pick and (String(pd["kind"]) in LIST_KINDS or _has_decline(pd) or String(pd["kind"]) == "stance" or (pd.get("options", []) as Array).size() > 4 or has_long_option(pd)):
		row = banner_list
	for o in pd["options"]:
		if pick and (o.has("ref") or o.has("slot") or o.has("card")):
			continue
		var idx: int = o["i"]
		if declare.has(idx):
			continue
		var chosen: bool = idx in gs.multi
		var label := ("✓ " if chosen else "") + String(o["label"])
		var decline := is_decline(String(o["label"]))
		if not decline and _tile_opts.has(idx):
			continue   # #1 / #2: the option's choice tile is its answer (_render_choices)
		var b: Button
		if decline:
			b = decline_button(String(o["label"]))
		elif status_choice and status_key_of(String(o["label"])) != "":
			b = status_button(String(o["label"]), 15)
			b.set_meta("type_choice", String(o["label"]))
			b.set_meta("status_choice", status_key_of(String(o["label"])))
		elif type_choice and not status_choice:
			b = type_button(String(o["label"]), 15)
			b.set_meta("type_choice", String(o["label"]))
		elif pd["kind"] == "confirm" and String(o["label"]) == MatchEngine.SACRIFICE_YES:
			b = FieldButton.danger(label, 13)       # J11: a sacrifice cannot be undone
			b.custom_minimum_size = Vector2(b.custom_minimum_size.x, CONFIRM_H)
		elif pd["kind"] == "attack_target" or (not pick and (String(o["label"]).begins_with("Activate") or (pd["kind"] == "confirm" and String(o["label"]) == "Yes") or (pd["kind"] == "transform" and String(o["label"]) == MatchEngine.TRANSFORM_YES))):
			b = FieldButton.primary(label, 14)
			if pd["kind"] != "attack_target":
				b.custom_minimum_size = Vector2(b.custom_minimum_size.x, CONFIRM_H)   # a gold answer (10 Dec 2026)
		elif String(pd["kind"]) == "stance" and stance_of(String(o["label"])) != "":
			b = stance_button(label, String(o["label"]))
		else:
			b = FieldButton.secondary(label, 13)
		if not decline:
			b.custom_minimum_size = Vector2(b.custom_minimum_size.x, maxf(b.custom_minimum_size.y, OPTION_H + (6 if type_choice else 0)))
		b.tooltip_text = ""      # O5: no tooltips on the prompt's buttons
		b.set_meta("option", idx)
		if is_main_answer(pd, o, 0, pick):
			b.set_meta(MAIN_META, true)   # owner, 14 Dec 2026 (#10): Enter answers with it (enter_button)
		b.pressed.connect(gs.selection.pick_option.bind(idx))
		b.mouse_entered.connect(func(): gs.targeting.hover_opt = idx)
		b.mouse_exited.connect(func(): if gs.targeting.hover_opt == idx: gs.targeting.hover_opt = -1)
		if decline:
			b.set_meta("decline", true)
			decline_col.add_child(b)
			continue
		if row == banner_list or row == banner_btns:
			list_button(b, String(o["label"]))
		row.add_child(b)
	# The plain Skip above "Skip for the rest of this turn" (the engine lists that one second).
	_order_declines()
	decline_col.visible = decline_col.get_child_count() > 0
	if int(pd["max"]) > 1:
		# O16: the Confirm of a multi-pick (materials, an exact cost) is a full-width gold banner.
		var c := FieldButton.primary("Confirm", CONFIRM_PX)
		c.name = "ConfirmButton"
		c.custom_minimum_size = Vector2(0, CONFIRM_H)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.disabled = MatchView.multi_pick_error(pd, gs.multi) != ""   # count and exact Spirit total (F03-04)
		c.pressed.connect(gs.selection.confirm_multi)
		banner_btns.add_child(c)
	if not pick and row.get_child_count() > 0:
		row.visible = true
	if type_choice:
		even_type_widths(row)
	_sync_choice_area()
	if pd["cancellable"] and not gs.view.has("tutorial"):   # a forced tutorial step has no Cancel button
		var x := PromptPlate.CancelButton.new()   # L6: a real button, not a text link
		x.pressed.connect(gs.selection.cancel)
		cancel_row.add_child(x)
		cancel_row.visible = true
	place_banner()


## Owner, 14 Dec 2026 (#10): meta on the pane's main answer button (the one Enter presses).
const MAIN_META := &"main_answer"


## #10: true when option `o` of my choice `pd` is its main answer, the one Enter gives: a Trap's Activate when only one
## Trap may answer, the Yes of a yes / no (never the Sacrifice of J11's danger confirm), Transform, or an optional
## effect's "Activate ...". A decline (Skip, No, Pass) never is; a pick on the board has none.
static func is_main_answer(pd: Dictionary, o: Dictionary, responders: int, pick: bool) -> bool:
	var label := String(o.get("label", ""))
	if is_decline(label):
		return false
	var kind := String(pd.get("kind", ""))
	if kind == "trap_response" and o.has("card"):
		return responders <= 1
	if pick:
		return false
	match kind:
		"confirm":
			return label == "Yes"
		"transform":
			return label == MatchEngine.TRANSFORM_YES
		"attack_target", "stance":
			return false
	return label.begins_with(ACTIVATE_LABEL)


## #10: the button Enter presses for my shown pick-one choice: its one main answer (is_main_answer) while it is shown
## and enabled; null when there is none or several (several Traps may answer: the player picks).
func enter_button() -> BaseButton:
	if ctx_banner == null or not ctx_banner.is_visible_in_tree():
		return null
	var found: Array = []
	for c in ctx_banner.find_children("*", "BaseButton", true, false):
		var b := c as BaseButton
		if b.has_meta(MAIN_META) and not b.is_queued_for_deletion() and b.is_visible_in_tree() and not b.disabled:
			found.append(b)
	return found[0] if found.size() == 1 else null


## #10: the option of my shown pick-one choice that is highlighted now (Enter takes it): the card, zone or answer button
## under the pointer, or the list card shown in the right pane; -1 when none.
func enter_option() -> int:
	if ctx_banner == null or not ctx_banner.is_visible_in_tree():
		return -1
	var pd := gs.pending()
	if pd.is_empty() or not pd.get("mine", false) or int(pd.get("max", 1)) > 1:
		return -1
	var opt := gs.targeting.option_under_pointer() if gs.is_inside_tree() else -1
	if opt == -1:
		var w := peeked()
		if w != null and is_instance_valid(w) and w.has_meta("option") and w.is_visible_in_tree():
			opt = int(w.get_meta("option"))
	if opt == -1:
		return -1
	for o in pd.get("options", []):
		if int(o["i"]) == opt:
			return opt
	return -1


## F11 / O6: a declining answer: a full-width Gilt box on its own line. The plain Skip (and No, Pass)
## is the bigger one; "Skip for the rest of this turn" is a shorter box under it in the italic label face.
## B24 (owner, 7 Dec 2026): both read in the same text colour (the secondary box's own).
static func decline_button(label: String) -> Button:
	var turn := label == EffectEngine.TRAP_PASS_TURN
	var b := FieldButton.secondary(label, PASS_TURN_PX if turn else SKIP_PX)
	b.custom_minimum_size = Vector2(0, PASS_TURN_H if turn else SKIP_H)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if turn:
		# The quieter answer: the italic Cormorant label face (it reads on one line in the pane).
		b.add_theme_font_override("font", Gilt.label_font(0.5))
		b.add_theme_font_size_override("font_size", PASS_TURN_PX)
	b.set_meta("skip_turn" if turn else "skip", true)
	return b


## The declining answers at the bottom in reading order: the plain declines (Skip, No, Pass), "Skip for the rest of
## this turn" last. (#1, 16 Dec 2026: a Trap's Activate is its choice tile above them, no longer B24's button here.)
func _order_declines() -> void:
	for b in decline_col.get_children():
		if (b as Node).has_meta("skip_turn"):
			decline_col.move_child(b, -1)


## O19: shows the choice area while any of its parts has content.
func _sync_choice_area() -> void:
	var any := false
	for c in choice_col.get_children():
		if (c as Control).visible and (c as Node).get_child_count() > 0:
			any = true
	choice_area.visible = any
	_update_scroll_min()


## O19: the choice area takes its content's height, up to the room the pane has left where it stands
## (`_scroll_avail` less the rest of the pane), never under SCROLL_MIN_H; beyond that it scrolls.
func _update_scroll_min() -> void:
	if choice_area == null or ctx_banner == null:
		return
	if not choice_area.visible:
		choice_area.custom_minimum_size.y = 0.0
		return
	var content := choice_col.get_combined_minimum_size().y
	var rest := ctx_banner.get_combined_minimum_size().y - choice_area.get_combined_minimum_size().y
	var cap := maxf(SCROLL_MIN_H, _scroll_avail - rest)
	var want := ceilf(minf(content, cap))
	if absf(choice_area.custom_minimum_size.y - want) > 0.5:
		choice_area.custom_minimum_size.y = want


## O19: option index -> the card it names (a def view), when every accepting option of a "mode"
## choice is a card name (An Auspicious Premonition's "Declare a card name"); {} otherwise.
static func declare_cards(pd: Dictionary) -> Dictionary:
	if pd.is_empty() or String(pd.get("kind", "")) != "mode":
		return {}
	var by_name := _card_names()
	var out := {}
	for o in pd.get("options", []):
		var l := String(o.get("label", ""))
		if is_decline(l):
			continue
		# Owner bug, 8 Dec 2026: the engine names the card in the chooser's deck (`card`: the Fire Basic Mage, not the
		# Water one that the name lookup finds first).
		if o.get("card") is Dictionary and not (o["card"] as Dictionary).is_empty():
			out[int(o["i"])] = o["card"]
			continue
		if not by_name.has(l):
			return {}
		out[int(o["i"])] = MatchView.def_view(int(by_name[l]))
	return out


static var _names_cache: Dictionary = {}


## Card name -> id over the whole card pool (cached).
static func _card_names() -> Dictionary:
	if _names_cache.is_empty():
		for df in CardDB.all():
			if not _names_cache.has(String(df["name"])):
				_names_cache[String(df["name"])] = int(df["id"])
	return _names_cache


## True when one of the prompt's options activates a card ("Activate ...").
static func _has_activate(pd: Dictionary) -> bool:
	for o in pd.get("options", []):
		if String(o.get("label", "")).begins_with("Activate"):
			return true
	return false


## True when one of the prompt's options declines it (Pass, No, Skip).
static func _has_decline(pd: Dictionary) -> bool:
	for o in pd.get("options", []):
		if is_decline(String(o.get("label", ""))):
			return true
	return false


## True when the decline pair fits side by side in `inner_w` px: its first button's stretch share
## of the row holds that button's longest word (with the button's padding). Else it stacks.
static func pair_fits(pair: BoxContainer, inner_w: float) -> bool:
	if pair.get_child_count() < 2:
		return true
	var a := pair.get_child(0) as Button
	var b := pair.get_child(1) as Button
	var sep := float(pair.get_theme_constant("separation"))
	var share := (inner_w - sep) * a.size_flags_stretch_ratio / (a.size_flags_stretch_ratio + b.size_flags_stretch_ratio)
	var font := a.get_theme_font("font")
	var fs := a.get_theme_font_size("font_size")
	var word := 0.0
	for wd in a.text.split(" "):
		word = maxf(word, font.get_string_size(wd, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	var sb := a.get_theme_stylebox("normal")
	return share >= word + sb.get_margin(SIDE_LEFT) + sb.get_margin(SIDE_RIGHT) + 2.0


## A full-width row button of the option list (G03): its label wraps instead of widening the panel
## (O5: no tooltip; the label is the whole answer).
## Owner, 8 Dec 2026: an option label longer than this (Heretic of Divine Pantheon's "Apply 1 Retain to a card in
## Hand") made its button wider than the prompt; such a choice lists its options one per row, wrapping.
const LONG_OPTION_CHARS := 18


## True when an option of `pd` (declines aside) has a label longer than LONG_OPTION_CHARS.
static func has_long_option(pd: Dictionary) -> bool:
	for o in pd.get("options", []):
		var l := String(o.get("label", ""))
		if not is_decline(l) and l.length() > LONG_OPTION_CHARS:
			return true
	return false


static func list_button(b: Button, _full: String = "") -> void:
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.tooltip_text = ""


## Where the banner goes (F03-25). Preferred: the free column left of the board below the
## opponent's hand (tall and narrow, clear of every zone, pile and plate). If that column is too
## narrow (small window) it falls back to the top strip, centred between the seat label and the
## opponent's plate.
func place_banner() -> void:
	if ctx_banner == null:
		return
	var area := gs.play_area
	var board := gs.board
	var have_zones := not board.slots.is_empty() and board.plates.size() > 1
	# Gilt field (owner 5 Dec 2026): the left column under the opponent's plate, as wide as the plates (up
	# to the zones beside it), ending above my own plate, which it never covers.
	var col_left := FieldGeo.PLATE_X
	var top := area.position.y + 6.0
	var bottom := area.end.y
	var col_right := area.end.x
	if have_zones:
		var opp := board.plates[0] as Control
		top = opp.position.y + opp.get_combined_minimum_size().y + BANNER_GAP + 4.0
		bottom = (board.plates[1] as Control).position.y - BANNER_GAP
		var edge := area.end.x
		for k in board.slots:
			edge = minf(edge, (board.slots[k]["zone_node"] as Control).position.x)
		col_right = edge - BANNER_GAP - 4.0
	var side_w := minf(BANNER_SIDE_MAX_W, col_right - col_left)
	var key := hash([prompt_sig, banner_title.text, side_w, bottom - top])
	if have_zones and side_w >= BANNER_SIDE_MIN_W and key != _side_overflow_key:
		_set_top_strip(false)
		ctx_banner.position = Vector2(col_left, top)
		_scroll_avail = bottom - top            # O19: long choices scroll inside this room
		if key != _tile_key:
			_tile_key = key                     # #1: a new Trap prompt or column: its tiles' first share of the column
			_tile_room = _tile_room_guess(bottom - top)
			_tile_tries = [_tile_room]
		_tight = key == _tight_key
		_size_banner(side_w, key == _compact_key or _tight)
		_check_side_fit(key, bottom)
		return
	var left := area.position.x + 230.0
	var right := area.end.x - 230.0
	var bw := clampf(right - left, BANNER_MIN_W, BANNER_MAX_W)
	_tight = false
	_set_top_strip(true)
	_scroll_avail = maxf(SCROLL_MIN_H + 120.0, area.size.y * 0.62)
	_size_banner(bw, true)
	ctx_banner.position = Vector2(maxf(area.position.x + 8.0, (left + right) / 2.0 - bw / 2.0), 10.0)


func _set_top_strip(on: bool) -> void:
	_in_top_strip = on
	if subject_box != null:
		subject_box.visible = _has_subject and not on
	# G03: the response strip is laid out differently there (one row); rebuild it on a change.
	if mention_box != null and _has_mentions and _mentions_top != on:
		_render_mentions(gs.pending())


## Once the panel has settled (HousePanel.fit takes a few frames), a side-column panel taller than
## the column (a long choice in a small window) is first laid out compact, and only if that still
## overruns does it move to the top strip for this prompt. #1 (owner, 16 Dec 2026): a Trap prompt's tiles first take
## the share of the column the rest of the panel leaves them (_refit_trap), and a Trap prompt never moves to the top
## strip over the board because of how many Traps may answer.
func _check_side_fit(key: int, bottom: float) -> void:
	if not is_instance_valid(gs) or not gs.is_inside_tree():
		return
	var tree := gs.get_tree()
	for i in 6:
		await tree.process_frame
	if not is_instance_valid(gs) or not ctx_banner.visible or key == _side_overflow_key:
		return
	if _refit_trap(key, bottom):
		place_banner()
		return
	if ctx_banner.position.y + ctx_banner.size.y > bottom + 0.5:
		if _compact_key != key:
			_compact_key = key
		elif _tight_key != key:
			_tight_key = key          # #16: the tight layout before the top strip
		elif _tile_layout():
			return                    # #1: the Trap prompt keeps the left column (its tiles are as small as they go)
		else:
			_side_overflow_key = key
		place_banner()


func _size_banner(w: float, compact: bool = false) -> void:
	_fit_subject(w, compact)
	_fit_well(w - (ctx_banner as HousePanel).chrome_size().x)
	_update_scroll_min()
	# F04-13: the plate measures itself in passes after layout (see HousePanel.fit), so wrapped
	# labels that were laid out at a stale width cannot leave it too tall.
	(ctx_banner as HousePanel).fit(w)


## The card strip (F05) adapts to the panel width: side by side when there is room, otherwise the
## card sits above a shorter text so the panel does not grow over the board.
## `compact`: the side column is short for this choice; headline, option buttons and rules text shrink.
func _fit_subject(w: float, compact: bool = false) -> void:
	if subject_box == null or subject_text == null:
		return
	_fit_mentions(w, compact)
	_fit_type_buttons(w - (ctx_banner as HousePanel).chrome_size().x, compact)
	GameUi.resize_card(subject_card, SUBJECT_CARD_COMPACT if compact else SUBJECT_CARD)
	var thin := w < BANNER_NARROW_W
	if is_instance_valid(decline_pair):
		decline_pair.vertical = not pair_fits(decline_pair, w - (ctx_banner as HousePanel).chrome_size().x)
	var px := HEADLINE_NARROW_PX if thin or compact else HEADLINE_PX
	if _exact_pay:
		px = HEADLINE_PAY_NARROW_PX if thin or compact else HEADLINE_PAY_PX
	var tw := w - (ctx_banner as HousePanel).chrome_size().x
	if subject_box.visible:
		tw -= subject_card.custom_minimum_size.x + float(lead_row.get_theme_constant("separation"))
	px = headline_px(banner_title.text, tw, px)
	banner_title.add_theme_font_size_override("font_size", px)
	banner_name.add_theme_font_size_override("font_size", px)
	if _tag_full != "":
		banner_tag.text = _tag_full
		banner_tag.tooltip_text = ""


## Design review #33: a title that ends with the name of the card it is about splits into
## [instruction, card name] ("Choose a stance for" / "Bastion Wyrm, the Eternal Guardian ..."), so
## the name reads on its own line; Cinzel has no lower case, so this is the readable form of the
## review's sentence case. Any other title is [title, ""]. The name's trailing full stop is dropped.
static func split_title(prompt: String, card_name: String) -> Array:
	var nm := card_name.strip_edges()
	if nm.length() < 3:
		return [prompt, ""]
	var at := prompt.rfind(nm)
	if at <= 0:
		return [prompt, ""]
	var tail := prompt.substr(at + nm.length()).strip_edges()
	if tail != "" and not tail in [".", ":", "?", "!"]:
		return [prompt, ""]
	var lead := prompt.substr(0, at).strip_edges()
	if lead.split(" ", false).size() < 2:
		return [prompt, ""]
	return [lead, nm + ("" if tail in ["", "."] else tail)]


## Owner (5 Dec 2026): the question without the card's name reads as a short question: the trailing
## joining word the name hung on is dropped ("Choose a stance for" -> "Choose a stance").
static func short_question(lead: String) -> String:
	var t := lead.strip_edges()
	for w in [" for", " of", " to", " with", " from", " on", " by", ":"]:
		if t.ends_with(w):
			t = t.substr(0, t.length() - w.length()).strip_edges()
			break
	return t


## Headline size for `text` in a `width` px column (design review #33): `px` when it fits in
## HEADLINE_MAX_LINES lines of the T2 face, else the largest size down to HEADLINE_MIN_PX that does
## (HEADLINE_MIN_PX when none does).
static func headline_px(text: String, width: float, px: int) -> int:
	if text == "" or width <= 1.0:
		return px
	for fs in range(px, HEADLINE_MIN_PX - 1, -1):
		if headline_lines(text, width, fs) <= HEADLINE_MAX_LINES:
			return fs
	return mini(px, HEADLINE_MIN_PX)


## Lines `text` takes word-wrapped at `width` px in the T2 face at `fs` px.
static func headline_lines(text: String, width: float, fs: int) -> int:
	var font := Gilt.heading_font(1.5)
	var h := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, fs, -1,
		TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE).y
	return maxi(1, roundi(h / maxf(1.0, font.get_height(fs))))


## Attention treatment (F03-25): a pop and gold flare when a new choice appears, then a gentle
## breathing border and glow (HousePanel.attend). Static with UIStyle.reduce_motion.
func _animate_banner(on: bool, pid: int) -> void:
	var plate := ctx_banner as HousePanel
	if not on:
		plate.calm()
		_banner_pid = -2
		return
	var fresh := pid != _banner_pid
	_banner_pid = pid
	plate.attend(fresh)
	if wants_alert(fresh, Time.get_ticks_msec(), _sent_ms):
		Sfx.play("prompt_alert")   # L1: a choice arrived that the player did not just ask for


## L1: whether a new choice of the local player (`fresh`) sounds prompt_alert at clock `now_ms`. A
## choice that follows the player's own command (sent at `sent_ms`, within PROMPT_ALERT_QUIET_MS:
## a target or stance step of their own action) is already answered by its click; one that arrives
## on its own (a Trap window opened by the opponent, a turn-start Transform offer) is announced.
static func wants_alert(fresh: bool, now_ms: int, sent_ms: int) -> bool:
	return fresh and now_ms - sent_ms > PROMPT_ALERT_QUIET_MS


## True when every option of a choice is a Type name (Waang, Chaos Witch, ...): those render as
## Type-coloured buttons with the Type icon (F03-27). Only the offered options are shown.
static func is_type_choice(pd: Dictionary) -> bool:
	if pd.is_empty() or String(pd.get("kind", "")) != "mode":
		return false
	var opts: Array = pd.get("options", [])
	if opts.is_empty():
		return false
	for o in opts:
		var l := String(o.get("label", ""))
		if l == "No type":
			continue
		if l == "" or not UIStyle.TYPE_COLORS.has(l):
			return false
	return true


static var _status_re: RegEx
static var _status_by_name: Dictionary = {}


## P batch B2: the status an option label names on its own ("1 Burn", "2 Pierce", "Nimble"), or "".
## 2026-12-09: by the status's player-facing name ("1 Shield" -> "eternal").
static func status_key_of(label: String) -> String:
	if _status_re == null:
		var words := []
		for k in CardDB.STATUS_ORDER:
			_status_by_name[CardDB.status_name(k)] = k
			words.append(CardDB.status_name(k))
		_status_re = RegEx.new()
		_status_re.compile("^(?:\\d+\\s+)?(%s)$" % "|".join(words))
	var m := _status_re.search(label.strip_edges())
	return String(_status_by_name.get(m.get_string(1), "")) if m != null else ""


## P batch B2 (owner, 18 Nov): true when every option of a "mode" choice (declines aside) names a
## status ("1 Shield", "1 Burn"...): those render as status-coloured buttons with the status badge.
static func is_status_choice(pd: Dictionary) -> bool:
	if pd.is_empty() or String(pd.get("kind", "")) != "mode":
		return false
	var any := false
	for o in pd.get("options", []):
		var l := String(o.get("label", ""))
		if is_decline(l):
			continue
		if status_key_of(l) == "":
			return false
		any = true
	return any


## Readable text colour (white or near-black, whichever contrasts more) on a fill.
static func type_text_color(fill: Color) -> Color:
	var dark := Color(0.06, 0.05, 0.05)
	return dark if _contrast(fill, dark) >= _contrast(fill, Color.WHITE) else Color.WHITE


static func _lum(c: Color) -> float:
	var f := func(v: float) -> float: return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * f.call(c.r) + 0.7152 * f.call(c.g) + 0.0722 * f.call(c.b)


## WCAG contrast ratio of two colours.
static func _contrast(a: Color, b: Color) -> float:
	var la := _lum(a)
	var lb := _lum(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


## Fill of a Type button: the Type colour at `v` of its brightness and 80% of its saturation.
static func type_fill(col: Color, v: float) -> Color:
	return Color.from_hsv(col.h, col.s * 0.8, col.v * v)


## A stance answer (#34): `label` on a full-width 44 px plate with the card's stance badge (the ATK
## sword-diamond or the DEF shield, as drawn on the card face) on the left.
static func stance_button(label: String, option: String) -> Button:
	var st_kind := stance_of(option)
	var b := FieldButton.secondary(label, 13)
	b.custom_minimum_size = Vector2(0, STANCE_H)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		if b.has_theme_stylebox_override(st):
			b.get_theme_stylebox(st).content_margin_left = 38
	var g := StanceGlyph.new(st_kind == "def")
	g.anchor_top = 0.5
	g.anchor_bottom = 0.5
	g.offset_left = 9
	g.offset_right = 33
	g.offset_top = -13
	g.offset_bottom = 13
	b.add_child(g)
	return b


## "atk" / "def" for a stance option label ("Attack stance", "Defense"), else "".
static func stance_of(option: String) -> String:
	var s := option.strip_edges().to_lower()
	if s.begins_with("attack"):
		return "atk"
	if s.begins_with("defen"):
		return "def"
	return ""


## The stance glyph of a stance answer: the card face's own ATK / DEF badge texture (grey with gold trim),
## fitted to the glyph's rect with its aspect kept.
class StanceGlyph extends Control:
	var defense := false

	func _init(def: bool) -> void:
		defense = def
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	## The texture drawn: the card face's DEF or ATK badge.
	func badge() -> Texture2D:
		return Gilt.part("def_badge" if defense else "atk_badge")

	func _draw() -> void:
		var tex := badge()
		if tex == null:
			return
		var ts := tex.get_size()
		var k := minf(size.x / ts.x, size.y / ts.y)
		var dst := ts * k
		draw_texture_rect(tex, Rect2((size - dst) / 2.0, dst), false)


## A Type declaration button: a deep tint of the Type's colour with a rim in the full colour
## (hover brighter with a glow, pressed darker), the Type icon on the left and the Type name as
## text, so the Type is never told by colour alone. Owner feedback 2026-10-18: the full-colour
## fills were too bright; the fill is now the Type's hue, softened and darkened.
static func type_button(type_name: String, size: int = 15) -> Button:
	var ty := "" if type_name == "No type" else type_name
	var px := icon_box(size)
	var badge := TypeIcons.TypeBadge.new(ty, px)
	badge.pip = true          # review F03: the same filled disc for every Type, readable on its own fill
	badge.set_meta("type_icon", true)
	return tinted_button(type_name, UIStyle.type_color(ty), badge, size)


## P batch B2 (owner, 18 Nov): a status option ("1 Burn") styled like a Type button, in the status's
## accent colour (CardStatusIcons.accent) with its badge where the Type icon sits.
static func status_button(label: String, size: int = 15) -> Button:
	var key := status_key_of(label)
	var tok := CardStatusIcons.Token.new(key, CardStatusIcons.kind_of(key), icon_box(size))
	tok.set_meta("status_icon", key)
	var b := tinted_button(label, CardStatusIcons.accent(key), tok, size)
	b.tooltip_text = StatusHelp.describe(key)   # as every status word does on hover
	return b


## The Type / status button body: `text` on a deep tint of `col` with a rim in the full colour and
## `icon` (a square Control) on the left, vertically centred.
static func tinted_button(text: String, col: Color, icon: Control, size: int = 15) -> Button:
	# Gilt tile (owner, 5 Dec 2026): a dark ink tile with a thin line in the Type's colour, warming with a
	# soft wash of it on hover; the label in Cinzel.
	var b := FieldButton.secondary(text, size - 2)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var fills := {"normal": Color(col.darkened(0.82), 0.92), "hover": Color(col.darkened(0.68), 0.95), "pressed": Color(col.darkened(0.86), 0.95)}
	for k in fills:
		var fill: Color = fills[k]
		var sb := StyleBoxFlat.new()
		sb.bg_color = fill
		sb.border_color = Color(col.lightened(0.15), 0.75 if k == "normal" else 1.0)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(3)
		sb.anti_aliasing = true
		sb.content_margin_left = 42
		sb.content_margin_right = 14
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		if k == "hover":
			sb.shadow_color = Color(col, 0.35)   # #37: the hover glows in the Type colour
			sb.shadow_size = 8
		b.add_theme_stylebox_override(k, sb)
		b.add_theme_color_override("font_color" if k == "normal" else "font_%s_color" % k, type_text_color(fill))
	b.add_theme_color_override("font_focus_color", type_text_color(col))
	if b is JuicyButton:
		(b as JuicyButton).hover_inner_glow = Color(col.lightened(0.2), 0.24)
	# F03: a fixed square icon box, centred on the button's vertical middle. The bottom anchor is
	# set before the top one: setting the top anchor (0.5) above a bottom anchor still at 0 made
	# Godot clamp it back to 0, which stretched the box from the button's top and drew every icon
	# high (Waang's Type choice). The box scales with the label size, not with the button height.
	var px := icon_box(size)
	icon.anchor_bottom = 0.5
	icon.anchor_top = 0.5
	icon.anchor_left = 0.0
	icon.anchor_right = 0.0
	icon.offset_top = -px / 2.0
	icon.offset_bottom = px / 2.0
	icon.offset_left = TYPE_ICON_X
	icon.offset_right = TYPE_ICON_X + px
	b.add_child(icon)
	return b


## Review F03: every Type button in `row` as wide as the widest, so the rows read as an even grid.
static func even_type_widths(row: Control) -> void:
	var w := 0.0
	for b in row.get_children():
		if b is Button and b.has_meta("type_choice"):
			(b as Button).custom_minimum_size.x = 0.0
			w = maxf(w, (b as Button).get_combined_minimum_size().x)
	for b in row.get_children():
		if b is Button and b.has_meta("type_choice"):
			(b as Button).custom_minimum_size.x = w


## Restyles a Type button between its regular look and the compact one (smaller label, tighter
## margins, shorter) used when the side column is short; the icon box keeps its size and place.
static func compact_type_button(b: Button, compact: bool) -> void:
	b.add_theme_font_size_override("font_size", TYPE_COMPACT_PX if compact else TYPE_PX)
	for k in ["normal", "hover", "pressed"]:
		var sb := b.get_theme_stylebox(k) as StyleBoxFlat
		if sb != null:
			sb.content_margin_left = TYPE_COMPACT_LEFT if compact else 42
			sb.content_margin_right = 8 if compact else 14
			sb.content_margin_top = 4 if compact else 6
			sb.content_margin_bottom = 4 if compact else 6
	b.custom_minimum_size.y = OPTION_H + (0 if compact else 6)


## Type buttons for a body `content_w` wide: regular or compact style, all one width, and as many
## grid columns as fit (at most TYPE_GRID_MAX_COLS); the columns share the row width evenly.
func _fit_type_buttons(content_w: float, compact: bool) -> void:
	if type_grid == null or not type_grid.visible:
		return
	var btns := type_grid.get_children().filter(func(b): return b is Button and b.has_meta("type_choice"))
	if btns.is_empty():
		return
	type_grid.add_theme_constant_override("v_separation", 6 if compact else TYPE_GRID_SEP)
	for b in btns:
		compact_type_button(b, compact)
	even_type_widths(type_grid)
	var bw: float = (btns[0] as Button).custom_minimum_size.x
	var cols := clampi(int(floor((content_w + TYPE_GRID_SEP) / (bw + TYPE_GRID_SEP))), 1, mini(TYPE_GRID_MAX_COLS, btns.size()))
	type_grid.columns = cols
	var cell := floorf((content_w - TYPE_GRID_SEP * (cols - 1)) / cols)
	for b in btns:
		(b as Button).custom_minimum_size.x = maxf(bw, cell)


## Side of the Type icon box of a Type button whose label is `font_px` (fits the left margin).
static func icon_box(font_px: int) -> float:
	return clampf(roundf(font_px * 1.6), 18.0, TYPE_ICON_MAX)


## Banner sub-line: how to answer the choice, or the hovered battle target coloured by the
## expected outcome (the full breakdown is the tooltip).
func update_banner_sub() -> void:
	if banner_sub == null:
		return
	var pv := gs.preview
	var t := "[color=#c2b8a2]%s[/color]" % _banner_how.replace("[", "(")
	if pv.text != "":
		# Only the target, coloured by the expected outcome (green / red / purple); the full
		# breakdown stays in the tooltip.
		var col: Color = GameScreen.VERDICT_COLORS.get(pv.verdict, UIStyle.TEXT)
		t = "[b][color=#%s]%s[/color][/b]" % [col.to_html(false), pv.target.replace("[", "(")]
	# G04: an exact payment reads from its headline and circles alone; the status stays the circles'
	# tooltip. A battle preview (never during a payment) would still show. A prompt with nothing to
	# say here (yes / no, a mode) leaves no empty line either.
	var shown := pv.text != "" or not (_exact_pay or _banner_how == "")
	if banner_sub.visible != shown:
		banner_sub.visible = shown
		if ctx_banner != null and ctx_banner.visible:
			place_banner()
	t = StatusHelp.linkify(t)
	if banner_sub.text != t:
		banner_sub.text = t
		banner_sub.tooltip_text = pv.text if pv.text != "" else _banner_how
		if ctx_banner != null and ctx_banner.visible:
			place_banner()


## B22 / D3 (owner, 7 Dec 2026): the width of a card of the list (`cols` cards wide, WELL_GAP apart) in a
## pane body `content_w` wide: the well's padding, the scroll bar's room and WELL_EDGE on each side (the
## selection corners and the hover grow) kept clear, WELL_CARD_MIN to WELL_CARD_MAX, and no taller than `max_h`.
static func well_card_w(content_w: float, max_h: float = INF, cols: int = WELL_COLS) -> float:
	var inner := content_w - 18.0 - (8.0 + UIStyle.SCROLL_CONTENT_GAP) - 2.0 * WELL_EDGE
	var n := maxi(1, cols)
	var cw := clampf(floorf((inner - WELL_GAP * float(n - 1)) / float(n)), WELL_CARD_MIN, WELL_CARD_MAX)
	if cw / GiltCardFace.ASPECT > max_h:
		cw = maxf(WELL_CARD_MIN, floorf(max_h * GiltCardFace.ASPECT))
	return cw


## B22: the source a card option of a choice comes from, as its list header ("Spent", "Draw", "Field",
## "Opponent's Spent"...): its zone, from my point of view `me`. "" for a non-card option or a card in no
## zone (a declared card name).
static func option_source(o: Dictionary, me: int) -> String:
	var zone := ""
	var who := me
	if o.has("ref"):
		zone = String((o["ref"] as Dictionary).get("zone", ""))
		who = int((o["ref"] as Dictionary).get("p", me))
	elif o.has("card"):
		var c: Dictionary = o["card"]
		zone = String(c.get("zone", ""))
		who = int(c.get("ctl", c.get("owner", me))) if zone in ["unit", "backrow", "power"] else int(c.get("owner", c.get("ctl", me)))
	var src := String(SOURCE_ZONES.get(zone, ""))
	if src == "":
		return ""
	return src if who == me or who < 0 else THEIR_PREFIX + src


## B22: the list's groups, [[header, [options]], ...] in SOURCE_ORDER (mine first): a header per source
## when the choice `pd` picks from more than one (counting the cards picked on the Field or in the Hand),
## else one group headed "". `opts` are the options the list shows, kept in their order within a group.
static func well_groups(pd: Dictionary, opts: Array, me: int) -> Array:
	var all := {}
	for o in pd.get("options", []):
		var k := option_source(o, me)
		if k != "":
			all[k] = true
	var many := all.size() > 1
	var by := {}
	var order := []
	for o in opts:
		var k := option_source(o, me) if many else ""
		if not by.has(k):
			by[k] = []
			order.append(k)
		(by[k] as Array).append(o)
	order.sort_custom(func(x, y): return source_rank(x) < source_rank(y))
	return order.map(func(k): return [k, by[k]])


## B22: the reading order of a list header (mine in SOURCE_ORDER, then the opponent's, then the rest).
static func source_rank(head: String) -> int:
	var theirs := head.begins_with(THEIR_PREFIX)
	var i := SOURCE_ORDER.find(head.trim_prefix(THEIR_PREFIX))
	return (i if i != -1 else SOURCE_ORDER.size()) + (SOURCE_ORDER.size() + 1 if theirs else 0)


## Kept for callers (the screen's relayout): the card well lives in the pane, which places it.
func place_tray() -> void:
	if ctx_banner != null and ctx_banner.visible:
		place_banner()


## O19 / B22 / D3: sizes the list's cards for a pane body `content_w` wide: WELL_COLS columns sharing the
## pane's width, never taller than the scrolling list's own height, so a whole card is always in view.
func _fit_well(content_w: float) -> void:
	if tray == null or not tray.visible:
		return
	var cw := well_card_w(content_w, well_card_max_h())
	var sz := Vector2(cw, roundf(cw / GiltCardFace.ASPECT))
	for w in _tray_widgets():
		if not (w as CardWidget).custom_minimum_size.is_equal_approx(sz):
			GameUi.resize_card(w, sz)
	_settle_well()


## B22: the tallest a list card may be: the height the scrolling list gets where the pane stands (the room
## left beside the rest of the pane, as _update_scroll_min gives it), less the well's padding, the lead and
## tail spacers and the room of the selection corners; at least WELL_CARD_MIN tall. The rest of the pane is
## measured from its laid-out size once it has one (its minimum size runs tall while the plate's labels still
## wrap at a stale width; _settle_well re-fits once the plate has settled).
func well_card_max_h() -> float:
	var rest := ctx_banner.get_combined_minimum_size().y - choice_area.get_combined_minimum_size().y
	if ctx_banner.is_visible_in_tree() and ctx_banner.size.y > 0.0 and choice_area.size.y > 0.0:
		rest = ctx_banner.size.y - choice_area.size.y
	var room := maxf(SCROLL_MIN_H, _scroll_avail - rest)
	var sb := tray.get_theme_stylebox("panel")
	var pad := sb.get_margin(SIDE_TOP) + sb.get_margin(SIDE_BOTTOM) + 8.0 + 4.0 + WELL_EDGE
	return maxf(WELL_CARD_MIN / GiltCardFace.ASPECT, room - pad)


var _well_settle_gen := 0


## B22: a few frames after the pane is placed (HousePanel.fit has settled its size), the list's cards are
## sized again from the settled pane; the pane is placed again only when that changes their size.
func _settle_well() -> void:
	_well_settle_gen += 1
	var gen := _well_settle_gen
	if not is_instance_valid(gs) or not gs.is_inside_tree():
		return
	var tree := gs.get_tree()
	for i in 5:
		await tree.process_frame
	if gen != _well_settle_gen or not is_instance_valid(gs) or tray == null or not tray.visible or not ctx_banner.visible:
		return
	var ws := _tray_widgets()
	if ws.is_empty():
		return
	var want := well_card_w(ctx_banner.size.x - (ctx_banner as HousePanel).chrome_size().x, well_card_max_h())
	if absf((ws[0] as Control).custom_minimum_size.x - want) > 1.0:
		place_banner()


## F02-10 / O19: the card well of a choice among cards that are on no board zone or Hand (Spent,
## Draw, Extra, an opponent's pile when the effect allows it; a declared card name): in the pane's
## scrolling choice area. Click a card to choose it; multi-choices keep their order and use the
## pane's Confirm. B22 (owner, 7 Dec 2026): a header per source when the effect picks from several; D3: two
## cards wide, and the header's expand button shows the same cards big (PromptOptionsModal). B18: hovering a
## card grows it a little and shows it in the right pane's Card details. B21: a picked card wears only the
## pulsing selection corners (no yellow frame); a card that would overpay dims.
func _render_tray() -> void:
	var pd := gs.pending()
	var opts: Array = gs.selection.tray_options(pd) if gs.selection.board_targeting() else []
	if opts.is_empty() and ctx_banner.visible:
		var dc := declare_cards(pd)
		for o in pd.get("options", []):
			if dc.has(int(o["i"])):
				opts.append({"i": int(o["i"]), "card": dc[int(o["i"])], "declare": true})
	var was_open := tray.visible
	var show := not opts.is_empty() and not gs.overlays.overlay.visible and ctx_banner.visible
	(ctx_banner as PromptPlate).expand_button.visible = show
	if not show:
		close_options()          # D3: the choice is over (or hidden): its big list goes with it
		_well_opts = []
		tray_cards.clear()
		GameUi.clear(tray_box)
		_tray_key = 0
		tray.visible = false
		_sync_choice_area()
		return
	var key := hash([pd.get("id", -1), opts])
	if was_open and key == _tray_key:
		# The same list (a pick of a multi-choice): only the marks change; hover and scroll stay put.
		for w in _tray_widgets():
			_mark_well_card(w, pd)
		_mark_options_modal(pd)
		_sync_choice_area()
		return
	close_options()              # D3: a new list
	_well_opts = opts
	_tray_key = key
	tray_cards.clear()
	GameUi.clear(tray_box)
	tray.visible = true
	var lead := Control.new()   # room above the cards for their order badges and corners (the scroll clips)
	lead.custom_minimum_size = Vector2(0, 8)
	lead.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tray_box.add_child(lead)
	var appear := not was_open and not UIStyle.reduce_motion
	var k := 0
	for g in well_groups(pd, opts, gs.me()):
		var head := String(g[0])
		if head != "":
			tray_box.add_child(_source_head(head, tray_box.get_child_count() > 1))
		var col := GridContainer.new()   # D3: two cards wide (B22 had one)
		col.columns = WELL_COLS
		col.add_theme_constant_override("h_separation", int(WELL_GAP))
		col.add_theme_constant_override("v_separation", int(WELL_GAP))
		col.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tray_box.add_child(col)
		for o in g[1]:
			var cv: Dictionary = o["card"]
			var uid: int = int(cv.get("uid", -1))
			tray_cards[uid] = cv
			var idx: int = o["i"]
			var w := CardWidget.new().setup(pane_view(cv), "mini")
			w.auto_hover = false     # B29 / B18: the grow and the right pane say it (no hover frame)
			w.hover_sound = true
			w.show_tooltip = false
			CardShadow.attach(w, 12.0, 5.0, Color(0, 0, 0, 0.7))
			w.set_meta("option", idx)
			_mark_well_card(w, pd)
			w.pressed.connect(func(_w): gs.selection.pick_option(idx))
			w.right_pressed.connect(gs.inspect.inspect_widget)
			w.mouse_entered.connect(_well_hover.bind(w, true))
			w.mouse_exited.connect(_well_hover.bind(w, false))
			col.add_child(w)
			if appear:
				# The cards deal into the well one after another (fade and a short rise).
				w.modulate.a = 0.0
				var tw := w.create_tween()
				tw.tween_interval(UIStyle.dur(0.03 * mini(k, 10)))
				tw.tween_property(w, "modulate:a", 1.0, UIStyle.dur(0.18)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			k += 1
	var tail := Control.new()   # the last card's corners clear the well's bottom edge
	tail.custom_minimum_size = Vector2(0, 4)
	tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tray_box.add_child(tail)
	if not was_open:
		Sfx.play("panel_open")
	_sync_choice_area()
	place_banner()


## D3 (owner, 7 Dec 2026): opens the list's cards at a big size in a modal (the header's expand button), over
## the screen; picking a card there answers like picking it in the list. No-op while there is no list.
func open_options() -> void:
	if _well_opts.is_empty() or not tray.visible or options_open():
		return
	var pd := gs.pending()
	gs.hover.clear()
	# Owner, 11 Dec 2026: the modal groups its cards by source (Draw, Spent...) as the pane's list does.
	var tagged := []
	for g in well_groups(pd, _well_opts, gs.me()):
		for o in g[1]:
			var t: Dictionary = (o as Dictionary).duplicate()
			t["head"] = String(g[0])
			tagged.append(t)
	var m := OptionsModal.open(gs, banner_title.text, tagged, int(pd.get("max", 1)) > 1) as OptionsModal
	options_modal = m
	m.picked.connect(_modal_pick)
	m.confirmed.connect(_modal_confirm)
	m.inspected.connect(func(w: CardWidget): gs.inspect.inspect_widget(w))
	m.closed.connect(func(): if options_modal == m: options_modal = null)
	_mark_options_modal(pd)


## D3: true while the big modal of the list is open.
func options_open() -> bool:
	return options_modal != null and is_instance_valid(options_modal) and options_modal.is_open()


## D3: closes the big modal of the list (the choice stays pending). True when it was open.
func close_options() -> bool:
	if not options_open():
		options_modal = null
		return false
	options_modal.close()
	options_modal = null
	return true


## D3: a card picked in the big modal answers like the list's own card; a single choice then closes the
## modal, a multi-choice keeps it open with the pick marked (its Confirm answers).
func _modal_pick(idx: int) -> void:
	var single := int(gs.pending().get("max", 1)) <= 1
	gs.selection.pick_option(idx)
	if single:
		close_options()


## D3: the modal's Confirm of a multi-choice: the pane's Confirm, then the modal closes.
func _modal_confirm() -> void:
	gs.selection.confirm_multi()
	close_options()


## D3: the big modal's cards wear the list's marks (picked corners and order, overpay dimmed); its
## Confirm is enabled as the pane's is.
func _mark_options_modal(pd: Dictionary) -> void:
	if not options_open():
		return
	for w in options_modal.card_widgets():
		_mark_well_card(w, pd)
	var c := options_modal.confirm_button()
	if c != null:
		c.disabled = MatchView.multi_pick_error(pd, gs.multi) != ""


## B22: a source header of the list: the Gilt section label ("SPENT ———"); a later one has air above it.
func _source_head(text: String, later: bool) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.set_meta("source_head", text)
	if later:
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 10)
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(gap)
	var s := GiltSection.new(text, SOURCE_HEAD_PX)
	s.name = "SourceHead"
	v.add_child(s)
	var under := Control.new()
	under.custom_minimum_size = Vector2(0, 8)
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(under)
	return v


## B21 (owner, 7 Dec 2026): a list card's marks for choice `pd`: picked -> the pulsing selection corners
## only (no yellow target frame, no border change), with its pick order; would overpay -> dimmed with the
## forbidden pointer; otherwise plain (every card of the list is a choice).
func _mark_well_card(w: CardWidget, pd: Dictionary) -> void:
	var idx := int(w.get_meta("option", -1))
	var over := would_overpay(pd, gs.multi, idx)
	w.set_marks(false, false, over)
	w.set_picked(idx in gs.multi)   # owner, 11 Dec 2026: picked cards glow blue instead of the corners
	w.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN if over else Control.CURSOR_POINTING_HAND
	w.set_meta("overpay", over)
	w.order_no = gs.selection.order_no(idx)


## B18 / B22: hovering a list card grows it a little about its centre and shows it in the right pane.
func _well_hover(w: CardWidget, on: bool) -> void:
	if not is_instance_valid(w):
		return
	peek_card(w, on)
	var to := Vector2.ONE * (WELL_HOVER_SCALE if on else 1.0)
	if UIStyle.reduce_motion:
		w.scale = Vector2.ONE
		return
	w.pivot_offset = w.size / 2.0
	var tw := UIStyle.restart_tween(w, &"well_hover_tw")
	tw.tween_property(w, "scale", to, WELL_HOVER_S if on else WELL_HOVER_S * 1.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Shows (text != "") or hides the wait notice (L16): it appears in the middle of the board, then
## settles under the opponent's plate (WaitNotice). "Opponent" in `text` becomes the acting player's
## name. O17 (7 Dec 2026, show don't tell): no line under it ("Making a choice" repeated "is choosing").
func show_wait(text: String) -> void:
	var wn := wait_chip as WaitNotice
	if text == "":
		wn.show_text("")
		return
	var pd := gs.pending()
	if not pd.is_empty() and not gs.mv.is_empty():
		var who := String(gs.pv(int(pd.get("player", gs.mv.get("active", 0))))["name"])
		if who != "" and text.begins_with("Opponent "):
			text = who + text.substr(8)
	wn.show_text(text)


## L16: [centre, dock, dock width] of the wait notice in this screen: the middle of the centre line
## between the two front rows, the top-right corner of its dock under the opponent's plate (right
## edges aligned) and, O17, the widest it may be there (the plate's width: it never runs off the
## screen's left edge).
func wait_anchors() -> Array:
	var board := gs.board
	var plate := board.plates[0] as Control
	var centre := Vector2(board.deco.x0 + (board.deco.x1 - board.deco.x0) / 2.0, board.deco.mid_y)
	return [centre, wait_dock(plate), maxf(plate.size.x, plate.get_combined_minimum_size().x)]


## L16: the top-right corner of the wait notice's dock under the opponent plate `plate`.
static func wait_dock(plate: Control) -> Vector2:
	var ph := maxf(plate.size.y, plate.get_combined_minimum_size().y)
	return Vector2(plate.position.x + plate.size.x, plate.position.y + ph + WaitNotice.DOCK_GAP)


## L16: true while the wait notice still has something to wait for (the opponent's choice in a live
## game, no series modal over the board); it clears itself as soon as this turns false.
func wait_wanted() -> bool:
	if gs.mv.is_empty() or String(gs.view.get("stage", "")) != "game" or int(gs.mv.get("winner", -1)) != -1:
		return false
	if gs.overlays.overlay.visible:
		return false
	var pd := gs.pending()
	return not pd.is_empty() and (not bool(pd.get("mine", false)) or gs.is_spectator())



## Short non-blocking message over the board; it never waits for input. G09: with an `anchor`
## ({"uid": card uid, "at": {p, zone, slot}}) about a card, it appears just above that card on the
## board, in the Hand or in the pile tray (below it when there is no room above), kept on screen,
## and follows the card while shown; it falls back to the top of the board when the card cannot be
## found (no longer visible).
func show_toast(text: String, col: Color, secs: float, anchor: Dictionary = {}) -> void:
	toast.text = text
	toast.visible = text != ""
	toast.size = Vector2.ZERO
	toast.add_theme_color_override("font_color", col)
	(toast as ToastLabel).anchor = anchor
	place_toast()
	if toast.visible and not UIStyle.reduce_motion:
		toast.modulate.a = 0.0
		gs.create_tween().tween_property(toast, "modulate:a", 1.0, UIStyle.dur(TOAST_FADE))
	else:
		toast.modulate.a = 1.0
	var t := gs.get_tree().create_timer(secs)
	t.timeout.connect(func():
		# The screen (and its toast) may be gone by now: a SceneTree timer outlives it.
		if is_instance_valid(toast) and toast.text == text:
			toast.text = ""
			toast.visible = false
			(toast as ToastLabel).anchor = {})


## Places the toast over its card (G09) or, without one, centred at the top of the board.
func place_toast() -> void:
	if toast == null or not toast.visible:
		return
	var tl := toast as ToastLabel
	var area := gs.play_area
	var sz := toast.get_combined_minimum_size()
	toast.size = sz
	var r := toast_anchor_rect(tl.anchor)
	if r.size == Vector2.ZERO:
		tl.pointer = 0
		toast.position = Vector2(area.position.x + (area.size.x - minf(area.size.x - 120.0, sz.x)) / 2.0, GameScreen.TOP_H + 8.0).round()
		return
	var inv := gs.get_global_transform().affine_inverse()
	var lr := Rect2(inv * r.position, inv * r.end - inv * r.position)
	var view := gs.get_rect().size
	var gap := TOAST_GAP + TOAST_POINTER
	var y := lr.position.y - gap - sz.y
	tl.pointer = 1                               # pointing down at the card under it
	if y < GameScreen.TOP_H + 4.0:
		y = lr.end.y + gap                       # no room above (the opponent's top row): below it
		tl.pointer = -1
	y = clampf(y, 4.0, view.y - sz.y - 4.0)
	var x := clampf(lr.get_center().x - sz.x / 2.0, 8.0, maxf(8.0, view.x - sz.x - 8.0))
	toast.position = Vector2(x, y).round()
	tl.pointer_x = clampf(lr.get_center().x - toast.position.x, 12.0, sz.x - 12.0)
	toast.queue_redraw()


## Global rect of the card a toast anchor names, or Rect2() when it is not visible: the card by uid
## (board, Hand, pile tray), else the board zone it was in.
func toast_anchor_rect(anchor: Dictionary) -> Rect2:
	if anchor.is_empty():
		return Rect2()
	var uid := int(anchor.get("uid", -1))
	if uid != -1:
		var slots := gs.board.slots
		for k in slots:
			var w: CardWidget = slots[k]["widget"]
			if w.visible and not w.view.get("hidden", false) and int(w.view.get("uid", -9)) == uid:
				return (slots[k]["holder"] as Control).get_global_rect()
		var items := gs.hand.items
		if items.has(uid) and (items[uid]["holder"] as Control).is_visible_in_tree():
			return (items[uid]["holder"] as Control).get_global_rect()
		if tray != null and tray.visible:
			for w in _tray_widgets():
				if int(w.view.get("uid", -9)) == uid:
					return w.get_global_rect()
	var at: Dictionary = anchor.get("at", {})
	if not at.is_empty():
		var it: Dictionary = gs.fx_slot_item(int(at["p"]), String(at["zone"]), int(at["slot"]))
		if not it.is_empty():
			var w2: CardWidget = it["widget"]
			# Only while a card is still in that zone (the uid lookup above failed: it may be hidden).
			if w2.visible and (uid == -1 or int(w2.view.get("uid", uid)) == uid):
				return (it["holder"] as Control).get_global_rect()
	return Rect2()


func _tray_widgets() -> Array:
	var out := []
	var stack: Array = [tray_box]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			if c is CardWidget:
				out.append(c)
			else:
				stack.append(c)
	return out


## Hides the toast at once (a command was sent). G09: remembers the card the command is about,
## so a refusal of it (on_status) appears over that card.
func hide_toast() -> void:
	toast.text = ""
	toast.visible = false
	(toast as ToastLabel).anchor = {}
	_sent_uid = gs.acting_uid
	_sent_ms = Time.get_ticks_msec()


## A rejected command / status message from the seat client. A refusal that answers a card's
## command just sent shows over that card (G09); connection messages stay at the top.
func on_status(text: String) -> void:
	if text != "":
		Sfx.play("deny")
	var anchor := {}
	if _sent_uid != -1 and Time.get_ticks_msec() - _sent_ms <= STATUS_ANCHOR_MS and not _is_connection_text(text):
		anchor = {"uid": _sent_uid}
	show_toast(text, UIStyle.BAD, 4.0, anchor)


## True for a session / connection message (never about a card).
static func _is_connection_text(text: String) -> bool:
	var t := text.to_lower()
	for w in ["connect", "host", "lobby", "steam", "reconnect"]:
		if t.contains(w):
			return true
	return false


## F02-09: log entries flagged as toasts (e.g. a triggered effect with no legal target)
## also show briefly over the board. Only new entries of the current game; never on attach.
## G09: over the card the entry is about when every shown entry is about the same card.
func show_log_toasts() -> void:
	var mv := gs.mv
	if mv.is_empty():
		return
	var game_no: int = gs.view.get("game_no", 0)
	var entries: Array = mv.get("log", [])
	var maxseq := -1
	for e in entries:
		maxseq = maxi(maxseq, int(e["seq"]))
	if game_no != _toast_game or seen_toast_seq < 0:
		_toast_game = game_no
		seen_toast_seq = maxseq
		return
	var shown := []
	for e in entries:
		if int(e["seq"]) > seen_toast_seq and e.get("toast", false) and String(e["text"]) != "":
			shown.append(e)
	seen_toast_seq = maxi(seen_toast_seq, maxseq)
	if shown.is_empty():
		return
	shown = shown.slice(maxi(0, shown.size() - 2))
	var anchor := log_toast_anchor(shown)
	Sfx.play("notice")
	show_toast("  ·  ".join(shown.map(func(e): return String(e["text"]))), UIStyle.GOLD_HI, 4.5, anchor)


## The card shared by toast log rows `rows` ({"uid", "at"}), or {} when they name different cards
## or none.
static func log_toast_anchor(rows: Array) -> Dictionary:
	var anchor := {}
	for e in rows:
		var a := {}
		if e.has("toast_uid"):
			a["uid"] = int(e["toast_uid"])
		if not (e.get("toast_at", {}) as Dictionary).is_empty():
			a["at"] = e["toast_at"]
		if a.is_empty():
			return {}
		if not anchor.is_empty() and (int(anchor.get("uid", -1)) != int(a.get("uid", -1)) or str(anchor.get("at", {})) != str(a.get("at", {}))):
			return {}
		anchor = a
	return anchor


## The toast label (G09): follows its card every frame while shown and draws a small pointer
## toward it.
class ToastLabel extends Label:
	## {"uid", "at"} of the card the toast is about, or {}.
	var anchor: Dictionary = {}
	## 1: pointing down (the toast is above its card), -1: pointing up, 0: no pointer.
	var pointer: int = 0
	## Pointer position along the toast (local x).
	var pointer_x: float = 0.0
	## Re-places the toast (the banner's place_toast).
	var follow: Callable

	func _process(_d: float) -> void:
		if visible and not anchor.is_empty() and follow.is_valid():
			follow.call()

	func _draw() -> void:
		if pointer == 0:
			return
		var h := GamePromptBanner.TOAST_POINTER
		var y := size.y if pointer == 1 else 0.0
		var tip := Vector2(pointer_x, y + h * pointer)
		var fill := Color(0.06, 0.05, 0.045, 0.94)
		var base := y - 1.5 * pointer             # over the plate's border, so the pointer joins it
		var pts := PackedVector2Array([Vector2(pointer_x - 7.0, base), Vector2(pointer_x + 7.0, base), tip])
		draw_colored_polygon(pts, fill)
		draw_polyline(PackedVector2Array([pts[0], tip, pts[1]]), Color(UIStyle.GOLD, 0.7), 1.0, true)
