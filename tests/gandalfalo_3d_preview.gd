extends Node

var arena
var directory = ""

func capture(file: String) -> void:
	await get_tree().create_timer(0.35).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join(file + ".png"))

func _ready() -> void:
	directory = ProjectSettings.globalize_path("user://gandalfalo-preview")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):directory = arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(directory)
	arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	arena.set_physics_process(false)
	arena.select_arena("forge")
	arena.select_hero("Gandalfalo")
	await capture("selection-1280")
	get_window().size = Vector2i(800, 600)
	await capture("selection-800")
	arena.start_solo()
	arena.phase = "lobby"
	await capture("lobby-800")
	var choices = arena.hud.root.get_node("LobbyChoices")
	for button in choices.get_children():
		if button.get_global_rect().end.x > 800:
			push_error("Lobby choice overflows: " + button.text)
	arena.phase = "active"
	get_window().size = Vector2i(1280, 720)
	arena.set_process(false)
	arena.selection_preview.hide()
	var hero = arena.actors[1]
	hero.position = Vector3(0, 0, 2.5)
	arena.actors[-1].position = Vector3(0, 0, -1.5)
	hero.target_id = -1
	arena.local_target = -1
	arena.camera.position = Vector3(0, 12, 11)
	arena.camera.look_at(Vector3(0, 0.6, 0))
	hero.cast("frost_lance", -1)
	hero.server_tick(0.45)
	hero.update_presentation(0)
	await capture("combat-cast")
	hero.kit.reset()
	hero.cooldowns.clear()
	hero.fury = 100
	hero.cast("blizzard", -1, arena.actors[-1].position)
	hero.server_tick(1.21)
	hero.update_presentation(0)
	await capture("combat-blizzard")
	arena.hud.hide()
	arena.actors[-1].hide()
	hero.nameplate.hide()
	hero.ring.hide()
	arena.clear_effects()
	hero.kit.reset()
	hero.position = Vector3.ZERO
	hero.visual.rotation.y = PI
	arena.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	arena.camera.size = 2.75
	arena.camera.position = Vector3(0, 1.7, 6)
	arena.camera.look_at(Vector3(0, 0.95, 0))
	for clip in ["idle", "run", "attack", "prepare_frost_lance", "frost_lance", "ice_shatter", "glacial_armor", "prepare_blizzard", "blizzard"]:
		hero.animation_tree.active = false
		hero.animation_player.play(clip)
		hero.animation_player.seek(0.12 if clip not in ["run", "prepare_frost_lance", "prepare_blizzard"] else 0.5, true)
		hero.animation_player.pause()
		await capture("pose-" + clip)
	print("GANDALFALO_PREVIEW_OK")
	get_tree().quit()
