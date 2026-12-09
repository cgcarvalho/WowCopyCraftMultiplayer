extends Node

var failures = 0
var directory = ""

func capture(file: String) -> void:
	print("CAPTURE: ", file)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join(file + ".png"))

func _ready() -> void:
	directory = ProjectSettings.globalize_path("user://lulu-skins-preview")
	var ids: Array = SkinCatalog3D.LULU.duplicate()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): directory = arg.trim_prefix("--output=")
		if arg.begins_with("--skin="): ids = Array(arg.trim_prefix("--skin=").split(","))
	DirAccess.make_dir_recursive_absolute(directory)
	var arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	arena.skin_profile_path = "user://lulu-preview-%d.cfg" % OS.get_process_id()
	add_child(arena)
	arena.select_hero("Lulu")
	for id in ids:
		arena.selected_skins.Lulu = id
		arena.show_preview()
		await get_tree().create_timer(.25).timeout
		await capture(id + "-menu-1280")
	for resolution in [Vector2i(960, 540), Vector2i(800, 600)]:
		get_window().size = resolution
		await get_tree().create_timer(.2).timeout
		var menu: Control = arena.hud.menu
		if not Rect2(Vector2.ZERO, Vector2(resolution)).encloses(menu.get_global_rect()):
			failures += 1
			push_error("Skin selection overflows at " + str(resolution) + " rect " + str(menu.get_global_rect()))
		await capture("menu-" + str(resolution.x))
	get_window().size = Vector2i(1280, 720)
	arena.start_solo()
	arena.set_physics_process(false)
	arena.set_process(false)
	arena.hud.hide()
	arena.selection_preview.hide()
	arena.actors[-1].hide()
	arena.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	arena.camera.size = 2.65
	arena.camera.position = Vector3(.12, 1.65, 4)
	arena.camera.look_at(Vector3(0, .95, 0))
	for id in ids:
		arena.remove_actor(1)
		var hero = arena.spawn_actor(1, false, Vector3.ZERO, "Lulu", "boss", TalentTree3D.default_build("Lulu"), id)
		hero.visual.rotation.y = PI
		hero.ring.hide()
		hero.nameplate.hide()
		hero.animation_tree.active = false
		for state in [["idle", .35], ["run", .14], ["strafe_left", .14], ["prepare_marks_aim", .45], ["marks_aim", .34], ["marks_pierce", .4], ["death", .85]]:
			hero.animation_player.play(state[0])
			hero.animation_player.seek(state[1], true)
			hero.animation_player.pause()
			await capture(id + "-" + state[0])
		hero.set_build({"spec": "pack", "choices": [0, 0, 0]})
		hero.nameplate.hide()
		hero.animation_tree.active = false
		for state in [["pack_mark", .34], ["pack_hunt", .4]]:
			hero.animation_player.play(state[0])
			hero.animation_player.seek(state[1], true)
			hero.animation_player.pause()
			await capture(id + "-" + state[0])
		hero.visual.rotation.y = 0
		hero.animation_player.play("idle")
		hero.animation_player.seek(.35, true)
		hero.animation_player.pause()
		await capture(id + "-back")
	arena.hud.show()
	arena.phase = "lobby"
	arena.camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	arena.update_camera(1)
	for resolution in [Vector2i(1280, 720), Vector2i(960, 540), Vector2i(800, 600)]:
		get_window().size = resolution
		await get_tree().create_timer(.2).timeout
		var picker: Control = arena.hud.lobby_skin_picker
		var results: Control = arena.hud.result
		var start: Control = arena.hud.start_button
		var screen = Rect2(Vector2.ZERO, Vector2(resolution))
		if picker.get_global_rect().intersects(results.get_global_rect()) or picker.get_global_rect().intersects(start.get_global_rect()) or results.get_global_rect().intersects(start.get_global_rect()) or not screen.encloses(start.get_global_rect()) or not screen.encloses(results.get_global_rect()):
			failures += 1
			push_error("Skin lobby overlaps at " + str(resolution))
		await capture("lobby-" + str(resolution.x))
	# An authentic in-engine comparison of the five finished runtime models.
	get_window().size = Vector2i(1600, 720)
	arena.hud.hide()
	for actor_id in arena.actors.keys(): arena.remove_actor(actor_id)
	arena.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	arena.camera.size = 2.9
	arena.camera.position = Vector3(0, 1.6, 4)
	arena.camera.look_at(Vector3(0, .95, 0))
	var names = ["Corsária\ndas Marés", "Ronin\nEscarlate", "Valquíria\nSolar", "Nômade\ndas Dunas", "Sentinela\nAstral"]
	for index in 5:
		var skin_id: String = SkinCatalog3D.LULU[index + 1]
		var hero = arena.spawn_actor(index + 1, false, Vector3((index - 2) * 1.13, 0, 0), "Lulu", "boss", {}, skin_id)
		hero.visual.rotation.y = PI
		hero.ring.hide()
		hero.nameplate.hide()
		hero.animation_tree.active = false
		hero.animation_player.play("idle")
		hero.animation_player.seek(.35, true)
		hero.animation_player.pause()
		var caption = Label3D.new()
		caption.text = names[index]
		caption.font_size = 32
		caption.pixel_size = .0013
		caption.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		caption.position.y = 2.1
		caption.no_depth_test = true
		hero.add_child(caption)
	await capture("five-skins-in-game")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(arena.skin_profile_path))
	print("LULU_SKINS_PREVIEW_OK failures=", failures)
	get_tree().quit(1 if failures else 0)
