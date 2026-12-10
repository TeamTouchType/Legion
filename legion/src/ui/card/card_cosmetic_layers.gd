class_name CardCosmeticLayers
extends RefCounted
## The canvas items a CardWidget draws its finish and border on (P2, owner 10 Dec 2026; CardCosmetics has the looks).
## Created only for a card whose view asks for a finish or border, so every other card is drawn exactly as before.
##
## Internal children of the widget, in draw order round its Face:
##   Under - the glows behind the card (Gold's warm glow, the Elemental card glow and aura, a big card's finish glow);
##   Art   - the card art itself, with the finish shader (the face then skips its own art: CardPainter.art_external);
##   Face  - the widget's face (frame, name, badges, text), unchanged;
##   Deco  - the metal frame or the Elemental rim and wreath, with its border shader.
## (then the widget's Overlay.) Each draws from the snapshot the face's last draw took (sync), in the same face
## transform, so a lifted, flipped or rotated card keeps its cosmetics in register. Animation is the shaders' TIME:
## none of these is repainted per frame. A widget given a material of its own (the dissolve / burn FX on a ghost) puts
## its layers on that material instead, so they burn away with the card.

const UNDER_NAME := "CosUnder"
const ART_NAME := "CosArt"
const DECO_NAME := "CosDeco"

var host: Control
var under: Control
var art: Control
var deco: Control
var finish_mat: ShaderMaterial
var deco_mat: ShaderMaterial
var under_mat: ShaderMaterial

## The snapshot the layers draw from (set by sync).
var xf := Transform2D.IDENTITY
var ps := Vector2.ZERO
var rad := 0.0
var view: Dictionary = {}
var finish := ""
var border := ""
var element := ""
## The front is showing (the rules back and a face-down card show no finish; the rules back keeps the border).
var front := true
var shown := false
var big := false
var _deco_kind := ""
## Holographic parallax: the pointer's offset from the card centre (-1..1), while hovered.
var tilt := Vector2.ZERO


func _init(owner: Control) -> void:
	host = owner


## Makes the layer items the view needs, in order round `face` / before `overlay` (the widget's internal children).
func ensure(face: Control, overlay: Control) -> void:
	if under == null:
		under = _layer(UNDER_NAME, _draw_under)
		host.move_child(under, face.get_index(true))
	if art == null:
		art = _layer(ART_NAME, _draw_art)
		host.move_child(art, face.get_index(true))
	if deco == null:
		deco = _layer(DECO_NAME, _draw_deco)
		host.move_child(deco, overlay.get_index(true))


func _layer(nm: String, cb: Callable) -> Control:
	var c := Control.new()
	c.name = nm
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.texture_filter = host.texture_filter
	c.texture_repeat = host.texture_repeat
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.draw.connect(cb)
	host.add_child(c, false, Node.INTERNAL_MODE_FRONT)
	return c


## True when the face should leave the art to the Art layer (the view has a finish and the front shows).
static func wants_art(v: Dictionary, front_showing: bool) -> bool:
	return front_showing and CardCosmetics.finish_of(v) != ""


## Takes the face draw's snapshot and repaints the layers. `pt` is the painter just used for the face (its face
## transform and size); `front_showing` the front was drawn, `back_showing` the rules back was.
func sync(pt: CardPainter, front_showing: bool, back_showing: bool) -> void:
	view = pt.view
	front = front_showing
	shown = front_showing or back_showing
	xf = pt.face_xform()
	ps = pt.ps
	rad = GiltCardFace.corner_radius(pt)
	finish = CardCosmetics.finish_of(view) if front else ""
	border = CardCosmetics.border_of(view) if shown else ""
	element = CardCosmetics.element_of(view) if border == "elemental" else ""
	big = ps.x >= CardCosmetics.HALO_FROM_PX
	var w := ps.x
	var own_mat := host.material != null
	for l in [under, art, deco]:
		if l != null:
			(l as CanvasItem).use_parent_material = own_mat
			(l as CanvasItem).self_modulate = host.self_modulate
	# Finish material (one per card: its art fit and seed are its own).
	if finish != "":
		var fp := CardCosmetics.finish_params(view, w)
		fp["tilt"] = tilt
		if finish_mat == null:
			finish_mat = CardCosmetics.new_material(CardCosmetics.FINISH_SHADER, fp, w >= CardCosmetics.STILL_BELOW_PX)
		else:
			CardCosmetics.apply(finish_mat, fp)
			finish_mat.set_meta("anim_ok", w >= CardCosmetics.STILL_BELOW_PX)
		art.material = finish_mat
	# Border material: metal or elemental (rebuilt when the kind changes).
	var kind := "" if border == "" else ("elemental:" + element if border == "elemental" else "metal:" + border)
	if kind != "":
		var params := CardCosmetics.elemental_params(element, w, view) if border == "elemental" else CardCosmetics.metal_params(border, w, view)
		var shader: Shader = CardCosmetics.ELEMENTAL_SHADER if border == "elemental" else CardCosmetics.METAL_SHADER
		if deco_mat == null or kind != _deco_kind:
			deco_mat = CardCosmetics.new_material(shader, params, w >= CardCosmetics.STILL_BELOW_PX)
			_deco_kind = kind
		else:
			CardCosmetics.apply(deco_mat, params)
			deco_mat.set_meta("anim_ok", w >= CardCosmetics.STILL_BELOW_PX)
		deco.material = deco_mat
	# The Under glows breathe through the metal shader's glow path (no glint).
	if under_mat == null:
		under_mat = CardCosmetics.new_material(CardCosmetics.METAL_SHADER, {"glint_strength": 0.0}, true)
	CardCosmetics.apply(under_mat, {"motion": 1.0 if CardCosmetics.animates(w) else 0.0, "fixed_time": CardCosmetics.fixed_time,
		"seed": CardCosmetics.seed_of(view)})
	under_mat.set_meta("anim_ok", w >= CardCosmetics.STILL_BELOW_PX)
	under.material = under_mat
	under.queue_redraw()
	art.queue_redraw()
	deco.queue_redraw()


## Hides everything (a card back, an empty zone, a view without cosmetics).
func clear() -> void:
	finish = ""
	border = ""
	shown = false
	front = false
	for l in [under, art, deco]:
		if l != null:
			(l as CanvasItem).queue_redraw()


## Holographic parallax from the pointer at widget point `at` (Vector2.INF: none).
func set_pointer(at: Vector2, card: Rect2) -> void:
	var t := Vector2.ZERO
	if at != Vector2.INF and card.size.x > 0.0:
		t = ((at - card.get_center()) / (card.size / 2.0)).clamp(Vector2(-1, -1), Vector2(1, 1))
	if t.is_equal_approx(tilt):
		return
	tilt = t
	if finish_mat != null and not UIStyle.reduce_motion:
		finish_mat.set_shader_parameter("tilt", tilt)


# ---------------------------------------------------------------- the layers' draws

func _draw_under() -> void:
	if not shown or (finish == "" and border not in ["gold", "elemental"]) or (border == "" and not big):
		return
	under.draw_set_transform_matrix(xf)
	CardCosmetics.under_mesh(finish, border, element, ps, rad, big).emit(under)


func _draw_art() -> void:
	if not front or finish == "":
		return
	art.draw_set_transform_matrix(xf)
	var face := Rect2(Vector2.ZERO, ps)
	var pts := CardGeometry.round_rect_pts(face, rad, GiltCardFace.corner_seg(rad))
	var t := CardArt.texture_for(view)
	var uvs := PackedVector2Array()
	if t != null:
		var fit := CardCosmetics.art_fit(Vector2(t.get_size()), ps)
		var off: Vector2 = fit[0]
		var vis: Vector2 = fit[1]
		for p in pts:
			uvs.append(off + (p / ps) * vis)
		finish_mat.set_shader_parameter("art_off", off)
		finish_mat.set_shader_parameter("art_vis", vis)
		art.draw_colored_polygon(pts, Color.WHITE, uvs, t)
	else:
		# No art: the face's dark type-tinted field, under the finish all the same.
		for p in pts:
			uvs.append(p / ps)
		finish_mat.set_shader_parameter("art_off", Vector2.ZERO)
		finish_mat.set_shader_parameter("art_vis", Vector2.ONE)
		art.draw_colored_polygon(pts, Color("0f0c0b"), uvs)
		var tc := Gilt.type_color(String(view.get("type", "")))
		art.draw_circle(face.get_center() - Vector2(0, face.size.y * 0.1), face.size.x * 0.42, Color(tc, 0.12))


func _draw_deco() -> void:
	if not shown or border == "":
		return
	deco.draw_set_transform_matrix(xf)
	if border == "elemental":
		CardCosmetics.element_rim_mesh(element, ps, rad).emit(deco)
		var wt := CardCosmetics.wreath_texture(element)
		if wt != null:
			deco.draw_texture_rect(wt, CardCosmetics.wreath_rect(element, ps), false)
	else:
		CardCosmetics.metal_mesh(border, ps, rad).emit(deco)


## The widget's dim (set_marks) reaches the layers too (self_modulate does not reach children).
func set_modulate(c: Color) -> void:
	for l in [under, art, deco]:
		if l != null:
			(l as CanvasItem).self_modulate = c
