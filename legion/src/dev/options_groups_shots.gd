extends SceneTree
## Dev-only (owner, 11 Dec 2026): the prompt's big options modal with cards from Spent and Draw (a header and a
## grid each, five a row). Run NOT headless, through the focus-safe wrapper:
##   godot_bg.sh --path legion -s res://src/dev/options_groups_shots.gd -- <out.png>
const OptionsModal := preload("res://src/ui/game/prompt_options_modal.gd")


func _initialize() -> void:
	_run.call_deferred(OS.get_cmdline_user_args()[0])


func _run(out: String) -> void:
	CardDB.ensure_loaded()
	root.size = Vector2i(1600, 1000)
	var host := Control.new()
	host.size = Vector2(1600, 1000)
	root.add_child(host)
	var bg := ColorRect.new()
	bg.color = Color("1b1712")
	bg.size = host.size
	host.add_child(bg)
	var opts := []
	var i := 0
	for id in [1, 2, 4]:
		opts.append({"i": i, "card": MatchView.def_view(id), "head": "Spent"})
		i += 1
	for id in [6, 70, 27, 32, 105, 108]:
		opts.append({"i": i, "card": MatchView.def_view(id), "head": "Draw"})
		i += 1
	OptionsModal.open(host, "Summon a unit from your Draw or Spent", opts, false)
	for f in 90:
		await process_frame
	root.get_texture().get_image().save_png(out)
	quit()
