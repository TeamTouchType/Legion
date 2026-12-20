class_name FxGameEnd
extends FxPart
## Victory / defeat presentation when a game ends, shown over the whole window and centred on it (the sidebar and the
## hand too, not only the play field), before the
## result modal. It is presentation only: the game is already over and the modal (held back through
## FxPlayer.game_end_hold) appears as soon as this finishes or any click skips it.
##
## Four looks: game win (gold light rays and sparks), series win (bigger, longer, more bursts),
## game loss (red-black darkening, a heavy title drop, falling ash) and series loss (darker, longer).

const WIN := Color("f2c14e")
## A loss's accent (the band's lines): the post-game screen's DEFEAT glow tone.
const LOSE := Color("c8766a")
## Seconds each look lasts before the modal (before UIStyle.dur scaling).
const LEN_GAME_WIN := 2.3
const LEN_SERIES_WIN := 3.4
const LEN_GAME_LOSS := 2.1
const LEN_SERIES_LOSS := 3.0

var _active := false
## The winner's name when a spectator watches (neutral wording, the winning look); "" otherwise.
var _spectating_winner := ""
## True in a campaign fight : a run has no series, so the result reads "Victory" /
## "Defeat" with no series wording and no score line (the run's own pages follow).
var _campaign := false


## True while the presentation is on screen.
func is_active() -> bool:
	return _active


## Forgets the running presentation (its nodes and tween are freed by FxPlayer).
func reset() -> void:
	_active = false


## The rect the presentation covers: the whole screen node (field, sidebar and hand), in global coordinates.
static func veil_rect(screen: Control) -> Rect2:
	return screen.get_global_rect()


## The seconds the look for this outcome lasts.
static func length_for(won: bool, series: bool) -> float:
	if won:
		return LEN_SERIES_WIN if series else LEN_GAME_WIN
	return LEN_SERIES_LOSS if series else LEN_GAME_LOSS


## Plays the presentation for the seat being shown: `winner` is the winning seat index.
func start(winner: int) -> void:
	var screen := _fx.screen
	var spectating := screen.is_spectator()
	var won: bool = winner == screen.me() or spectating
	_spectating_winner = String(screen.view.get("names", ["", ""])[clampi(winner, 0, 1)]) if spectating else ""
	var view: Dictionary = screen.view
	var series: bool = String(view.get("stage", "")) == "over"
	_campaign = GameLeave.is_campaign(view)
	_active = true
	var life := length_for(won, series)
	var layer := screen.top_layer()
	var area: Rect2 = veil_rect(screen)
	var inv := layer.get_global_transform().affine_inverse()
	var top_left: Vector2 = inv * area.position
	var col := WIN if won else LOSE
	Sfx.play(("victory_big" if series else "victory") if won else "defeat", 0.0, 0.0)
	# Root veil covering the play area (click-through; a click skips through FxPlayer.finish_all).
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.position = top_left
	root.size = area.size
	root.clip_contents = true
	root.z_index = UiLayers.GAME_END   # above the sidebar, the hand and every board overlay
	_fx.add_node(root, layer)
	var dim := ColorRect.new()
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.size = area.size
	dim.color = Color(0.09, 0.06, 0.0, 0.5) if won else Color(0.07, 0.0, 0.0, 0.66)
	dim.modulate.a = 0.0
	root.add_child(dim)
	var centre := area.size / 2.0
	var reduced := UIStyle.reduce_motion
	var fx_node := FxSigil.new()
	fx_node.kind = "rays" if won else "ash"
	fx_node.col = WIN if won else Color("a89a96")
	fx_node.radius = (area.size.length() * (0.75 if series else 0.55)) if won else area.size.x * 0.45
	fx_node.position = centre
	root.add_child(fx_node)
	var band := _band(area.size.x, won, col)
	root.add_child(band)
	var title := _title(won, series)
	root.add_child(title)
	var sub := _sub_label(won, series, view)
	sub.visible = sub.text != ""
	root.add_child(sub)
	title.reset_size()
	sub.reset_size()
	title.position = Vector2(centre.x - title.size.x / 2.0, centre.y - title.size.y / 2.0 - 12.0)
	sub.position = Vector2(centre.x - sub.size.x / 2.0, title.position.y + title.size.y + 6.0)
	title.pivot_offset = title.size / 2.0
	title.modulate.a = 0.0
	sub.modulate.a = 0.0
	band.position = Vector2(0.0, title.position.y - 34.0)
	band.size.y = title.size.y + (sub.size.y if sub.visible else 0.0) + 80.0
	band.modulate.a = 0.0
	var home := title.position
	var tw := _fx.new_tween()
	if reduced:
		tw.set_parallel(true)
		tw.tween_property(dim, "modulate:a", 1.0, 0.15)
		tw.tween_property(band, "modulate:a", 1.0, 0.15)
		tw.tween_property(title, "modulate:a", 1.0, 0.15)
		tw.tween_property(sub, "modulate:a", 1.0, 0.15)
		tw.chain().tween_interval(minf(life, 1.4))
		tw.chain().tween_property(root, "modulate:a", 0.0, 0.15)
		tw.chain().tween_callback(_finish.bind(root))
		return
	tw.set_parallel(true)
	tw.tween_property(dim, "modulate:a", 1.0, UIStyle.dur(0.35))
	tw.tween_property(band, "modulate:a", 1.0, UIStyle.dur(0.5)).set_delay(UIStyle.dur(0.1))
	tw.tween_property(fx_node, "t", 1.0, UIStyle.dur(life))
	tw.tween_property(sub, "modulate:a", 1.0, UIStyle.dur(0.3)).set_delay(UIStyle.dur(0.45))
	if won:
		title.scale = Vector2(0.3, 0.3)
		tw.tween_property(title, "modulate:a", 1.0, UIStyle.dur(0.12))
		tw.tween_property(title, "scale", Vector2.ONE, UIStyle.dur(0.55)).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		var burst_at := area.get_center()
		var bursts: Array = [[0.15, burst_at, 28, 260.0]]
		if series:
			bursts.append([0.55, burst_at + Vector2(-area.size.x * 0.28, area.size.y * 0.12), 22, 200.0])
			bursts.append([0.75, burst_at + Vector2(area.size.x * 0.28, area.size.y * 0.12), 22, 200.0])
			bursts.append([1.25, burst_at + Vector2(0, -area.size.y * 0.2), 30, 300.0])
		for b in bursts:
			tw.tween_callback(func(): _fx.burst(FxBurst.Kind.SPARK, b[1], WIN.lightened(0.25), b[2], b[3], 0.8)).set_delay(UIStyle.dur(b[0]))
		tw.tween_callback(func(): screen.plate_of(winner).pulse()).set_delay(UIStyle.dur(0.2))
		# A slow breath while it holds.
		tw.tween_property(title, "scale", Vector2(1.04, 1.04), UIStyle.dur(0.8)).set_delay(UIStyle.dur(0.7)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		title.position = home + Vector2(0, -area.size.y * 0.25)
		tw.tween_property(title, "modulate:a", 1.0, UIStyle.dur(0.2))
		tw.tween_property(title, "position", home, UIStyle.dur(0.5)).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func(): _fx.shake(root, 9.0)).set_delay(UIStyle.dur(0.42))
		tw.tween_callback(func(): screen.plate_of(screen.me()).pulse()).set_delay(UIStyle.dur(0.45))
		# The title sinks slowly while it holds.
		tw.tween_property(title, "position:y", home.y + 16.0, UIStyle.dur(life - 0.7)).set_delay(UIStyle.dur(0.7)).set_trans(Tween.TRANS_SINE)
	tw.chain().tween_property(root, "modulate:a", 0.0, UIStyle.dur(0.3))
	tw.chain().tween_callback(_finish.bind(root))


func _finish(root: Control) -> void:
	_active = false
	_fx.free_node(root)
	_fx.release_game_end_hold()


## Soft horizontal band behind the title and score line: dark in the middle, fading to nothing at both
## edges, with thin accent lines top and bottom, so the text reads over any board.
func _band(w: float, won: bool, col: Color) -> Control:
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.0))
	g.set_color(1, Color(0, 0, 0, 0.0))
	g.add_point(0.5, Color(0.03, 0.02, 0.01, 0.62) if won else Color(0.03, 0.0, 0.0, 0.7))
	var grad_tex := RadialTexture.rect(_hgrad(g, 4))
	grad_tex.size = Vector2(w, 200.0)
	for edge in [0.0, 1.0]:
		var lg := Gradient.new()
		lg.set_color(0, Color(col, 0.0))
		lg.set_color(1, Color(col, 0.0))
		lg.add_point(0.5, Color(col.lightened(0.2), 0.85))
		var line := RadialTexture.rect(_hgrad(lg, 2))
		grad_tex.add_child(line)
		line.anchor_top = edge
		line.anchor_bottom = edge
		line.offset_left = w * 0.1
		line.offset_right = w * 0.9
		line.offset_top = -2.0 * edge
		line.offset_bottom = line.offset_top + 2.0
	return grad_tex


func _hgrad(g: Gradient, h: int) -> GradientTexture2D:
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_LINEAR
	gt.fill_from = Vector2(0.0, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 256
	gt.height = h
	return gt


## The Gilt result title: a win (or a spectator's "X WINS") in the gilded gradient capitals of the series
## pages, a loss in the post-game screen's grey-rose DEFEAT capitals.
func _title(won: bool, series: bool) -> Control:
	var text := ("Series victory" if series else "Victory") if won else ("Series lost" if series else "Defeat")
	if _campaign:
		text = "Victory" if won else "Defeat"
	var fs := (92 if series else 84) if won else (76 if series else 72)
	if _spectating_winner != "":
		text = "%s wins" % _spectating_winner
		fs = 72 if series else 64
	if won or _spectating_winner != "":
		var t := SeriesTitle.new(text, fs, 12.0)
		t.name = "ResultTitle"
		return t
	# A loss wears the post-game screen's DEFEAT tone: its grey-rose gradient,
	# drop shadow and glow (PostGameScreen.LOOKS), so the word reads the same on both screens.
	var look: Dictionary = PostGameScreen.LOOKS[false]
	var l := PostGameText.new(text.to_upper(), Gilt.font("h", 600, 12.0), fs)
	l.name = "ResultTitle"
	l.grad = look["title"]
	l.grad_mid = float(look["title_mid"])
	l.shadows = [{"offset": Vector2(0, 4), "blur": 7.0, "color": Color(0, 0, 0, 0.9)},
		{"offset": Vector2.ZERO, "blur": 18.0, "color": look["glow"]}]
	l.trail = 12.0
	l.refresh()
	l.fit()
	return l


## The line under the title: the game (or the series) and its score, in the Gilt label face.
func _sub_label(won: bool, series: bool, view: Dictionary) -> Label:
	var scores: Array = view.get("scores", [0, 0])
	var me: int = int(view.get("you", 0))
	var text := ""
	if _spectating_winner != "":
		var hi := maxi(int(scores[0]), int(scores[1]))
		var lo := mini(int(scores[0]), int(scores[1]))
		text = ("Series won %d — %d" % [hi, lo]) if series else ("Game %d  ·  %d — %d" % [int(view.get("game_no", 1)), scores[0], scores[1]])
	elif _campaign:
		text = ""
	elif series:
		text = "You win the series  ·  %d — %d" % [scores[me], scores[1 - me]] if won else "Your opponent wins the series  ·  %d — %d" % [scores[1 - me], scores[me]]
	else:
		text = "Game %d  ·  %d — %d" % [int(view.get("game_no", 1)), scores[me], scores[1 - me]]
	var l := Gilt.eyebrow(text.to_upper(), 20, Gilt.PARCH, 5.0)
	Gilt.text_shadow(l, 0.9, 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
