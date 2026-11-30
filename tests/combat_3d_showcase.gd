extends Node

var arena
var heading: Label
var caption: Label
var directory = ""
var current_skill = ""
var camera_point = Vector3.ZERO

func _ready() -> void:
	directory = ProjectSettings.globalize_path("user://combat-showcase")
	var heroes = HeroCatalog3D.ORDER.duplicate()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			directory = arg.trim_prefix("--output=")
		if arg.begins_with("--hero="):
			heroes = [arg.trim_prefix("--hero=")]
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
	caption.add_theme_font_size_override("font_size", 22)
	layer.add_child(caption)
	for id in heroes:
		for skill in ["attack"] + HeroCatalog3D.HEROES[id].skills:
			current_skill = skill
			arena.clear_effects()
			arena.remove_actor(1)
			var hero = arena.spawn_actor(1, false, Vector3(-1.2, 0, 0), id)
			hero.fury = int(HeroCatalog3D.HEROES[id].cap)
			hero.hp = hero.max_hp - 40
			hero.target_id = -1
			var boss = arena.actors[-1]
			boss.max_hp = 100000
			boss.reset_combat()
			boss.position = Vector3(-0.1 if id in ["Tiagolas", "SirGura", "Charger"] else 1.4, 0, 0)
			hero.nameplate.hide()
			boss.nameplate.hide()
			if skill in ["steel_step", "charge"]:
				boss.position.x = 1.5
			if skill == "overload":
				hero.kit.beacon = Vector3(0.1, 0, 0)
				hero.kit.beacon_time = 10
			heading.text = HeroCatalog3D.HEROES[id].name + " • " + ("Ataque básico" if skill == "attack" else HeroCatalog3D.ability(skill).name)
			caption.text = "Novas animações e efeitos • Godot 3D"
			await get_tree().create_timer(0.15).timeout
			var cast_time = 0.0
			if skill == "attack":
				hero.basic_attack()
			else:
				var data = HeroCatalog3D.ability(skill)
				cast_time = float(data.cast)
				var point = boss.position if data.mode == "GROUND" else Vector3(INF, INF, INF)
				var error = hero.cast(skill, 1 if skill in ["holy_light", "divine_dawn"] else -1, point)
				if not error.is_empty():
					push_error(id + " " + skill + ": " + error)
			await get_tree().create_timer(cast_time + (1.1 if skill in ["arrow_rain", "overload", "bladestorm", "blade_dance", "consecration"] else 0.18)).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(directory.path_join(id + "-" + skill + ".png"))
			await get_tree().create_timer(0.7).timeout
	print("COMBAT_3D_SHOWCASE_OK")
	get_tree().quit()

func _physics_process(delta: float) -> void:
	if arena == null:
		return
	for actor in arena.actors.values():
		actor.server_tick(delta)

func _process(delta: float) -> void:
	if arena == null:
		return
	arena._process(delta)
	arena.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	arena.camera.size = 3.9
	arena.camera.position = Vector3(-0.1, 2.5, -6.5)
	arena.camera.look_at(Vector3(0.3, 0.9, 0))
