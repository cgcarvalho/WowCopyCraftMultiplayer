extends Node

func _ready() -> void:
	var directory = ProjectSettings.globalize_path("user://poses-3d")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			directory = arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(directory)
	var arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	arena.start_solo()
	arena.set_physics_process(false)
	arena.set_process(false)
	arena.hud.hide()
	arena.actors[-1].hide()
	var hero = arena.actors[1]
	hero.position = Vector3.ZERO
	hero.nameplate.hide()
	hero.ring.hide()
	arena.camera.position = Vector3(0, 1.8, -3.5)
	arena.camera.look_at(Vector3(0, 0.9, 0))
	hero.animation_tree.active = false
	await get_tree().create_timer(0.4).timeout
	var times = {"idle": 0.4, "run": 0.2, "dual_attack": 0.22, "cross": 0.22, "dash": 0.2, "guard": 0.4, "spin": 0.17, "hit": 0.14, "death": 1.05}
	for clip in times:
		hero.animation_player.play(clip)
		hero.animation_player.seek(times[clip], true)
		hero.animation_player.pause()
		await get_tree().create_timer(0.08).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(directory.path_join(clip + ".png"))
	print("POSES_3D_SAVED")
	get_tree().quit()
