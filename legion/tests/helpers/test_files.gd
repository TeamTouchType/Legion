class_name TestFiles
extends RefCounted
## Files and folders a suite writes under user:// (a test HOME in automated runs) and removes again.


## Deletes folder `path` with everything in it; nothing happens when it does not exist.
static func wipe_dir(path: String) -> void:
	var da := DirAccess.open(path)
	if da == null:
		return
	for d in da.get_directories():
		wipe_dir(path.path_join(d))
	for f in da.get_files():
		DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)
