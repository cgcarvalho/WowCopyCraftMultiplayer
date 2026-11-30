extends Node

var arena: Node3D
var heading: Label
var caption: Label
var directory = ""
var tick_boss = false

func _ready() -> void:
	directory = ProjectSettings.globalize_path("user://movement-showcase")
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
	heading = Label.new()
	heading.position = Vector2(28, 20)
	heading.add_theme_font_size_override("font_size", 30)
	layer.add_child(heading)
	caption = Label.new()
	caption.position = Vector2(28, 60)
	caption.add_theme_font_size_override("font_size", 21)
	layer.add_child(caption)
	for id in HeroCatalog3D.ORDER:
		arena.clear_effects()
		arena.remove_actor(1)
		var hero = arena.spawn_actor(1, false, Vector3(-1.4, 0, 0), id)
		var boss = arena.actors[-1]
		boss.position = Vector3(1.3, 0, 0)
		boss.max_hp = 100000
		boss.reset_combat()
		hero.nameplate.hide()
		boss.nameplate.hide()
		hero.target_id = -1
		heading.text = HeroCatalog3D.HEROES[id].name
		caption.text = "Corrida • passos, joelhos e apoio dos pés"
		hero.move_input = Vector2.RIGHT
		await get_tree().create_timer(0.25).timeout
		await capture(id + "-corrida")
		await get_tree().create_timer(0.4).timeout
		hero.move_input = Vector2.ZERO
		await get_tree().create_timer(0.16).timeout
		hero.position = Vector3.ZERO
		hero.attack_time = 0
		caption.text = "Ataque • preparação, contato e recuperação"
		hero.basic_attack()
		await get_tree().create_timer(0.17).timeout
		await capture(id + "-ataque")
		await get_tree().create_timer(0.65).timeout
		hero.reset_combat()
		hero.position = Vector3.ZERO
		hero.target_id = -1
		caption.text = "Ataque em movimento • passos laterais"
		hero.basic_attack()
		hero.move_input = Vector2(0, 1)
		await get_tree().create_timer(0.22).timeout
		await capture(id + "-lateral")
		caption.text = "Diagonal • apoio durante a mudança de direção"
		hero.move_input = Vector2(-1, 1).normalized()
		await get_tree().create_timer(0.2).timeout
		await capture(id + "-diagonal")
		caption.text = "Recuo • mantendo a arma voltada para o alvo"
		hero.move_input = Vector2.LEFT
		await get_tree().create_timer(0.25).timeout
		await capture(id + "-recuo")
		hero.move_input = Vector2.ZERO
		await get_tree().create_timer(0.5).timeout
		if id in ["Tiagolas", "SirGura"]:
			hero.reset_combat()
			hero.position = Vector3(-0.5, 0, 0)
			boss.position = Vector3(2.6, 0, 0)
			caption.text = "Investida • cadência acompanha a velocidade"
			hero.cast("steel_step" if id == "Tiagolas" else "charge", -1)
			await get_tree().create_timer(0.23).timeout
			await capture(id + "-investida")
			await get_tree().create_timer(0.8).timeout
	var boss = arena.actors[-1]
	var hero = arena.actors[1]
	hero.reset_combat()
	hero.position = Vector3(-1.2, 0, 0)
	boss.reset_combat()
	boss.position = Vector3(2.3, 0, 0)
	heading.text = "Jefferson, o Arcanista"
	caption.text = "Locomoção e ataque • passos sob o manto"
	arena.encounter.reset()
	arena.encounter.cast_cooldown = 999
	arena.encounter.melee_cooldown = 0
	tick_boss = true
	await get_tree().create_timer(0.8).timeout
	await capture("Jefferson-passos")
	await get_tree().create_timer(2.2).timeout
	await capture("Jefferson-ataque")
	tick_boss = false
	print("MOVEMENT_3D_SHOWCASE_OK")
	get_tree().quit()

func capture(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join(name_ + ".png"))

func _physics_process(delta: float) -> void:
	if arena == null:
		return
	for actor in arena.actors.values():
		actor.server_tick(delta)
	if tick_boss:
		arena.encounter.server_tick(delta)

func _process(delta: float) -> void:
	if arena == null:
		return
	arena._process(delta)
	arena.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	arena.camera.size = 4.5
	arena.camera.position = Vector3(0.6, 3.2, -7)
	arena.camera.look_at(Vector3(0.6, 1, 0))
