class_name Sfx
extends Node
## Presentation-only sound effects (F02-13). Never touches game state or network rules.
## Voices live on one lazily created node under the scene-tree root and play on an "SFX"
## bus created at runtime. Sounds are rate-limited so multi-effect sequences stay readable.
## Only public presentation events are mapped (positions/amounts, never card identities).

const DIR := "res://assets/audio/sfx/"
## Asset extensions tried in order (asset_path).
const EXTENSIONS: PackedStringArray = [".wav", ".ogg"]
const BUS := "SFX"
const SETTINGS_PATH := "user://audio_settings.cfg"
## Automated runs read and write this file instead, so a test never depends on or changes the player's own
## audio settings (9 Dec 2026, batch 4: a muted player's file failed the sound-counting tests).
const TEST_SETTINGS_PATH := "user://test_audio_settings.cfg"


## The settings file in use: TEST_SETTINGS_PATH in automated runs (DeckStore's test switch), else SETTINGS_PATH.
static func settings_path() -> String:
	return TEST_SETTINGS_PATH if DeckStore.PATH == DeckStore.TEST_PATH else SETTINGS_PATH
const NAMES: PackedStringArray = [
	"card_draw", "card_play", "card_set", "summon", "select", "confirm", "cancel", "deny",
	"attack", "impact", "damage", "heal", "destroy", "buff", "debuff", "turn", "phase",
	"notice", "victory", "defeat", "exhaust", "fuse", "arcane", "spirit", "victory_big",
	"boom", "charge", "click_primary", "click_secondary", "back", "deck_add", "deck_remove", "chat",
	# D8 / B5 / D6 (2026-10-20): the summon set pieces, the Serpents' strike, sacrifice and AP changes.
	"fusion_vortex", "fusion_buildup", "fusion_impact", "arcane_choir", "arcane_impact", "spirit_shimmer", "spirit_impact",
	"card_slam", "serpent_coil", "serpent_strike", "sacrifice", "ap_gain", "ap_loss",
	# H1 WP-1 / WP-3 (design review 1.4.6): UI feedback cues and the low-HP heartbeat. A missing file
	# is silent (_stream_for returns null), so a name may be registered before its sound exists.
	"ui_hover", "panel_open", "panel_close", "tab", "toggle_on", "toggle_off", "hp_low_heartbeat",
	# H1 WP-9 (design review 1.4.6): the card hover (a paper slide), the reward reveal and pick, a
	# tutorial step done, and a toast.
	"card_hover", "reward_reveal", "reward_pick", "step_done",
	# J17 (22 Oct): the new-chat-message pop.
	"chat_pop",
	# K1 (23 Oct): the Spell / Trap spotlight cues (FxSpotlight).
	"spell_cast", "trap_spring",
	# L batch (5 Nov, design/owner-feedback-2026-11-05.md): names reserved up front so every feature
	# agent can call them; the ElevenLabs set supplies the files. Status application, one per status (L8):
	"status_rune", "status_retain", "status_reveal", "status_eternal", "status_burn", "status_pierce",
	"status_cleanse", "status_paralyse", "status_medic", "status_curse", "status_poison",
	"status_infiltrate", "status_blind", "status_nimble", "status_debilitate",
	# A Cleanse / Curse stack stopping an application, a status wearing off, Burn / Poison damage ticks.
	"status_blocked", "status_expire", "burn_tick", "poison_tick",
	# L23 Transform: the build-up and the transformation burst.
	"transform_charge", "transform_burst",
	# L5 sacrifice mode, L7 targeting (the arrow arms, a target locks in).
	"sacrifice_mode_on", "sacrifice_mode_off", "target_arm", "target_lock",
	# L9 Hypnotise and other control changes, L11 Shapeshifter Loak / Mimic copying a Unit's form.
	"control_steal", "control_return", "copy_form",
	# L18 the duel hourglass flipping, the low-time tick and warning; L16 the opponent-responding notice.
	"hourglass_flip", "timer_tick", "timer_warning", "opponent_responding", "prompt_alert",
	# Card movement and battle detail.
	"card_discard", "card_return", "card_shuffle", "card_flip", "stance_attack", "stance_defense",
	"block", "miss", "zone_pick",
	# Series, draft and menus (L3, L26, L28).
	"game_start", "series_point", "draft_reveal", "draft_pick", "coin_flip", "slider_tick",
	"customise_select",
	# M batch (owner, 9 Nov): choosing an item in any dropdown (OptionButton). A missing file borrows
	# another cue's file (FALLBACKS).
	"dropdown_select",
	# M batch (owner, 10 Nov): the draft offer's own hover (other card hovers keep card_hover).
	"draft_hover",
	# M batch (owner, 10 Nov): the Arcane and Spirit set pieces as one long cue each (build, impact, tail).
	"arcane_full", "spirit_full",
	# Owner (7 Dec): a Power's flourish, straight after its card_play (FxPlayer).
	"power_play",
	# Owner (10 Dec 2026; 11 Dec #13): a ticking clock on the player's move after 30 s without a click or 15 s without a mouse move (IdleClock).
	"clock_tick",
	# Owner (10 Dec 2026 b, #35): the gem shop's purchase success (a rising jingle into a fanfare chord; owner's pick).
	"gem_purchase",
	# Owner (10 Dec 2026 b, #35): the gems rattling into the pouch when the player continues from the success screen.
	"gem_pouch",
	# Owner (10 Dec 2026, evening; design/card-collection.md): the Treasure Spin. spin_tick is the short ding the spin
	# screen plays by hand each time a new card crosses the pointer (play_pitched); the rest are its set pieces.
	"spin_tick", "spin_start", "spin_land", "reveal_common", "reveal_foil", "reveal_gilded", "reveal_holo", "reveal_alt",
	# Owner (11 Dec 2026, #3): the spin's ~1 s wind-up before the strip is let go (spin_start plays at the release).
	"spin_windup",
	"room_burn",
	# Owner, 14 Dec 2026 (#29): the burning room's crackling fire, layered under the room_burn whoosh for the whole burn.
	"room_burn_crackle",
	"coin_land",
	# The Customise Card screen (10 Dec 2026, evening): buying a copy (coins into a card), equipping a border.
	"card_buy", "border_equip",
	# A card reaching a new mastery tier (an achievement flourish; MasteryNotice, at the end of a game).
	"mastery_tier",
	# Owner (11 Dec 2026, group O): a card's first copy unlocking (a sparkle clink layered on card_buy as its lock opens).
	"card_unlock",
	# Owner (11 Dec 2026, group L): the Team Touch Type boot splash, one click per keycap pressed (SplashScreens).
	"key_click",
	# Owner (14 Dec 2026, #23): an activated effect or a declared attack that does not resolve (a shutdown / fizzle).
	"effect_fizzle",
]
## F22 / F25: UI sounds. One user action makes exactly one UI sound: within one frame only the request
## with the highest priority plays (a later, higher one stops the earlier voice, a lower or equal one is
## dropped). So a button's own click and the meaningful sound its handler asks for (confirm, back, a
## deck edit) never both play, wherever either comes from.
const UI_PRIORITY := {
	"select": 0, "click_secondary": 1, "click_primary": 2,
	"tab": 2, "toggle_on": 2, "toggle_off": 2, "panel_open": 3, "panel_close": 3,
	"deck_add": 3, "deck_remove": 3, "cancel": 3, "confirm": 3, "reward_pick": 3, "reward_reveal": 4, "deny": 4, "back": 5,
	"slider_tick": 1, "dropdown_select": 2, "customise_select": 3, "card_buy": 3, "border_equip": 3, "draft_pick": 3, "sacrifice_mode_on": 4, "sacrifice_mode_off": 4,
}
## Cues that borrow another cue's file until their own asset exists (asset_path). The owner's chosen
## take for a name replaces the borrowed one as soon as `<name>.wav` / `.ogg` lands in DIR.
const FALLBACKS := {"dropdown_select": "select", "draft_hover": "card_hover",
	# The Treasure Spin's cues borrow the nearest existing sound until their own files land.
	"spin_tick": "slider_tick", "spin_start": "card_shuffle", "spin_land": "card_slam", "reveal_common": "card_flip",
	"reveal_foil": "reward_reveal", "reveal_gilded": "draft_reveal", "reveal_holo": "gem_purchase", "reveal_alt": "spirit_shimmer",
	"spin_windup": "charge",
	"room_burn": "destroy",
	# Until its own take lands, the Burn status's flames (borrowing room_burn would only double the whoosh).
	"room_burn_crackle": "status_burn",
	"coin_land": "coin_flip",
	"card_buy": "reward_pick", "border_equip": "customise_select",
	"card_unlock": "mastery_tier",
	"key_click": "slider_tick",
	"effect_fizzle": "status_blocked"}
## Owner, 8 Dec 2026: a unit moving zone (Nimble) sounds for the player watching it: the zone-pick cue the mover hears
## when they choose the zone.
const MOVE_SFX := "zone_pick"
## M batch: the cue of a user's choice in a dropdown (OptionButton.item_selected, which a scripted
## select() never emits, so building a form is silent).
const DROPDOWN_SFX := "dropdown_select"
## Popup meta: the row the hover cue last sounded for (-1: none since the list opened).
const POPUP_ROW_META := "_sfx_row"
## Hover cue (design review 1.4.6): at most one per HOVER_MIN_MS, pitch +/- HOVER_JITTER, quiet. It
## is not a UI action sound (it never replaces or blocks a click) and skips the game-sound limiter.
const HOVER_SFX := "ui_hover"
## The card variant of the hover cue (design review #32): a soft paper slide. Shares the limiter.
const CARD_HOVER_SFX := "card_hover"
## L1: the volume-slider step cue (shares the hover limiter).
const SLIDER_SFX := "slider_tick"
const HOVER_MIN_MS := 60
const HOVER_JITTER := 0.04
const HOVER_DB := 0.0
## Button meta: "none" silences a button's hover cue.
const HOVER_META := "sfx_hover"
## Button meta overriding the automatic click: a sound name, or "none" for silence.
const BUTTON_META := "sfx"
## Button meta set by UIStyle.primary_button: the gold family (else gold-filled styles are detected).
const FAMILY_META := "sfx_family"
const DROP := 0
const PLAY := 1
const REPLACE := 2
## L1: the ElevenLabs set pieces ring for 2-4 s, so a busy turn (a set piece, its slam, statuses,
## damage and UI clicks) holds more voices at once than the short procedural set did.
const POOL_SIZE := 16
const MIN_INTERVAL_MS := 70
const BURST_MAX := 4
const BURST_WINDOW_MS := 120
## Cues the burst cap never drops (they still count towards it, and the per-name MIN_INTERVAL_MS still
## applies, so one can never repeat into a roll). QA 2026-11-05: the turn-start draw shares its batch
## with `turn`, `ap_gain` and `phase`, and the draw, the one the player most needs, was the one dropped.
const BURST_EXEMPT := ["card_draw"]
## Owner, 11 Dec 2026: "I run the sfx about 50, can we make whatever that volume is the default at 80". The slider's
## range maps onto 0..MAX_GAIN of the old output, so the new default 80 plays as the old 50 (100 = the old 62.5); a
## volume saved before the change is converted once (SCALE_KEY) and keeps its loudness.
const MAX_GAIN := 0.625
const SCALE_KEY := "volume_scale_2"
const DEFAULT_VOLUME := 0.8

static var _instance: Sfx = null
static var _voices: Array[AudioStreamPlayer] = []
static var _streams: Dictionary = {}
static var _last_by_name: Dictionary = {}
static var _recent_starts: Array[int] = []
static var _volume: float = DEFAULT_VOLUME
static var _muted: bool = false
static var _loaded: bool = false
## Names of sounds actually started (bounded; dev/QA verification only).
static var debug_played: Array[String] = []
## UI sounds that won their frame, in order (bounded; also recorded when muted or headless; tests).
static var debug_ui: Array[String] = []
static var _ui_frame: int = -1
static var _ui_prio: int = -1
static var _ui_voice: AudioStreamPlayer = null
static var _hook: ButtonHook = null
static var _last_hover_ms: int = -100000
## Hover cues actually started (bounded; tests).
static var debug_hover: Array[String] = []


## Wires every BaseButton entering the tree to its click (see button_sound). Connected once.
class ButtonHook extends RefCounted:
	func on_added(n: Node) -> void:
		Sfx.wire_button(n)

	func on_pressed(b: BaseButton) -> void:
		if is_instance_valid(b) and not b.disabled:
			Sfx.play(Sfx.button_sound(b), 0.0, 0.03)

	func on_hovered(b: BaseButton) -> void:
		if is_instance_valid(b):
			Sfx.hover(b)

	func on_item_selected(_index: int, ob: OptionButton) -> void:
		if is_instance_valid(ob):
			Sfx.dropdown_selected(ob)

	func on_popup_input(ev: InputEvent, pm: PopupMenu) -> void:
		if ev is InputEventMouseMotion and is_instance_valid(pm):
			Sfx.popup_hover(pm, Sfx.popup_row_at(pm, (ev as InputEventMouseMotion).position.y))

	func on_popup_focused(id: int, pm: PopupMenu) -> void:
		if is_instance_valid(pm):
			Sfx.popup_hover(pm, pm.get_item_index(id))

	func on_popup_shown(pm: PopupMenu) -> void:
		if is_instance_valid(pm):
			pm.set_meta(Sfx.POPUP_ROW_META, -1)


## Plays sound `name` at `volume_db` with random pitch jitter (+/- fraction).
## Safe no-op if muted, unknown, rate-limited, or the scene tree is not available yet.
static func play(name: String, volume_db: float = 0.0, pitch_jitter: float = 0.04) -> void:
	if name == "" or not NAMES.has(name):
		return
	if UI_PRIORITY.has(name):
		_play_ui(name, volume_db, pitch_jitter)
		return
	_start(name, volume_db, pitch_jitter)


## Plays game sound `name` at `volume_db` from `from_sec` seconds into its file, at normal speed and pitch
## (7 Dec audit, item 6: a set-piece cue whose animation is sped up starts further in, so its impact still
## lands on the visual; FxPlayer.cue_start). `from_sec` <= 0 is play() without pitch jitter.
static func play_from(name: String, volume_db: float, from_sec: float) -> void:
	if from_sec <= 0.0 or UI_PRIORITY.has(name):
		play(name, volume_db, 0.0)
		return
	if name == "" or not NAMES.has(name):
		return
	_start(name, volume_db, 0.0, true, from_sec)


## Plays sound `name` at `volume_db` (no jitter, outside the rate limiter) and returns its voice, for a caller that
## shapes it over time (the burning room's crackle fades with its animation, owner 14 Dec 2026, #29). Null when muted,
## silent, unknown or every voice is busy. The voice goes back to the pool when it stops.
static func play_voice(name: String, volume_db: float = 0.0) -> AudioStreamPlayer:
	if name == "" or not NAMES.has(name):
		return null
	return _start(name, volume_db, 0.0, false)


## Plays sound `name` at exactly `pitch` (no jitter), outside the game-sound rate limiter: the caller paces it
## itself (the spin screen's manual tick plays once per card crossing the pointer, owner 10 Dec 2026). True when a
## voice started (false when muted, silent, unknown or every voice is busy).
static func play_pitched(name: String, volume_db: float, pitch: float, from_sec: float = 0.0) -> bool:
	if name == "" or not NAMES.has(name):
		return false
	var v := _start(name, volume_db, 0.0, false, from_sec)
	if v == null:
		return false
	v.pitch_scale = clampf(pitch, 0.25, 4.0)
	return true


## F22 / F25: the coalescing decision for UI sound `name` requested in process frame `frame`: PLAY (first
## UI sound of the frame), REPLACE (outranks the one already playing this frame) or DROP.
static func ui_decide(name: String, frame: int) -> int:
	if frame != _ui_frame:
		return PLAY
	return REPLACE if int(UI_PRIORITY.get(name, 0)) > _ui_prio else DROP


static func _play_ui(name: String, volume_db: float, pitch_jitter: float) -> void:
	var frame := Engine.get_process_frames()
	var d := ui_decide(name, frame)
	if d == DROP:
		return
	if d == REPLACE:
		if is_instance_valid(_ui_voice) and _ui_voice.playing:
			_ui_voice.stop()
		if not debug_ui.is_empty():
			debug_ui.pop_back()
	_ui_frame = frame
	_ui_prio = int(UI_PRIORITY[name])
	debug_ui.append(name)
	if debug_ui.size() > 200:
		debug_ui.remove_at(0)
	# The rate limiter is for bursts of game sounds; UI is already one per frame and never dropped by FX.
	_ui_voice = _start(name, volume_db, pitch_jitter, false)


## Forgets the UI sound of the current frame (tests).
static func _reset_ui() -> void:
	_ui_frame = -1
	_ui_prio = -1
	_ui_voice = null
	debug_ui.clear()


## The hover cue of button `b` (ui_hover), rate-limited to one per HOVER_MIN_MS. Silent for a
## disabled button or one whose HOVER_META is "none". Returns true when it played.
static func hover(b: BaseButton) -> bool:
	if b.disabled or String(b.get_meta(HOVER_META, "")) == "none":
		return false
	return hover_at(Time.get_ticks_msec())


## The hover rate limit at clock `now_ms` (injectable for tests): true (and records it) when the
## last hover cue is at least HOVER_MIN_MS old; the sound `cue` (ui_hover, or the card variant)
## starts when the tree is available. Every hover cue shares the one limiter.
static func hover_at(now_ms: int, cue: String = HOVER_SFX) -> bool:
	if now_ms - _last_hover_ms < HOVER_MIN_MS:
		return false
	_last_hover_ms = now_ms
	debug_hover.append(cue)
	if debug_hover.size() > 200:
		debug_hover.remove_at(0)
	_start(cue, HOVER_DB, HOVER_JITTER, false)
	return true


## The hover cue of a non-button target (a deck tile, a reward tile): ui_hover, rate-limited.
static func hover_item() -> bool:
	return hover_at(Time.get_ticks_msec())


## The hover cue of a card (hand, draft, rewards, catalogue, pile browser): the paper slide,
## rate-limited with the other hover cues so sweeping across a row never chatters. `cue` picks a
## screen's own card hover (the draft offer's draft_hover).
static func hover_card(cue: String = CARD_HOVER_SFX) -> bool:
	return hover_at(Time.get_ticks_msec(), cue)


## L1: a volume slider step: the soft bead click, rate-limited with the hover cues so a fast drag
## never chatters. Returns true when it played.
static func slider_tick() -> bool:
	return hover_at(Time.get_ticks_msec(), SLIDER_SFX)


## Forgets the hover limiter (tests).
static func _reset_hover() -> void:
	_last_hover_ms = -100000
	debug_hover.clear()


## The click a button makes (F25): its BUTTON_META override, toggle_on / toggle_off for check boxes
## and toggle switches, "back" for Back / Cancel / Close / Exit / Leave, the gold "click_primary" for
## primary (gold) buttons and menu items, else "click_secondary".
static func button_sound(b: BaseButton) -> String:
	if b.has_meta(BUTTON_META):
		var v := String(b.get_meta(BUTTON_META))
		return "" if v == "none" else v
	if b is CheckBox or b is CheckButton:
		return "toggle_on" if b.button_pressed else "toggle_off"
	var text := ""
	if b is MenuItem:
		text = (b as MenuItem).label_text
	elif b is Button:
		text = (b as Button).text
	if is_back_text(text):
		return "back"
	if b is MenuItem or String(b.get_meta(FAMILY_META, "")) == "primary" or _is_gold(b):
		return "click_primary"
	return "click_secondary"


## True for the labels of navigation-back controls ("Back", "< Back", "Back to menu", "Cancel", "Close",
## "Exit tutorial", "Leave").
static func is_back_text(text: String) -> bool:
	var s := text.strip_edges().to_lower()
	while s != "" and s[0] in ["<", "‹", "←", "«", "◂", "◀", " "]:
		s = s.substr(1)
	return s.begins_with("back") or s == "cancel" or s == "close" or s.begins_with("exit") or s.begins_with("leave")


## A gold-filled button style (the yellow family) that was not made by primary_button.
static func _is_gold(b: BaseButton) -> bool:
	if not b.has_theme_stylebox_override("normal"):
		return false
	var sb := b.get_theme_stylebox("normal") as StyleBoxFlat
	if sb == null:
		return false
	var c := sb.bg_color
	return c.a > 0.5 and c.s > 0.4 and c.v > 0.55 and c.h > 0.08 and c.h < 0.17


## Connects every button that enters the scene tree from now on (and those already in it) to its
## click. Idempotent; JuicyButton, MenuItem and main call it.
static func install_button_sounds() -> void:
	if _hook != null:
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	_hook = ButtonHook.new()
	tree.node_added.connect(_hook.on_added)
	if tree.root != null:
		_wire_tree(tree.root)
	install_focus_watch()
	TooltipGuard.install()   # 7 Dec 2026 (O9): a tooltip never sits under the pointer and eats its click
	EnterKey.install()   # owner, 14 Dec 2026 (#21): Enter presses the topmost modal's or screen's main button


static func _wire_tree(n: Node) -> void:
	wire_button(n)
	for c in n.get_children():
		_wire_tree(c)


## Gives button `n` its click once (no-op for other nodes or when already wired). A dropdown
## (OptionButton) also gets the dropdown_select cue for a chosen item, and its list (and any other
## PopupMenu) the hover cue as the pointer or the arrow keys move from item to item.
static func wire_button(n: Node) -> void:
	if _hook == null:
		return
	if n is PopupMenu:
		wire_popup(n as PopupMenu)
		return
	if not (n is BaseButton) or n.has_meta("_sfx_wired"):
		return
	n.set_meta("_sfx_wired", true)
	(n as BaseButton).pressed.connect(_hook.on_pressed.bind(n))
	(n as BaseButton).mouse_entered.connect(_hook.on_hovered.bind(n))
	if n is OptionButton:
		(n as OptionButton).item_selected.connect(_hook.on_item_selected.bind(n))
		wire_popup((n as OptionButton).get_popup())


## Gives PopupMenu `pm` the hover cue (once): a new row under the pointer, or a row reached with the
## arrow keys, plays ui_hover through the shared hover limiter. No-op before install_button_sounds().
static func wire_popup(pm: PopupMenu) -> void:
	if _hook == null or pm == null or pm.has_meta("_sfx_wired"):
		return
	pm.set_meta("_sfx_wired", true)
	pm.set_meta(POPUP_ROW_META, -1)
	pm.window_input.connect(_hook.on_popup_input.bind(pm))
	pm.id_focused.connect(_hook.on_popup_focused.bind(pm))
	pm.about_to_popup.connect(_hook.on_popup_shown.bind(pm))


## The dropdown cue for a user's choice in dropdown `ob`: one dropdown_select per choice (a UI
## sound, so a handler's weightier cue in the same frame wins instead). Silent when the dropdown's
## BUTTON_META is "none".
static func dropdown_selected(ob: OptionButton) -> void:
	if String(ob.get_meta(BUTTON_META, "")) == "none":
		return
	play(DROPDOWN_SFX, 0.0, 0.03)


## The row of PopupMenu `pm` at local height `y` (px, the popup window's own coordinates), or -1
## outside its items or on a separator / disabled item. Godot exposes no item rects, so the rows are
## taken as equal slices of the panel's content height: right for the plain text lists the game
## uses (no separators, no scrolling).
static func popup_row_at(pm: PopupMenu, y: float) -> int:
	var n := pm.item_count
	if n <= 0:
		return -1
	var top := 0.0
	var bottom := 0.0
	var sb := pm.get_theme_stylebox(&"panel")
	if sb != null:
		top = sb.get_margin(SIDE_TOP)
		bottom = sb.get_margin(SIDE_BOTTOM)
	var h := float(pm.size.y) - top - bottom
	if h <= 0.0 or y < top or y >= top + h:
		return -1
	var row := clampi(floori((y - top) / (h / float(n))), 0, n - 1)
	if pm.is_item_separator(row) or pm.is_item_disabled(row):
		return -1
	return row


## The hover cue for row `row` of PopupMenu `pm`: plays (rate-limited with every hover cue) only
## when the row differs from the last one that sounded in this list. Returns true when it played.
static func popup_hover(pm: PopupMenu, row: int) -> bool:
	if row < 0 or int(pm.get_meta(POPUP_ROW_META, -1)) == row:
		return false
	pm.set_meta(POPUP_ROW_META, row)
	return hover_at(Time.get_ticks_msec())


static func _start(name: String, volume_db: float, pitch_jitter: float, limit: bool = true, from_sec: float = 0.0) -> AudioStreamPlayer:
	if not _loaded:
		load_settings()
	if _muted:
		return null
	var stream: AudioStream = _stream_for(name)
	if stream == null:
		return null
	var voice: AudioStreamPlayer = _free_voice()
	if voice == null:
		return null
	if limit and not _allow(name, Time.get_ticks_msec()):
		return null
	voice.stream = stream
	voice.volume_db = volume_db
	voice.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	voice.play(maxf(from_sec, 0.0))
	debug_played.append(name)
	if debug_played.size() > 200:
		debug_played.remove_at(0)
	return voice


## Maps a public presentation event `e` (a log `fx` entry) to a sound name, or "" for silence.
## `me` is the local player index (used for victory/defeat perspective).
static func for_fx(e: Dictionary, me: int) -> String:
	match String(e.get("k", "")):
		"draw":
			return "card_draw"
		"reveal":    # #9 (10 Dec 2026 b): a set Spell/Trap turned face up by an effect (no longer a status)
			return "status_reveal"
		"shuffle":   # M batch: cards shuffled into a deck (Spent recycled into Draw)
			return "card_shuffle"
		"play":
			return "card_set" if String(e.get("zone", "")) == "backrow" else "card_play"
		"summon":
			return "summon"
		"attack":
			return "attack"
		"hp":
			return "heal" if float(e.get("d", 0)) > 0.0 else "damage"
		"ap":
			var dap := float(e.get("d", 0))
			return "ap_gain" if dap > 0.0 else ("ap_loss" if dap < 0.0 else "")
		"sacrifice":
			return "sacrifice"
		"control":
			# L9: Hypnotise takes a unit, and it goes back at end of turn.
			return "control_return" if bool(e.get("back", false)) else "control_steal"
		"destroy":
			return "exhaust" if String(e.get("dest", "spent")) == "exhaust" else "destroy"
		"exhaust":
			return "exhaust"
		"discard":
			return "card_discard"   # L1: the end-of-turn discard to Spent (a count, never the cards)
		"to_hand":
			return "card_return"    # QA final: a card added to a Hand by an effect (identity redacted per seat)
		"miss":
			return ""               # owner, 14 Dec 2026 (#23): the "fizzle" beside it carries the stopped attack's cue
		"fizzle":
			return "effect_fizzle"  # owner, 14 Dec 2026 (#23): a resolution was stopped (EffectEngine.fizzle_fx)
		"stance":
			return "stance_defense" if String(e.get("to", "")) == "def" else "stance_attack"   # L1
		"move":
			# Owner, 8 Dec 2026: the opponent's Nimble move is heard; the mover heard their own zone pick.
			return "" if int(e.get("at", {}).get("p", -1)) == me else MOVE_SFX
		"stat":
			# L1: ATK / DEF changes were silent; a net gain shimmers up, a net loss sinks.
			var net := float(e.get("atk", 0)) + float(e.get("def", 0))
			return "buff" if net > 0.0 else ("debuff" if net < 0.0 else "")
		"status":
			var s: String = String(e.get("s", ""))
			return "buff" if (s == "rune" or CardDB.is_buff(s)) else "debuff"
		"turn":
			return "turn"
		"phase":
			return "phase"
		"game_over":
			return "victory" if int(e.get("winner", -1)) == me else "defeat"
	return ""


## L1: the hit sound of an attack into a unit: "block" (a shield clang) when the defender's public
## view `defender` shows Defense stance, else "impact". Units on the field are face up, so the stance
## is public; a missing view (the slot was empty or changed) falls back to "impact".
static func hit_for(defender: Variant) -> String:
	if defender is Dictionary and String((defender as Dictionary).get("stance", "")) == "def":
		return "block"
	return "impact"


## Sets master SFX volume (linear 0..1, clamped) and persists it.
static func set_volume(linear: float) -> void:
	_volume = clampf(linear, 0.0, 1.0)
	_apply_bus()
	_save()


## Returns the master SFX volume (linear 0..1).
static func get_volume() -> float:
	return _volume


## Mutes/unmutes all SFX and persists the choice.
static func set_muted(on: bool) -> void:
	_muted = on
	_apply_bus()
	_save()


## Returns whether SFX are muted.
static func is_muted() -> bool:
	return _muted


## Loads persisted settings (defaults: volume 0.5, unmuted, sound kept when unfocused) and applies
## them to the bus.
static func load_settings() -> void:
	_loaded = true
	_volume = DEFAULT_VOLUME
	_muted = false
	_mute_unfocused = false
	var cf := ConfigFile.new()
	var old_scale := false
	if cf.load(settings_path()) == OK:
		_volume = clampf(float(cf.get_value("audio", "volume", DEFAULT_VOLUME)), 0.0, 1.0)
		old_scale = cf.has_section_key("audio", "volume") and not bool(cf.get_value("audio", SCALE_KEY, false))
		_muted = bool(cf.get_value("audio", "muted", false))
		_mute_unfocused = bool(cf.get_value("audio", "mute_unfocused", false))
	if old_scale:
		_volume = rescaled(_volume)   # saved on the old scale: same loudness on the new one, saved once
		_save()
	_apply_bus()
	_apply_focus_mute()


# ---------------------------------------------------------------- mute when unfocused (M batch, 10 Nov)

## Settings option: silence the whole game (music and effects, the Master bus) while its window is
## not focused. Off by default; persisted with the other audio settings.
static var _mute_unfocused: bool = false
## True while the game window has lost focus (set by FocusWatch).
static var _unfocused: bool = false
static var _focus_watch: Node


## Whether the game goes silent while its window is unfocused.
static func mute_when_unfocused() -> bool:
	return _mute_unfocused


## Turns "mute when unfocused" on or off and persists it.
static func set_mute_when_unfocused(on: bool) -> void:
	_mute_unfocused = on
	_apply_focus_mute()
	_save()


## Records the window's focus (FocusWatch, or a test) and applies the mute.
static func set_window_focused(focused: bool) -> void:
	_unfocused = not focused
	_apply_focus_mute()


## True while the Master bus is held silent by "mute when unfocused".
static func focus_muted() -> bool:
	return _mute_unfocused and _unfocused


## Applies the Master bus mute: "mute when unfocused" while unfocused, or an agent's run (agent_muted).
static func _apply_focus_mute() -> void:
	AudioServer.set_bus_mute(0, focus_muted() or agent_muted())


# ---------------------------------------------------------------- agent runs start silent (owner, 11 Dec 2026)

## Owner, 11 Dec 2026: "make it a setting so that when the agents open a new game to run/test something it turns
## music/sfx off by default". A windowed game started by a Claude agent (Claude Code's shell sets CLAUDECODE=1, and the
## game inherits it) or as a dev script (`-s res://src/dev/...`) runs with the Master bus silent, for that run only:
## nothing is saved, so the player's own audio settings are never changed. The setting is the environment variable
## AGENT_AUDIO_ENV: "on" keeps the sound in such a run (an agent checking how something sounds), "off" silences any
## run. Headless runs (the test suite) have no sound anyway and are left alone.
const AGENT_AUDIO_ENV := "LEGION_AGENT_AUDIO"
static var _agent_muted: Variant = null


## True while this run is an agent's or a dev script's and so starts silent (decided once per run).
static func agent_muted() -> bool:
	if _agent_muted == null:
		_agent_muted = agent_mute_for(OS.get_environment(AGENT_AUDIO_ENV), OS.get_environment("CLAUDECODE"),
			OS.get_cmdline_args(), DisplayServer.get_name())
	return bool(_agent_muted)


## The decision, from the AGENT_AUDIO_ENV choice, the CLAUDECODE variable, the engine's command line and the display
## server's name (pure; tests).
static func agent_mute_for(choice: String, claudecode: String, args: PackedStringArray, display: String) -> bool:
	match choice.strip_edges().to_lower():
		"on", "1", "true", "yes":
			return false
		"off", "0", "false", "no":
			return true
	if display == "headless":
		return false
	return claudecode.strip_edges() == "1" or args.has("-s") or args.has("--script")


## Overrides the decision for this run (tests); null decides again from the environment.
static func set_agent_muted(on: Variant) -> void:
	_agent_muted = on
	_apply_focus_mute()


## Adds the FocusWatch node to the tree once (idempotent; install_button_sounds calls it at startup).
static func install_focus_watch() -> void:
	if _focus_watch != null and is_instance_valid(_focus_watch):
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	_focus_watch = FocusWatch.new()
	_focus_watch.name = "SfxFocusWatch"
	tree.root.add_child.call_deferred(_focus_watch)
	_apply_focus_mute()   # an agent's run starts silent (agent_muted)


## Receives the OS's application focus notifications for "mute when unfocused".
class FocusWatch extends Node:
	func _notification(what: int) -> void:
		if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
			Sfx.set_window_focused(false)
		elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
			Sfx.set_window_focused(true)


## Rate limiter with injectable clock: false if `name` repeated within MIN_INTERVAL_MS or more
## than BURST_MAX sounds started within BURST_WINDOW_MS (except a BURST_EXEMPT cue). Records the start
## when allowed.
static func _allow(name: String, now_ms: int) -> bool:
	if _last_by_name.has(name) and now_ms - int(_last_by_name[name]) < MIN_INTERVAL_MS:
		return false
	while not _recent_starts.is_empty() and now_ms - _recent_starts[0] >= BURST_WINDOW_MS:
		_recent_starts.pop_front()
	if _recent_starts.size() >= BURST_MAX and not BURST_EXEMPT.has(name):
		return false
	_last_by_name[name] = now_ms
	_recent_starts.append(now_ms)
	return true


## Clears the rate limiter history (tests).
static func _reset_limiter() -> void:
	_last_by_name.clear()
	_recent_starts.clear()


## A volume saved on the old full-loudness scale, on the new scale (same loudness, capped at the new maximum).
static func rescaled(old: float) -> float:
	return clampf(old / MAX_GAIN, 0.0, 1.0)


static func _save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("audio", SCALE_KEY, true)
	cf.set_value("audio", "volume", _volume)
	cf.set_value("audio", "muted", _muted)
	cf.set_value("audio", "mute_unfocused", _mute_unfocused)
	cf.save(settings_path())


static func _ensure_bus() -> int:
	var idx: int = AudioServer.get_bus_index(BUS)
	if idx == -1:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, BUS)
		AudioServer.set_bus_send(idx, "Master")
		_apply_focus_mute()   # an agent's run is silent from its first sound (agent_muted)
	return idx


static func _apply_bus() -> void:
	var idx: int = _ensure_bus()
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(_volume * MAX_GAIN, 0.0001)))
	AudioServer.set_bus_mute(idx, _muted or _volume <= 0.0)


## The asset path of sound `name`: `<name>.wav`, else `<name>.ogg` (L1: the ElevenLabs set may ship a
## long cue as Ogg Vorbis), else the file of its FALLBACKS cue, or "" when none exists (the sound is
## then silent).
static func asset_path(name: String) -> String:
	for ext in EXTENSIONS:
		var path: String = DIR + name + ext
		if ResourceLoader.exists(path):
			return path
	if FALLBACKS.has(name):
		return asset_path(String(FALLBACKS[name]))
	return ""


## True when sound `name` has an asset file (tests and QA).
static func has_asset(name: String) -> bool:
	return asset_path(name) != ""


## Seconds of sound `name`'s file (its fallback's when it has none), or 0 when it has no file.
static func length_of(name: String) -> float:
	var s := _stream_for(name)
	return s.get_length() if s != null else 0.0


## Stops every voice now playing sound `name`'s file (owner, 11 Dec 2026, #3: the spin's wind-up cut short when the
## player skips it). True when a voice stopped.
static func stop(name: String) -> bool:
	var s: AudioStream = _streams.get(name) as AudioStream
	if s == null:
		return false
	var hit := false
	for v in _voices:
		if is_instance_valid(v) and v.playing and v.stream == s:
			v.stop()
			hit = true
	return hit


static func _stream_for(name: String) -> AudioStream:
	if _streams.has(name):
		return _streams[name] as AudioStream
	var path := asset_path(name)
	var s: AudioStream = null
	if path != "":
		s = load(path) as AudioStream
	_streams[name] = s
	return s


## Creates the voice pool now so the first sounds of a screen are not dropped, and loads the streams of `names`
## (owner, 11 Dec 2026: the splash's first key click was the game's first sound, and the pool dropped it).
static func warm_up(names: Array = []) -> void:
	_free_voice()
	for n in names:
		if NAMES.has(String(n)):
			_stream_for(String(n))


## Returns an idle voice from the pool (creating the pool on first use), or null if all busy.
static func _free_voice() -> AudioStreamPlayer:
	if not is_instance_valid(_instance):
		var tree := Engine.get_main_loop() as SceneTree
		if tree == null or tree.root == null:
			return null
		_ensure_bus()
		_instance = Sfx.new()
		_instance.name = "Sfx"
		_voices.clear()
		for i in POOL_SIZE:
			var p := AudioStreamPlayer.new()
			p.bus = BUS
			_instance.add_child(p)
			_voices.append(p)
		tree.root.add_child.call_deferred(_instance)
	if not _instance.is_inside_tree():
		return null   # first frame: the pool joins the tree deferred; drop this sound
	for v in _voices:
		if is_instance_valid(v) and not v.playing:
			return v
	return null
