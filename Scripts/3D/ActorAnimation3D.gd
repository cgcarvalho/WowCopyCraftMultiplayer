extends RefCounted

var actor

func _init(owner) -> void:
	actor = owner

func install_build_animations() -> void:
	if actor.animation_player==null:return
	# Always resolve from the model's pristine library. Visiting another tree
	# must not permanently add that tree's aliases to this actor.
	var library=actor.base_animation_library.duplicate() as AnimationLibrary
	actor.animation_player.remove_animation_library("");actor.animation_player.add_animation_library("",library)
	if actor.enemy and actor.enemy_kind == "boss":
		for alias in ["rift","arcane_storm"]:
			if not library.has_animation(alias): library.add_animation(alias,library.get_animation("rupture" if alias=="rift" else "channel").duplicate())
			if not library.has_animation("prepare_"+alias): library.add_animation("prepare_"+alias,library.get_animation("prepare_rupture" if alias=="rift" else "prepare_channel").duplicate())
	if actor.build.is_empty() and actor.hero_id not in ["Samira","Rafaelton"]:return
	for id in actor.skill_ids():
		var source=HeroCatalog3D.ability(id).get("animation",id)
		if not library.has_animation(id) and library.has_animation(source):library.add_animation(id,library.get_animation(source).duplicate())
		if float(HeroCatalog3D.ability(id).cast)>0 and not library.has_animation("prepare_"+id):
			var prepare="prepare_"+source if library.has_animation("prepare_"+source) else "cast"
			library.add_animation("prepare_"+id,library.get_animation(prepare).duplicate())

func setup_animation_tree() -> void:
	var machine = AnimationNodeStateMachine.new()
	var easing = Curve.new()
	easing.add_point(Vector2.ZERO, 0, 0)
	easing.add_point(Vector2.ONE, 0, 0)
	actor.animation_easing = easing
	for clip in actor.animation_player.get_animation_list():
		if clip == "RESET":
			continue
		var animation = actor.animation_player.get_animation(clip)
		animation.loop_mode = Animation.LOOP_LINEAR if actor.looping_pose(clip) else Animation.LOOP_NONE
		var node = AnimationNodeAnimation.new()
		node.animation = clip
		var state = AnimationNodeBlendTree.new()
		state.add_node("Clip", node)
		state.add_node("Rate", AnimationNodeTimeScale.new())
		state.connect_node("Rate", 0, "Clip")
		state.connect_node("output", 0, "Rate")
		machine.add_node(clip, state)
	actor.animation_tree = AnimationTree.new()
	actor.animation_player.get_parent().add_child(actor.animation_tree)
	actor.animation_tree.anim_player = actor.animation_tree.get_path_to(actor.animation_player)
	actor.animation_tree.root_node = actor.animation_tree.get_path_to(actor.animation_player.get_node(actor.animation_player.root_node))
	var root = AnimationNodeBlendTree.new()
	root.add_node("Action", machine)
	var running = AnimationNodeBlendSpace2D.new()
	running.sync = true
	for item in [["run", Vector2(0, 1)], ["backpedal", Vector2(0, -1)], ["strafe_left", Vector2(-1, 0)], ["strafe_right", Vector2(1, 0)]]:
		var direction_clip = AnimationNodeAnimation.new()
		direction_clip.animation = item[0]
		running.add_blend_point(direction_clip, item[1], -1, item[0])
	root.add_node("Running", running)
	root.add_node("RunningFull", running.duplicate(true))
	root.add_node("GaitRate", AnimationNodeTimeScale.new())
	root.add_node("GaitSeek", AnimationNodeTimeSeek.new())
	root.add_node("FullRate", AnimationNodeTimeScale.new())
	root.add_node("FullSeek", AnimationNodeTimeSeek.new())
	root.connect_node("GaitRate", 0, "Running")
	root.connect_node("GaitSeek", 0, "GaitRate")
	root.connect_node("FullRate", 0, "RunningFull")
	root.connect_node("FullSeek", 0, "FullRate")
	var movement = AnimationNodeBlend2.new()
	movement.sync = true
	movement.filter_enabled = true
	var run = actor.animation_player.get_animation("run")
	for track in run.get_track_count():
		var path = run.track_get_path(track)
		for bone in ["Hips", "LeftUpLeg", "LeftLeg", "LeftFoot", "RightUpLeg", "RightLeg", "RightFoot"]:
			if String(path).ends_with(":" + bone):
				movement.set_filter_path(path, true)
	root.add_node("Movement", movement)
	root.connect_node("Movement", 0, "Action")
	root.connect_node("Movement", 1, "GaitSeek")
	# Synchronized gait branches keep the full body and the combat legs in phase.
	# Blend trees cannot fan out a node into two different inputs.
	var locomotion = AnimationNodeBlend2.new()
	locomotion.sync = true
	root.add_node("Locomotion", locomotion)
	root.connect_node("Locomotion", 0, "Movement")
	root.connect_node("Locomotion", 1, "FullSeek")
	root.connect_node("output", 0, "Locomotion")
	actor.animation_tree.tree_root = root
	actor.animation_tree.active = true
	actor.playback = actor.animation_tree.get("parameters/Action/playback")
	actor.playback.start("idle")

func travel_pose(value: String) -> void:
	var from = actor.playback.get_current_node()
	var machine = actor.animation_tree.tree_root.get_node("Action") as AnimationNodeStateMachine
	if not from.is_empty() and from != value and not machine.has_transition(from, value):
		# Only allocate transitions that are actually used. Keep the same direct
		# crossfade rather than routing attacks through an intermediate idle.
		var transition = AnimationNodeStateMachineTransition.new()
		transition.xfade_time = 0.18 if value == "idle" else (0.12 if value == "run" else 0.08)
		transition.xfade_curve = actor.animation_easing
		machine.add_transition(from, value, transition)
	actor.playback.travel(value, true)

func start_pose_presentation() -> void:
	if actor.playback == null or not actor.animation_player.has_animation(actor.pose):
		return
	var length = actor.animation_player.get_animation(actor.pose).length
	var rate = 1.0 if actor.looping_pose(actor.pose) or actor.pose == "death" else length / maxf(0.01, actor.pose_duration)
	actor.animation_tree.set("parameters/Action/" + actor.pose + "/Rate/scale", rate)
	var elapsed = maxf(0, actor.pose_duration - actor.pose_time)
	if elapsed > 0.05 or actor.presentation_serial < 0 or actor.playback.get_current_node() == actor.pose or actor.pose == "death":
		actor.playback.start(actor.pose, true)
	else:
		actor.travel_pose(actor.pose)
	actor.animation_tree.advance(0)
	# Prime the target blend tree after a state-machine crossfade starts.
	actor.animation_tree.advance(0)
	if actor.pose_duration > actor.pose_time:
		actor.animation_tree.advance(actor.pose_duration - actor.pose_time)
	actor.presentation_serial = actor.pose_serial

func update_presentation(delta: float) -> void:
	if not actor.multiplayer.is_server():
		actor.pose_time = maxf(0, actor.pose_time - delta)
		actor.position = actor.position.lerp(actor.net_position, 1 - exp(-18.0 * delta))
	actor.update_motion_style(delta)
	if actor.guard_mesh:actor.guard_mesh.visible = actor.shield + actor.aux_shield > 0 and actor.alive()
	if actor.ring:actor.ring.visible = not actor.dormant and (actor.arena.local_target == actor.actor_id or (not actor.enemy and actor.actor_id == actor.multiplayer.get_unique_id()))
	if actor.playback:
		var desired = "death" if not actor.alive() else (actor.pose if actor.pose_time > 0 else ("run" if actor.velocity.length() > 0.1 else "idle"))
		var moving = actor.velocity.length() > 0.1 and actor.alive()
		var speed_ratio = actor.velocity.length() / actor.reference_move_speed()
		if moving:
			var local_motion = actor.visual.global_basis.inverse() * actor.velocity
			var direction = Vector2(local_motion.x, -local_motion.z).normalized()
			# Follow the rendered facing, so rotating into a diagonal doesn't turn
			# into a sideways slide. The angle is continuous across +/- PI.
			actor.gait_direction = direction
			if not actor.was_moving:
				actor.animation_tree.set("parameters/GaitSeek/seek_request", 0.0)
				actor.animation_tree.set("parameters/FullSeek/seek_request", 0.0)
				actor.gait_direction = direction
		var direction_length = maxf(0.001, actor.gait_direction.length())
		var normalized_direction = actor.gait_direction / direction_length
		var diagonal = maxf(1, absf(normalized_direction.x) + absf(normalized_direction.y))
		actor.animation_tree.set("parameters/Running/blend_position", normalized_direction / diagonal)
		actor.animation_tree.set("parameters/RunningFull/blend_position", normalized_direction / diagonal)
		actor.animation_tree.set("parameters/GaitRate/scale", maxf(0.1, speed_ratio * diagonal))
		actor.animation_tree.set("parameters/FullRate/scale", maxf(0.1, speed_ratio * diagonal))
		actor.animation_tree.set("parameters/Action/run/Rate/scale", maxf(0.1, speed_ratio * diagonal))
		if desired in ["dash", "steel_step", "charge"]:
			actor.animation_tree.set("parameters/Action/" + desired + "/Rate/scale", maxf(1, speed_ratio))
		actor.was_moving = moving
		var moving_action = actor.velocity.length() > 0.1 and actor.alive() and desired not in ["death", "spin", "blade_dance", "bladestorm", "dash", "charge", "steel_step"]
		actor.movement_blend = move_toward(actor.movement_blend, 1.0 if moving_action else 0.0, delta * 12)
		if not actor.alive():
			actor.movement_blend = 0
		actor.animation_tree.set("parameters/Movement/blend_amount", actor.movement_blend)
		actor.locomotion_blend = move_toward(actor.locomotion_blend, 1.0 if moving and desired == "run" else 0.0, delta * 16)
		if not actor.alive():actor.locomotion_blend = 0
		actor.animation_tree.set("parameters/Locomotion/blend_amount", actor.locomotion_blend)
		if actor.pose_time > 0 and actor.presentation_serial != actor.pose_serial:
			actor.start_pose_presentation()
		if actor.playback.get_current_node() != desired:
			actor.travel_pose(desired)
	elif actor.enemy:
		actor.visual.rotation.z = lerpf(actor.visual.rotation.z, 1.45 if not actor.alive() else 0, minf(1, delta * 3))

func update_motion_style(delta: float) -> void:
	var old_yaw = actor.visual.rotation.y
	var in_action = actor.pose_time > 0 and actor.pose not in ["idle", "run"]
	# Physics and snapshots use facing_yaw immediately. Only the artwork turns.
	actor.visual.rotation.y = lerp_angle(old_yaw, actor.facing_yaw, 1 - exp(-(34.0 if in_action else 18.0) * delta))
	if actor.motion_lean == null:return
	var target_lean = Vector2.ZERO
	if actor.alive() and not in_action and delta > 0:
		var motion = actor.visual.global_basis.inverse() * actor.velocity
		var change = actor.visual.global_basis.inverse() * (actor.velocity - actor.previous_visual_velocity)
		var turning = angle_difference(old_yaw, actor.visual.rotation.y) / maxf(delta, 0.001)
		target_lean.x = clampf(-motion.z * 0.007 - change.z * 0.010, -0.055, 0.055)
		target_lean.y = clampf(turning * actor.velocity.length() * 0.003 + change.x * 0.008, -0.055, 0.055)
	actor.motion_lean.lean = actor.motion_lean.lean.lerp(target_lean, 1 - exp(-11.0 * delta))
	actor.previous_visual_velocity = actor.velocity
