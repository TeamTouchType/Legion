class_name MapLayout
extends RefCounted
## Where each room of a campaign map (CampaignMap.generate) sits on the map screen (owner, 9 Dec 2026): the floors
## COL_STEP apart left to right; inside a floor the rooms keep their order (so the threads never cross) and sit as
## near as they can to the rooms they link to (shorter threads, no odd zig-zags), at least GAP apart and inside the
## band Y_MIN..Y_MAX; then every room is nudged a little at random (JITTER) so the map does not look like a grid.
## The nudge comes from a seed (the run's `derive("layout")`), so the same run always looks the same.
##
##   var at := MapLayout.compute(run.map, run.derive("layout"))   # room id -> its card's centre; -1: the start

## The first floor's x, the step between floors, the start spot left of the first floor, the boss right of the
## last floor and the map's tail right of the boss (to the map's end). Owner, 9 Dec 2026 (second round): the map
## art is smaller than the screen's height and every room sits on it, so the floors are a little closer than
## before (230) and the art is widened a little past its own shape to hold them (art_rect).
const COL0 := 460.0
const COL_STEP := 200.0
const START_GAP := 170.0
const BOSS_GAP := 260.0
const TAIL := 260.0
## The rows: the middle (the start and the boss), the band the rooms' centres stay inside, the least distance
## between two rooms of a floor, and the spacing a floor starts from (its rooms evenly about the middle).
const MID_Y := 540.0
const Y_MIN := 225.0
const Y_MAX := 815.0
const GAP := 185.0
const SPREAD := 200.0
## How strongly a room keeps to its even start spot (against each linked room's pull of 1): enough to keep the
## floors using the map's height rather than collapsing onto one line.
const ANCHOR_W := 0.5
## Passes over the floors (alternately left to right and back).
const SWEEPS := 16
## The random nudge: up to this far either way.
const JITTER := Vector2(16, 10)
## The map art (owner, 9 Dec 2026, second round: "a bit smaller", its torn transparent edges showing on the dark
## behind it): its height (centred on the screen's height), its own width : height, and the dark left beyond it
## at each end of the map.
const ART_H := 900.0
const ART_ASPECT := 3.0
const ART_END := 70.0


## The boss's centre x for a map of `tiers` floors.
static func boss_x(tiers: int) -> float:
	return COL0 + COL_STEP * float(tiers - 1) + BOSS_GAP


## The map's width for a map of `tiers` floors (never narrower than the art at its own shape).
static func width(tiers: int) -> float:
	return maxf(boss_x(tiers) + TAIL, ART_H * ART_ASPECT + ART_END * 2.0)


## Where the map art sits on a map of `tiers` floors, `stage_h` high: ART_H high, centred on the height below `top`
## (the screen's top bar, owner 10 Dec 2026: the map starts under the band), from ART_END to ART_END short of the map's
## end (widened past ART_ASPECT when the floors need the room).
static func art_rect(tiers: int, stage_h: float, top: float = 0.0) -> Rect2:
	return Rect2(ART_END, top + (stage_h - top - ART_H) / 2.0, width(tiers) - ART_END * 2.0, ART_H)


## Room id -> the centre of its card on the map (the boss: its card's centre), and -1 -> the start spot.
## `jitter` false: without the random nudge (tests).
static func compute(m: Dictionary, seed_value: int, jitter: bool = true) -> Dictionary:
	var tiers := int(m["tiers"])
	var boss := int(m["boss"])
	var floors := []
	for t in tiers:
		floors.append(CampaignMap.floor_ids(m, t))
	var y := {-1: MID_Y, boss: MID_Y}
	var anchor := {}
	var nb := {}
	for ids in floors:
		var n: int = ids.size()
		for i in n:
			var a := MID_Y + (float(i) - float(n - 1) / 2.0) * SPREAD
			anchor[ids[i]] = a
			y[ids[i]] = a
			nb[ids[i]] = []
	# Each room is pulled by every room it links to and every room linking to it (the first floor: the start).
	for r in m["rooms"]:
		var id := int(r["id"])
		if id == boss:
			continue
		for to in r["links"]:
			nb[id].append(int(to))
			if int(to) != boss:
				nb[int(to)].append(id)
	for id in floors[0]:
		nb[id].append(-1)
	for s in SWEEPS:
		var order: Array = range(tiers) if s % 2 == 0 else range(tiers - 1, -1, -1)
		for t in order:
			var ids: Array = floors[t]
			var targets := []
			var weights := []
			for id in ids:
				var sum := ANCHOR_W * float(anchor[id])
				var w := ANCHOR_W
				for o in nb[id]:
					sum += float(y[o])
					w += 1.0
				targets.append(sum / w)
				weights.append(w)
			var placed := spaced(targets, weights, GAP, Y_MIN, Y_MAX)
			for i in ids.size():
				y[ids[i]] = placed[i]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out := {-1: Vector2(COL0 - START_GAP, MID_Y), boss: Vector2(boss_x(tiers), MID_Y)}
	for t in tiers:
		for id in floors[t]:
			var j := Vector2(rng.randf_range(-JITTER.x, JITTER.x), rng.randf_range(-JITTER.y, JITTER.y))
			if not jitter:
				j = Vector2.ZERO
			out[id] = (Vector2(COL0 + COL_STEP * float(t), float(y[id])) + j).round()
	return out


## The positions nearest `targets` (weighted least squares, `weights`) that keep their order, at least `gap`
## apart, all inside `lo`..`hi`: the pool-adjacent-violators pass on the targets shifted by i * gap, clamped.
static func spaced(targets: Array, weights: Array, gap: float, lo: float, hi: float) -> Array:
	var n := targets.size()
	# Blocks of [weighted sum, weight, count]: z_i = t_i - i * gap must not decrease.
	var blocks := []
	for i in n:
		var w := float(weights[i])
		blocks.append([(float(targets[i]) - gap * float(i)) * w, w, 1])
		while blocks.size() > 1 and blocks[-2][0] / blocks[-2][1] > blocks[-1][0] / blocks[-1][1]:
			var b: Array = blocks.pop_back()
			blocks[-1][0] += b[0]
			blocks[-1][1] += b[1]
			blocks[-1][2] += b[2]
	var top := maxf(lo, hi - gap * float(n - 1))
	var out := []
	for b in blocks:
		var z := clampf(float(b[0]) / float(b[1]), lo, top)
		for k in int(b[2]):
			out.append(z + gap * float(out.size()))
	return out
