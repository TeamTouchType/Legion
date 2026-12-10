class_name DevCommands
extends RefCounted
## Owner, 10 Dec 2026 (b #5): the dev window's commands, applied by the authority (MatchEngine.submit) as direct
## state edits: no card effect, trigger, response window, cost or once-per-turn use is involved, and nothing is
## queued. Only the log line and the plates' presentation events (an "ap" / "hp" fx) follow, so the view refreshes
## and animates as for any change.
##
##   {"t": "dev_ap", "p": seat, "d": delta}   AP of either seat (never below 0)
##   {"t": "dev_hp", "p": seat, "d": delta}   HP of either seat (healing stops at the maximum and 0
##                                             ends the game, as in play)
##   {"t": "dev_card", "id": card id}         a new copy of any card in the sender's Hand (an Extra Deck card goes
##                                             to their Extra Deck, the only place it can be used from)
##
## Refused unless the engine's `dev_commands` is on: DevMode.enabled() (the developer build or the editor) and not
## a network series (Series._start_game turns it off for LAN / Steam; NetSession also refuses every "dev_"
## command), so a playtest or live build, or a peer across the network, can never apply one.

## Command kinds.
const KINDS := ["dev_ap", "dev_hp", "dev_card"]
## Refusal when dev commands are off (it says nothing more).
const OFF := "Not available."
## Largest change one command may make (a typo never sends 1e9 HP).
const MAX_STEP := 99


## True for a dev command `cmd` (by its kind).
static func is_dev(cmd: Dictionary) -> bool:
	return String(cmd.get("t", "")) in KINDS


## Applies dev command `cmd` from seat `p` to match `m`. Returns "" or the refusal.
static func apply(m: MatchEngine, p: int, cmd: Dictionary) -> String:
	if not m.dev_commands:
		return OFF
	if m.winner != -1:
		return "The game is over."
	var t := String(cmd.get("t", ""))
	if t == "dev_card":
		return _add_card(m, p, int(cmd.get("id", -1)))
	var who := int(cmd.get("p", -1))
	var d := int(cmd.get("d", 0))
	if not (who in [0, 1]):
		return "No such player."
	if d == 0 or absi(d) > MAX_STEP:
		return "Invalid amount."
	if t == "dev_ap":
		if d < 0 and int(m.players[who]["ap"]) <= 0:
			return "No AP to remove."
		m.change_ap(who, maxi(d, -int(m.players[who]["ap"])), " (dev)")
		return ""
	if t == "dev_hp":
		m.change_hp(who, d, " (dev)")
		return ""
	return "Unknown command."


## A new instance of card `id` for seat `p`: in their Hand, or their Extra Deck for an Extra Deck card.
static func _add_card(m: MatchEngine, p: int, id: int) -> String:
	if not CardDB.has(id):
		return "Unknown card."
	var uid := m._create_instance(id, p)
	var extra := CardDB.is_extra_category(String(CardDB.get_def(id)["category"]))
	var zone := "extra" if extra else "hand"
	m.cards[uid]["zone"] = zone
	m.players[p][zone].append(uid)
	var where := "Extra Deck" if extra else "Hand"
	m.add_log("%s adds a card to their %s (dev)." % [m.pname(p), where], {p: "You add %s to your %s (dev)." % [m.name_of(uid), where]})
	return ""
