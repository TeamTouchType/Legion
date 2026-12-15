class_name GameCombatPreview
extends RefCounted
## F02-12 combat preview. While I choose an attack target, the target under the pointer shows
## the values the battle would compare (type advantage applied by the authority) on both cards,
## a verdict-coloured arrow and an outcome line in the banner. Presentation only: nothing is
## sent or changed.

## The host screen this component works on.
var gs: GameScreen
## Widgets currently showing a preview.
var ws: Array = []
## Full outcome line ("" while nothing is previewed).
var text: String = ""
## Target name shown in the banner while previewing.
var target: String = ""
## "good", "bad", "neutral" or "".
var verdict: String = ""
## O26 / owner 10 Dec 2026: the forecast says the defender loses the battle but is not destroyed (Shield, Parasitic
## Carnivore Plant against an Earth attacker, a Warrior guard...): the arrow's verdict mark then shows the Shield badge.
var eternal: bool = false
## Owner, 14 Dec 2026 (#1): the fight's HP result on the attack indicator (hp_result of the shown forecast; [] while
## nothing is previewed).
var hp: Array = []
## #1: the direct attack whose button the pointer is on: {"uid": the attacker, "pv": its forecast}; {} otherwise.
var direct: Dictionary = {}
var _opt: int = -2   # option whose preview is shown


func _init(screen: GameScreen) -> void:
	gs = screen


## Drops the current preview and forgets which option it was for.
func reset() -> void:
	_opt = -2
	clear()


## Follows the pointer over attack targets (called every frame).
func update() -> void:
	if not direct.is_empty():
		if direct_uid() != -1:
			return
		clear()   # #1: its action row closed under the pointer (no exit signal): the direct indicator goes
	var pd := gs.pending()
	var opt := -2
	if not pd.is_empty() and pd.get("mine", false) and pd.get("kind", "") == "attack_target" and not gs.overlays.overlay.visible:
		opt = gs.targeting.option_under_pointer()
	if opt == _opt:
		return
	clear()
	_opt = opt
	var o := {}
	for oo in pd.get("options", []):
		if oo["i"] == opt:
			o = oo
	var pv: Dictionary = o.get("preview", {})
	if pv.is_empty():
		gs.prompt.update_banner_sub()
		return
	var src := gs.selection.item_for_uid(gs.targeting.source_uid())
	var src_name := ""
	if not src.is_empty():
		var aw: CardWidget = src["w"]
		src_name = String(aw.view.get("name", ""))
		aw.set_preview("atk", int(pv["av"]), int(pv.get("bonus", 0)) if pv.get("adv", "") == "attacker" else 0)
		ws.append(aw)
	var tgt_name := "your opponent"
	if o.has("ref"):
		var tit: Dictionary = gs.fx_slot_item(o["ref"]["p"], o["ref"]["zone"], o["ref"]["slot"])
		if not tit.is_empty():
			var tw: CardWidget = tit["widget"]
			tgt_name = String(tw.view.get("name", "the target"))
			tw.set_preview("atk" if pv.get("defending_atk", true) else "def", int(pv["dv"]), int(pv.get("bonus", 0)) if pv.get("adv", "") == "defender" else 0)
			ws.append(tw)
			eternal = target_survives(pv)
	verdict = String(pv.get("verdict", "neutral"))
	hp = hp_result(pv)
	_sync_arrow()
	text = preview_text(pv, src_name, tgt_name)
	target = "Direct attack" if not o.has("ref") else tgt_name
	gs.prompt.update_banner_sub()


## #1 (owner, 14 Dec 2026): the pointer is on the "Attack Direct" button of my unit `uid`, whose forecast is `pv`
## (the action's "preview"): the attack indicator points from it at the opponent with the verdict and the HP result
## (GameTargeting draws it while that unit's action row is open).
func show_direct(uid: int, pv: Dictionary) -> void:
	clear()
	direct = {"uid": uid, "pv": pv}
	verdict = String(pv.get("verdict", "neutral"))
	hp = hp_result(pv)
	var it := gs.selection.item_for_uid(uid) if gs != null and gs.selection != null else {}
	var src_name := String((it["w"] as CardWidget).view.get("name", "")) if not it.is_empty() else ""
	text = preview_text(pv, src_name, "your opponent")
	target = "Direct attack"
	_sync_arrow()


## #1: the pointer left the "Attack Direct" button (or the button went): the indicator goes.
func hide_direct() -> void:
	if not direct.is_empty():
		clear()


## #1: the attacker uid of the direct attack previewed now, -1 when none (or its action row has closed).
func direct_uid() -> int:
	if direct.is_empty() or gs == null or not gs.row_open or gs.selected_uid != int(direct["uid"]):
		return -1
	return int(direct["uid"])


## Restores every previewed widget and clears the outcome.
func clear() -> void:
	direct = {}
	for w in ws:
		if is_instance_valid(w):
			(w as CardWidget).clear_preview()
	ws.clear()
	text = ""
	target = ""
	verdict = ""
	eternal = false
	hp = []
	_sync_arrow()


## Owner, 10 Dec 2026: true when battle forecast `pv` (BattleOps.battle_preview) has the defender losing the battle
## (the attacker wins, or both would be destroyed) yet surviving it, for whatever reason the authority found (Shield,
## "cannot be Destroyed by Battle with an Earth Unit", a guard): the arrow shows the Shield badge then, as for Shield.
static func target_survives(pv: Dictionary) -> bool:
	return String(pv.get("outcome", "")) in ["win", "trade"] and not bool(pv.get("t_dies", false)) and pv.has("t_dies")


## O26: true when card view `v` carries the Eternal status.
static func has_eternal(v: Dictionary) -> bool:
	var st: Variant = v.get("statuses", {})
	return st is Dictionary and int((st as Dictionary).get("eternal", 0)) > 0


## Owner, 14 Dec 2026 (#1): "We should add the result of a combat to the indicator, e.g -4 HP in green if your atk is
## 20 and theirs is 16, and red if vice versa". The HP each player would lose in battle forecast `pv`
## (BattleOps.battle_preview: the authority's own battle maths, Defense stance, Pierce, Burn, "attacks do not inflict
## damage" and the rest already applied), as the attack indicator shows it: [{"text": "-4 HP", "key": "good"}] for the
## opponent's loss (it favours me: green), then {"text": "-4 HP", "key": "bad"} for mine (red); a fight in which nobody
## loses HP (a tie, a Defense-stance target, no damage) shows nothing, [] (owner, 14 Dec 2026: "show nothing when 0hp").
static func hp_result(pv: Dictionary) -> Array:
	if pv.is_empty():
		return []
	var out := []
	var opp := int(pv.get("dmg_opp", 0))
	var you := int(pv.get("dmg_you", 0))
	if opp > 0:
		out.append({"text": "-%d HP" % opp, "key": "good"})
	if you > 0:
		out.append({"text": "-%d HP" % you, "key": "bad"})
	return out


## O26: tells the targeting arrow whether the defender has Eternal (its even verdict shows the symbol), and (#1) the
## fight's HP result.
func _sync_arrow() -> void:
	if gs == null or not is_instance_valid(gs) or gs.arrow == null:
		return
	var ar: ArrowLayer = gs.arrow
	if ar.eternal != eternal or ar.hp != hp:
		ar.eternal = eternal
		ar.hp = hp.duplicate(true)
		ar.queue_redraw()


## One-line outcome for a battle preview (also used by tests).
static func preview_text(pv: Dictionary, a_name: String, t_name: String) -> String:
	var lead: String = {"good": "Favourable", "bad": "Unfavourable", "neutral": "Even"}.get(pv.get("verdict", "neutral"), "Even")
	var parts := []
	if pv.get("outcome", "") == "direct":
		parts.append("%s: direct attack, %s takes %d Damage" % [lead, t_name, int(pv.get("dmg_opp", 0))])
	else:
		var adv := ""
		if pv.get("adv", "") == "attacker":
			adv = " (+%d type advantage)" % int(pv["bonus"])
		var dadv := ""
		if pv.get("adv", "") == "defender":
			dadv = " (+%d type advantage)" % int(pv["bonus"])
		parts.append("%s: %s %d%s vs %s %s %d%s" % [lead, a_name, int(pv["av"]), adv, t_name,
			"ATK" if pv.get("defending_atk", true) else "DEF", int(pv["dv"]), dadv])
		var res := []
		match String(pv.get("outcome", "")):
			"win": res.append("%s destroyed" % t_name if pv.get("t_dies", false) else "%s survives" % t_name)
			"loss": res.append("%s destroyed" % a_name if pv.get("a_dies", false) else "%s survives" % a_name)
			"trade":
				if pv.get("a_dies", false) and pv.get("t_dies", false):
					res.append("both destroyed")
				else:
					res.append("%s destroyed" % (a_name if pv.get("a_dies", false) else t_name) if (pv.get("a_dies", false) or pv.get("t_dies", false)) else "neither destroyed")
			"stalemate": res.append("no damage, nothing destroyed")
		if int(pv.get("dmg_opp", 0)) > 0:
			res.append("opponent takes %d Damage" % int(pv["dmg_opp"]))
		if int(pv.get("dmg_you", 0)) > 0:
			res.append("you take %d Damage" % int(pv["dmg_you"]))
		parts.append(", ".join(res))
	for n in pv.get("notes", []):
		if not String(n).begins_with("type advantage"):
			parts.append(String(n))
	if pv.get("hidden_risk", false):
		parts[0] = parts[0].replace(lead + ":", lead + " (set Spells/Traps may change this):")
	return " · ".join(parts)
