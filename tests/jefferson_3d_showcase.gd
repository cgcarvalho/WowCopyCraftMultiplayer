extends Node

var arena: Node3D
var directory = ""
var heading: Label
var caption: Label
var simulate_encounter = false
var current_skill = ""

func label_at(y: float, size: int) -> Label:
	var label = Label.new()
	label.position = Vector2(28, y)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color("f2e6ff"))
	return label

func _ready() -> void:
	directory = ProjectSettings.globalize_path("user://jefferson-showcase")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			directory = arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(directory)
	arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	arena.start_solo()
	arena.set_physics_process(false)
	arena.set_process(false)
	arena.hud.hide()
	arena.selection_preview.hide()
	var layer = CanvasLayer.new()
	add_child(layer)
	heading = label_at(20, 30)
	caption = label_at(60, 21)
	layer.add_child(heading)
	layer.add_child(caption)
	var boss = arena.actors[-1]
	var hero = arena.actors[1]
	boss.nameplate.hide()
	hero.nameplate.hide()
	for skill in ["idle", "run", "attack", "rupture", "lance", "channel", "interrupted", "death"]:
		current_skill = skill
		simulate_encounter = false
		arena.clear_effects()
		arena.encounter.reset()
		boss.reset_combat()
		hero.reset_combat()
		boss.velocity = Vector3.ZERO
		boss.position = Vector3(1.1, 0, 0)
		hero.position = Vector3(-1.8, 0, 0)
		boss.face_action(1)
		heading.text = "Jefferson, o Arcanista"
		caption.text = {"idle":"Novo modelo 3D • cajado, manto e olhos arcanos", "run":"Locomoção • passos e movimento do manto", "attack":"Ataque próximo", "rupture":"Ruptura Sombria • saia do círculo", "lance":"Lança Arcana • saia da faixa", "channel":"Cataclismo Arcano • interrompa com F", "interrupted":"Interrupção • conjuração cancelada", "death":"Derrota do Arcanista"}[skill]
		if skill in ["idle", "run"]:
			if skill == "idle":
				boss.visual.rotation.y = 0.25
			boss.velocity = Vector3.LEFT * (1.35 if skill == "run" else 0)
			await get_tree().create_timer(1.1).timeout
		elif skill == "attack":
			hero.position.x = 0
			arena.encounter.cast_cooldown = 999
			arena.encounter.melee_cooldown = 0
			arena.encounter.server_tick(0.01)
			await get_tree().create_timer(0.22).timeout
		elif skill == "death":
			boss.receive_damage(9999)
			await get_tree().create_timer(1.3).timeout
		else:
			if skill == "interrupted":
				hero.position.x = -0.3
			arena.encounter.begin_cast("channel" if skill == "interrupted" else skill, boss, hero)
			simulate_encounter = true
			if skill == "interrupted":
				await get_tree().create_timer(1.7).timeout
				arena.encounter.interrupt(hero)
				simulate_encounter = false
				await get_tree().create_timer(0.2).timeout
			else:
				await get_tree().create_timer(arena.encounter.duration - 0.4).timeout
				await capture(skill + "-preparacao")
				await get_tree().create_timer(0.56).timeout
				simulate_encounter = false
		await capture(skill)
		await get_tree().create_timer(0.8).timeout
	print("JEFFERSON_3D_SHOWCASE_OK")
	get_tree().quit()

func capture(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join(name_ + ".png"))

func _physics_process(delta: float) -> void:
	if arena == null:
		return
	for actor in arena.actors.values():
		actor.server_tick(delta)
	if arena.actors[-1].velocity.length_squared() > 0 and arena.encounter.kind.is_empty() and not simulate_encounter:
		arena.actors[-1].position += arena.actors[-1].velocity * delta
	if simulate_encounter:
		arena.encounter.server_tick(delta)

func _process(delta: float) -> void:
	if arena == null:
		return
	arena._process(delta)
	arena.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	arena.camera.size = 5.2
	arena.camera.position = Vector3(-0.6, 4.2, -8.5)
	arena.camera.look_at(Vector3(-0.6, 1.1, 0))
	if current_skill == "idle":
		arena.camera.size = 4.0
		arena.camera.position = Vector3(-0.2, 2.3, -8)
		arena.camera.look_at(Vector3(-0.2, 1.25, 0))
