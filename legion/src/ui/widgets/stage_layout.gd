class_name StageLayout
extends RefCounted
## The fixed 1600 x 1000 stage of the full-window pages (gem shop, card spin, campaign event, post-game): the page is laid
## out in stage px, and the stage is scaled to the window, whichever side is reached first, and centred.
##
##     stage = StageLayout.make(self)
##     resized.connect(func(): StageLayout.place(stage, size))

const STAGE := Vector2(1600, 1000)


## The scale at which the stage fits a window of size `win` (1 before the window has a size).
static func fit(win: Vector2) -> float:
	return minf(win.x / STAGE.x, win.y / STAGE.y) if win.x > 0.0 and win.y > 0.0 else 1.0


## Scales and centres `stage` in a window of size `win`. Returns its scale.
static func place(stage: Control, win: Vector2) -> float:
	var k := fit(win)
	stage.scale = Vector2(k, k)
	stage.position = ((win - STAGE * k) / 2.0).floor()
	return k


## A new click-through stage under `parent`.
static func make(parent: Node, stage_name: String = "Stage") -> Control:
	var stage := Control.new()
	stage.name = stage_name
	stage.size = STAGE
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(stage)
	return stage
