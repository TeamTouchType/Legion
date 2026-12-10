class_name DevMode
extends RefCounted
## Owner, 10 Dec 2026 (b #5): true in the developer build only. The dev window (backtick) and the engine's dev
## commands (DevCommands) exist there and nowhere else: never in the playtest build nor the live game.
##
## The channel is told from the executable's name, as the telemetry channel is (TelemetryConfig.is_dev_executable:
## Legion-dev.exe, Legion-dev-0.8.18.exe, Legion-dev.app's Legion-dev). The editor, and every headless run of it
## (tests, dev drivers), counts as dev.

## Tests: -1 uses the real channel; 0 forces off, 1 forces on.
static var override: int = -1

static var _cached: int = -1


## True in the developer build (or the editor).
static func enabled() -> bool:
	if override != -1:
		return override == 1
	if _cached == -1:
		_cached = 1 if detect(OS.has_feature("editor"), OS.get_executable_path()) else 0
	return _cached == 1


## The rule on its own: the editor, or an exported executable named "<name>-dev[-<version>]".
static func detect(editor: bool, executable_path: String) -> bool:
	return editor or TelemetryConfig.is_dev_executable(executable_path)
