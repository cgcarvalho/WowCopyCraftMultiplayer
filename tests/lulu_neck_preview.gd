extends Node3D

var directory = ""

func capture(file: String) -> void:
	for index in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join(file + ".png"))
	print("CAPTURE: ", file)

func _ready() -> void:
	directory = ProjectSettings.globalize_path("user://lulu-neck-preview")
	var ids: Array = SkinCatalog3D.LULU.duplicate()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): directory = arg.trim_prefix("--output=")
		if arg.begins_with("--skin="): ids = Array(arg.trim_prefix("--skin=").split(","))
	DirAccess.make_dir_recursive_absolute(directory)
	var world = WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("252c38")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.WHITE
	world.environment.ambient_light_energy = .5
	add_child(world)
	for position in [Vector3(-2, 3, 4), Vector3(3, 2, 2)]:
		var light = DirectionalLight3D.new()
		add_child(light)
		light.position = position
		light.look_at(Vector3(0, 1.45, 0))
		light.light_energy = 1 if position.x < 0 else .5
	var camera = Camera3D.new()
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = .74
	camera.position = Vector3(0, 1.55, 3)
	camera.look_at(Vector3(0, 1.48, 0))
	for id in ids:
		var model = HeroCatalog3D.instantiate_model("Lulu", id)
		add_child(model)
		model.rotation.y = PI
		var player = model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		for angle in [["front", PI], ["side", PI * .5], ["three-quarter", PI * .8]]:
			model.rotation.y = angle[1]
			player.play("idle"); player.seek(0, true); player.pause()
			await capture(id + "-" + angle[0])
		model.rotation.y = PI
		for pose in [["run", .14], ["prepare_aimed_shot", .65], ["aimed_shot", .25]]:
			player.play(pose[0]); player.seek(pose[1], true); player.pause()
			await capture(id + "-" + pose[0])
		remove_child(model); model.queue_free()
	print("LULU_NECK_PREVIEW_OK")
	get_tree().quit()
