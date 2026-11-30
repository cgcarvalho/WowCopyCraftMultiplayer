extends Node

var arena: Node3D
var directory=""

func _ready() -> void:
	directory=ProjectSettings.globalize_path("user://dot-timers-preview")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):directory=arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(directory)
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	arena.select_arena("garden")
	arena.select_hero("Aurora")
	arena.start_solo()
	arena.set_physics_process(false)
	arena.set_process(false)
	arena.selection_preview.hide()
	var caster=arena.actors[1]
	caster.position=Vector3(-1.7,0,1.5)
	arena.actors[-1].position=Vector3(0,0,-2.2)
	var hunter=arena.spawn_actor(2,false,Vector3(1.7,0,1.5),"Lulu")
	caster.kit.proc_chance=0
	caster.cast("corruption",-1)
	caster.cast("curse_of_death",-1)
	hunter.cast("poison_arrow",-1)
	arena.rules.add_hazard("thorns",caster.position,.7,0,.1,6)
	arena.rules.next_hazard=999
	arena.camera.position=Vector3(0,11.5,10)
	arena.camera.look_at(Vector3(0,.7,-.7))
	await capture("timers-1280")
	arena.hud.hide()
	await capture("timers-mundo")
	if not OS.get_cmdline_user_args().has("--demo"):
		arena.hud.show()
		get_window().size=Vector2i(800,600)
		await capture("timers-800")
	print("DOT_TIMERS_3D_PREVIEW_OK")
	get_tree().quit()

func _physics_process(delta: float) -> void:
	if not is_instance_valid(arena):return
	for actor in arena.actors.values():actor.server_tick(delta)
	arena.rules.tick(delta)

func _process(delta: float) -> void:
	if not is_instance_valid(arena):return
	for actor in arena.actors.values():actor.update_presentation(delta)

func capture(file: String) -> void:
	await get_tree().create_timer(1.4).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join(file+".png"))
