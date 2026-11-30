extends Node

var arena: Node3D
var directory = ""

func _ready() -> void:
	directory = ProjectSettings.globalize_path("user://health-bars-preview")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):directory=arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(directory)
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	arena.select_arena("garden")
	arena.start_solo()
	arena.set_physics_process(false)
	arena.set_process(false)
	arena.selection_preview.hide()
	arena.hud.hide()
	var points=[Vector3(-6,0,4),Vector3(-2,0,4),Vector3(2,0,4),Vector3(6,0,4),Vector3(-4,0,0),Vector3(4,0,0)]
	var hp=[112,63,145,89,22,80]
	for index in HeroCatalog3D.ORDER.size():
		var hero=arena.actors[1] if index==0 else arena.spawn_actor(index+1,false,points[index],HeroCatalog3D.ORDER[index])
		hero.position=points[index]
		hero.hp=hp[index]
		hero.visual.rotation.y=PI
	arena.actors[1].shield=24
	arena.actors[-1].hp=360
	arena.camera.position=Vector3(0,14.5,12.5)
	arena.camera.look_at(Vector3(0,.5,0))
	await capture("elenco")
	for id in [2,3,5,6]:arena.actors[id].hide()
	var hero=arena.actors[1]
	var ally=arena.actors[4]
	hero.position=Vector3(-.25,0,3.0)
	ally.position=Vector3(.25,0,3.1)
	await capture("proximos")
	ally.position=Vector3(2.0,0,2.6)
	hero.position=Vector3(-1.2,0,2.6)
	arena.hud.show()
	await capture("hud-1280")
	if not OS.get_cmdline_user_args().has("--demo"):
		get_window().size=Vector2i(800,600)
		await capture("hud-800")
	print("HEALTH_BARS_3D_PREVIEW_OK")
	get_tree().quit()

func _process(delta: float) -> void:
	if not is_instance_valid(arena):return
	for actor in arena.actors.values():actor.update_presentation(delta)

func capture(file: String) -> void:
	await get_tree().create_timer(1.1).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join(file+".png"))
