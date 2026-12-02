extends Node

func _ready() -> void:
	var directory = ProjectSettings.globalize_path("user://roster-preview")
	var benchmark = false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			directory = arg.trim_prefix("--output=")
		if arg == "--benchmark":
			benchmark = true
	if benchmark:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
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
		var hero = arena.spawn_actor(index + 1, false, Vector3((index - (HeroCatalog3D.ORDER.size() - 1) * 0.5) * 1.65, 0, 3), id)
		hero.visual.rotation.y = PI
		hero.nameplate.display_name = HeroCatalog3D.HEROES[id].name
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
	arena.camera.size = maxf(3.6, (HeroCatalog3D.ORDER.size() * 1.65 + 0.5) / (viewport_size.x / viewport_size.y))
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
	if benchmark:
		var viewport_rid = get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(viewport_rid, true)
		for index in 120:
			await get_tree().process_frame
		var gpu: Array[float] = []
		for index in 180:
			await get_tree().process_frame
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport_rid))
		gpu.sort()
		var report = {"scene": "%d heroes in arena" % HeroCatalog3D.ORDER.size(), "resolution": str(get_viewport().get_visible_rect().size), "gpu": RenderingServer.get_video_adapter_name(), "gpu_median_ms": gpu[gpu.size() / 2], "gpu_p95_ms": gpu[floori(gpu.size() * 0.95)]}
		var file = FileAccess.open(directory.path_join("render-timing.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify(report, "\t"))
		print("RENDER_TIMING ", JSON.stringify(report))
	print("ROSTER_PREVIEW_OK")
	get_tree().quit()
