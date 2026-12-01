extends Node

const Projectile = preload("res://Scripts/3D/ProjectileFX3D.gd")
var arena: Node3D
var directory = ""
var recording = false

func _ready() -> void:
	directory = ProjectSettings.globalize_path("user://shadow-bolt-preview")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):directory=arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(directory)
	arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	arena.select_hero("Aurora")
	arena.select_arena("garden")
	arena.start_solo()
	arena.set_physics_process(false)
	arena.set_process(false)
	arena.hud.hide()
	arena.selection_preview.hide()
	var hero = arena.actors[1]
	hero.position = Vector3(-3.2,0,1)
	var boss = arena.actors[-1]
	boss.position = Vector3(2.8,0,1)
	if OS.get_cmdline_user_args().has("--record"):
		await movie()
		return
	for stage in [["esfera",.15],["transformacao",.43],["caveira",.72],["impacto",1.0]]:
		arena.clear_effects()
		await get_tree().process_frame
		var projectile = Projectile.new()
		projectile.arena = arena
		projectile.source_id = 1
		projectile.target_id = -1
		projectile.token = arena.round_id
		projectile.duration = 1
		projectile.position = hero.weapon_position()
		arena.add_child(projectile)
		projectile.set_process(false)
		for index in 30:projectile._process(float(stage[1])/30)
		if stage[0]=="impacto":projectile._process(.001)
		var visual = projectile.shadow_visual
		if visual.impact_age>=0:
			visual.set_process(false)
			visual._process(.075)
		var point = visual.global_position
		arena.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		arena.camera.size = 2.5
		arena.camera.position = point+Vector3(0,2.2,4.0)
		arena.camera.look_at(point)
		visual.face.global_basis = arena.camera.global_basis
		await capture(stage[0])
		if stage[0]=="caveira":
			arena.camera.projection = Camera3D.PROJECTION_PERSPECTIVE
			arena.camera.position = Vector3(0,11.5,10)
			arena.camera.look_at(Vector3(0,.8,0))
			visual.face.global_basis = arena.camera.global_basis
			arena.hud.show()
			await capture("gameplay")
			arena.hud.hide()
	print("SHADOW_BOLT_3D_PREVIEW_OK")
	get_tree().quit()

func capture(file: String) -> void:
	await get_tree().create_timer(.2).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join(file+".png"))

func movie() -> void:
	arena.actors[1].nameplate.hide()
	arena.actors[-1].nameplate.hide()
	arena.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	arena.camera.size = 5.3
	arena.camera.position = Vector3(0,5,7)
	arena.camera.look_at(Vector3(0,1,1))
	recording = true
	for repeat in 2:
		var hero = arena.actors[1]
		hero.reset_combat()
		hero.fury = 100
		hero.cast("shadow_bolt",-1)
		await get_tree().create_timer(2.5).timeout
	recording = false
	print("SHADOW_BOLT_3D_MOVIE_OK")
	get_tree().quit()

func _physics_process(delta: float) -> void:
	if recording:
		for actor in arena.actors.values():actor.server_tick(delta)

func _process(delta: float) -> void:
	if recording:
		arena._process(delta)
		arena.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		arena.camera.size = 5.3
		arena.camera.position = Vector3(0,5,7)
		arena.camera.look_at(Vector3(0,1,1))
