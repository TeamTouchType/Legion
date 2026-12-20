class_name SteamOff
extends RefCounted
## Keeps a suite away from the Steam client that may be running here: a suite that starts main.tscn connects to it, and
## later suites in the same process would then see the owner's Steam name and publish a presence to their friends.
## Call begin() in before_test and end() in after_test.

static var _was := false


static func begin() -> void:
	_was = SteamBridge._ok
	SteamBridge._ok = false


static func end() -> void:
	SteamBridge._ok = _was
