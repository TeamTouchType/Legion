class_name RunMode
extends RefCounted
## Whether this process is the player's game or an automated run, told from its command line. The one place that decides
## it: everything that keeps a player's file asks here, so a test or a screenshot run can never read or write one.
##
##     static var PATH := RunMode.user_path("user://decks.json", "user://test_decks.json")
##     if RunMode.automated(): return
##
## Safe to call from any thread (it only reads the command line).

enum Kind {
	PLAYER,   ## A person's game.
	TEST,     ## The gdUnit runner (command line or editor panel) or any script run with -s / --script.
	SHOTS,    ## The game itself, driven by a user argument that contains "shots" (--net-shots=<dir>, ...).
}


## The kind of run these arguments start: the engine's (OS.get_cmdline_args) and the user's, after "--"
## (OS.get_cmdline_user_args).
static func kind_of(args: PackedStringArray, user_args: PackedStringArray) -> Kind:
	for a in args:
		if a == "-s" or a == "--script" or a.contains("GdUnitCmdTool") or a.contains("gdUnit4"):
			return Kind.TEST
	for a in user_args:
		if a.contains("shots"):
			return Kind.SHOTS
	return Kind.PLAYER


## The kind of this run.
static func kind() -> Kind:
	return kind_of(OS.get_cmdline_args(), OS.get_cmdline_user_args())


## True in every run that is not a person playing.
static func automated() -> bool:
	return kind() != Kind.PLAYER


## `real` in the player's game, `test` in an automated run.
static func user_path(real: String, test: String) -> String:
	return test if automated() else real


## True when telemetry labels a run with these arguments "test". Wider than automated() on purpose: a user argument that
## contains "driver" also counts, although such a run keeps the player's files.
static func telemetry_test(args: PackedStringArray, user_args: PackedStringArray) -> bool:
	if kind_of(args, user_args) != Kind.PLAYER:
		return true
	for a in user_args:
		if a.contains("driver"):
			return true
	return false
