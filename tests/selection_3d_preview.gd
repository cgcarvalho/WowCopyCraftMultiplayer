extends Node

func _ready() -> void:
	var directory = ProjectSettings.globalize_path("user://selection-3d")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			directory = arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(directory)
	var arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	arena.hud.cycle_hero(1)
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join("aurora-menu.png"))
	arena.start_solo()
	arena.actors[1].position = Vector3.ZERO
	arena.actors[-1].position = Vector3(0, 0, -2)
	arena.zoom = 10
	await get_tree().create_timer(0.5).timeout
	arena.request_skill("corruption")
	await get_tree().create_timer(0.4).timeout
	arena.request_skill("curse_of_death")
	await get_tree().create_timer(0.8).timeout
	arena.request_skill("shadow_bolt")
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join("aurora-gameplay.png"))
	print("SELECTION_3D_PREVIEW_OK")
	get_tree().quit()
