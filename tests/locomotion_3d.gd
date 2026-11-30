extends Node

var failures = 0
var arena: Node3D

func check(value: bool, title: String) -> void:
	if value:
		print("PASS: " + title)
	else:
		failures += 1
		push_error("FAIL: " + title)

func foot_position(actor: Tiagolas3D, name_: String) -> Vector3:
	var index = actor.skeleton.find_bone(name_)
	return actor.skeleton.global_transform * actor.skeleton.get_bone_global_pose(index).origin

func _ready() -> void:
	arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	arena.start_solo()
	arena.set_physics_process(false)
	arena.set_process(false)
	arena.encounter.set_process(false)
	await get_tree().physics_frame
	for id in HeroCatalog3D.ORDER + ["Jefferson"]:
		var actor: Tiagolas3D
		if id == "Jefferson":
			actor = arena.actors[-1]
		else:
			arena.remove_actor(1)
			actor = arena.spawn_actor(1, false, Vector3.ZERO, id)
		for clip in ["run", "backpedal", "strafe_left", "strafe_right"]:
			check(actor.animation_player.has_animation(clip) and actor.animation_player.get_animation(clip).loop_mode == Animation.LOOP_LINEAR, id + " looping gait: " + clip)
		var speed = 1.35 if actor.enemy else 3.0
		var duration = actor.animation_player.get_animation("run").length
		var step = duration * 0.16
		actor.position = Vector3.ZERO
		actor.visual.rotation.y = 0
		actor.animation_tree.set("parameters/Movement/blend_amount", 0.0)
		actor.animation_tree.set("parameters/Action/run/Rate/scale", 1.0)
		actor.playback.start("run", true)
		actor.animation_tree.advance(0)
		var planted_start = foot_position(actor, "LeftFoot")
		actor.position.z -= speed * step
		actor.animation_tree.advance(step)
		var planted_end = foot_position(actor, "LeftFoot")
		check(Vector2(planted_end.x - planted_start.x, planted_end.z - planted_start.z).length() < 0.035, id + " stance foot stays planted against world movement")
		check(absf(planted_end.y - planted_start.y) < 0.012, id + " support foot does not bounce with the pelvis")
		for item in [["backpedal", Vector3(0, 0, speed)], ["strafe_left", Vector3(-speed, 0, 0)], ["strafe_right", Vector3(speed, 0, 0)]]:
			actor.position = Vector3.ZERO
			actor.playback.start(item[0], true)
			actor.animation_tree.advance(0)
			var first = foot_position(actor, "LeftFoot")
			actor.position += item[1] * step
			actor.animation_tree.advance(step)
			var second = foot_position(actor, "LeftFoot")
			check(first.distance_to(second) < 0.04, id + " grounded stance while " + item[0])
		actor.position = Vector3.ZERO
		actor.playback.start("attack", true)
		actor.animation_tree.advance(0)
		var boot_y = foot_position(actor, "LeftFoot").y
		actor.animation_tree.advance(0.3)
		check(absf(foot_position(actor, "LeftFoot").y - boot_y) < 0.02, id + " attack weight shift keeps support boot on the floor")
		actor.velocity = Vector3(3, 0, 0) if not actor.enemy else Vector3(1.35, 0, 0)
		actor.visual.rotation.y = 0
		actor.play_pose("attack", 0.72)
		actor.update_presentation(0.2)
		var blend: Vector2 = actor.animation_tree.get("parameters/Running/blend_position")
		check(blend.x > 0.9 and absf(blend.y) < 0.1, id + " moving attack selects lateral footwork")
		actor.velocity = Vector3(0, 0, speed)
		actor.update_presentation(0.2)
		blend = actor.animation_tree.get("parameters/Running/blend_position")
		check(blend.y < -0.9, id + " backward movement selects backpedal without rotating the attack")
		actor.velocity = Vector3(1, 0, -1).normalized() * speed
		actor.update_presentation(0.2)
		blend = actor.animation_tree.get("parameters/Running/blend_position")
		check(blend.is_equal_approx(Vector2(0.5, 0.5)), id + " diagonal blend preserves the movement direction")
		check(is_equal_approx(actor.animation_tree.get("parameters/GaitRate/scale"), sqrt(2.0)), id + " diagonal cadence compensates the blended stride length")
		var state = actor.snapshot()
		check(state.v == actor.velocity, id + " snapshots contain actual velocity for directional animation")
	arena.remove_actor(1)
	var hero: Tiagolas3D = arena.spawn_actor(1, false, Vector3.ZERO, "Tiagolas")
	hero.reset_combat()
	check(hero.velocity == Vector3.ZERO and not hero.was_moving and hero.movement_blend == 0, "round reset clears stale animation velocity")
	hero.velocity = Vector3(0, 0, -9)
	hero.play_pose("steel_step", 0.8)
	hero.update_presentation(0.1)
	check(is_equal_approx(hero.animation_tree.get("parameters/Action/steel_step/Rate/scale"), 3.0), "dash gait cadence follows its actual movement speed")
	var projectile = preload("res://Scripts/3D/ProjectileFX3D.gd").new()
	projectile.arena = arena
	projectile.source_id = 1
	projectile.target_id = -1
	projectile.token = arena.round_id
	projectile.duration = 0.2
	projectile.windup = 0.065
	arena.actors[-1].reset_combat()
	arena.add_child(projectile)
	projectile.set_process(false)
	projectile._process(0.03)
	check(not projectile.released and not projectile.body.visible, "ranged projectile waits for the weapon-raising anticipation")
	projectile._process(0.04)
	check(projectile.released and projectile.body.visible, "ranged projectile releases after anticipation")
	projectile._process(0.13)
	check(projectile.is_queued_for_deletion(), "visual windup preserves the authoritative arrival deadline")
	await get_tree().process_frame
	print("Locomotion 3D failures: ", failures)
	get_tree().quit(1 if failures else 0)
