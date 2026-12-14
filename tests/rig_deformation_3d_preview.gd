extends Node3D

var directory = ""

func capture(file: String) -> void:
	for frame in 4:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(directory.path_join(file + ".png"))
	print("CAPTURE: ",file)

func _ready() -> void:
	var hero = "Tiagolas"
	var skin = "original"
	var baseline = ""
	directory = ProjectSettings.globalize_path("user://rig-review")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--hero="):hero = arg.trim_prefix("--hero=")
		if arg.begins_with("--skin="):skin = arg.trim_prefix("--skin=")
		if arg.begins_with("--output="):directory = arg.trim_prefix("--output=")
		if arg.begins_with("--baseline="):baseline = arg.trim_prefix("--baseline=")
	DirAccess.make_dir_recursive_absolute(directory)
	var environment = WorldEnvironment.new()
	environment.environment = preload("res://Scripts/3D/RenderQuality3D.gd").environment()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("252c38")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color.WHITE
	environment.environment.ambient_light_energy = 0.6
	add_child(environment)
	for angle in [Vector3(-38,-30,0), Vector3(-25,145,0)]:
		var light = DirectionalLight3D.new()
		light.rotation_degrees = angle
		light.light_energy = 1.0 if angle.y < 0 else 0.5
		add_child(light)
	var camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.3
	add_child(camera)
	var overlay = CanvasLayer.new()
	add_child(overlay)
	var label = Label.new()
	label.position = Vector2(24,16)
	label.add_theme_font_size_override("font_size",24)
	overlay.add_child(label)
	for version in (["original", "upgraded"] if not baseline.is_empty() else ["upgraded"]):
		var model: Node3D
		if version == "original":
			var document = GLTFDocument.new()
			var state = GLTFState.new()
			var base_dir = ProjectSettings.globalize_path(SkinCatalog3D.model_path(hero,skin)).get_base_dir() + "/"
			state.base_path = base_dir
			var error = document.append_from_buffer(FileAccess.get_file_as_bytes(baseline), base_dir, state)
			if error != OK:
				push_error("Baseline import failed: " + str(error));get_tree().quit(1);return
			model = document.generate_scene(state)
		else:model = HeroCatalog3D.instantiate_model(hero,skin)
		add_child(model)
		model.rotation.y = PI
		var player = model.find_children("*","AnimationPlayer",true,false)[0] as AnimationPlayer
		var rig = model.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
		for view in [["front",Vector3(0,1.15,4)], ["profile",Vector3(4,1.15,0)], ["three-quarter",Vector3(3,1.8,3)]]:
			camera.position = view[1]
			camera.look_at(Vector3(0,.95,0))
			player.play("idle");player.seek(0,true);player.pause()
			label.text = "%s • %s • %s" % [hero,skin,version]
			await capture("%s-%s-%s-%s" % [hero,skin,version,view[0]])
		camera.position = Vector3(2.4,1.9,3.2)
		camera.look_at(Vector3(0,.95,0))
		for pose in [["run",.17],["attack",.12],["attack",.30],["cast",.18]]:
			player.play(pose[0]);player.seek(pose[1],true);player.pause()
			label.text = "%s • %s • %s • %s" % [hero,skin,version,pose[0]]
			await capture("%s-%s-%s-%s-%d" % [hero,skin,version,pose[0],int(pose[1]*100)])
		player.play("idle");player.seek(0,true);player.pause()
		camera.size = 1.1
		camera.position = Vector3(1.5,1.65,3)
		var neck = rig.find_bone("Neck")
		var head = rig.find_bone("Head")
		var focus = rig.global_transform * rig.get_bone_global_pose(head).origin + Vector3.UP * HeroCatalog3D.model_height(hero) * 0.075
		camera.look_at(focus)
		label.text = "%s • %s • %s • neck turn" % [hero,skin,version]
		if neck >= 0:
			rig.set_bone_pose_rotation(neck, rig.get_bone_pose_rotation(neck)*Quaternion(Vector3.UP,deg_to_rad(12)))
			rig.set_bone_pose_rotation(head, rig.get_bone_pose_rotation(head)*Quaternion(Vector3.UP,deg_to_rad(8)))
		else:rig.set_bone_pose_rotation(head,rig.get_bone_pose_rotation(head)*Quaternion(Vector3.UP,deg_to_rad(20)))
		await capture("%s-%s-%s-neck-turn" % [hero,skin,version])
		camera.size = 2.3
		remove_child(model);model.queue_free()
	print("RIG_DEFORMATION_PREVIEW_OK")
	get_tree().quit()
