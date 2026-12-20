class_name SpreadGaps
extends Node
## Spreads a column's content over its height: spacers after the named children, each its base height plus its weight's
## share of the free height, up to its most. The column's list (`fill`, a scroll) takes its content's height while that
## fits, so the gaps share what is left; once the list outgrows the room it takes it all and scrolls, the gaps back at
## their base.

var box: BoxContainer
var fill: ScrollContainer
## [spacer, base, weight, most extra] each.
var gaps: Array = []


## Adds the spacers to `column` after the children named in `spec` ({name: [base, weight, most]}) and keeps them
## sized.
static func install(column: BoxContainer, list: ScrollContainer, spec: Dictionary) -> SpreadGaps:
	var sg := SpreadGaps.new()
	sg.name = "SpreadGaps"
	sg.box = column
	sg.fill = list
	column.add_theme_constant_override("separation", 0)
	for k in spec:
		var after := column.find_child(String(k), false, false) as Control
		if after == null:
			continue
		var gap := Control.new()
		gap.name = "Gap" + String(k)
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gap.custom_minimum_size.y = float(spec[k][0])
		column.add_child(gap)
		column.move_child(gap, after.get_index() + 1)
		sg.gaps.append([gap, float(spec[k][0]), float(spec[k][1]), float(spec[k][2])])
	column.add_child(sg)
	column.pre_sort_children.connect(sg.spread)
	return sg


## The extra px of each gap for `free` px shared by weight, each up to its most (what a full gap cannot take goes
## to the others).
static func shares(free: float, weights: Array, most: Array) -> Array:
	var out: Array = []
	out.resize(weights.size())
	out.fill(0.0)
	var open: Array = range(weights.size()).filter(func(i): return float(weights[i]) > 0.0)
	var left := maxf(free, 0.0)
	while not open.is_empty() and left > 0.01:
		var wsum := 0.0
		for i in open:
			wsum += float(weights[i])
		var unit := left / wsum
		var capped: Array = open.filter(func(i): return float(out[i]) + unit * float(weights[i]) >= float(most[i]))
		if capped.is_empty():
			for i in open:
				out[i] = float(out[i]) + unit * float(weights[i])
			break
		for i in capped:
			left -= float(most[i]) - float(out[i])
			out[i] = float(most[i])
			open.erase(i)
	return out


## The free height of the column shared out among the gaps (run before every layout of the column).
func spread() -> void:
	if not is_instance_valid(box) or box.size.y <= 1.0:
		return
	var used := 0.0
	var spacers := {}
	for g in gaps:
		spacers[g[0]] = true
		used += float(g[1])
	for c in box.get_children():
		var cc := c as Control
		if cc == null or not cc.visible or spacers.has(cc) or cc == fill:
			continue
		used += cc.get_combined_minimum_size().y
	var avail := box.size.y - used
	var content := 0.0
	if fill != null and fill.get_child_count() > 0:
		content = (fill.get_child(0) as Control).get_combined_minimum_size().y
	var free := 0.0
	if fill != null and content > avail:
		# The list outgrows the room: it takes the free height and scrolls.
		fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
		fill.custom_minimum_size.y = 0.0
	else:
		if fill != null:
			fill.size_flags_vertical = Control.SIZE_FILL
			fill.custom_minimum_size.y = content
		free = avail - content
	var extra := shares(free, gaps.map(func(g): return g[2]), gaps.map(func(g): return g[3]))
	for i in gaps.size():
		(gaps[i][0] as Control).custom_minimum_size.y = roundf(float(gaps[i][1]) + float(extra[i]))
