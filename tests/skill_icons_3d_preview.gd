extends Node

var arena: Node3D
var directory=""

func _ready() -> void:
	directory=ProjectSettings.globalize_path("user://skill-icons-preview")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):directory=arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(directory)
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	arena.set_physics_process(false)
	arena.set_process(false)
	arena.select_arena("garden")
	for id in HeroCatalog3D.ORDER:
		fresh(id)
		await capture(id)
	fresh("Teo")
	var hero=arena.actors[1]
	hero.cooldowns.rivet_shot=5
	hero.cooldowns.field_beacon=2.4
	hero.fury=0
	arena.encounter.interrupts[1]=8
	await capture("recargas")
	hero.cooldowns.clear()
	hero.fury=100
	arena.encounter.interrupts.clear()
	get_window().size=Vector2i(800,600)
	await capture("janela-800")
	print("SKILL_ICONS_3D_PREVIEW_OK")
	get_tree().quit()

func fresh(id: String) -> void:
	arena.disconnect_game()
	arena.select_hero(id)
	arena.start_solo()
	arena.selection_preview.hide()
	var hero=arena.actors[1]
	hero.fury=int(HeroCatalog3D.HEROES[id].cap)
	hero.position=Vector3(-1.1,0,2.5)
	if id=="Teo":
		hero.kit.beacon=hero.position
		hero.kit.beacon_time=10
	arena.camera.position=Vector3(0,13,11)
	arena.camera.look_at(Vector3(0,.7,-.5))

func _process(delta: float) -> void:
	if not is_instance_valid(arena):return
	for actor in arena.actors.values():actor.update_presentation(delta)

func capture(file: String) -> void:
	await get_tree().create_timer(.8).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join(file+".png"))
