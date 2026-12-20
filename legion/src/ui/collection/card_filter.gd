class_name CardFilter
extends RefCounted
## One filter of a card list: its values ([label, value] each) and which are ticked. A card passes when its value is ticked;
## every value ticked filters nothing, none ticked lets no card through. CardFilterMenu shows it, CardBrowser reads it.

var options: Array
## The values ticked at the start and by reset().
var defaults: Array = []
var _ticked: Array = []


## `opts`: the values as [label, value]; `default_vals` (null: every value) are ticked.
func _init(opts: Array, default_vals: Variant = null) -> void:
	options = opts
	defaults = (opts.map(func(o): return o[1]) if default_vals == null else default_vals).map(func(v): return String(v))
	reset()


## The ticked values, in list order.
func values() -> Array:
	return _ticked.duplicate()


func all_ticked() -> bool:
	return _ticked.size() == options.size()


func none_ticked() -> bool:
	return _ticked.is_empty()


## The values to filter by: [] while every value is ticked (no filtering), else the ticked ones. Check none_ticked()
## first: [] then means no card, not any.
func active_values() -> Array:
	return [] if all_ticked() else values()


## Ticks exactly `vals` (unknown values are ignored).
func set_values(vals: Array) -> void:
	var want := vals.map(func(v): return String(v))
	_ticked = options.map(func(o): return String(o[1])).filter(func(v): return want.has(v))


## Ticks the defaults again.
func reset() -> void:
	set_values(defaults)
