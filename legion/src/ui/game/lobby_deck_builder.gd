class_name LobbyDeckBuilder
extends Control
## The deck builder over the deck stage of a series (owner, 11 Dec 2026, #6: "Allow adding a new deck in the pre-game
## lobby deck select screen"): the deck stage's New Deck tile (DeckSelectView) opens the game's own DeckBuilder on a new
## deck as a full page over the game screen, in place, so the series, its network session and the lobby never close
## or change while it is open: nothing here talks to the session, and the deck stage under it keeps following it.
## The builder's top bar reads "NEW DECK" between diamonds (no Decks / Cards tabs: those lead out of the series) and its
## crumb names the deck stage; Back, Esc, Save deck (a save returns here, as on the Decks page) close it. `finished`
## then tells the deck stage the saved deck's name ("" when nothing was saved), which it selects.
## While it shows, the game screen's own keys are off (its shortcuts would act on the page under it) and come back as it
## closes. The builder's menu (Settings, Main menu, Quit to desktop) and the gem shop open inside this page
## (GiltTopBar.SCREEN_ROOT_META). It fades in and out (at once under Reduce motion).
##
##   var lb := LobbyDeckBuilder.open(game_screen, "Choose your deck")
##   lb.finished.connect(func(saved_name: String): ...)

## The builder closed: `saved_name` is the deck it saved ("" when none was).
signal finished(saved_name: String)

const TITLE := "New deck"
const FADE_IN_S := 0.2
const FADE_OUT_S := 0.18

## The builder on the page.
var builder: DeckBuilder
## The screen it opened over (its input is off while this shows).
var host: Control

var _host_input := [true, true, true]
var _done := false


## Opens the builder on a new deck over `p_host` (a GameScreen), its crumb reading `back_text`. Returns the page (null
## without a host).
static func open(p_host: Control, back_text: String = "Back") -> LobbyDeckBuilder:
	if p_host == null or not is_instance_valid(p_host):
		return null
	var lb := LobbyDeckBuilder.new()
	lb.host = p_host
	p_host.add_child(lb)
	lb._build(back_text)
	return lb


func _init() -> void:
	name = "LobbyDeckBuilder"
	z_index = UiLayers.LOBBY_BUILDER
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_meta(GiltTopBar.SCREEN_ROOT_META, true)


func _build(back_text: String) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	builder = DeckBuilder.new()
	builder.back_to_decks = false
	add_child(builder)
	builder.new_deck()
	var bar := builder.header
	bar.back_button.text = back_text
	bar.title_box.add_theme_constant_override("separation", 14)
	bar.set_title(TITLE)
	builder.closed.connect(_on_closed)
	if host != null:
		_host_input = [host.is_processing_input(), host.is_processing_unhandled_input(),
			host.is_processing_unhandled_key_input()]
		host.set_process_input(false)
		host.set_process_unhandled_input(false)
		host.set_process_unhandled_key_input(false)
		var f := host.get_viewport().gui_get_focus_owner() if host.is_inside_tree() else null
		if f != null and not is_ancestor_of(f):
			f.release_focus()
	Sfx.play("panel_open")
	if not UIStyle.reduce_motion and is_inside_tree():
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, UIStyle.dur(FADE_IN_S)).set_trans(Tween.TRANS_SINE) \
			.set_ease(Tween.EASE_OUT)


## True until the page starts closing.
func is_open() -> bool:
	return not _done


## The builder left (Back, Esc, or after Save deck): hands the saved deck's name on and fades the page out.
func _on_closed() -> void:
	if _done:
		return
	_done = true
	var saved := builder.loaded_name() if builder != null and builder.has_saved_deck_loaded() else ""
	_restore_host()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	finished.emit(saved)
	if UIStyle.reduce_motion or not is_inside_tree():
		queue_free()
		return
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, UIStyle.dur(FADE_OUT_S)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)


func _restore_host() -> void:
	if host == null or not is_instance_valid(host):
		return
	host.set_process_input(bool(_host_input[0]))
	host.set_process_unhandled_input(bool(_host_input[1]))
	host.set_process_unhandled_key_input(bool(_host_input[2]))


func _exit_tree() -> void:
	if not _done:
		_restore_host()   # freed with the page still open (the series left): nothing to hand back
