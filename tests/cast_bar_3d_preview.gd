extends Node

var arena: Node3D
var directory = ""

func _ready() -> void:
	directory = ProjectSettings.globalize_path("user://cast-bar-preview")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):directory=arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(directory)
	arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	arena.set_physics_process(false)
	arena.set_process(false)
	arena.select_arena("garden")
	for item in [["Aurora","shadow_bolt"],["Charger","holy_light"],["Lulu","aimed_shot"],["Teo","rivet_shot"]]:
		arena.disconnect_game()
		arena.select_hero(item[0])
		arena.start_solo()
		arena.selection_preview.hide()
		var hero = arena.actors[1]
		hero.fury = int(HeroCatalog3D.HEROES[item[0]].cap)
		hero.position = Vector3(-1.1,0,2.5)
		arena.camera.position = Vector3(0,13,11)
		arena.camera.look_at(Vector3(0,.7,-.5))
		hero.cast(item[1],1 if item[1]=="holy_light" else -1)
		hero.kit.tick(float(HeroCatalog3D.ability(item[1]).cast)*.5)
		await capture(item[0]+"-1280")
		if item[0]=="Aurora":
			get_window().size = Vector2i(800,600)
			await capture("Aurora-800")
			get_window().size = Vector2i(1280,720)
	print("CAST_BAR_3D_PREVIEW_OK")
	get_tree().quit()

func _process(delta: float) -> void:
	if not is_instance_valid(arena):return
	for actor in arena.actors.values():actor.update_presentation(delta)

func capture(file: String) -> void:
	await get_tree().create_timer(.8).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join(file+".png"))
