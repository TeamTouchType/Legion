extends RefCounted
## The development hooks of the entry scene's command line (Main._parse_cmdline and _ready), kept here so the product
## code names no dev script. Main loads this script only when it exists: an export leaves out src/dev, so there these
## flags do nothing.

## Flags that run a driver inside the entry scene: the flag, up to and including "=", and the driver's script. The value
## after "=" is the driver's output folder.
const DRIVERS := {
	"--net-shots=": "res://src/dev/net_shot_driver.gd",
	"--f02-shots=": "res://src/dev/f02_driver.gd",
}
## `-- --debug-margins`: the margin overlay over every screen.
const DEBUG_MARGINS_FLAG := "--debug-margins"
const DEBUG_MARGINS_SCRIPT := "res://src/dev/debug_margins.gd"


## The driver that command-line argument `arg` starts, as {"script": path, "dir": output folder}, or {} when it starts none.
static func driver_for(arg: String) -> Dictionary:
	for flag: String in DRIVERS:
		if arg.begins_with(flag):
			return {"script": DRIVERS[flag], "dir": arg.split("=", true, 1)[1]}
	return {}


## The margin overlay to add to the root when `args` hold --debug-margins, else null.
static func overlay_for(args: PackedStringArray) -> Node:
	if DEBUG_MARGINS_FLAG in args:
		return (load(DEBUG_MARGINS_SCRIPT) as GDScript).new()
	return null
