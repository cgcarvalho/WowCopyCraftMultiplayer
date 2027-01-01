extends SceneTree
const Release=preload("res://Scripts/3D/ReleaseInfo3D.gd")
var failures=0
var checks=0

func check(value: bool,message: String) -> void:
	checks+=1
	if not value:failures+=1;printerr("FAIL: "+message)

func _initialize() -> void:
	var fixture=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fixtures="):fixture=arg.trim_prefix("--fixtures=")
	var root=fixture.path_join("install");var folder=root.path_join("versions/1.0.0")
	var state=Release.read_json(root.path_join("current.json"))
	state.pending={"version":"1.0.0","token":"a".repeat(32)}
	var file=FileAccess.open(root.path_join("current.json"),FileAccess.WRITE);file.store_string(JSON.stringify(state));file.close()
	check(Release.installed_version().is_empty(),"editor has no shipping version label")
	check(not Release.confirm_at(folder,"b".repeat(32)),"wrong token rejected")
	check(not Release.confirm_at(folder,"../bad"),"invalid token rejected")
	check(not Release.confirm_at(root,"a".repeat(32)),"wrong installation folder rejected")
	check(Release.confirm_at(folder,"a".repeat(32)),"main game startup confirmation")
	check(Release.confirm_at(folder,"a".repeat(32)),"atomic confirmation can be repeated")
	var proof=Release.read_json(root.path_join(".update/boot-confirmation.json"))
	check(proof.get("token")=="a".repeat(32) and proof.get("version")=="1.0.0","launcher-compatible proof")
	print("RELEASE_INFO_CHECKS: %d checks, %d failures" % [checks,failures]);quit(1 if failures else 0)
