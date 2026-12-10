class_name GemShop
extends RefCounted
## The gem shop's packs and their purchase (owner, 10 Dec 2026, batch b, #35: "Clicking on gems in the top right of the
## main menu should allow buying gems ... for now just make clicking on the gem should for now instantly award you the
## gems"). The packs are data (data/gem_shop.json: gems, the display price, the bonus pill, the ribbon, the featured
## card, the pile size); buying one adds its gems to the player's real total (GemBank) at once. No payment is taken
## yet, so the prices are display only. GemShopScreen shows the packs; GemPurchaseOverlay celebrates a purchase.

const PATH := "res://data/gem_shop.json"
## Ribbon kinds (a pack's "ribbon") and their labels.
const RIBBONS := {"popular": "Most popular", "value": "Best value"}


## The packs, in shop order: [{"id", "gems", "price", "bonus_pct", "ribbon", "featured", "pile"}]. Malformed entries
## (no positive gem count) are skipped; [] when the file is missing.
static func packs() -> Array:
	var d = _load()
	var out: Array = []
	for p in (d.get("packs", []) as Array):
		if not (p is Dictionary) or int(p.get("gems", 0)) <= 0:
			continue
		out.append({"id": String(p.get("id", "gems_%d" % int(p["gems"]))), "gems": int(p["gems"]),
			"price": String(p.get("price", "")), "bonus_pct": maxi(0, int(p.get("bonus_pct", 0))),
			"ribbon": String(p.get("ribbon", "")) if String(p.get("ribbon", "")) in RIBBONS else "",
			"featured": bool(p.get("featured", false)), "pile": clampi(int(p.get("pile", 1)), 1, 5)})
	return out


## The footer line under the packs ("" when none).
static func footer() -> String:
	return String(_load().get("footer", ""))


## Buys pack `pack` (an entry of packs()): adds its gems to GemBank now and returns {"gems": added, "before": the total
## before, "total": the total after}. A pack without gems adds nothing.
static func buy(pack: Dictionary) -> Dictionary:
	var before := GemBank.total()
	var n := maxi(0, int(pack.get("gems", 0)))
	var after := GemBank.add(n)
	return {"gems": n, "before": before, "total": after}


## The "+20% bonus gems" pill text of `pack` ("" for none).
static func bonus_text(pack: Dictionary) -> String:
	var b := int(pack.get("bonus_pct", 0))
	return "+%d%% bonus gems" % b if b > 0 else ""


static func _load() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return d if d is Dictionary else {}
