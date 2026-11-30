extends Node

func _ready() -> void:
	var directory = ProjectSettings.globalize_path("user://roster-preview")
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
	arena.selection_preview.hide()
	arena.actors[-1].hide()
	arena.remove_actor(1)
	for index in HeroCatalog3D.ORDER.size():
		var id = HeroCatalog3D.ORDER[index]
		var hero = arena.spawn_actor(index + 1, false, Vector3((index - 2.5) * 1.65, 0, 3), id)
		hero.visual.rotation.y = PI
		hero.nameplate.text = HeroCatalog3D.HEROES[id].name
		hero.nameplate.font_size = 40
		hero.ring.hide()
		for child in hero.get_children():
			if child.get_script() == preload("res://Scripts/3D/ClassPresentation3D.gd"):
				child.hide()
		if hero.animation_player:
			hero.animation_tree.active = false
			hero.animation_player.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
			hero.animation_player.play("idle")
	arena.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var viewport_size = get_viewport().get_visible_rect().size
	arena.camera.size = maxf(3.6, 9.6 / (viewport_size.x / viewport_size.y))
	arena.camera.position = Vector3(0, 2.65, 10)
	arena.camera.look_at(Vector3(0, 0.95, 3))
	await get_tree().create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join("roster-idle.png"))
	for hero in arena.actors.values():
		if not hero.enemy:
			hero.animation_player.play("dual_attack")
			hero.animation_player.seek(0.3, true)
			hero.animation_player.pause()
	await get_tree().create_timer(0.2).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join("roster-attack.png"))
	print("ROSTER_PREVIEW_OK")
	get_tree().quit()
