class_name LTSaveCarry
## The game was called Living Town until Dec 2026. Godot keeps saves in a folder
## named after the game, so a computer that played the old build has its towns
## in ".../app_userdata/Living Town". On the first start under the new name they
## are copied over (never moved: the old folder stays as a backup), and nothing
## already in the new folder is overwritten. Phones keep saves inside the app
## itself, so there is nothing to carry there.

const OLD_NAME: String = "Living Town"
const MARK: String = ".carried_from_living_town"


static func old_dir() -> String:
	return OS.get_data_dir().path_join("godot/app_userdata").path_join(OLD_NAME)


## Copies saves and settings from `from_dir` into `to_dir`. Returns how many
## files were copied. Runs once: a mark file in `to_dir` says it is done.
static func carry(from_dir: String, to_dir: String) -> int:
	if from_dir == to_dir or not DirAccess.dir_exists_absolute(from_dir):
		return 0
	if FileAccess.file_exists(to_dir.path_join(MARK)):
		return 0
	DirAccess.make_dir_recursive_absolute(to_dir)
	var n: int = 0
	var d: DirAccess = DirAccess.open(from_dir)
	if d == null:
		return 0
	for f in d.get_files():
		if not (f.ends_with(".ltsave") or f == "settings.cfg"):
			continue
		var dst: String = to_dir.path_join(f)
		if FileAccess.file_exists(dst):
			continue
		if DirAccess.copy_absolute(from_dir.path_join(f), dst) == OK:
			n += 1
	var m: FileAccess = FileAccess.open(to_dir.path_join(MARK), FileAccess.WRITE)
	if m != null:
		m.store_string("Copied %d files from %s\n" % [n, from_dir])
		m.close()
	return n


## Called once at start-up.
static func on_start() -> int:
	if OS.has_feature("android") or OS.has_feature("web") or OS.has_feature("ios"):
		return 0
	return carry(old_dir(), ProjectSettings.globalize_path("user://"))
