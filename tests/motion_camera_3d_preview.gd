extends Node
## Repeatable native gameplay capture, also usable as a short visual playtest.
var arena: Node3D
var hero: Tiagolas3D
var elapsed = 0.0
var caption: Label
var output = ""
var captured: Dictionary = {}
var previous_stage = -1

func _ready() -> void:
	var hero_id = "Tiagolas"
	var show_hud = false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--hero="):hero_id = arg.trim_prefix("--hero=")
		if arg.begins_with("--output="):output = arg.trim_prefix("--output=")
		if arg == "--hud":show_hud = true
	if not output.is_empty():DirAccess.make_dir_recursive_absolute(output)
	arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	arena.selected_hero = hero_id
	add_child(arena)
	arena.start_solo()
	arena.set_physics_process(false)
	arena.set_process(false)
	arena.hud.visible = show_hud
	arena.zoom = 8
	hero = arena.actors[1]
	hero.position = Vector3(0, 0, 1)
	hero.set_facing(PI, true)
	var boss = arena.actors[-1]
	boss.position = Vector3(-1.5, 0, -1.5)
	boss.max_hp = 100000
	boss.reset_combat()
	arena.update_camera(0)
	var layer = CanvasLayer.new()
	add_child(layer)
	caption = Label.new()
	caption.position = Vector2(24, 145 if show_hud else 22)
	caption.add_theme_font_size_override("font_size", 23)
	caption.add_theme_constant_override("outline_size", 6)
	caption.add_theme_color_override("font_outline_color", Color("111a27"))
	layer.add_child(caption)

func _physics_process(delta: float) -> void:
	if hero == null:return
	elapsed += delta
	var stage = 0 if elapsed < 0.7 else (1 if elapsed < 2.0 else (2 if elapsed < 2.7 else (3 if elapsed < 3.4 else (4 if elapsed < 4.1 else (5 if elapsed < 5.0 else (6 if elapsed < 6.4 else (7 if elapsed < 8.0 else (8 if elapsed < 9.5 else 9))))))))
	if stage != previous_stage:
		match stage:
			0:caption.text = hero.hero_id + " • movimento e câmera"
			1:caption.text = "Arranque imediato • giro suave • inclinação nas curvas"
			2:caption.text = "Mudanças de direção • passos acompanham a velocidade"
			4:
				hero.target_id = -1
				caption.text = "Parada • sem inércia no comando"
			5, 6:
				hero.position = Vector3.ZERO
				arena.actors[-1].position = Vector3(1.2, 0, 0)
				hero.attack_time = 0
				hero.basic_attack()
				caption.text = "Ataque em movimento • tronco e pernas independentes" if stage == 5 else "Novo ataque • preparação, contato e recuperação"
			7:
				arena.zoom = 14
				caption.text = "Zoom suave • visão ampla da arena"
			8:
				arena.zoom = 8
				hero.position = Vector3(-3.8, 0, -1.5)
				hero.target_id = 0
				caption.text = "Cenário esmaece ao esconder o personagem"
			9:
				hero.position.x = -2.2
				caption.text = "Visibilidade restaurada ao sair de trás do obstáculo"
		previous_stage = stage
	hero.move_input = Vector2.RIGHT if stage == 1 else (Vector2.DOWN if stage == 2 else (Vector2.LEFT if stage == 3 else (Vector2(0, 0.7) if stage == 5 else Vector2.ZERO)))
	hero.server_tick(delta)
	if elapsed > 11:
		print("MOTION_CAMERA_PREVIEW_OK")
		get_tree().quit()

func _process(delta: float) -> void:
	if arena == null:return
	arena._process(delta)
	for sample in [[1.7,"corrida"], [4.45,"ataque-em-movimento"], [7.5,"arena"], [9.2,"oclusao"], [10.5,"visibilidade"]]:
		if elapsed >= sample[0] and not captured.has(sample[1]) and not output.is_empty():
			captured[sample[1]] = true
			capture.call_deferred(sample[1])

func capture(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(output.path_join(hero.hero_id + "-" + name_ + ".png"))
	var faded: Array = []
	for item in arena.camera_rig.meshes:
		if is_instance_valid(item.mesh):
			faded.append({"name": item.mesh.name, "bounds": str(item.box), "opacity_fade": item.mesh.transparency, "cutaway": item.amount})
	var report = FileAccess.open(output.path_join(hero.hero_id + "-" + name_ + ".json"), FileAccess.WRITE)
	report.store_string(JSON.stringify({"hero":str(hero.position), "camera":str(arena.camera.position), "faded":faded}, "\t"))
