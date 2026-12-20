class_name FxBatchPlanner
extends RefCounted
## Turns one batch of log events into an FxPlan: one planner per kind of event, in log order. One planner is made per
## batch and keeps what the events share (the killing blow, the Serpents' strike, materials waiting for their summon).
##
## Planning already touches the board where the final state must not show early: a card about to arrive is hidden, a
## struck HP bar and the status rows keep their old value, a transforming card is covered by its old look.

## Seconds from the start of an event to the next one. The kinds missing here take none or set it themselves.
const NEXT := {"declare": 0.1, "summon": 0.16, "play": 0.16, "exhaust": 0.3, "hp": 0.06, "ap": 0.04,
	"status": 0.06, "status_blocked": 0.06, "status_tick": 0.04, "status_expire": 0.04, "stance": 0.12, "trigger": 0.1,
	"fizzle": 0.1, "transform": 0.05, "copy_form": 0.05, "spotlight": 0.05}
const DESTROY_NEXT := 0.12
const LONE_MATERIAL_NEXT := 0.14
## Seconds from a strike to the next event, and until the next attack may start: [full motion, reduced motion].
const ATTACK_NEXT: Array[float] = [0.2, 0.1]
const ATTACK_END: Array[float] = [0.46, 0.2]
const DIRECT_NEXT: Array[float] = [0.3, 0.1]
const LETHAL_END: Array[float] = [0.9, 0.3]
## A unit sent to Spent as control of it ends: its swirl shows this long before it goes, and before the next event.
const CONTROL_SPENT_AT := 0.15
const CONTROL_SPENT_NEXT := 0.2
## The victory / defeat look after a game that did not end by damage.
const GAME_END_AT := 0.2
## Fraction of a zone move that plays before the next event.
const MOVE_NEXT_K := 0.6
## A card that arrives later than this is hidden until then.
const HIDE_FROM := 0.02
## A unit summoned and removed in the same batch stands this long (as a ghost) before it can be removed.
const TRANSIENT_HOLD := 0.55
## Fizzles within this many batch seconds of a sounding one are silent (one cue per effect).
const FIZZLE_CUE_GAP := 0.35
## The flourish that follows a Power's card_play.
const POWER_CUE := "power_play"
## Phases with a banner; the Setup phase only when no turn banner announces it.
const BANNER_PHASES := ["battle", "main2"]

const BANNER_MINE := UIStyle.GOLD_HI
const BANNER_THEIRS := Color("d8c9a8")
const BANNER_PHASE := Color("e8dcc0")

var _fx: FxPlayer
var _screen: FxHost
var _events: Array
var _prev_mv: Dictionary
var _plan := FxPlan.new()
## Index into the [full, reduced] pairs.
var _motion := 0
## The killing blow of this batch (FxStrike.detect), {} when it has none.
var _lethal: Dictionary
## The Divine Serpents' strike (FxSerpent.detect), {} when there is none, and the events it shows itself.
var _serpent: Dictionary
var _serpent_owned := {}
## HP events whose damage a direct attack shows itself.
var _claimed := {}
## Player -> materials of the special summon that follows.
var _materials := {}
## Event index -> kind of the next status event on the same card; card slot -> when its next status may start.
var _status_after: Dictionary
var _status_free := {}
## When this batch's last fizzle cue sounds.
var _fizzle_cue_t := -INF
var _has_turn := false


## Plans `events` (strikes staged by FxPlayer.stage_attacks) for `fx`; `prev_mv` is the match view before them and
## `lethal` their killing blow ({} for none).
func _init(fx: FxPlayer, events: Array, prev_mv: Dictionary, lethal: Dictionary) -> void:
	_fx = fx
	_screen = fx.screen
	_events = events
	_prev_mv = prev_mv
	_lethal = lethal
	_motion = 1 if UIStyle.reduce_motion else 0


## The schedule of the batch.
func plan() -> FxPlan:
	_has_turn = _events.any(func(e): return e["k"] == "turn")
	_serpent = FxSerpent.detect(_events)
	if not _serpent.is_empty():
		_fx.serpent.prepare(_serpent)   # the struck HP bar waits for the blow
		_serpent_owned[int(_serpent["hp"])] = true
		for j in _serpent["destroys"]:
			_serpent_owned[int(j)] = true
	_hold_loser_hp()
	_status_after = FxPlayer.next_status_kinds(_events)
	_fx.status.hold_badges(_events, _prev_mv)
	for i in _events.size():
		_event(i, _events[i])
	_lone_materials()
	return _plan


## The loser's vial keeps its value until the killing blow lands, then shatters (FxStrike). The Serpents hold their own.
func _hold_loser_hp() -> void:
	if _lethal.is_empty() or (not _serpent.is_empty() and int(_serpent["hp"]) == int(_lethal["hp"])):
		return
	var loser := int(_lethal["loser"])
	var plate := _screen.plate_of(loser)
	if not is_instance_valid(plate) or plate.hp_held():
		return
	# The HP before the batch (the damage can exceed what was left); else the real HP plus the blow.
	var before := plate.hp_bar.hp + int(_lethal["d"])
	var players: Array = _prev_mv.get("players", [])
	if loser < players.size():
		before = int(players[loser].get("hp", before))
	plate.hold_hp(before)
	_fx.add_cleanup_on(plate, func(p: PlayerPlate) -> void: p.release_hp(true))


func _event(i: int, e: Dictionary) -> void:
	var k := String(e["k"])
	if i == _late_blow_at():
		_blow(maxf(_plan.t, _plan.attack_end))
	var start := _status_start(i, e) if k in FxPlayer.STATUS_FX else _plan.t
	_sound(i, e, start)
	match k:
		"attack": _attack(i, e)
		"declare": _plan.add(start, "declare", _fx.cards.declare.bind(e))
		"summon": _summon(e)
		"material": _material(e)
		"sacrifice": _sacrifice(e)
		"exhaust": _plan.add(start, "exhaust", _fx.piles.exhaust.bind(e, _prev_mv))
		"play": _arrive("play", int(e["p"]), String(e["zone"]), int(e["slot"]))
		"hp": _hp(i, e)
		"ap": _plan.add(start, "ap:%d" % int(e["p"]), _fx.resources.ap.bind(int(e["p"]), int(e["d"])))
		"draw": _draw(e)
		"discard": _plan.add(start, "discard", _fx.resources.discard.bind(int(e["p"]), int(e["n"])))
		"destroy": _destroy(i, e)
		"status", "status_blocked", "status_tick", "status_expire": _status(e, start)
		"control": _control(e)
		"stat": _stat(e)
		"move": _move(e)
		"stance": _plan.add(start, "stance", _fx.cards.stance.bind(int(e["at"]["p"]), int(e["at"]["slot"]), String(e.get("to", "def"))))
		"trigger": _plan.add(start, "trigger", _fx.cards.trigger.bind(e["at"]))
		"fizzle": _plan.add(start, "fizzle", FxFizzle.play.bind(_fx, e.get("at", {})))
		"transform", "copy_form": _transform(e)
		"spotlight": _spotlight(e)
		"turn": _turn(e)
		"phase": _phase(e)
		"game_over": _game_over(e)
	_plan.t += float(NEXT.get(k, 0.0))


# ---------------------------------------------------------------- sounds

## The cue of event `i`, which starts with its animation; "" when it is silent or its effect plays its own.
func _cue_of(i: int, e: Dictionary) -> String:
	var k := String(e["k"])
	if _serpent_owned.has(i) or _set_piece_of(e) != "":
		return ""
	if k in FxPlayer.STATUS_FX:
		return FxStatus.sound_for(e)
	match k:
		"material", "game_over", "turn", "phase":
			return ""
		"hp":
			if not _lethal.is_empty() and i == int(_lethal["hp"]):
				return ""   # the killing blow's boom
		"destroy":
			if _shown_by_a_blow(i):
				return ""
		"draw":
			if not UIStyle.reduce_motion:
				return ""   # each card in flight plays its own
		"fizzle":
			if _plan.t - _fizzle_cue_t < FIZZLE_CUE_GAP:
				return ""   # one effect stopped on several cards
			_fizzle_cue_t = _plan.t
	return Sfx.for_fx(e, _screen.me())


## Schedules the sounds of event `i`, whose look starts at `start`.
func _sound(i: int, e: Dictionary, start: float) -> void:
	var cue := _cue_of(i, e)
	if cue == "":
		return
	match String(e["k"]):
		"summon", "play":
			_arrival_sound(e, cue, start)
		"attack":
			var at := maxf(start, _plan.attack_end)
			_add_cue(at, cue)
			if not e.get("to", {}).get("direct", false) and not _kills(i):
				_add_cue(at, Sfx.hit_for(defender_view(e, _prev_mv)), FxCardEffects.attack_impact_at())
		"stat":
			_add_cue(start + (FxCardEffects.STAT_ARROW_LEAD if e.has("from") else 0.0), cue)   # with the glow, after its arrow
		_:
			_add_cue(start, cue)


## Cue `cue` of an arriving card: its hit lands with the card. A Power's flourish follows once it has played out.
func _arrival_sound(e: Dictionary, cue: String, start: float) -> void:
	var scale := _fx.time_scale()
	var sync := FxCardEffects.arrive_cue(cue, scale)   # (real seconds to wait, seconds into the file to start from)
	if sync.y <= 0.0:
		_add_cue(start, cue, sync.x / scale)
	else:
		_plan.add(start, "sfx:" + cue, Sfx.play_from.bind(cue, 0.0, sync.y), sync.x / scale)
	if String(e["k"]) == "play" and String(e.get("zone", "")) == "power":
		var rest := sync.x + maxf(Sfx.length_of(cue) - sync.y, 0.0)
		_add_cue(start, POWER_CUE, rest / scale, 0.0)


## The public view of the unit attack event `e` targets, from the view before the batch (null when there is none: a
## direct attack, an empty slot or no previous view).
static func defender_view(e: Dictionary, prev_mv: Dictionary) -> Variant:
	var to: Dictionary = e.get("to", {})
	if prev_mv.is_empty() or to.is_empty() or to.get("direct", false) or not prev_mv.has("players"):
		return null
	var units: Array = prev_mv["players"][int(to.get("p", 0))].get(Zones.KEY["unit"], [])
	var slot := int(to.get("slot", -1))
	return units[slot] if slot >= 0 and slot < units.size() else null


func _add_cue(at: float, cue: String, inner: float = 0.0, jitter: float = 0.04) -> void:
	_plan.add(at, "sfx:" + cue, Sfx.play.bind(cue, 0.0, jitter), inner)


# ---------------------------------------------------------------- attacks and the killing blow

## True when the attack at `i` is the killing blow.
func _kills(i: int) -> bool:
	return not _lethal.is_empty() and int(_lethal["attack"]) == i


## Where the killing blow plays when its attack came in an earlier batch (a Trap was asked about in between), or -1.
func _late_blow_at() -> int:
	if _lethal.is_empty() or String(_lethal["mode"]) == "effect" or int(_lethal["attack"]) >= 0:
		return -1
	return int(_lethal["start"])


## The killing blow at `at`.
func _blow(at: float) -> void:
	var e: Dictionary = _lethal["e"]
	var strike := _fx.strike.lethal.bind(e, _lethal)
	if String(_lethal["mode"]) == "unit":
		strike = _fx.strike.lethal_unit.bind(e, _lethal, _lethal.get("destroy_e", {}), _prev_mv)
	_plan.add(at, "lethal", strike)
	_plan.attack_end = at + LETHAL_END[_motion]
	_plan.t = at + DIRECT_NEXT[_motion]


func _attack(i: int, e: Dictionary) -> void:
	var at := maxf(_plan.t, _plan.attack_end)
	var direct := bool(e["to"].get("direct", false))
	var hit := FxStrike.hp_after(_events, i) if direct else -1
	if hit >= 0:
		_claimed[hit] = true
	if _kills(i):
		_blow(at)
	elif direct:
		_plan.add(at, "direct", _fx.strike.direct.bind(e, -int(_events[hit]["d"]) if hit >= 0 else 0))
		_plan.attack_end = at + FxStrike.direct_back_at()
		_plan.t = at + DIRECT_NEXT[_motion]
	else:
		_plan.add(at, "attack", _fx.cards.attack.bind(e))
		_plan.attack_end = at + ATTACK_END[_motion]
		_plan.t = at + ATTACK_NEXT[_motion]


func _hp(i: int, e: Dictionary) -> void:
	var p := int(e["p"])
	var final := not _lethal.is_empty() and i == int(_lethal["hp"])
	if _serpent_owned.has(i):
		_plan.add(_plan.t, "serpent", _fx.serpent.play.bind(_serpent, _events, _prev_mv, _lethal if final else {}))
		_plan.hold(FxSerpent.length_for())
	elif not final:
		_plan.add(_plan.t, "hp:%d" % p, _fx.resources.hp.bind(p, int(e["d"]), _claimed.has(i)))
	elif String(_lethal["mode"]) == "effect":
		_plan.add(_plan.t, "flourish", _fx.strike.flourish.bind(_lethal))
	# else the strike that kills shows this damage itself


## True when the destruction at `i` is shown by the killing blow or by the Serpents.
func _shown_by_a_blow(i: int) -> bool:
	return i == int(_lethal.get("destroy", -1)) or _serpent_owned.has(i)


func _destroy(i: int, e: Dictionary) -> void:
	if not _shown_by_a_blow(i):
		_plan.add(_plan.t, "destroy:%s" % _place(e["at"]), _fx.piles.destroy.bind(e, _prev_mv))
		_plan.t += DESTROY_NEXT


func _game_over(e: Dictionary) -> void:
	if _lethal.is_empty():   # a killing blow starts the victory / defeat look when it has played
		_plan.add(_plan.t + GAME_END_AT, "game_end", _fx.game_end.start.bind(int(e["winner"])))


# ---------------------------------------------------------------- cards arriving, moving and leaving

## A card arriving in a slot by `effect` (its flight from the hand by default): hidden until then.
func _arrive(tag: String, p: int, zone: String, slot: int, effect: Callable = Callable()) -> void:
	if _plan.t > HIDE_FROM:
		_fx.hide_until_played(p, zone, slot)
	_plan.add(_plan.t, tag, effect if effect.is_valid() else _fx.cards.arrive.bind(p, zone, slot))


## The special-summon kind of summon event `e` ("" for an ordinary summon or any other event).
func _set_piece_of(e: Dictionary) -> String:
	if String(e["k"]) != "summon" or not _materials.has(int(e["p"])):
		return ""
	return String(_materials[int(e["p"])][0].get("kind", "fusion"))


func _summon(e: Dictionary) -> void:
	var p := int(e["p"])
	var slot := int(e["slot"])
	var place := "%d:%d" % [p, slot]
	var kind := _set_piece_of(e)
	if kind != "":
		_arrive("set_piece:%s:%s" % [kind, place], p, "unit", slot, _fx.summon.play.bind(kind, p, slot, _materials[p], e, _prev_mv))
		_materials.erase(p)
		_plan.hold(FxSummon.length_for(kind))
		return
	var it := _screen.fx_slot_item(p, "unit", slot)
	if e.has("id") and (it.is_empty() or not (it["widget"] as CardWidget).visible):
		# It already left the field in this batch: a ghost stands in its slot until whatever removes it plays.
		_plan.add(_plan.t, "summon_ghost:" + place, _fx.piles.summon_ghost.bind(p, slot, e, true))
		_plan.hold(TRANSIENT_HOLD)
		return
	_arrive("summon:" + place, p, "unit", slot)


## A material is drawn in by the set piece of the summon that follows.
func _material(e: Dictionary) -> void:
	_materials.get_or_add(int(e["p"]), []).append(e)


## The materials whose summon never came: each is still drawn in and sent to its pile.
func _lone_materials() -> void:
	for p in _materials:
		for e in _materials[p]:
			_plan.add(_plan.t, "material", _fx.piles.material.bind(e, _prev_mv, _screen.side_center(int(p))))
			_plan.t += LONE_MATERIAL_NEXT


func _sacrifice(e: Dictionary) -> void:
	_plan.add(_plan.t, "sacrifice:%s" % _place(e["at"]), _fx.piles.sacrifice.bind(e, _prev_mv))
	if not UIStyle.reduce_motion:
		_plan.t += FxPileEffects.SACRIFICE_TO_AP   # the AP gain lands with its embers


func _control(e: Dictionary) -> void:
	var to: Dictionary = e.get("to", {})
	if not to.is_empty():
		_arrive("control", int(to["p"]), String(to.get("zone", "unit")), int(to["slot"]), _fx.control.move.bind(e))
		_plan.hold(FxControlMove.length_for())
		return
	# Its own zone was filled: it goes to Spent from where it stood.
	var from: Dictionary = e.get("from", {})
	_plan.add(_plan.t, "control_swirl", _fx.control.swirl_at.bind(from))
	if not from.is_empty():
		var gone := {"k": "destroy", "at": from, "dest": String(e.get("dest", "spent"))}
		if e.has("id"):
			gone["id"] = e["id"]
		_plan.add(_plan.t + CONTROL_SPENT_AT, "control_spent", _fx.piles.destroy.bind(gone, _prev_mv))
	_plan.t += CONTROL_SPENT_NEXT


func _move(e: Dictionary) -> void:
	var from: Dictionary = e.get("from", {})
	var at: Dictionary = e["at"]
	if from.is_empty() or at.is_empty():
		return
	_plan.add(_plan.t, "move", _fx.cards.move.bind(from, at))
	_plan.t += FxCardEffects.MOVE_S * MOVE_NEXT_K


func _draw(e: Dictionary) -> void:
	if int(e["p"]) != _screen.me():   # mine are dealt by the hand
		_plan.add(_plan.t, "draw", _fx.resources.draw_opp.bind(int(e["p"]), int(e["n"])))


# ---------------------------------------------------------------- statuses and changes on a card

## When status event `i` starts: statuses landing on one card play one after another. Its step of the card's own status
## row is scheduled with it.
func _status_start(i: int, e: Dictionary) -> float:
	var key := FxPart.slot_key(e.get("at", {}))
	var start := maxf(_plan.t, float(_status_free.get(key, 0.0)))
	_status_free[key] = start + FxStatus.gap_after(e, String(_status_after.get(i, "")), UIStyle.reduce_motion)
	var step := _fx.status.badge_step(e)
	if step.is_valid():
		_plan.add(start + FxStatus.badge_delay(e, UIStyle.reduce_motion), "badges:" + String(e["k"]), step)
	return start


func _status(e: Dictionary, start: float) -> void:
	var at: Dictionary = e["at"]
	var s := String(e.get("s", ""))
	match String(e["k"]):
		"status":
			_plan.add(start, "status:" + s, _fx.status.apply.bind(at, s, int(e.get("n", 1))))
		"status_blocked":
			var by := String(e.get("by", "cleanse"))
			_plan.add(start, "status_blocked:" + by, _fx.status.blocked.bind(at, s, by, int(e.get("left", -1))))
		"status_tick":
			_plan.add(start, "status_tick", _fx.status.tick.bind(at, s, int(e.get("n", 1))))
		"status_expire":
			_plan.add(start, "status_expire", _fx.status.expire.bind(at, s))


func _stat(e: Dictionary) -> void:
	if e.has("from"):
		_plan.add(_plan.t, "arrow", _fx.cards.effect_arrow.bind(e["from"], e["at"]))
		_plan.t += FxCardEffects.STAT_ARROW_LEAD
	_plan.add(_plan.t, "stat", _fx.cards.stat.bind(e["at"]))


## The old look covers the slot from now until its effect plays.
func _transform(e: Dictionary) -> void:
	var k := String(e["k"])
	_plan.add(_plan.t, k, _fx.transform.play.bind(e, _fx.transform.prepare(e, _prev_mv)))
	_plan.hold(FxTransform.length_for() if k == "transform" else FxTransform.copy_hold())


# ---------------------------------------------------------------- spotlights and banners

func _spotlight(e: Dictionary) -> void:
	_plan.add(_plan.t, "spotlight", _fx.spotlight.enqueue.bind(e))
	_plan.hold(FxSpotlight.HOLD)


func _turn(e: Dictionary) -> void:
	var mine := int(e["p"]) == _screen.me()
	_plan.add(_plan.t, "turn", _fx.banner.enqueue.bind("YOUR TURN" if mine else "OPPONENT'S TURN", "Turn %d" % int(e["turn"]),
		BANNER_MINE if mine else BANNER_THEIRS, mine, Sfx.for_fx(e, _screen.me())))


func _phase(e: Dictionary) -> void:
	var ph := String(e["phase"])
	if ph in BANNER_PHASES or (ph == "main1" and not _has_turn):
		_plan.add(_plan.t, "phase", _fx.banner.enqueue.bind(FxBanner.PHASE_NAMES[ph], "", BANNER_PHASE, false, Sfx.for_fx(e, _screen.me())))


static func _place(at: Dictionary) -> String:
	return "%d:%d" % [int(at["p"]), int(at["slot"])]
