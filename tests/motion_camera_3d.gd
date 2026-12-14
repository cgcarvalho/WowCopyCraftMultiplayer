extends Node

var failures = 0
var arena: Node3D

func check(value: bool, title: String) -> void:
	if value:print("PASS: " + title)
	else:
		failures += 1
		push_error("FAIL: " + title)

func fresh(id: String) -> Tiagolas3D:
	arena.remove_actor(1)
	return arena.spawn_actor(1, false, Vector3.ZERO, id)

func _ready() -> void:
	arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	arena.camera_rig.profile_path = "user://motion_camera_test.cfg"
	add_child(arena)
	arena.start_solo()
	arena.set_physics_process(false)
	arena.set_process(false)
	arena.encounter.cast_cooldown = 999
	arena.encounter.melee_cooldown = 999
	await get_tree().physics_frame
	for id in HeroCatalog3D.ORDER:
		var actor = fresh(id)
		actor.set_facing(0, true)
		actor.set_facing(PI * 0.5)
		check(is_equal_approx(actor.snapshot().yaw, PI * 0.5) and is_zero_approx(actor.visual.rotation.y), id + " authoritative aim changes before the artwork")
		actor.update_presentation(1.0 / 60)
		check(actor.visual.rotation.y > 0 and actor.visual.rotation.y < PI * 0.5, id + " turns progressively without delaying movement")
		actor.set_facing(0, true)
		actor.set_facing(PI * 0.5)
		for frame in 30:actor.update_presentation(1.0 / 30)
		var low_rate = actor.visual.rotation.y
		actor.set_facing(0, true)
		actor.set_facing(PI * 0.5)
		for frame in 144:actor.update_presentation(1.0 / 144)
		check(absf(angle_difference(low_rate, actor.visual.rotation.y)) < 0.0001, id + " turn smoothing is independent of rendering frame rate")
		actor.set_facing(PI - 0.02, true)
		actor.set_facing(-PI + 0.02)
		actor.update_presentation(0.016)
		check(absf(angle_difference(PI - 0.02, actor.visual.rotation.y)) < 0.04, id + " turning across PI follows the short arc")
		actor.set_facing(0, true)
		actor.velocity = Vector3(0, 0, -3)
		actor.update_presentation(0.1)
		actor.animation_tree.advance(0.1)
		check(actor.locomotion_blend == 1 and actor.motion_lean.lean.length() > 0, id + " moving body and subtle leaning activate together")
		var foot = actor.skeleton.find_bone("LeftFoot")
		var before = actor.skeleton.get_bone_global_pose(foot)
		actor.motion_lean.lean = Vector2(0.05, 0.05)
		actor.motion_lean._process_modification_with_delta(0)
		check(before.is_equal_approx(actor.skeleton.get_bone_global_pose(foot)), id + " torso lean leaves the support foot intact")
		actor.update_presentation(0.1)
		actor.animation_tree.advance(0.17)
		var free_foot = actor.skeleton.get_bone_global_pose(foot).origin
		actor.animation_tree.set("parameters/Locomotion/blend_amount", 0.0)
		actor.animation_tree.advance(0)
		check(free_foot.distance_to(actor.skeleton.get_bone_global_pose(foot).origin) < 0.002, id + " full-body and combat strides keep the same phase")
		actor.play_action("attack", 0.72)
		actor.update_presentation(0.1)
		check(actor.locomotion_blend == 0 and actor.movement_blend > 0.9 and actor.playback.get_current_node() == "attack", id + " attack takes the upper body while the gait keeps running")
		actor.animation_tree.advance(0.17)
		var gait_foot = actor.skeleton.get_bone_global_pose(foot).origin
		actor.play_action("attack", 0.72)
		check(gait_foot.distance_to(actor.skeleton.get_bone_global_pose(foot).origin) < 0.002, id + " repeated attacks don't reset the support foot")
		var packed = actor.snapshot()
		packed.yaw = -0.7
		actor.apply_snapshot(packed, true)
		check(is_equal_approx(actor.facing_yaw, -0.7) and is_equal_approx(actor.visual.rotation.y, -0.7), id + " immediate snapshots restore facing without a full turn")
		actor.reset_combat()
		check(actor.motion_lean.lean == Vector2.ZERO and actor.locomotion_blend == 0, id + " round reset clears motion offsets")
	var actor = fresh("Tiagolas")
	actor.target_id = 0
	arena.local_target = 0
	arena.input_time = 0.049
	Input.action_press("move_right")
	arena._physics_process(1.0 / 60)
	check(actor.move_input.x == 1 and actor.velocity.x > 2.9, "host starts moving on the next physics tick before the 50 ms send interval")
	Input.action_release("move_right")
	arena._physics_process(1.0 / 60)
	check(actor.move_input == Vector2.ZERO and actor.velocity == Vector3.ZERO, "release stops the collider immediately without simulated inertia")
	var rig = arena.camera_rig
	arena.update_camera(0)
	arena.zoom = 8
	arena.update_camera(0.016)
	check(rig.rendered_zoom > 8 and rig.rendered_zoom < 14, "zoom starts smoothly instead of jumping")
	for frame in 120:arena.update_camera(1.0 / 60)
	check(absf(rig.rendered_zoom - 8) < 0.001, "zoom converges to the requested distance")
	actor.velocity = Vector3(9, 0, 0)
	for frame in 60:arena.update_camera(1.0 / 60)
	check(rig.look_ahead.x > 0.5 and rig.look_ahead.length() <= 0.601, "look-ahead is bounded even during a fast dash")
	actor.velocity = Vector3.ZERO
	for frame in 120:arena.update_camera(1.0 / 60)
	check(rig.look_ahead.length() < 0.001, "look-ahead settles when movement stops")
	rig.shake_enabled = true
	rig.impact(0.07)
	arena.update_camera(0.016)
	check(rig.shake_offset.length() > 0, "strong impacts add a short camera displacement")
	arena.aiming_skill = "blade_dance"
	arena.update_camera(0.016)
	check(rig.shake_offset == Vector3.ZERO and rig.shake_strength == 0, "ground targeting suppresses shake for accurate placement")
	arena.aiming_skill = ""
	rig.set_shake_enabled(false)
	rig.impact(0.07)
	check(rig.shake_strength == 0, "disabling shake prevents new impulses")
	var preferences = preload("res://Scripts/3D/CameraRig3D.gd").new()
	preferences.profile_path = rig.profile_path
	preferences.load_preferences()
	check(not preferences.shake_enabled, "camera preference survives reloading")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(rig.profile_path))
	check(arena.hud.camera_shake.text == "Tremor da câmera", "camera setting is available in the actual game interface")
	var scenery = Node3D.new()
	add_child(scenery)
	var shared = StandardMaterial3D.new()
	var wall = make_box(scenery, Vector3(0, 3, 2.5), Vector3(1, 2, 1), shared)
	var side = make_box(scenery, Vector3(4, 3, 2.5), Vector3(1, 2, 1), shared)
	var floor_mesh = make_box(scenery, Vector3.ZERO, Vector3(20, 0.1, 20), shared)
	actor.position = Vector3.ZERO
	rig.update_occlusion(scenery, Vector3(0, 5, 5), actor, 0.5)
	check(wall.transparency > 0.7 and side.transparency == 0, "only scenery between camera and character fades")
	check(floor_mesh.transparency == 0 and shared.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED, "occlusion preserves the floor and shared materials")
	check(wall.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "faded scenery retains its shadows")
	actor.position.x = 4
	for frame in 120:rig.update_occlusion(scenery, Vector3(0, 5, 5), actor, 1.0 / 60)
	check(wall.transparency == 0, "scenery becomes fully opaque after the character moves away")
	actor.position = Vector3.ZERO
	rig.update_occlusion(scenery, Vector3(0, 5, 5), actor, 0.5)
	rig.reset(arena.zoom)
	check(wall.transparency == 0 and rig.meshes.is_empty(), "camera reset restores every faded mesh")
	scenery.queue_free()
	print("Motion camera 3D failures: ", failures)
	get_tree().quit(1 if failures else 0)

func make_box(parent: Node3D, point: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh = MeshInstance3D.new()
	var box = BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = material
	mesh.position = point
	parent.add_child(mesh)
	return mesh
