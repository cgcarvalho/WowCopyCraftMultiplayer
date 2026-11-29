extends Node

func _ready() -> void:
	var arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	arena.start_solo()
	arena.actors[1].position = Vector3(0, 0, 2)
	arena.actors[-1].position = Vector3(0, 0, -1.25)
	arena.actors[1].fury = 100
	arena.zoom = 10
	await get_tree().create_timer(0.35).timeout
	arena.request_skill("steel_step")
	await get_tree().create_timer(0.9).timeout
	arena.request_skill("blade_guard")
	await get_tree().create_timer(0.2).timeout
	arena.local_attacking = true
	await get_tree().create_timer(1.0).timeout
	arena.request_skill("twin_cross")
	await get_tree().create_timer(0.2).timeout
	arena.request_skill("blade_dance")
	await get_tree().create_timer(0.45).timeout
	await RenderingServer.frame_post_draw
	var path = ProjectSettings.globalize_path("user://tiagolas-3d-preview.png")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			path = arg.trim_prefix("--output=")
	get_viewport().get_texture().get_image().save_png(path)
	print("PREVIEW_3D_SAVED")
	get_tree().quit()
