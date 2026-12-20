class_name CardFaceParts
extends RefCounted
## What the cost gem of a card view says: its text, and whether the live cost is under or over the printed one.

## Text on the cost gem: "F" (Fusion), else the current cost (Arcane Runes / Spirit total / AP);
## an Arcane / Spirit view without a current cost (summaries) shows the printed cost.
static func cost_text(view: Dictionary) -> String:
	match String(view.get("cost_kind", "ap")):
		"fusion": return "F"
		"arcane", "spirit":
			var cur = view.get("cost")
			var pc = view.get("printed_cost")
			if cur != null and view.has("uid") and int(view["uid"]) >= 0:
				return str(cur)
			return "?" if pc == null else str(pc)
	var c = view.get("cost")
	return "?" if c == null else str(c)


## -1 / 0 / +1: the live cost of `view` against its printed cost (cheaper, the same, dearer). Arcane and Spirit costs
## only change on a real card (uid 0 and up); a Fusion has no cost, and an unknown cost or printed cost reads 0.
static func cost_trend(view: Dictionary) -> int:
	match String(view.get("cost_kind", "ap")):
		"ap": pass
		"arcane", "spirit":
			if not view.has("uid") or int(view["uid"]) < 0:
				return 0
		_: return 0
	var live = view.get("cost")
	var printed = view.get("printed_cost")
	if live == null or printed == null:
		return 0
	return -1 if live < printed else (1 if live > printed else 0)
