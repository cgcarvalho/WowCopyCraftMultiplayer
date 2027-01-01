extends RefCounted
## Sidecar metadata belongs to the portable installation, never to user:// saves.
const APP_ID = "cgcarvalho.WowCopyCraftMultiplayer"

static func read_json(path: String) -> Dictionary:
	var file = FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > 8192: return {}
	var parser = JSON.new()
	if parser.parse(file.get_as_text()) != OK: return {}
	var value = parser.data
	return value if value is Dictionary else {}

static func installed_version() -> String:
	if OS.has_feature("editor"): return ""
	var release = read_json(OS.get_executable_path().get_base_dir().path_join("release.json"))
	return str(release.get("version", "")) if release.get("app_id") == APP_ID else ""

static func confirm_at(folder: String, token: String) -> bool:
	if token.length() != 32: return false
	for character in token:
		if character not in "0123456789abcdef": return false
	var release = read_json(folder.path_join("release.json"))
	var version = str(release.get("version", ""))
	if release.get("app_id") != APP_ID or release.get("update_protocol") != 1 or folder.get_file() != version: return false
	var versions = folder.get_base_dir()
	if versions.get_file() != "versions": return false
	var root = versions.get_base_dir()
	var directory = DirAccess.open(root)
	if directory == null or directory.is_link(".update") or directory.is_link("versions"): return false
	if DirAccess.open(versions).is_link(version): return false
	var marker = read_json(root.path_join("launcher.json"))
	var state = read_json(root.path_join("current.json"))
	var pending = state.get("pending", {})
	if marker.get("app_id") != APP_ID or state.get("app_id") != APP_ID or not pending is Dictionary: return false
	if pending.get("version") != version or pending.get("token") != token: return false
	var cache = root.path_join(".update")
	var target = cache.path_join("boot-confirmation.json")
	if not DirAccess.dir_exists_absolute(cache) or DirAccess.open(cache).is_link("boot-confirmation.json"): return false
	var temporary = target + ".tmp-" + token
	if DirAccess.open(cache).is_link(temporary.get_file()): return false
	var file = FileAccess.open(temporary, FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify({"app_id": APP_ID, "version": version, "token": token}))
	file.flush()
	var error = file.get_error()
	file.close()
	if error == OK and DirAccess.rename_absolute(temporary, target) == OK: return true
	DirAccess.remove_absolute(temporary)
	return false

static func confirm_started(tree: SceneTree) -> void:
	if OS.has_feature("editor"): return
	var token = ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--update-token="): token = arg.trim_prefix("--update-token=")
	if token.is_empty(): return
	# Confirm only after the main scene, HUD and initial preview have initialized.
	for frame in 3: await tree.process_frame
	confirm_at(OS.get_executable_path().get_base_dir(), token)
