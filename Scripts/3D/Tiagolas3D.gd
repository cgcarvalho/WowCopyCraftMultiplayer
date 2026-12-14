class_name Tiagolas3D
extends CharacterBody3D

const MODEL = preload("res://Art3D/Tiagolas/Tiagolas.glb")
const MOVES = preload("res://Scripts/Skills/DualWarriorAbility.gd").MOVES
const SKILLS = ["twin_cross", "steel_step", "blade_guard", "blade_dance"]
const SPEED = 3.0
const MELEE = 1.55
var hero_id = "Tiagolas"
var skin_id = SkinCatalog3D.ORIGINAL
var build: Dictionary = {}
var kit: RefCounted
var aux_shield = 0
var aux_time = 0.0
var dash_damage = 10
var dash_gain = 10
var total_healing = 0
var arena: Node3D
var actor_id = 1
var enemy = false
var enemy_kind = "boss"
var dormant = false
var hp = 140
var max_hp = 140
var fury = 0
var cadence = 0
var cadence_time = 0.0
var shield = 0
var guard_time = 0.0
var riposte = false
var cooldowns: Dictionary = {}
var move_input = Vector2.ZERO
var target_id = -1
var auto_attack = false
var attack_time = 0.0
var pending: Array[Dictionary] = []
var dash_time = 0.0
var dash_target = 0
var dance_time = 0.0
var dance_tick = 0.0
var pose = "idle"
var pose_time = 0.0
var pose_duration = 0.0
var pose_serial = 0
var presentation_serial = -1
var movement_blend = 0.0
var gait_direction = Vector2(0, 1)
var was_moving = false
var facing_yaw = 0.0
var locomotion_blend = 0.0
var previous_visual_velocity = Vector3.ZERO
var motion_lean: SkeletonModifier3D
var action_target = 0
var action_point = Vector3(INF, INF, INF)
var skeleton: Skeleton3D
var total_damage = 0
var total_absorbed = 0
var visual: Node3D
var animation_player: AnimationPlayer
var animation_tree: AnimationTree
var playback: AnimationNodeStateMachinePlayback
var ring: MeshInstance3D
var guard_mesh: MeshInstance3D
var nameplate: Node3D
var net_position = Vector3.ZERO
var net_yaw = 0.0

func _ready() -> void:
	collision_layer = 4 if enemy else 2
	collision_mask = 1
	var shape = CollisionShape3D.new()
	var capsule = CapsuleShape3D.new()
	var model_height = HeroCatalog3D.model_height(model_key())
	capsule.radius = .5 if enemy and enemy_kind == "boss" else .3
	capsule.height = model_height
	shape.shape = capsule
	shape.position.y = model_height * 0.5
	add_child(shape)
	visual = Node3D.new()
	add_child(visual)
	replace_model()
	ring = torus(0.48 if not enemy else 0.7, Color("eecc83"))
	ring.position.y = 0.035
	add_child(ring)
	guard_mesh = MeshInstance3D.new()
	var sphere = SphereMesh.new()
	sphere.radius = 0.85
	sphere.height = model_height + 0.1
	guard_mesh.mesh = sphere
	var material = StandardMaterial3D.new()
	material.albedo_color = Color(0.35, 0.75, 1.0, 0.14)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	guard_mesh.material_override = material
	guard_mesh.position.y = model_height * 0.5
	add_child(guard_mesh)
	nameplate = preload("res://Scripts/3D/ActorNameplate3D.gd").new()
	nameplate.actor = self
	nameplate.position.y = model_height + 0.35
	add_child(nameplate)
	if not enemy:
		if hero_id != "Tiagolas" or not build.is_empty():
			var kit_script = specialization_script() if not build.is_empty() else ("GandalfaloKit3D" if hero_id == "Gandalfalo" else "ClassKit3D")
			kit = load("res://Scripts/3D/%s.gd" % kit_script).new(self)
			var presentation = load("res://Scripts/3D/ClassPresentation3D.gd").new()
			add_child(presentation)
		add_child(load("res://Scripts/3D/CombatPresentation3D.gd").new())
		add_child(load("res://Scripts/3D/SpecializationPresentation3D.gd").new())
	elif enemy_kind == "boss":
		add_child(load("res://Scripts/3D/JeffersonPresentation3D.gd").new())
	else:
		add_child(load("res://Scripts/3D/CombatPresentation3D.gd").new())
	net_position = position
	net_yaw = visual.rotation.y
	update_presentation(0)
	set_dormant(dormant)
	if not build.is_empty():max_hp=int(kit.data().hp);hp=max_hp;fury=int(kit.data().start)

func replace_model() -> void:
	if is_instance_valid(animation_tree):
		animation_tree.active = false
	for child in visual.get_children():
		visual.remove_child(child)
		child.queue_free()
	skeleton = null
	animation_player = null
	animation_tree = null
	playback = null
	motion_lean = null
	presentation_serial = -1
	var model = HeroCatalog3D.instantiate_model(model_key(), skin_id if not enemy else "original")
	visual.add_child(model)
	var skeletons = model.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		skeleton = skeletons[0]
	var players = model.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		animation_player = players[0]
		install_build_animations()
		setup_animation_tree()
	if skeleton:
		motion_lean = preload("res://Scripts/3D/MotionLean3D.gd").new()
		motion_lean.actor = self
		skeleton.add_child(motion_lean)
	if is_instance_valid(guard_mesh):
		update_presentation(0)

func set_skin(id: String) -> bool:
	if enemy or not SkinCatalog3D.available(hero_id, id):
		return false
	if skin_id == id:
		return true
	skin_id = id
	if is_instance_valid(visual):
		replace_model()
	return true

func set_build(value: Dictionary) -> bool:
	if enemy or not TalentTree3D.valid(hero_id,value):return false
	if build==value:return true
	build=value.duplicate(true)
	if not build.is_empty():
		kit=load("res://Scripts/3D/%s.gd" % specialization_script()).new(self)
		max_hp=int(kit.data().hp)
		if not get_children().any(func(child):return child.get_script()==preload("res://Scripts/3D/ClassPresentation3D.gd")):
			add_child(preload("res://Scripts/3D/ClassPresentation3D.gd").new())
	else:
		kit=null if hero_id=="Tiagolas" else load("res://Scripts/3D/%s.gd" % ("GandalfaloKit3D" if hero_id=="Gandalfalo" else "ClassKit3D")).new(self)
		max_hp=int(HeroCatalog3D.HEROES[hero_id].hp)
	install_build_animations()
	if animation_tree!=null:
		animation_tree.active=false;animation_tree.get_parent().remove_child(animation_tree);animation_tree.queue_free()
	setup_animation_tree()
	reset_combat()
	return true

func specialization_script() -> String:
	if hero_id=="Aurora":return "AuroraKit3D"
	if hero_id=="Charger":return "ChargerKit3D"
	if hero_id=="Lulu":return "LuluKit3D"
	return "SpecializationKit3D"

func ability(id: String) -> Dictionary:
	return kit.ability(id) if kit!=null and kit.has_method("ability") else HeroCatalog3D.ability(id)

func install_build_animations() -> void:
	if build.is_empty() or animation_player==null:return
	var library=animation_player.get_animation_library("").duplicate(true) as AnimationLibrary
	animation_player.remove_animation_library("");animation_player.add_animation_library("",library)
	for id in TalentTree3D.skills(build):
		var source=HeroCatalog3D.ability(id).get("animation",id)
		if not library.has_animation(id) and library.has_animation(source):library.add_animation(id,library.get_animation(source).duplicate())
		if float(HeroCatalog3D.ability(id).cast)>0 and not library.has_animation("prepare_"+id):
			var prepare="prepare_"+source if library.has_animation("prepare_"+source) else "cast"
			library.add_animation("prepare_"+id,library.get_animation(prepare).duplicate())

func model_key() -> String:
	return ("BronzeGladiator" if enemy_kind == "gladiator" else "Jefferson") if enemy else hero_id

func reference_move_speed() -> float:
	return 1.35 if enemy and enemy_kind == "boss" else SPEED

func set_dormant(value: bool) -> void:
	dormant = value
	collision_layer = 0 if dormant else (4 if enemy else 2)
	if visual:visual.visible = not dormant
	if nameplate:nameplate.visible = not dormant

func setup_animation_tree() -> void:
	var machine = AnimationNodeStateMachine.new()
	var easing = Curve.new()
	easing.add_point(Vector2.ZERO, 0, 0)
	easing.add_point(Vector2.ONE, 0, 0)
	var available: Array = []
	for clip in animation_player.get_animation_list():
		if clip == "RESET":
			continue
		available.append(clip)
		var animation = animation_player.get_animation(clip)
		animation.loop_mode = Animation.LOOP_LINEAR if looping_pose(clip) else Animation.LOOP_NONE
		var node = AnimationNodeAnimation.new()
		node.animation = clip
		var state = AnimationNodeBlendTree.new()
		state.add_node("Clip", node)
		state.add_node("Rate", AnimationNodeTimeScale.new())
		state.connect_node("Rate", 0, "Clip")
		state.connect_node("output", 0, "Rate")
		machine.add_node(clip, state)
	for from in available:
		for to in available:
			if from == to:
				continue
			var transition = AnimationNodeStateMachineTransition.new()
			transition.xfade_time = 0.18 if to == "idle" else (0.12 if to == "run" else 0.06)
			transition.xfade_curve = easing
			machine.add_transition(from, to, transition)
	animation_tree = AnimationTree.new()
	animation_player.get_parent().add_child(animation_tree)
	animation_tree.anim_player = animation_tree.get_path_to(animation_player)
	animation_tree.root_node = animation_tree.get_path_to(animation_player.get_node(animation_player.root_node))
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
	var run = animation_player.get_animation("run")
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
	animation_tree.tree_root = root
	animation_tree.active = true
	playback = animation_tree.get("parameters/Action/playback")
	playback.start("idle")

func looping_pose(value: String) -> bool:
	return value in ["idle", "run", "backpedal", "strafe_left", "strafe_right", "dash", "spin", "steel_step", "charge", "blade_dance", "bladestorm", "fury_storm","duel_blades","blood_dance"]

func weapon_position(left: bool = false) -> Vector3:
	if skeleton:
		var bone = skeleton.find_bone("WeaponL" if left else "WeaponR")
		if bone >= 0:
			return skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
	return global_position + Vector3.UP * effect_height()

func set_facing(yaw: float, immediate: bool = false) -> void:
	facing_yaw = yaw
	if immediate and visual:
		visual.rotation.y = yaw

func face_action(chosen: int, point: Vector3 = Vector3(INF, INF, INF)) -> void:
	action_target = chosen
	action_point = point
	var target = arena.actors.get(chosen)
	var destination: Vector3 = target.position if target != null else point
	if destination.is_finite() and position.distance_squared_to(destination) > 0.001:
		var aim = position.direction_to(destination)
		set_facing(atan2(-aim.x, -aim.z))

func play_action(value: String, duration: float = -1) -> void:
	var length = 0.72
	if animation_player and animation_player.has_animation(value):
		length = animation_player.get_animation(value).length
	play_pose(value, length if duration < 0 else duration)

func start_pose_presentation() -> void:
	if playback == null or not animation_player.has_animation(pose):
		return
	var length = animation_player.get_animation(pose).length
	var rate = 1.0 if looping_pose(pose) or pose == "death" else length / maxf(0.01, pose_duration)
	animation_tree.set("parameters/Action/" + pose + "/Rate/scale", rate)
	var elapsed = maxf(0, pose_duration - pose_time)
	if elapsed > 0.05 or presentation_serial < 0 or playback.get_current_node() == pose or pose == "death":
		playback.start(pose, true)
	else:
		playback.travel(pose, true)
	animation_tree.advance(0)
	# Prime the target blend tree after a state-machine crossfade starts.
	animation_tree.advance(0)
	if pose_duration > pose_time:
		animation_tree.advance(pose_duration - pose_time)
	presentation_serial = pose_serial

func effect_height() -> float:
	return HeroCatalog3D.model_height(model_key()) * 0.56

static func torus(radius: float, color: Color) -> MeshInstance3D:
	var instance = MeshInstance3D.new()
	var mesh = TorusMesh.new()
	mesh.inner_radius = radius - 0.025
	mesh.outer_radius = radius + 0.025
	mesh.rings = 32
	mesh.ring_segments = 8
	instance.mesh = mesh
	var material = StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.emission_enabled = true
	material.emission = color
	instance.material_override = material
	return instance

func reset_combat() -> void:
	set_dormant(false)
	hp = max_hp
	fury = int(kit.data().start if not build.is_empty() and kit else HeroCatalog3D.HEROES[hero_id].start)
	aux_shield = 0
	aux_time = 0
	dash_damage = 10
	dash_gain = 10
	total_healing = 0
	if kit:
		kit.reset()
	cadence = 0
	cadence_time = 0
	shield = 0
	guard_time = 0
	riposte = false
	cooldowns.clear()
	pending.clear()
	dash_time = 0
	dance_time = 0
	dance_tick = 0
	attack_time = 0
	move_input = Vector2.ZERO
	velocity = Vector3.ZERO
	was_moving = false
	movement_blend = 0
	locomotion_blend = 0
	previous_visual_velocity = Vector3.ZERO
	if motion_lean:motion_lean.lean = Vector2.ZERO
	set_facing(facing_yaw, true)
	gait_direction = Vector2(0, 1)
	if animation_tree:
		animation_tree.set("parameters/Movement/blend_amount", 0.0)
		animation_tree.set("parameters/Locomotion/blend_amount", 0.0)
		animation_tree.set("parameters/GaitSeek/seek_request", 0.0)
		animation_tree.set("parameters/FullSeek/seek_request", 0.0)
	auto_attack = false
	pose = "idle"
	pose_time = 0
	pose_duration = 0
	pose_serial += 1
	presentation_serial = -1
	action_target = 0
	action_point = Vector3(INF, INF, INF)
	total_damage = 0
	total_absorbed = 0
	if playback:
		playback.start("idle", true)

func alive() -> bool:
	return hp > 0 and not dormant

func play_pose(value: String, duration: float) -> void:
	pose = value
	pose_time = duration
	pose_duration = duration
	pose_serial += 1
	start_pose_presentation()

func server_tick(delta: float) -> void:
	pose_time = maxf(0, pose_time - delta)
	if not alive():
		pending.clear()
		dance_time = 0
		dash_time = 0
		return
	attack_time = maxf(0, attack_time - delta)
	cadence_time = maxf(0, cadence_time - delta)
	if cadence_time == 0:
		cadence = 0
	guard_time = maxf(0, guard_time - delta)
	if guard_time == 0:
		shield = 0
		riposte = false
	for key in cooldowns:
		cooldowns[key] = maxf(0, float(cooldowns[key]) - delta)
	if aux_time > 0:
		aux_time = maxf(0, aux_time - delta)
		if aux_time == 0:
			aux_shield = 0
	if enemy:
		return
	if kit:
		kit.tick(delta)
	var direction = Vector3(move_input.x, 0, move_input.y)
	if dash_time > 0:
		dash_time = maxf(0, dash_time - delta)
		var target = arena.actors.get(dash_target)
		if target == null or not target.alive():
			dash_time = 0
		else:
			var distance = position.distance_to(target.position)
			if distance <= 1.1:
				if arena.hit(self, target, dash_damage):
					gain_fury(dash_gain)
					if kit!=null and kit.has_method("on_dash_hit"):kit.on_dash_hit(target)
				dash_time = 0
			else:
				direction = position.direction_to(target.position) * 3.0
	velocity = direction * SPEED
	move_and_slide()
	position.x = clampf(position.x, -10.5, 10.5)
	position.z = clampf(position.z, -7.5, 7.5)
	position.y = 0
	if kit!=null and kit.has_method("after_movement"):kit.after_movement()
	if pose_time > 0 and (arena.actors.has(action_target) or action_point.is_finite()):
		face_action(action_target, action_point)
	elif direction.length_squared() > 0.01:
		set_facing(atan2(-direction.x, -direction.z))
	else:
		var target = arena.actors.get(target_id)
		if target != null and target.alive():
			var aim = position.direction_to(target.position)
			set_facing(atan2(-aim.x, -aim.z))
	for index in range(pending.size() - 1, -1, -1):
		pending[index].time -= delta
		if pending[index].time > 0:
			continue
		var hit_data = pending[index]
		pending.remove_at(index)
		var target = arena.actors.get(hit_data.target)
		if target != null and target.alive() and position.distance_to(target.position) <= MELEE:
			if arena.hit(self, target, int(hit_data.damage)):
				gain_fury(int(hit_data.fury))
				if hit_data.get("offhand", false):
					cadence = mini(3, cadence + 1)
					cadence_time = 4
	if dance_time > 0:
		var elapsed = minf(delta, dance_time)
		dance_time = maxf(0, dance_time - delta)
		dance_tick -= elapsed
		while dance_tick <= 0.00001:
			for target in arena.enemies_near(self, 1.5):
				arena.hit(self, target, 6)
			dance_tick += 0.5
	if auto_attack and attack_time <= 0 and dash_time <= 0 and dance_time <= 0:
		basic_attack()

func basic_attack() -> bool:
	if kit:
		return kit.basic_attack()
	var target = arena.actors.get(target_id)
	if target == null or not target.alive() or not target.enemy or position.distance_to(target.position) > MELEE or attack_time > 0:
		return false
	attack_time = 1.0
	face_action(target_id)
	play_action("attack", 0.72)
	pending.append({"time": 0.12, "target": target_id, "damage": 5, "fury": 5})
	pending.append({"time": 0.30, "target": target_id, "damage": 5, "fury": 5, "offhand": true})
	return true

func cast(skill_id: String, chosen_target: int, aim: Vector3 = Vector3(INF, INF, INF)) -> String:
	if kit:
		return kit.cast(skill_id, chosen_target, aim)
	if not alive() or not MOVES.has(skill_id) or enemy:
		return "Habilidade indisponível"
	if dash_time > 0 or dance_time > 0:
		return "Aguarde a habilidade atual"
	var skill: Dictionary = MOVES[skill_id]
	if float(cooldowns.get(skill_id, 0)) > 0:
		return "Em recarga"
	if fury < int(skill.mana):
		return "Fúria insuficiente"
	var target = arena.actors.get(chosen_target)
	if skill.mode == "ENEMY":
		if target == null or not target.alive() or not target.enemy:
			return "Selecione um inimigo"
		if position.distance_to(target.position) > float(skill.range) * 0.01:
			return "Fora de alcance"
	fury -= int(skill.mana)
	cooldowns[skill_id] = float(skill.cd)
	face_action(chosen_target, aim)
	match skill_id:
		"twin_cross":
			var stacks = cadence
			if arena.hit(self, target, 18 + stacks * 4):
				cadence = 0
				cadence_time = 0
				gain_fury(10)
			play_action(skill_id)
		"steel_step":
			dash_target = chosen_target
			dash_time = 0.8
			play_action(skill_id, 0.8)
		"blade_guard":
			shield = 24
			guard_time = 3.0
			riposte = true
			play_action(skill_id)
		"blade_dance":
			dance_time = 4.0
			dance_tick = 0.5
			play_action(skill_id, 4.0)
	arena.effect(skill_id, actor_id, chosen_target, aim)
	return ""

func gain_fury(amount: int) -> void:
	fury = clampi(fury + amount, 0, int(HeroCatalog3D.HEROES[hero_id].cap))

func receive_damage(amount: int, transferred: bool = false) -> int:
	if not alive():
		return 0
	var support_absorbed = mini(aux_shield, amount)
	aux_shield -= support_absorbed
	var guard_absorbed = mini(shield, amount - support_absorbed)
	shield -= guard_absorbed
	var absorbed = support_absorbed + guard_absorbed
	if kit!=null and kit.has_method("on_absorb"):kit.on_absorb(guard_absorbed)
	total_absorbed += absorbed
	var health_damage = mini(hp, amount - absorbed)
	hp -= health_damage
	if kit!=null and kit.has_method("on_damage_received"):
		kit.on_damage_received(health_damage,guard_absorbed,transferred)
	if hp <= 0:
		pending.clear()
		dance_time = 0
		dash_time = 0
		shield = 0
		aux_shield = 0
		riposte = false
		if kit:
			kit.reset()
		play_pose("death", 100000)
	elif guard_absorbed > 0 and riposte and guard_time > 0:
		riposte = false
		gain_fury(12)
		var targets = arena.enemies_near(self, 1.8)
		if not targets.is_empty():
			arena.hit(self, targets[0], 8)
	elif pose_time <= 0:
		play_pose("hit", 0.28)
	return health_damage + absorbed

func configure_hero(id: String) -> void:
	hero_id = id if HeroCatalog3D.HEROES.has(id) else "Tiagolas"
	max_hp = int(HeroCatalog3D.HEROES[hero_id].hp)
	hp = max_hp
	fury = int(HeroCatalog3D.HEROES[hero_id].start)

func skill_ids() -> Array:
	if not build.is_empty():return TalentTree3D.skills(build)
	return HeroCatalog3D.HEROES[hero_id].skills

func passive_status() -> String:
	return kit.passive_status() if kit else "Cadência %d/3" % cadence

func receive_heal(amount: int) -> int:
	if not alive():
		return 0
	var actual = mini(amount, max_hp - hp)
	hp += actual
	return actual

func protect(amount: int, duration: float = -1) -> void:
	aux_shield += amount
	aux_time = maxf(aux_time, duration) if aux_time >= 0 else -1
	if duration < 0:
		aux_time = -1

func snapshot() -> Dictionary:
	return {"id": actor_id, "hero": hero_id, "skin": skin_id, "build": build.duplicate(true), "enemy_kind": enemy_kind, "dormant": dormant, "kit": kit.pack() if kit else {}, "aux": aux_shield, "aux_time": aux_time, "healing": total_healing, "enemy": enemy, "p": position, "yaw": facing_yaw,
		"hp": hp, "max_hp": max_hp, "fury": fury, "cadence": cadence, "cadence_time": cadence_time,
		"shield": shield, "guard_time": guard_time, "cd": cooldowns.duplicate(), "pose": pose,
		"pose_time": pose_time, "pose_duration": pose_duration, "pose_serial": pose_serial, "dance": dance_time, "damage": total_damage, "absorbed": total_absorbed,
		"moving": velocity.length() > 0.1, "v": velocity, "target": target_id}

func apply_snapshot(data: Dictionary, immediate: bool = false) -> void:
	if data.get("build",{})!=build:set_build(data.get("build",{}))
	var remote_skin = data.get("skin", SkinCatalog3D.ORIGINAL)
	set_skin(SkinCatalog3D.normalize(hero_id, remote_skin if remote_skin is String else SkinCatalog3D.ORIGINAL))
	set_dormant(data.get("dormant", false))
	aux_shield = data.get("aux", 0)
	aux_time = data.get("aux_time", 0)
	total_healing = data.get("healing", 0)
	if kit:
		kit.unpack(data.get("kit", {}))
	net_position = data.p
	net_yaw = data.yaw
	facing_yaw = net_yaw
	if immediate:
		position = net_position
		set_facing(net_yaw, true)
	hp = data.hp
	max_hp = data.max_hp
	fury = data.fury
	cadence = data.cadence
	cadence_time = data.cadence_time
	shield = data.shield
	guard_time = data.guard_time
	cooldowns = data.cd
	pose = data.pose
	pose_time = data.pose_time
	pose_duration = data.get("pose_duration", pose_time)
	pose_serial = data.get("pose_serial", 0)
	dance_time = data.dance
	total_damage = data.damage
	total_absorbed = data.absorbed
	velocity = data.get("v", Vector3.FORWARD * reference_move_speed() if data.moving else Vector3.ZERO)
	target_id = data.target

func update_presentation(delta: float) -> void:
	if not multiplayer.is_server():
		pose_time = maxf(0, pose_time - delta)
		position = position.lerp(net_position, 1 - exp(-18.0 * delta))
	update_motion_style(delta)
	guard_mesh.visible = shield + aux_shield > 0 and alive()
	ring.visible = not dormant and (arena.local_target == actor_id or (not enemy and actor_id == multiplayer.get_unique_id()))
	if playback:
		var desired = "death" if not alive() else (pose if pose_time > 0 else ("run" if velocity.length() > 0.1 else "idle"))
		var moving = velocity.length() > 0.1 and alive()
		var speed_ratio = velocity.length() / reference_move_speed()
		if moving:
			var local_motion = visual.global_basis.inverse() * velocity
			var direction = Vector2(local_motion.x, -local_motion.z).normalized()
			# Follow the rendered facing, so rotating into a diagonal doesn't turn
			# into a sideways slide. The angle is continuous across +/- PI.
			gait_direction = direction
			if not was_moving:
				animation_tree.set("parameters/GaitSeek/seek_request", 0.0)
				animation_tree.set("parameters/FullSeek/seek_request", 0.0)
				gait_direction = direction
		var direction_length = maxf(0.001, gait_direction.length())
		var normalized_direction = gait_direction / direction_length
		var diagonal = maxf(1, absf(normalized_direction.x) + absf(normalized_direction.y))
		animation_tree.set("parameters/Running/blend_position", normalized_direction / diagonal)
		animation_tree.set("parameters/RunningFull/blend_position", normalized_direction / diagonal)
		animation_tree.set("parameters/GaitRate/scale", maxf(0.1, speed_ratio * diagonal))
		animation_tree.set("parameters/FullRate/scale", maxf(0.1, speed_ratio * diagonal))
		animation_tree.set("parameters/Action/run/Rate/scale", maxf(0.1, speed_ratio * diagonal))
		if desired in ["dash", "steel_step", "charge"]:
			animation_tree.set("parameters/Action/" + desired + "/Rate/scale", maxf(1, speed_ratio))
		was_moving = moving
		var moving_action = velocity.length() > 0.1 and alive() and desired not in ["death", "spin", "blade_dance", "bladestorm", "dash", "charge", "steel_step"]
		movement_blend = move_toward(movement_blend, 1.0 if moving_action else 0.0, delta * 12)
		if not alive():
			movement_blend = 0
		animation_tree.set("parameters/Movement/blend_amount", movement_blend)
		locomotion_blend = move_toward(locomotion_blend, 1.0 if moving and desired == "run" else 0.0, delta * 16)
		if not alive():locomotion_blend = 0
		animation_tree.set("parameters/Locomotion/blend_amount", locomotion_blend)
		if pose_time > 0 and presentation_serial != pose_serial:
			start_pose_presentation()
		if playback.get_current_node() != desired:
			playback.travel(desired)
	elif enemy:
		visual.rotation.z = lerpf(visual.rotation.z, 1.45 if not alive() else 0, minf(1, delta * 3))

func update_motion_style(delta: float) -> void:
	var old_yaw = visual.rotation.y
	var in_action = pose_time > 0 and pose not in ["idle", "run"]
	# Physics and snapshots use facing_yaw immediately. Only the artwork turns.
	visual.rotation.y = lerp_angle(old_yaw, facing_yaw, 1 - exp(-(34.0 if in_action else 18.0) * delta))
	if motion_lean == null:return
	var target_lean = Vector2.ZERO
	if alive() and not in_action and delta > 0:
		var motion = visual.global_basis.inverse() * velocity
		var change = visual.global_basis.inverse() * (velocity - previous_visual_velocity)
		var turning = angle_difference(old_yaw, visual.rotation.y) / maxf(delta, 0.001)
		target_lean.x = clampf(-motion.z * 0.007 - change.z * 0.010, -0.055, 0.055)
		target_lean.y = clampf(turning * velocity.length() * 0.003 + change.x * 0.008, -0.055, 0.055)
	motion_lean.lean = motion_lean.lean.lerp(target_lean, 1 - exp(-11.0 * delta))
	previous_visual_velocity = velocity
