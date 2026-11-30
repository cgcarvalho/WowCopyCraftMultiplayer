extends Node

# Native renderer QA for the authored rigs, gear attachments and child scale.
func _ready() -> void:
	var directory = ProjectSettings.globalize_path("user://unified-poses")
	var ids = HeroCatalog3D.ORDER.duplicate()
	var shadows = true
	var lods = true
	var rest = false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			directory = arg.trim_prefix("--output=")
		if arg.begins_with("--hero="):
			ids = [arg.trim_prefix("--hero=")]
		if arg == "--no-shadows":
			shadows = false
		if arg == "--no-lods":
			lods = false
		if arg == "--rest":
			rest = true
	DirAccess.make_dir_recursive_absolute(directory)
	var arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	arena.start_solo()
	arena.set_physics_process(false)
	arena.set_process(false)
	arena.hud.hide()
	arena.selection_preview.hide()
	arena.actors[-1].hide()
	if not shadows:
		for light in arena.find_children("*", "DirectionalLight3D", true, false):
			light.shadow_enabled = false
	arena.remove_actor(1)
	arena.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	arena.camera.size = 2.4
	arena.camera.position = Vector3(0, 2.4, 7)
	arena.camera.look_at(Vector3(0, 0.9, 3))
	for id in ids:
		var hero = arena.spawn_actor(1, false, Vector3(0, 0, 3), id)
		hero.visual.rotation.y = PI
		hero.set_process(false)
		hero.ring.hide()
		hero.nameplate.hide()
		hero.animation_tree.active = false
		if not lods:
			for mesh in hero.visual.find_children("*", "MeshInstance3D", true, false):
				mesh.lod_bias = 128
		for clip in ["idle", "run", "dual_attack", "cast", "guard", "death"]:
			hero.animation_player.play(clip)
			hero.animation_player.seek(0.0 if rest else (1.05 if clip == "death" else 0.30), true)
			hero.animation_player.pause()
			await get_tree().process_frame
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(directory.path_join(id + "-" + clip + ".png"))
		arena.remove_actor(1)
	print("UNIFIED_POSES_3D_OK")
	get_tree().quit()
