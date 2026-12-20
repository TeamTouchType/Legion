class_name SeriesScoreLine
extends HBoxContainer
## The series score line under a series page title (reward-screen.png, draft-rewards.png):
## "You ◆◇ 0 — 1 ◆◇ The Ashen Court": each side's name in Cormorant italic, its wins as diamond pips
## (one per win the series needs, lit from the left) and the score in Cinzel between them.

var left_pips: GiltPips
var right_pips: GiltPips
var score_label: Label


## `names` and `scores` are [mine, theirs] (left, right); `best_of` sets the pips (wins needed).
func _init(names: Array = ["You", ""], scores: Array = [0, 0], best_of: int = 3, gap: int = 14) -> void:
	name = "ScoreLine"
	add_theme_constant_override("separation", gap)
	alignment = BoxContainer.ALIGNMENT_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var need := maxi(1, int(best_of / 2.0) + 1)
	var l := Gilt.eyebrow(String(names[0]), 15, Gilt.PARCH, 2.0)
	l.name = "LeftName"
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(l)
	left_pips = GiltPips.new(need, mini(int(scores[0]), need), 11.0, 6.0)
	left_pips.name = "LeftPips"
	left_pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(left_pips)
	score_label = Gilt.heading("%d — %d" % [int(scores[0]), int(scores[1])], 18, Gilt.GOLD_L, 2.0, false)
	score_label.name = "Score"
	score_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(score_label)
	right_pips = GiltPips.new(need, mini(int(scores[1]), need), 11.0, 6.0)
	right_pips.name = "RightPips"
	right_pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(right_pips)
	var r := Gilt.eyebrow(String(names[1]), 15, Gilt.PARCH, 2.0)
	r.name = "RightName"
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(r)
