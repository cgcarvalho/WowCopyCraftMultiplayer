extends Node

var arena: Node3D
var directory = ""
var title: Label
var caption: Label
var overview = true

func _ready() -> void:
	directory = ProjectSettings.globalize_path("user://arenas-preview")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):directory=arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(directory)
	arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	arena.set_physics_process(false)
	arena.set_process(false)
	var layer = CanvasLayer.new()
	add_child(layer)
	title = Label.new();title.position=Vector2(28,18);title.add_theme_font_size_override("font_size",28);layer.add_child(title)
	caption = Label.new();caption.position=Vector2(28,57);caption.add_theme_font_size_override("font_size",18);layer.add_child(caption)
	for label in [title,caption]:
		label.add_theme_color_override("font_outline_color",Color("101722"))
		label.add_theme_constant_override("outline_size",4)
	for id in ArenaCatalog3D.IDS:
		if arena.phase=="active":arena.finish_round("defeat")
		arena.select_arena(id)
		if arena.actors.is_empty():
			arena.start_solo()
			arena.spawn_actor(2,false,Vector3(1.1,0,2.5),"Charger")
		else:arena.start_round()
		arena.hud.hide()
		arena.rules.next_hazard=999
		for actor in arena.actors.values():actor.nameplate.hide()
		title.text=ArenaCatalog3D.definition(id).name
		caption.text="Cenário 3D no Godot • solo e cooperativo"
		await get_tree().create_timer(.7).timeout
		await capture(id)
		var hero=arena.actors[1]
		match id:
			"ruins":
				arena.hit(hero,arena.actors[-1],arena.actors[-1].max_hp)
				caption.text="Égide Rúnica • desative os dois condutores com E"
			"coliseum":
				caption.text="Duas ondas de gladiadores • depois, o duelo com Jefferson"
			"dock":
				arena.rules.spawn_hazard()
				hero.position=ArenaCatalog3D.definition(id).objects[0].point
				arena.rules.interact(1)
				caption.text="Para-raios ativado • a descarga foi desviada"
			_:
				arena.rules.spawn_hazard()
				caption.text=ArenaCatalog3D.definition(id).description
		await get_tree().create_timer(1.9).timeout
		await capture(id+"-mecanica")
		await get_tree().create_timer(.5).timeout
	arena.disconnect_game()
	overview=false
	arena.hud.show()
	title.hide();caption.hide()
	await get_tree().create_timer(.5).timeout
	await capture("menu-1280")
	if not OS.get_cmdline_user_args().has("--demo"):
		get_window().size=Vector2i(800,600)
		await get_tree().create_timer(.4).timeout
		await capture("menu-800")
	print("ARENAS_3D_PREVIEW_OK")
	get_tree().quit()

func capture(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join(name_+".png"))

func _physics_process(delta: float) -> void:
	if arena==null or arena.phase!="active":return
	for actor in arena.actors.values():actor.server_tick(delta)
	arena.rules.tick(delta)

func _process(delta: float) -> void:
	if arena==null:return
	arena._process(delta)
	if overview:
		arena.camera.position=Vector3(0,19,15.2)
		arena.camera.look_at(Vector3(0,.4,-.8))
