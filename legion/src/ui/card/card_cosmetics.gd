class_name CardCosmetics
extends RefCounted
## Card finishes and borders (P2, owner 10 Dec 2026; design/card-collection.md, design finishes-borders,
## customlib.js `fin`, borderlib.js `frameOver` / ELF). The pure half: which look a card view asks for, the shader
## parameters for it, and the geometry of the frames. CardCosmeticLayers owns the canvas items and materials.
##
## View keys (the contract): "finish" (common|foil|gilded|holo), "alt_art" (true) with "alt_rarity" (rare|super|ultra),
## "border" (standard|bronze|silver|gold|elemental). Absent or default keys draw today's card, untouched.
## - Finishes light the card ART only (canvas_card_finish on its own canvas item under the face), so the frame, name
##   and numbers drawn above stay exactly as readable as on a Common card. An alt art copy looks like its rarity:
##   Rare the foil sparkle, Super the golden shine, Ultra the rainbow (ALT_LOOK; P1's variant_parts agrees).
## - Bronze / Silver / Gold: the design's metal frames (rim, inner line, corner brackets, rivets, crests, jewels) as
##   vertex-coloured triangles with a travelling glint (canvas_card_border_metal); Gold adds its warm glow.
## - Elemental: the owner's painted wreath for the card's Type (Spells, Traps and Powers their category's), placed as
##   the design places it and brought alive by canvas_card_border_elemental, over a thin element rim and glow.
## Everything animates on the GPU clock (TIME): no card face is repainted per frame. Under reduce motion, and on cards
## narrower than STILL_BELOW_PX (thumbnails), every effect holds still at a flattering pose (and drops its glints).

const FINISH_SHADER := preload("res://assets/shaders/canvas_card_finish.gdshader")
const METAL_SHADER := preload("res://assets/shaders/canvas_card_border_metal.gdshader")
const ELEMENTAL_SHADER := preload("res://assets/shaders/canvas_card_border_elemental.gdshader")
const WREATH_PATH := "res://assets/art/card_fx/wreath_%s.webp"

## Finish -> canvas_card_finish `mode`.
const FINISH_MODES := {"foil": 1, "gilded": 2, "holo": 3}
## An alt art copy's look follows its rarity (design: "Alt Art Rare: new artwork with the foil sparkle", Super the
## golden shine, Ultra the rainbow shimmer).
const ALT_LOOK := {"rare": "foil", "super": "gilded", "ultra": "holo"}
const METALS := ["bronze", "silver", "gold"]
## Wreath keys: the seven Types, then the three categories without a Type.
const ELEMENTS := ["water", "fire", "earth", "lightning", "light", "dark", "physical", "spell", "trap", "power"]
const NO_TYPE_CATS := ["spell", "trap", "power"]
## A unit with no Type wears this wreath (steel shards and sparks: the neutral one).
const UNTYPED_ELEMENT := "physical"

## A face narrower than this (px) holds its finish and border still and drops the glints (thumbnails: a deck list
## strip, a 60 px back-size card). The board token (95 px and up) and every bigger card animate.
const STILL_BELOW_PX := 64.0
## A face at least this wide (px) also gets the design's outer finish glow (finGlow) and the Elemental aura: the
## big single-card views (inspect, details, results, customise). Grid and board cards stay clean.
const HALO_FROM_PX := 200.0
## Where a frozen effect rests (s on its clock): the gilded sweep mid-card, the sheen and swirl at a good angle.
const STILL_TIMES := {"foil": 1.6, "gilded": 1.0, "holo": 1.6}
## How strongly Foil and Gilded read (owner, 14 Dec 2026, #5: "gilded and foil effects should be a bit more obvious"):
## canvas_card_finish uniforms per finish, on top of `intensity`. Foil: the sheen band's peak (screen) and half-width
## (share of the card's diagonal; the first cut peaked at 0.41 over about 0.12). Gilded: the gold wash's floor (the first
## cut's 0.18) and the gilt edge round the art (its opacity; none at first). Holographic is unchanged.
const FINISH_TUNING := {
	"foil": {"sheen_strength": 0.72, "sheen_width": 0.17},
	"gilded": {"gold_wash": 0.3, "gold_edge": 0.85},
	"holo": {},
}

## Design card width (px) every finishes-borders measurement below is given against (320.9 x 453.6).
const DESIGN_W := 320.9

## Metal gradients (borderlib MET: [position, colour]) and the design's frame recipe per metal (design px):
## rim width, inner line inset (0 none), corner bracket arm / thickness, rivets, crest size and jewel, corner jewels,
## base crest, outer glow (blur px, colour), glint colour.
const METAL_STOPS := {
	"bronze": [[0.0, Color("f7d2ae")], [0.35, Color("c47a44")], [0.65, Color("6e3416")], [1.0, Color("e0a070")]],
	"silver": [[0.0, Color("ffffff")], [0.35, Color("c9d2de")], [0.65, Color("5e6878")], [1.0, Color("eef2f8")]],
	"gold": [[0.0, Color("fff6d0")], [0.35, Color("f0c250")], [0.65, Color("7a4e12")], [1.0, Color("ffe08a")]],
}
const METAL_SPEC := {
	"bronze": {"rim": 7.0, "inner": 0.0, "arm": 26.0, "thick": 3.0, "rivets": true, "crest": 0.0, "crest_gem": false,
		"corner_gems": false, "base_crest": false, "glow": 0.0, "glint": Color("ffd9b0")},
	"silver": {"rim": 7.0, "inner": 12.0, "arm": 40.0, "thick": 4.0, "rivets": false, "crest": 28.0, "crest_gem": false,
		"corner_gems": false, "base_crest": false, "glow": 0.0, "glint": Color("ffffff")},
	"gold": {"rim": 9.0, "inner": 13.0, "arm": 56.0, "thick": 5.0, "rivets": false, "crest": 40.0, "crest_gem": true,
		"corner_gems": true, "base_crest": true, "glow": 22.0, "glint": Color("fff1c0")},
}
const GOLD_GLOW := Color("f0c250")
## The jewels (design Crest Gem / Corner Gem): light, mid, dark red.
const JEWEL := [Color("ffd0c0"), Color("d8343a"), Color("5a0a10")]
const JEWEL_GLOW := Color("ff4a4a")
## The metal rim's gradient angle (CSS deg; design -144.722: light top-right and bottom-left, dark between) and the
## inner line's (-34.6).
const RIM_DEG := -144.722
const INNER_DEG := -34.6

## Elemental rims (borderlib ELF stops at the design's 14.6 / 42.9 / 64.1 / 85.4 %) and glow colours.
const ELEMENT_STOPS := {
	"water": ["d8f4ff", "3aa0e0", "0a3a6a", "9ad8ff"], "fire": ["ffe6a0", "f06a2a", "6a1408", "ffb050"],
	"earth": ["e8f0b0", "7aa040", "3a2a14", "b8c870"], "lightning": ["fffbd0", "f0cc30", "6a5208", "fff08a"],
	"light": ["ffffff", "f6e7b8", "b09050", "fff8e0"], "dark": ["e8d0ff", "8a4ae0", "1e0a36", "c090ff"],
	"physical": ["f4f4f2", "a8a29a", "3a3632", "d6cfc2"], "spell": ["e0ffe8", "4fcb7a", "0e4a24", "a8f0c0"],
	"trap": ["ffd8d0", "e0443c", "5a0e0c", "ff9a8a"], "power": ["d8e4ff", "3a6ce0", "0a1a4a", "8eb0ff"],
}
const ELEMENT_STOP_POS := [0.146, 0.429, 0.641, 0.854]
const ELEMENT_GLOW := {
	"water": "3aa0e0", "fire": "f06a2a", "earth": "7aa040", "lightning": "f0cc30", "light": "fff1c8", "dark": "8a4ae0",
	"physical": "d6cfc2", "spell": "4fcb7a", "trap": "e0443c", "power": "3a6ce0",
}
## Spell and Trap rims are at 75% in the design.
const ELEMENT_RIM_ALPHA := {"spell": 0.75, "trap": 0.75}
## Each wreath's rect relative to the card (x, y, w, h as shares of the card's width / height), measured from the
## design's FX layers (e.g. Water: 480.9 x 591.4 at -7.1, -30.9 round a 320.9 x 453.6 card at 69.55, 33.2).
const WREATH_RECTS := {
	"water": [-0.2388, -0.1414, 1.4986, 1.3037], "fire": [-0.2976, -0.1911, 1.5889, 1.4104],
	"earth": [-0.3040, -0.1595, 1.5969, 1.3418], "lightning": [-0.2474, -0.2002, 1.4963, 1.3961],
	"light": [-0.3538, -0.1867, 1.7058, 1.3901], "dark": [-0.2839, -0.1541, 1.5679, 1.3108],
	"physical": [-0.2664, -0.1427, 1.5251, 1.2932], "spell": [-0.3278, -0.1712, 1.6640, 1.3684],
	"trap": [-0.2619, -0.1440, 1.5178, 1.3037], "power": [-0.1889, -0.1170, 1.3973, 1.2352],
}
## How each wreath lives (canvas_card_border_elemental uniforms; flow.y > 0 drifts the effect upward).
const WREATH_FX := {
	# Ribbons of glowing tidewater: a sideways current, light running round the rim, glints of spray.
	"water": {"flow": Vector2(0.035, 0.0), "distort_amp": 0.006, "distort_freq": 8.0, "flicker_amp": 0.12,
		"flicker_freq": 6.0, "flicker_speed": 0.1, "travel_amp": 0.5, "travel_speed": 0.07, "travel_count": 3.0,
		"sparkle_amp": 0.6, "breath_amp": 0.06, "breath_rate": 1.3, "glow_color": Color("aee4ff")},
	# Flames flickering along the edge: licking upward, fast flicker, rising embers.
	"fire": {"flow": Vector2(0.0, 0.11), "distort_amp": 0.011, "distort_freq": 10.0, "flicker_amp": 0.38,
		"flicker_freq": 9.0, "flicker_speed": 1.3, "travel_amp": 0.15, "travel_speed": 0.05, "travel_count": 2.0,
		"sparkle_amp": 0.7, "breath_amp": 0.05, "breath_rate": 3.1, "glow_color": Color("ffc070")},
	# Vines and roots: a slow sway, fireflies.
	"earth": {"flow": Vector2(0.008, 0.015), "distort_amp": 0.004, "distort_freq": 6.0, "flicker_amp": 0.1,
		"flicker_freq": 5.0, "flicker_speed": 0.1, "travel_amp": 0.25, "travel_speed": 0.04, "travel_count": 2.0,
		"sparkle_amp": 0.9, "breath_amp": 0.06, "breath_rate": 1.1, "glow_color": Color("e2f59a")},
	# Fine arcs tracing the rim: jumpy crackle, hard flicker, bright pulses racing round.
	"lightning": {"flow": Vector2(0.0, 0.0), "distort_amp": 0.006, "distort_freq": 16.0, "crackle_rate": 12.0,
		"flicker_amp": 0.45, "flicker_freq": 14.0, "flicker_speed": 0.0, "travel_amp": 0.8, "travel_speed": 0.32,
		"travel_count": 3.0, "sparkle_amp": 0.45, "breath_amp": 0.1, "breath_rate": 6.0, "glow_color": Color("fff6b0")},
	# A soft corona of holy light: a slow breath, gentle shimmer.
	"light": {"flow": Vector2(0.0, 0.025), "distort_amp": 0.003, "distort_freq": 6.0, "flicker_amp": 0.08,
		"flicker_freq": 5.0, "flicker_speed": 0.2, "travel_amp": 0.35, "travel_speed": 0.05, "travel_count": 2.0,
		"sparkle_amp": 0.6, "breath_amp": 0.13, "breath_rate": 1.2, "glow_color": Color("fff6d8")},
	# Curling wisps of shadow flame: a slow rising curl, smoky flicker.
	"dark": {"flow": Vector2(0.025, 0.06), "distort_amp": 0.012, "distort_freq": 6.0, "flicker_amp": 0.25,
		"flicker_freq": 5.0, "flicker_speed": 0.4, "travel_amp": 0.3, "travel_speed": -0.05, "travel_count": 2.0,
		"sparkle_amp": 0.0, "breath_amp": 0.08, "breath_rate": 1.5, "glow_color": Color("c090ff")},
	# Steel shards and flying sparks: still steel, glints racing round, many sparks.
	"physical": {"flow": Vector2(0.0, 0.0), "distort_amp": 0.002, "distort_freq": 8.0, "flicker_amp": 0.1,
		"flicker_freq": 8.0, "flicker_speed": 0.3, "travel_amp": 0.4, "travel_speed": 0.12, "travel_count": 4.0,
		"sparkle_amp": 1.3, "breath_amp": 0.04, "breath_rate": 2.0, "glow_color": Color("ffd8a0")},
	# Emerald spell ribbons and glyphs: flowing ribbons, light running along them.
	"spell": {"flow": Vector2(0.03, 0.0), "distort_amp": 0.006, "distort_freq": 7.0, "flicker_amp": 0.1,
		"flicker_freq": 6.0, "flicker_speed": 0.1, "travel_amp": 0.5, "travel_speed": 0.06, "travel_count": 2.0,
		"sparkle_amp": 0.5, "breath_amp": 0.06, "breath_rate": 1.4, "glow_color": Color("b8f5cc")},
	# Barbed crimson thorns and runes: still thorns, a menacing pulse.
	"trap": {"flow": Vector2(0.0, 0.0), "distort_amp": 0.003, "distort_freq": 6.0, "flicker_amp": 0.15,
		"flicker_freq": 6.0, "flicker_speed": 0.2, "travel_amp": 0.3, "travel_speed": 0.05, "travel_count": 4.0,
		"sparkle_amp": 0.3, "breath_amp": 0.16, "breath_rate": 2.2, "glow_color": Color("ffaa9a")},
	# Deep sapphire wisps and starlight: drifting wisps, twinkling stars.
	"power": {"flow": Vector2(0.02, 0.05), "distort_amp": 0.009, "distort_freq": 6.0, "flicker_amp": 0.2,
		"flicker_freq": 5.0, "flicker_speed": 0.3, "travel_amp": 0.35, "travel_speed": 0.05, "travel_count": 2.0,
		"sparkle_amp": 0.9, "breath_amp": 0.07, "breath_rate": 1.3, "glow_color": Color("b0c8ff")},
}
## Elemental card glow (design: box-shadow 0 0 20px <glow>99) and the rim (2.5 px, its glow 8 px), design px.
const ELEMENT_CARD_GLOW := 20.0
const ELEMENT_RIM := 2.5
const ELEMENT_RIM_GLOW := 8.0
## The design's finish glows round a big card (customlib finGlow): blur (design px), colour.
const FINISH_GLOW := {"foil": [20.0, Color("dde6f066")], "gilded": [28.0, Color("f3c95a99")], "holo": [30.0, Color("c9a6f566")]}
const HOLO_GLOW_SIDES := [Color("ff6ae066"), Color("5ad0ff66")]

## UV flags of geometry drawn through the border shaders: a glow (breathes) and a shadow (static, no glint).
const UV_GLOW := Vector2(-1.0, -1.0)
const UV_SHADOW := Vector2(-1.0, -2.0)

## Dev / screenshots: a fixed time (s) for every cosmetic material (-1 = live TIME). Set it with set_fixed_time().
static var fixed_time := -1.0
## Live cosmetic materials (WeakRef), so a global change (reduce motion, the dev clock) reaches them all at once.
static var _live: Array = []
static var _wreaths := {}


# ---------------------------------------------------------------- what a view asks for

## The finish look of card view `v`: "foil" / "gilded" / "holo", or "" (Common, hidden, unknown). An alt art copy
## looks like its rarity (ALT_LOOK).
static func finish_of(v: Dictionary) -> String:
	if v.is_empty() or bool(v.get("hidden", false)):
		return ""
	if is_alt_art(v):
		var look := String(ALT_LOOK.get(String(v.get("alt_rarity", "")), ""))
		if look != "":
			return look
	var f := String(v.get("finish", ""))
	return f if FINISH_MODES.has(f) else ""


## True when view `v` is an alt art copy: `"alt_art": true` (P1's view key: card views already carry "art", the art's
## image paths) or, as the feature doc first wrote it, `"art": "alt"`.
static func is_alt_art(v: Dictionary) -> bool:
	var a: Variant = v.get("art", null)
	return bool(v.get("alt_art", false)) or (a is String and a == "alt")


## The border of card view `v`: "bronze" / "silver" / "gold" / "elemental", or "" (Standard, hidden, unknown).
static func border_of(v: Dictionary) -> String:
	if v.is_empty() or bool(v.get("hidden", false)):
		return ""
	var b := String(v.get("border", ""))
	return b if b in METALS or b == "elemental" else ""


## The wreath an Elemental border wears: the card's Type, or its category for a Spell, Trap or Power.
static func element_of(v: Dictionary) -> String:
	var cat := String(v.get("category", ""))
	if cat in NO_TYPE_CATS:
		return cat
	var t := String(v.get("type", "")).to_lower()
	return t if t in ELEMENTS else UNTYPED_ELEMENT


## True when view `v` asks for any finish or border (else the card is drawn exactly as before).
static func has_any(v: Dictionary) -> bool:
	return finish_of(v) != "" or border_of(v) != ""


## True when a face `width_px` wide animates (not under reduce motion, not a thumbnail).
static func animates(width_px: float) -> bool:
	return not UIStyle.reduce_motion and width_px >= STILL_BELOW_PX


## Per-card phase (s) of view `v`, stable for the same card instance (its uid, else id and place).
static func seed_of(v: Dictionary) -> float:
	var key: Variant = v.get("uid", [v.get("id", 0), v.get("zone", ""), v.get("slot", -1), v.get("owner", -1)])
	return float(absi(hash(key)) % 997) / 997.0 * 23.0


# ---------------------------------------------------------------- shader parameters

## canvas_card_finish parameters for view `v` on a face `width_px` wide ({} when it has no finish). The art fit
## (art_off / art_vis) is set by the layer that draws the art.
static func finish_params(v: Dictionary, width_px: float) -> Dictionary:
	var f := finish_of(v)
	if f == "":
		return {}
	var out := {"mode": FINISH_MODES[f], "motion": 1.0 if animates(width_px) else 0.0,
		"detail": 1.0 if width_px >= STILL_BELOW_PX else 0.0, "aspect": GiltCardFace.ASPECT, "seed": seed_of(v),
		"still_time": float(STILL_TIMES[f]), "fixed_time": fixed_time, "intensity": 1.0}
	out.merge(FINISH_TUNING.get(f, {}) as Dictionary)
	return out


## canvas_card_border_metal parameters for a `metal` border on a face `width_px` wide.
static func metal_params(metal: String, width_px: float, v: Dictionary = {}) -> Dictionary:
	var spec: Dictionary = METAL_SPEC.get(metal, METAL_SPEC["bronze"])
	return {"glint_color": spec["glint"], "glint_strength": 0.9 if metal == "silver" else 0.75,
		"glint_period": {"bronze": 6.0, "silver": 5.0, "gold": 4.2}.get(metal, 5.0), "aspect": GiltCardFace.ASPECT,
		"motion": 1.0 if animates(width_px) else 0.0, "seed": seed_of(v), "fixed_time": fixed_time}


## canvas_card_border_elemental parameters for the `element` wreath on a face `width_px` wide.
static func elemental_params(element: String, width_px: float, v: Dictionary = {}) -> Dictionary:
	var out: Dictionary = (WREATH_FX.get(element, WREATH_FX[UNTYPED_ELEMENT]) as Dictionary).duplicate()
	if not out.has("crackle_rate"):
		out["crackle_rate"] = 0.0
	var r: Array = WREATH_RECTS.get(element, WREATH_RECTS[UNTYPED_ELEMENT])
	out["card_uv"] = Vector4(-float(r[0]) / float(r[2]), -float(r[1]) / float(r[3]), 1.0 / float(r[2]), 1.0 / float(r[3]))
	out["motion"] = 1.0 if animates(width_px) else 0.0
	out["seed"] = seed_of(v)
	out["fixed_time"] = fixed_time
	if width_px < STILL_BELOW_PX:
		out["sparkle_amp"] = 0.0
	return out


## A new material for `shader` with `params`, registered for global changes (reduce motion, the dev clock).
## `anim_ok` = the card is big enough to animate.
static func new_material(shader: Shader, params: Dictionary, anim_ok: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	apply(m, params)
	m.set_meta("anim_ok", anim_ok)
	_live = _live.filter(func(w: WeakRef) -> bool: return w.get_ref() != null)
	_live.append(weakref(m))
	return m


## Sets `params` on material `m`.
static func apply(m: ShaderMaterial, params: Dictionary) -> void:
	for k in params:
		m.set_shader_parameter(k, params[k])


## Re-applies reduce motion to every live cosmetic material (UIStyle.set_reduce_motion calls it).
static func apply_motion() -> void:
	for w in _live:
		var m: ShaderMaterial = w.get_ref()
		if m != null:
			var anim := bool(m.get_meta("anim_ok", true)) and not UIStyle.reduce_motion
			m.set_shader_parameter("motion", 1.0 if anim else 0.0)


## Dev / screenshots: every cosmetic material shows time `t` (s); -1 returns them to the live clock.
static func set_fixed_time(t: float) -> void:
	fixed_time = t
	for w in _live:
		var m: ShaderMaterial = w.get_ref()
		if m != null:
			m.set_shader_parameter("fixed_time", t)


## The wreath texture for `element` (cached; null when the art is missing).
static func wreath_texture(element: String) -> Texture2D:
	if not _wreaths.has(element):
		var p := WREATH_PATH % element
		_wreaths[element] = load(p) if ResourceLoader.exists(p) else null
	return _wreaths[element]


## The wreath's rect for `element` round a face of size `ps` (face space).
static func wreath_rect(element: String, ps: Vector2) -> Rect2:
	var r: Array = WREATH_RECTS.get(element, WREATH_RECTS[UNTYPED_ELEMENT])
	return Rect2(float(r[0]) * ps.x, float(r[1]) * ps.y, float(r[2]) * ps.x, float(r[3]) * ps.y)


# ---------------------------------------------------------------- geometry (face space: the card is 0,0 .. ps)

## A vertex-coloured triangle list, emitted as one draw call.
class CosMesh:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()

	func vert(p: Vector2, c: Color, uv: Vector2) -> int:
		pts.append(p)
		cols.append(c)
		uvs.append(uv)
		return pts.size() - 1

	func tri(a: int, b: int, c: int) -> void:
		idx.append_array([a, b, c])

	func emit(ci: CanvasItem, tex: Texture2D = null) -> void:
		if idx.is_empty():
			return
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, pts, cols, uvs, PackedInt32Array(),
			PackedFloat32Array(), tex.get_rid() if tex != null else RID())


## Position (0 start .. 1 end) of point `p` along a CSS linear-gradient at `deg` over a box `size` at the origin.
static func css_pos(p: Vector2, size: Vector2, deg: float) -> float:
	var a := deg_to_rad(deg)
	var dir := Vector2(sin(a), -cos(a))
	var l := absf(size.x * sin(a)) + absf(size.y * cos(a))
	return dir.dot(p - size / 2.0) / maxf(l, 0.001) + 0.5


## Colour at `x` (0..1) of gradient `stops` ([[position, Color]...], ascending).
static func grad_at(stops: Array, x: float) -> Color:
	if x <= float(stops[0][0]):
		return stops[0][1]
	for i in range(1, stops.size()):
		if x <= float(stops[i][0]):
			var a := float(stops[i - 1][0])
			var b := float(stops[i][0])
			return (stops[i - 1][1] as Color).lerp(stops[i][1], (x - a) / maxf(b - a, 0.0001))
	return stops[stops.size() - 1][1]


## The element's rim stops as [[position, Color]...].
static func element_stops(element: String) -> Array:
	var hexes: Array = ELEMENT_STOPS.get(element, ELEMENT_STOPS[UNTYPED_ELEMENT])
	var out := []
	for i in hexes.size():
		out.append([ELEMENT_STOP_POS[i], Color(String(hexes[i]))])
	return out


## Points round `rect` with corners of radius `rad` (`seg` per corner), clockwise from the top-left corner's top end,
## the straight edges cut every ~`step` px so a gradient across the frame keeps its stops. Two calls with the same
## counts (`ns`, filled by the first) give rings whose points pair up.
static func perimeter(rect: Rect2, rad: float, seg: int, step: float, ns: Array) -> PackedVector2Array:
	var r := clampf(rad, 0.0, minf(rect.size.x, rect.size.y) / 2.0)
	var centres := [Vector2(rect.end.x - r, rect.position.y + r), Vector2(rect.end.x - r, rect.end.y - r),
		Vector2(rect.position.x + r, rect.end.y - r), Vector2(rect.position.x + r, rect.position.y + r)]
	var edge_len := [rect.size.y - 2.0 * r, rect.size.x - 2.0 * r, rect.size.y - 2.0 * r, rect.size.x - 2.0 * r]
	if ns.is_empty():
		for k in 4:
			ns.append(maxi(1, ceili(float(edge_len[k]) / maxf(step, 1.0))))
	var pts := PackedVector2Array()
	for k in 4:
		var a0 := -PI / 2.0 + float(k) * PI / 2.0
		for i in seg + 1:
			var a := a0 + float(i) / float(seg) * PI / 2.0
			pts.append((centres[k] as Vector2) + Vector2(cos(a), sin(a)) * r)
		# The straight edge to the next corner's start.
		var from := pts[pts.size() - 1]
		var a1 := a0 + PI / 2.0
		var to: Vector2 = (centres[(k + 1) % 4] as Vector2) + Vector2(cos(a1), sin(a1)) * r
		for j in range(1, int(ns[k])):
			pts.append(from.lerp(to, float(j) / float(ns[k])))
	return pts


## A band round the face between `d0` and `d1` px from its edge (negative inside), colour `col_fn(point)` or a
## fixed colour with alpha a0 -> a1 across the band; UV the face position or `uv_flag`.
static func ring(m: CosMesh, ps: Vector2, rad: float, d0: float, d1: float, cols: Array, uv_flag: Vector2 = Vector2.INF,
		stops: Array = [], deg: float = 0.0, alpha: float = 1.0) -> void:
	var face := Rect2(Vector2.ZERO, ps)
	var ns := []
	var seg := GiltCardFace.corner_seg(rad + maxf(d1, 0.0))
	var step := maxf(4.0, ps.x / 24.0)
	var inner := perimeter(face.grow(d0), maxf(0.0, rad + d0), seg, step, ns)
	var outer := perimeter(face.grow(d1), maxf(0.0, rad + d1), seg, step, ns)
	var n := inner.size()
	var base := m.pts.size()
	for ring_i in 2:
		var src := inner if ring_i == 0 else outer
		for p in src:
			var c: Color
			if not stops.is_empty():
				c = grad_at(stops, css_pos(p, ps, deg))
				c.a *= alpha
			else:
				c = cols[ring_i]
			m.vert(p, c, uv_flag if uv_flag != Vector2.INF else p / ps)
	for j in n:
		var j2 := (j + 1) % n
		m.tri(base + j, base + j2, base + n + j2)
		m.tri(base + j, base + n + j2, base + n + j)


## A soft glow round the face: `col` (its alpha the peak) fading out over `reach` px from `start` px outside the edge.
static func glow(m: CosMesh, ps: Vector2, rad: float, col: Color, reach: float, start: float = 0.0, uv: Vector2 = UV_GLOW) -> void:
	var c0 := col
	var c1 := Color(col, col.a * 0.42)
	var c2 := Color(col, col.a * 0.12)
	var c3 := Color(col, 0.0)
	ring(m, ps, rad, start - 1.0, start + reach * 0.18, [Color(col, 0.0), c0], uv)
	ring(m, ps, rad, start + reach * 0.18, start + reach * 0.45, [c0, c1], uv)
	ring(m, ps, rad, start + reach * 0.45, start + reach * 0.75, [c1, c2], uv)
	ring(m, ps, rad, start + reach * 0.75, start + reach, [c2, c3], uv)


## A convex polygon `poly` coloured by `col_of(point)`, fanned from its centroid (coloured `centre_col`).
static func fan(m: CosMesh, poly: PackedVector2Array, cols: PackedColorArray, centre: Vector2, centre_col: Color, ps: Vector2,
		uv_flag: Vector2 = Vector2.INF) -> void:
	var c := m.vert(centre, centre_col, uv_flag if uv_flag != Vector2.INF else centre / ps)
	var first := m.pts.size()
	for i in poly.size():
		m.vert(poly[i], cols[i], uv_flag if uv_flag != Vector2.INF else poly[i] / ps)
	for i in poly.size():
		m.tri(c, first + i, first + (i + 1) % poly.size())


## A diamond `size` px across centred at `c`, with eight rim points so its gradient reads.
static func diamond_pts(c: Vector2, size: float) -> PackedVector2Array:
	var h := size / 2.0
	var corners := [c + Vector2(0, -h), c + Vector2(h, 0), c + Vector2(0, h), c + Vector2(-h, 0)]
	var out := PackedVector2Array()
	for i in 4:
		out.append(corners[i])
		out.append((corners[i] as Vector2).lerp(corners[(i + 1) % 4], 0.5))
	return out


## A metal-gradient diamond (crest plate, base crest) with its dark edge, and optionally its drop shadow.
static func metal_diamond(m: CosMesh, ps: Vector2, c: Vector2, size: float, stops: Array, k: float, shadow: bool) -> void:
	if shadow:
		var sp := diamond_pts(c + Vector2(0, 3.0 * k), size + 4.0 * k)
		var sc := PackedColorArray()
		sc.resize(sp.size())
		sc.fill(Color(0, 0, 0, 0.0))
		fan(m, sp, sc, c + Vector2(0, 3.0 * k), Color(0, 0, 0, 0.55), ps, UV_SHADOW)
	# The dark edge (design: 0.53 black stroke) under the plate.
	var edge := diamond_pts(c, size + maxf(1.0, k * 1.4))
	var ec := PackedColorArray()
	ec.resize(edge.size())
	ec.fill(Color(0, 0, 0, 0.53))
	fan(m, edge, ec, c, Color(0, 0, 0, 0.53), ps, UV_SHADOW)
	var pts := diamond_pts(c, size)
	var box := Rect2(c - Vector2(size, size) / 2.0, Vector2(size, size))
	var cols := PackedColorArray()
	for p in pts:
		cols.append(grad_at(stops, css_pos(p - box.position, box.size, 225.0)))
	fan(m, pts, cols, c, grad_at(stops, 0.5), ps)


## A red jewel (design Crest Gem / Corner Gem): light at its upper left, dark at its rim, with a breathing glow.
static func jewel(m: CosMesh, ps: Vector2, c: Vector2, size: float, glow_col: Color, k: float) -> void:
	var gp := diamond_pts(c, size * 1.9)
	var gc := PackedColorArray()
	gc.resize(gp.size())
	gc.fill(Color(glow_col, 0.0))
	fan(m, gp, gc, c, Color(glow_col, glow_col.a * 0.8), ps, UV_GLOW)
	var edge := diamond_pts(c, size + maxf(1.0, k * 1.2))
	var ec := PackedColorArray()
	ec.resize(edge.size())
	ec.fill(Color(0, 0, 0, 0.55))
	fan(m, edge, ec, c, Color(0, 0, 0, 0.55), ps, UV_SHADOW)
	var pts := diamond_pts(c, size)
	var cols := PackedColorArray()
	for i in pts.size():
		# Corners (even) dark, edge midpoints mid red; the upper-left ones lighter.
		var p := pts[i]
		var lit := clampf(0.5 - (p - c).dot(Vector2(1, 1).normalized()) / size, 0.0, 1.0)
		cols.append((JEWEL[2] as Color).lerp(JEWEL[1], 0.35 + 0.65 * lit) if i % 2 == 0 else (JEWEL[1] as Color).lerp(JEWEL[0], lit * 0.6))
	fan(m, pts, cols, c - Vector2(size, size) * 0.08, JEWEL[0], ps)


## A rivet (design: radial white -> metal -> dark, lit from the upper left) with its dark outline.
static func rivet(m: CosMesh, ps: Vector2, c: Vector2, r: float, stops: Array) -> void:
	var n := 14
	var outline := PackedVector2Array()
	var oc := PackedColorArray()
	for i in n:
		var a := TAU * float(i) / float(n)
		outline.append(c + Vector2(cos(a), sin(a)) * (r + maxf(0.6, r * 0.18)))
		oc.append(Color(0, 0, 0, 0.55))
	fan(m, outline, oc, c, Color(0, 0, 0, 0.55), ps, UV_SHADOW)
	var hi := c - Vector2(r, r) * 0.3
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i in n:
		var a := TAU * float(i) / float(n)
		var p := c + Vector2(cos(a), sin(a)) * r
		pts.append(p)
		var x := clampf(p.distance_to(hi) / (r * 1.3), 0.0, 1.0)
		cols.append(grad_at([[0.0, Color.WHITE], [0.5, stops[1][1]], [1.0, stops[2][1]]], x))
	fan(m, pts, cols, hi, Color.WHITE, ps)


## The four corner brackets: L shapes `arm` long and `thick` wide whose stroke centre sits `inset` in from each side
## (design path: outer corner at inset - thick / 2), with a soft drop shadow.
static func brackets(m: CosMesh, ps: Vector2, inset: float, arm: float, thick: float, stops: Array, k: float) -> void:
	for pass_i in 2:
		var shadow := pass_i == 0
		var dy := Vector2(0, k) if shadow else Vector2.ZERO
		for corner in 4:
			var sx := 1.0 if corner in [0, 3] else -1.0
			var sy := 1.0 if corner in [0, 1] else -1.0
			var o := Vector2(0.0 if sx > 0 else ps.x, 0.0 if sy > 0 else ps.y)
			var x0 := inset - thick / 2.0
			var l := inset + arm - x0
			var local := [Vector2(x0, x0), Vector2(x0 + l, x0), Vector2(x0 + l, x0 + thick), Vector2(x0 + thick, x0 + thick),
				Vector2(x0 + thick, x0 + l), Vector2(x0, x0 + l)]
			var pts := PackedVector2Array()
			for lp in local:
				pts.append(o + Vector2((lp as Vector2).x * sx, (lp as Vector2).y * sy) + dy)
			var ids := []
			for p in pts:
				var c := Color(0, 0, 0, 0.5) if shadow else grad_at(stops, css_pos(p, ps, RIM_DEG))
				ids.append(m.vert(p, c, UV_SHADOW if shadow else p / ps))
			# Two quads: the horizontal arm (0 1 2 3) and the vertical one (0 3 4 5).
			m.tri(ids[0], ids[1], ids[2])
			m.tri(ids[0], ids[2], ids[3])
			m.tri(ids[0], ids[3], ids[4])
			m.tri(ids[0], ids[4], ids[5])


## Bronze / Silver / Gold frame over a face of size `ps` (corner `rad`): rim, inner line, brackets, rivets, jewels and
## crests (borderlib frameOver with the design's recipe, METAL_SPEC).
static func metal_mesh(metal: String, ps: Vector2, rad: float) -> CosMesh:
	var m := CosMesh.new()
	var spec: Dictionary = METAL_SPEC.get(metal, METAL_SPEC["bronze"])
	var stops: Array = METAL_STOPS.get(metal, METAL_STOPS["bronze"])
	var k := ps.x / DESIGN_W
	var rim := maxf(1.5, float(spec["rim"]) * k)
	# The rim straddles the card's edge (design: border box grown by half its width).
	ring(m, ps, rad, -rim / 2.0, rim / 2.0, [], Vector2.INF, stops, RIM_DEG)
	var inner := float(spec["inner"]) * k
	if inner > 0.0:
		var lw := maxf(0.9, 1.2 * k)
		ring(m, ps, maxf(1.0, rad - inner * 0.75), -inner - lw / 2.0, -inner + lw / 2.0, [], Vector2.INF, stops, INNER_DEG, 0.85)
	brackets(m, ps, 7.0 * k, float(spec["arm"]) * k, maxf(1.0, float(spec["thick"]) * k), stops, k)
	if bool(spec["rivets"]):
		# Design rivets: (14, 14) in from each corner and mid top / bottom 8 in (design px).
		for p in [Vector2(14, 14), Vector2(DESIGN_W - 14, 14), Vector2(DESIGN_W / 2.0, 8)]:
			for top in [true, false]:
				var pp := Vector2(p.x * k, p.y * k if top else ps.y - p.y * k)
				rivet(m, ps, pp, maxf(1.2, 4.0 * k), stops)
	if bool(spec["corner_gems"]):
		var a := 7.0 * k
		for c in [Vector2(a, a), Vector2(ps.x - a, a), Vector2(ps.x - a, ps.y - a), Vector2(a, ps.y - a)]:
			jewel(m, ps, c, maxf(3.0, 14.0 * k), Color(GOLD_GLOW, 0.6), k)
	var cs := float(spec["crest"]) * k
	if cs > 0.0:
		var top := Vector2(ps.x / 2.0, -cs * 0.45 + cs / 2.0)
		metal_diamond(m, ps, top, cs, stops, k, true)
		if bool(spec["crest_gem"]):
			jewel(m, ps, top, cs * 0.44, Color(JEWEL_GLOW, 0.75), k)
	if bool(spec["base_crest"]):
		var bs := 28.0 * k
		metal_diamond(m, ps, Vector2(ps.x / 2.0, ps.y + 2.0 * k), bs, stops, k, false)
	return m


## The glows behind a card (CardCosmeticLayers' Under item): Gold's warm glow, the Elemental card glow (and, on a
## big card, its aura), and on a big card the finish's outer glow (design finGlow).
static func under_mesh(finish: String, border: String, element: String, ps: Vector2, rad: float, big: bool) -> CosMesh:
	var m := CosMesh.new()
	var k := ps.x / DESIGN_W
	if big and finish != "":
		var fg: Array = FINISH_GLOW[finish]
		if finish == "holo":
			# Pink from the left, cyan from the right (design: two offset shadows): two glows, slightly shifted.
			glow(m, ps, rad, Color(HOLO_GLOW_SIDES[0]), float(fg[0]) * k, -2.0 * k)
			glow(m, ps, rad, Color(HOLO_GLOW_SIDES[1]), float(fg[0]) * k * 0.8, -2.0 * k)
		else:
			glow(m, ps, rad, fg[1], float(fg[0]) * k, -2.0 * k)
	if border == "gold":
		glow(m, ps, rad, Color(GOLD_GLOW, 0.6), float(METAL_SPEC["gold"]["glow"]) * k, float(METAL_SPEC["gold"]["rim"]) * k * 0.3)
	elif border == "elemental":
		var gc := Color(String(ELEMENT_GLOW.get(element, "d6cfc2")))
		glow(m, ps, rad, Color(gc, 0.6), ELEMENT_CARD_GLOW * k, 0.0)
		if big:
			# The design's Element Aura: a faint radial wash of the glow colour behind the card.
			var n := 40
			var poly := PackedVector2Array()
			var cols := PackedColorArray()
			var c := ps / 2.0
			for i in n:
				var a := TAU * float(i) / float(n)
				poly.append(c + Vector2(cos(a) * ps.x * 0.72, sin(a) * ps.y * 0.64))
				cols.append(Color(gc, 0.0))
			fan(m, poly, cols, c, Color(gc, 0.18), ps, UV_GLOW)
	return m


## The Elemental border's rim (2.5 design px in the element's gradient) and its 8 px glow, under the wreath.
static func element_rim_mesh(element: String, ps: Vector2, rad: float) -> CosMesh:
	var m := CosMesh.new()
	var k := ps.x / DESIGN_W
	var gc := Color(String(ELEMENT_GLOW.get(element, "d6cfc2")))
	glow(m, ps, rad, Color(gc, 0.55), ELEMENT_RIM_GLOW * k, ELEMENT_RIM * k * 0.5)
	var w := maxf(1.0, ELEMENT_RIM * k)
	var stops := element_stops(element)
	var a := float(ELEMENT_RIM_ALPHA.get(element, 1.0))
	# Through the elemental shader a geometry vertex carries UV_GLOW (it breathes; no wreath sampling).
	ring(m, ps, rad, -w / 2.0, w / 2.0, [], UV_GLOW, stops, RIM_DEG, a)
	return m


# ---------------------------------------------------------------- art fit

## The cover fit of art texture `t` (size `ts`) on a face `face_size`: [uv offset, visible uv span] (the art centred,
## its overflow cropped; GiltCardFace._art draws the same).
static func art_fit(ts: Vector2, face_size: Vector2) -> Array:
	var kk := maxf(face_size.x / ts.x, face_size.y / ts.y)
	var vis := face_size / (ts * kk)
	return [(Vector2.ONE - vis) / 2.0, vis]
