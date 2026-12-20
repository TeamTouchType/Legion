class_name MapRoom
extends Control
## One room on the campaign map (CampaignMapScreen): a tilted card pinned to the parchment, with its badge on the card's
## bottom edge. A fight shows its encounter deck's unit card (the real card face), a ? or rest room its own card back, the
## Draft node the player's. While the room can be entered it pulses in the game's "can act" blue (CardOverlays.ready_glow);
## out of reach it is greyed. Hovering lifts it a little and outlines it in its kind's colour (the boss: a ring of fire); a
## combat that can be entered keeps its blue glow instead, so the two never stack into a double border.
##
## Once done, a fight's card burns and stays charred (burn, with its crackle), a ? or rest room flips over to its done back
## (flip); both are marked with a check, or the rewards' present while those are still being picked.

## The pinned card (2:3); an elite's and the boss's are bigger. The badge, centred on the card's bottom edge, and the boss's.
const CARD := Vector2(84, 126)
const ELITE_CARD := Vector2(98, 147)
const BOSS_CARD := Vector2(180, 270)
const BADGE := 34.0
const BOSS_BADGE := 48.0
## The margin of the node around its card (room for the glow, the badge and the hover outline).
const PAD := 18.0
## The backs of the rooms that flip over once done; a visited one shows it from then on.
const DONE_ART := {"unknown": "res://assets/art/campaign/question_complete.png",
	"rest": "res://assets/art/campaign/rest_complete.png"}
## The flip: seconds for the whole turn, the lift and the swell at its middle, and how dark the card is when edge-on.
const FLIP_S := 0.55
const FLIP_LIFT := 10.0
const FLIP_SWELL := 0.1
const FLIP_SHADE := 0.55
## The marks at the card's top right (CardFrame.mark), in the top bar icons' own colour (GiltIconButton.ringed).
const DONE_MARK := "check"
const REWARDS_ICON := "gift"
const MARK_COL := Gilt.PARCH
## How opaque a greyed room is.
const GREY_A := 0.38
## The boss's hover: its ring of fire's reach out from the card's edge and the rect's extra margin.
const FIRE_REACH := 30.0
const FIRE_MARGIN := 8.0
## The hover: the outline by kind, and the nudge (lift in px, grow) eased in over HOVER_S.
const HOVER_LINE := Color("fff1c8")
const HOVER_DANGER := Color("ff5a4a")
const HOVER_UNKNOWN := Color("c49bff")
const HOVER_REST := Color("ff9a3c")
const HOVER_LIFT := 4.0
const HOVER_GROW := 0.07
const HOVER_S := 0.14
## The blue glow is drawn this much bolder than at the cards' small map size, so it reads on the light parchment.
const REACH_GLOW_K := 1.8
const CARD_LINE := Color("d4af6acc")
const ELITE_LINE := Color("e0605a")
const UNKNOWN_LINE := Color("b98af0")
## The pause before the burn or the flip starts, and the burn's length (s).
const BURN_DELAY := 0.5
const BURN_S := 1.6
## The burn's parts (shares of its `secs`): the char sets in at CHAR_AT for CHAR_DUR; then the embers stop and die out
## over EMBER_LIFE seconds (their lifetime). With BURN_S the whole animation runs 1.6 x 1.15 + 0.9 = 2.74 s (burn_length).
const CHAR_AT := 0.55
const CHAR_DUR := 0.6
const EMBER_LIFE := 0.9
## The crackle under the burn's whoosh: it rises over CRACKLE_RISE, burns at CRACKLE_DB and fades over CRACKLE_FADE to end
## with the last embers (crackle_envelope).
const CRACKLE := "room_burn_crackle"
const CRACKLE_RISE := 0.12
const CRACKLE_FADE := 0.9
const CRACKLE_DB := -4.0
const BURN_SHADER := preload("res://src/ui/campaign/burn.gdshader")
const FIRE_SHADER := preload("res://src/ui/campaign/canvas_campaign_fire_ring.gdshader")

signal pressed(id: int)
signal hovered(id: int, on: bool)
## A right-click on a fight's card (its details).
signal inspect_requested(id: int)
var id := -1
var kind := ""
## The tilted card node: the card face, its frame and its badge are its children.
var tilt: Control
## The card face taking the burn material (a CardWidget, or a card back).
var card: Control
var frame: CardFrame
var reachable := false
## The map is only being viewed (CampaignMapScreen.peek): the room cannot be entered, so no hand cursor.
var peeked := false
var visited := false
var passed := false
## Its rewards are still to be picked (or it has not burnt yet): the present in place of the check.
var unpicked := false
## A click on it returns to the page the map is viewed from (CampaignMapScreen).
var leads_back := false
## True when the player can no longer reach the room (CampaignMapScreen.out_of_reach).
var off_route := false
## A ? or rest room's card back, and the back it shows once done; null for the other rooms.
var back_tex: Texture2D
var done_tex: Texture2D
## The boss's ring of fire, null for the other rooms.
var fire: ColorRect
## 0..1: how greyed the room is drawn (CampaignMapScreen's dims: out of reach, or off the hovered routes).
var dim := 0.0
## True while the card turns over (flip).
var flipping := false
## True from the moment its burn or flip is asked for until the card has changed: meanwhile `apply` leaves the card's char, its
## back and its mark to the animation.
var changing := false
## Where the room rests on the map (the hover lifts it from here).
var home := Vector2.ZERO
var _hover := false
## 0..1: how far the hover look (outline, lift, grow) has eased in.
var _hover_k := 0.0
var _hover_tw: Tween


## The room of kind `p_kind` and id `p_id` with its card pinned: `r` is the map's room (its "kind", its tilt "rot" and, for a
## fight, the card "art" it shows).
static func make(p_id: int, p_kind: String, r: Dictionary) -> MapRoom:
	var sz := card_size(p_kind)
	var node := MapRoom.new(p_id, p_kind, sz + Vector2(PAD, PAD) * 2.0)
	node.pivot_offset = node.size / 2.0
	node._pin_card(r, sz)
	return node


func _init(p_id: int, p_kind: String, sz: Vector2) -> void:
	id = p_id
	kind = p_kind
	name = "Room%d" % id
	size = sz
	custom_minimum_size = sz
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(set_hover.bind(true))
	mouse_exited.connect(set_hover.bind(false))


func _ready() -> void:
	set_process(reachable and not UIStyle.reduce_motion)


## The blue glow breathes (CardOverlays.ready_pulse, steady under reduced motion): redrawn each frame while
## the room can be entered.
func _process(_d: float) -> void:
	queue_redraw()


## True while the pointer is over the room.
func hovering() -> bool:
	return _hover


## The hover look on or off: the outline, a small lift and grow (eased; at once with reduced motion), the
## preview; the hovered room is drawn over its neighbours.
func set_hover(on: bool) -> void:
	if _hover == on:
		return
	_hover = on
	if on and get_parent() != null:
		get_parent().move_child(self, -1)   # over its neighbours; still under the marker (drawn after PinnedNodes)
	hovered.emit(id, on)
	var to := 1.0 if on else 0.0
	if UIStyle.reduce_motion or not is_inside_tree():
		if _hover_tw != null:
			_hover_tw.kill()
		_set_hover_k(to)
		return
	_hover_tw = UIStyle.ease_to(self, _hover_tw, _set_hover_k, _hover_k, to, UIStyle.dur(HOVER_S), Tween.TRANS_SINE, Tween.EASE_OUT)


func _set_hover_k(k: float) -> void:
	_hover_k = k
	# The lift is smaller than the grow at the room's foot, so the pointer never slips off its lower edge.
	var motion := 0.0 if UIStyle.reduce_motion else k
	scale = Vector2.ONE * (1.0 + HOVER_GROW * motion)
	position = home - Vector2(0, HOVER_LIFT * motion)
	if fire != null:
		fire.visible = k > 0.0
		var fm := fire.material as ShaderMaterial
		fm.set_shader_parameter("intensity", k)
		fm.set_shader_parameter("animate", 0.0 if UIStyle.reduce_motion else 1.0)
	queue_redraw()


## Greys the room by `k` (0..1): its card fades to GREY_A.
func set_dim(k: float) -> void:
	dim = k
	modulate = Color(1, 1, 1, lerpf(1.0, GREY_A, k))


func apply() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if leads_back or (reachable and not peeked) \
		else Control.CURSOR_ARROW
	if not changing:
		var mat := (card as CanvasItem).material as ShaderMaterial if card != null else null
		if mat != null:
			# A ? or rest room once done shows its done back in full colour; the others char.
			mat.set_shader_parameter("char_amt", 1.0 if visited and done_tex == null else 0.0)
		if done_tex != null and card is TextureRect:
			(card as TextureRect).texture = done_tex if visited else back_tex
		if frame != null:
			frame.mark = DONE_MARK if visited else REWARDS_ICON if unpicked else ""
			frame.queue_redraw()
	set_process(reachable and not UIStyle.reduce_motion)
	queue_redraw()


## The room just done catches fire, BURN_DELAY after the map shows, and is left charred grey (`secs`), with a few embers.
func burn(secs: float) -> void:
	changing = true
	if not UIStyle.reduce_motion and is_inside_tree():
		await get_tree().create_timer(BURN_DELAY).timeout
		if not is_inside_tree():
			return
	var mat := (card as CanvasItem).material as ShaderMaterial if card != null else null
	Sfx.play("room_burn")
	play_crackle(secs)   # under it, as long as the burn
	if mat == null or UIStyle.reduce_motion or not is_inside_tree():
		_changed()
		return
	var embers := CPUParticles2D.new()
	embers.name = "Embers"
	var csz := card_size(kind)
	embers.position = Vector2(size.x / 2.0, PAD + csz.y * 0.8)
	embers.amount = 30
	embers.lifetime = EMBER_LIFE
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = Vector2(csz.x / 2.0, 12)
	embers.direction = Vector2(0, -1)
	embers.spread = 25.0
	embers.gravity = Vector2(0, -60)
	embers.initial_velocity_min = 20.0
	embers.initial_velocity_max = 60.0
	embers.scale_amount_min = 1.5
	embers.scale_amount_max = 3.5
	embers.color = Color("ffb050")
	embers.one_shot = false
	add_child(embers)
	var tw := create_tween()
	tw.tween_method(func(v): mat.set_shader_parameter("burn", v), 0.0, 1.0, secs).set_trans(Tween.TRANS_SINE)
	var char_s := secs * CHAR_DUR
	var char_at := secs * CHAR_AT
	tw.parallel().tween_method(func(v): mat.set_shader_parameter("char_amt", v), 0.0, 1.0, char_s).set_delay(char_at)
	tw.tween_callback(func():
		embers.emitting = false
		mat.set_shader_parameter("burn", 0.0)
		_changed())
	tw.tween_interval(1.0)
	tw.tween_callback(embers.queue_free)


## A ? or rest room just done turns over to its done back instead of burning, BURN_DELAY after the map shows: the card lifts
## and swells a little as it turns edge-on (shaded), the back swaps at the middle, and it settles. At once under reduced
## motion.
func flip(secs: float) -> void:
	changing = true
	if not UIStyle.reduce_motion and is_inside_tree():
		await get_tree().create_timer(BURN_DELAY).timeout
		if not is_inside_tree():
			return
	Sfx.play("card_flip")
	if UIStyle.reduce_motion or tilt == null or not is_inside_tree():
		_changed()
		return
	flipping = true
	set_process(true)   # the shadow follows the turning card (_draw)
	var half := secs / 2.0
	var lift := Vector2(0, -FLIP_LIFT)
	var rest_pos := tilt.position
	var swell := 1.0 + FLIP_SWELL
	var shade := Color(FLIP_SHADE, FLIP_SHADE, FLIP_SHADE)
	var tw := create_tween()
	tw.tween_property(tilt, "scale", Vector2(0.0, swell), half).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(tilt, "position", rest_pos + lift, half).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(tilt, "modulate", shade, half).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		flipping = false
		_changed()
		set_process(true))
	tw.tween_property(tilt, "scale", Vector2.ONE, half).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(tilt, "position", rest_pos, half).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(tilt, "modulate", Color.WHITE, half).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(apply)


## The burn is over, or the card is edge-on in its flip: the room now looks done.
func _changed() -> void:
	changing = false
	visited = true
	apply()


## The game's "can act" glow (UIStyle.READY, breathing with CardOverlays.ready_pulse) round a card `sz` (corner
## `rad`) centred at `at`, tilted `rot`: drawn REACH_GLOW_K bolder. Leaves the draw transform as it found it.
func _reach_glow(at: Vector2, rot: float, sz: Vector2, rad: float) -> void:
	var k := REACH_GLOW_K
	draw_set_transform(at, rot, Vector2(k, k))
	CardOverlays.ready_glow(self, Rect2(-sz / (2.0 * k), sz / k), rad / k, 1.0, CardOverlays.ready_pulse())
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _gui_input(e: InputEvent) -> void:
	# On release, so a press that turns into a drag of the map enters no room (the screen knows it dragged).
	if (reachable or leads_back) and e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		pressed.emit(id)
	elif card is CardWidget and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
		accept_event()
		inspect_requested.emit(id)


func _draw() -> void:
	var sz: Vector2 = card_size(kind)
	var rot := deg_to_rad(tilt.rotation_degrees) if tilt != null else 0.0
	# Drawn about the card's centre, tilted like it.
	draw_set_transform(Vector2(PAD, PAD) + sz / 2.0, rot, Vector2.ONE)
	var local := Rect2(-sz / 2.0, sz)
	var rad := GiltCardFace.radius_for(sz.x) if not (kind in RoomBadge.BACK_ART or kind == RoomBadge.DRAFT_KIND) else 4.0
	# The card's shadow on the map (as narrow as the card while it turns over).
	var fs := tilt.scale if tilt != null else Vector2.ONE
	if fs.x > 0.02:
		GiltDraw.box(self, Rect2(-sz * fs / 2.0 + Vector2(3, 8), sz * fs), Color(0, 0, 0, 0.6), Color.TRANSPARENT, rad)
	# Elites, the boss and ? rooms wear their own colour under the pointer, in place of the blue glow of a
	# room that can be entered; a combat that can be entered keeps its blue glow alone (the lift and grow are the
	# cue), so the two never stack into a double border.
	# The boss's is its ring of fire (FireRing), not a line.
	var coloured := kind in ["elite", "boss", "unknown", "rest"]
	var line_k := _hover_k if (not reachable or coloured) else 0.0
	if kind == "boss" and fire != null:
		line_k = 0.0
	if reachable and not (coloured and _hover_k >= 0.5):
		_reach_glow(Vector2(PAD, PAD) + sz / 2.0, rot, sz, rad)
		draw_set_transform(Vector2(PAD, PAD) + sz / 2.0, rot, Vector2.ONE)
	if line_k > 0.0:
		GiltDraw.box(self, local.grow(8.0), Color.TRANSPARENT, Color(0.1, 0.06, 0.03, 0.7 * line_k), 10.0, 2.0)
		GiltDraw.box(self, local.grow(5.5), Color.TRANSPARENT, Color(hover_line(kind), line_k), 8.0, 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The card size of a room of `kind` (a rest and a ? are their card backs).
static func card_size(room_kind: String) -> Vector2:
	match room_kind:
		"boss": return BOSS_CARD
		"elite": return ELITE_CARD
	return CARD


## The hover outline's colour for a room of `kind` (HOVER_LINE for combats; the boss's is its ring of fire).
static func hover_line(room_kind: String) -> Color:
	match room_kind:
		"elite", "boss": return HOVER_DANGER
		"unknown": return HOVER_UNKNOWN
		"rest": return HOVER_REST
	return HOVER_LINE


## The space room `kind` takes on the map around its centre `c` (its card, tilted up to 5 degrees, and its badge):
## no two rooms' spaces overlap (tests).
static func room_rect(room_kind: String, c: Vector2) -> Rect2:
	match room_kind:
		"boss":
			return Rect2(c - BOSS_CARD / 2.0, BOSS_CARD + Vector2(0, BOSS_BADGE / 2.0))
	# A card tilted 5 degrees about its centre reaches out about 6 px each side, 4 px up and down.
	var cs := card_size(room_kind)
	return Rect2(c - cs / 2.0 - Vector2(6, 4), cs + Vector2(12, 8 + BADGE / 2.0))


# ---------------------------------------------------------------- building

## Pins the card, `sz` on the map: one tilted node "Card" holding the real card face (the CardWidget the game draws
## everywhere, its "big" layout scaled down to `sz`; a ? or rest room its card back, the Draft node the player's), the pin and
## mark (CardFrame) and the room's badge, so all of it tilts together. The face takes the burn material.
func _pin_card(r: Dictionary, sz: Vector2) -> void:
	if kind == "boss":
		fire = _fire_ring(sz)
		add_child(fire)
	tilt = Control.new()
	tilt.name = "Card"
	tilt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tilt.size = sz
	tilt.position = Vector2(PAD, PAD)
	tilt.pivot_offset = sz / 2.0
	tilt.rotation_degrees = 0.0 if kind == "boss" else float(r.get("rot", 0.0))
	add_child(tilt)
	var mat := ShaderMaterial.new()
	mat.shader = BURN_SHADER
	if kind == RoomBadge.DRAFT_KIND:
		# The Draft node: the player's own card back (Options > Customisation), the deck still to be drafted.
		var back := TextureRect.new()
		back.name = "Art"
		back.texture = CardBack.texture()
		back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		back.size = sz
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mat.set_shader_parameter("size", sz)
		back.material = mat
		tilt.add_child(back)
		card = back
	elif kind in RoomBadge.BACK_ART:
		# The ? and rest rooms: their own card backs, the "?" and the campfire drawn in.
		var art := TextureRect.new()
		art.name = "Art"
		back_tex = load(String(RoomBadge.BACK_ART[kind]))
		done_tex = load(String(DONE_ART[kind]))
		art.texture = back_tex
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.size = sz
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mat.set_shader_parameter("size", sz)
		art.material = mat
		tilt.add_child(art)
		card = art
	else:
		var big: Vector2 = CardWidget.SIZES["big"]
		var cw := CardWidget.new().setup(MatchView.summary_view(Series.card_summary(int(r["art"]))), "big")
		cw.name = "BossCard" if kind == "boss" else "RoomCard"
		cw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mat.set_shader_parameter("size", big)
		cw.material = mat
		# The widget keeps its own "big" size (it re-applies it and its pivot): a holder scales it to `sz`.
		var fit := Control.new()
		fit.name = "Fit"
		fit.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fit.scale = Vector2.ONE * (sz.x / big.x)
		fit.add_child(cw)
		tilt.add_child(fit)
		card = cw
	frame = CardFrame.new(sz, kind)
	frame.name = "CardFrame"
	# The card face has its own border: only the Draft node's bare card back keeps the drawn outline.
	frame.outline = kind == RoomBadge.DRAFT_KIND
	tilt.add_child(frame)
	var bpx := BOSS_BADGE if kind == "boss" else BADGE
	var b := RoomBadge.new(String(RoomBadge.KIND_ICON[kind]), RoomBadge.KIND_COL[kind], bpx, RoomBadge.kind_icon_k(kind))
	b.name = "NodeBadge"
	b.position = Vector2(sz.x / 2.0 - bpx / 2.0, sz.y - bpx / 2.0)
	tilt.add_child(b)


## The boss's ring of fire, behind its card: a ColorRect the card grown by FIRE_REACH and FIRE_MARGIN, hidden until the boss
## is hovered (_set_hover_k).
func _fire_ring(sz: Vector2) -> ColorRect:
	var m := FIRE_REACH + FIRE_MARGIN
	var ring := ColorRect.new()
	ring.name = "FireRing"
	ring.color = Color.WHITE
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.position = Vector2(PAD, PAD) - Vector2(m, m)
	ring.size = sz + Vector2(m, m) * 2.0
	var mat := ShaderMaterial.new()
	mat.shader = FIRE_SHADER
	mat.set_shader_parameter("rect_size", ring.size)
	mat.set_shader_parameter("card_size", sz)
	mat.set_shader_parameter("corner", GiltCardFace.radius_for(sz.x))
	mat.set_shader_parameter("reach", FIRE_REACH)
	mat.set_shader_parameter("intensity", 0.0)
	ring.material = mat
	ring.visible = false
	return ring


# ---------------------------------------------------------------- the burn's length and sound

## Seconds of a burn of `secs` from its first flame to its last ember: the flames, the char (from CHAR_AT for
## CHAR_DUR of `secs`) and the embers' last life after they stop.
static func burn_length(secs: float = BURN_S) -> float:
	return maxf(secs, secs * (CHAR_AT + CHAR_DUR)) + EMBER_LIFE


## The crackle's shape for a clip of `clip_s` seconds under a burn of `secs`: [full at, fade from, silent at] (seconds
## from the burn's start). It ends with the burn (burn_length), or with the clip when that is shorter; it fades over
## CRACKLE_FADE (less for a very short clip), never before it has risen.
static func crackle_envelope(clip_s: float, secs: float = BURN_S) -> Array:
	var end := burn_length(secs)
	if clip_s > 0.0:
		end = minf(end, clip_s)
	var rise := minf(CRACKLE_RISE, end * 0.25)
	var fade_from := maxf(rise, end - CRACKLE_FADE)
	return [rise, fade_from, end]


## Plays the burn's crackle shaped to a burn of `secs` (crackle_envelope): a quick rise from silence, then a slower fade
## that ends with the animation (or the clip). The voice's own tween carries it, so it ends cleanly even if the map goes
## first. Returns the voice (null when muted, silent or no voice is free).
static func play_crackle(secs: float = BURN_S) -> AudioStreamPlayer:
	var v := Sfx.play_voice(CRACKLE, CRACKLE_DB)
	if v == null:
		return null
	var stream := v.stream
	var env := crackle_envelope(stream.get_length() if stream != null else 0.0, secs)
	var gain := func(k: float):
		if is_instance_valid(v) and v.stream == stream:
			v.volume_db = CRACKLE_DB + linear_to_db(maxf(k, 0.0001))
	gain.call(0.0)
	var tw := v.create_tween()
	tw.tween_method(gain, 0.0, 1.0, float(env[0])).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_interval(float(env[1]) - float(env[0]))
	tw.tween_method(gain, 1.0, 0.0, float(env[2]) - float(env[1])).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func():
		if is_instance_valid(v) and v.stream == stream:
			v.stop())
	# The clip over by itself (shorter than the shape): the voice goes back to the pool untouched by the rest.
	v.finished.connect(tw.kill, CONNECT_ONE_SHOT)
	return v


## A pinned card's frame over its art: the gold outline (red for an elite, violet for a ? room), the fine inner trim, the brass
## pin at the top and its mark: the check once done, the present while its rewards are still being picked.
class CardFrame extends Control:
	var kind := ""
	var outline := true
	## The icon of the round mark at the card's top right ("" none): DONE_MARK or REWARDS_ICON.
	var mark := ""

	func _init(sz: Vector2, p_kind: String) -> void:
		size = sz
		kind = p_kind
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if outline:
			var line: Color = MapRoom.CARD_LINE
			if kind == "elite":
				line = MapRoom.ELITE_LINE
			elif kind == "unknown":
				line = MapRoom.UNKNOWN_LINE
			GiltDraw.box(self, r, Color.TRANSPARENT, line, 4.0)
			GiltDraw.box(self, r.grow(-3.0), Color.TRANSPARENT, Color("f3dda455"), 3.0)
		var pin := Vector2(size.x / 2.0, 5.0)
		draw_circle(pin + Vector2(3, 5), 6.5, Color(0, 0, 0, 0.5), true, -1.0, true)
		for k in 6:
			var t := float(k) / 5.0
			draw_circle(pin - Vector2(1.5, 1.5) * (1.0 - t), 7.5 * (1.0 - t * 0.85), Color("5a3a16").lerp(Color("fff1c8"), t), true, -1.0, true)
		draw_arc(pin, 7.5, 0.0, TAU, 24, Color("2a1c0c"), 0.8, true)
		if mark != "":
			# On the card's top-right corner, clear of the pin and of the player's marker above it.
			var c := Vector2(size.x + 6.0, 2.0)
			draw_circle(c, 13.0, Color("2a1f12"), true, -1.0, true)
			draw_arc(c, 12.5, 0.0, TAU, 32, Color("c9a15e"), 1.0, true)
			var ic := Gilt.icon(mark)
			if ic != null:
				draw_texture_rect(ic, Rect2(c - Vector2(8, 8), Vector2(16, 16)), false, MapRoom.MARK_COL)
