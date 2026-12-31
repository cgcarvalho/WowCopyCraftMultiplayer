class_name CombatActor3D
extends CharacterBody3D

const MOVES = preload("res://Scripts/Data/AbilityDefinitions.gd").MOVES
const SKILLS = ["twin_cross", "steel_step", "blade_guard", "blade_dance"]
const SPEED = 3.0
const MELEE = 1.55
var hero_id = HeroCatalog3D.DEFAULT_HERO
var skin_id = SkinCatalog3D.ORIGINAL
var build: Dictionary = {}
var kit: RefCounted
var aux_shield = 0
var aux_time = 0.0
var slow_time = 0.0
var slow_factor = 1.0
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
var base_animation_library: AnimationLibrary
var animation_easing: Curve
var animation_tree: AnimationTree
var playback: AnimationNodeStateMachinePlayback
var ring: MeshInstance3D
var guard_mesh: MeshInstance3D
var nameplate: Node3D
var net_position = Vector3.ZERO
var net_yaw = 0.0

var actor_controller = preload("res://Scripts/3D/ActorAnimation3D.gd").new(self)
var barriers = preload("res://Scripts/3D/SupportBarriers3D.gd").new(self)

func _ready() -> void:
	collision_layer = 4 if enemy else 2
	collision_mask = 1
	var shape = CollisionShape3D.new()
	var capsule = CapsuleShape3D.new()
	var model_height = HeroCatalog3D.model_height(model_key())
	capsule.radius = .5 if is_boss() else .3
	capsule.height = model_height
	shape.shape = capsule
	shape.position.y = model_height * 0.5
	add_child(shape)
	visual = Node3D.new()
	add_child(visual)
	replace_model()
	if arena.presentation_enabled:
		if DisplayServer.get_name()!="headless": preload("res://Scripts/3D/CharacterFinish3D.gd").shadow(self)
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
		add_presentation("ActorStatusVFX3D")
	if not enemy:
		if hero_id != "Tiagolas" or not build.is_empty():
			var kit_script = specialization_script() if not build.is_empty() or hero_id in ["Samira","Rafaelton"] else ("GandalfaloKit3D" if hero_id == "Gandalfalo" else "ClassKit3D")
			kit = load("res://Scripts/3D/%s.gd" % kit_script).new(self)
			add_presentation("ClassPresentation3D")
		add_presentation("CombatPresentation3D")
		add_presentation("SpecializationPresentation3D")
		if hero_id in ["Samira","Rafaelton"]:add_presentation("FrontierPresentation3D")
	elif enemy_kind == "boss":
		add_presentation("JeffersonPresentation3D")
	else:
		add_presentation("CombatPresentation3D")
	net_position = position
	net_yaw = visual.rotation.y
	update_presentation(0)
	set_dormant(dormant)
	if not build.is_empty():max_hp=int(kit.data().hp);hp=max_hp;fury=int(kit.data().start)

func add_presentation(script_name: String) -> void:
	if arena.presentation_enabled:add_child(load("res://Scripts/3D/%s.gd" % script_name).new())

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
	var model = HeroCatalog3D.instantiate_model(model_key(), skin_id if not enemy else "original",arena.presentation_enabled)
	visual.add_child(model)
	var skeletons = model.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		skeleton = skeletons[0]
	var players = model.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		animation_player = players[0]
		base_animation_library = animation_player.get_animation_library("")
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
		if arena.presentation_enabled and not get_children().any(func(child):return child.get_script()==preload("res://Scripts/3D/ClassPresentation3D.gd")):
			add_child(preload("res://Scripts/3D/ClassPresentation3D.gd").new())
	else:
		kit=null if hero_id=="Tiagolas" else load("res://Scripts/3D/%s.gd" % (specialization_script() if hero_id in ["Samira","Rafaelton"] else ("GandalfaloKit3D" if hero_id=="Gandalfalo" else "ClassKit3D"))).new(self)
		max_hp=int(HeroCatalog3D.HEROES[hero_id].hp)
	install_build_animations()
	if animation_tree!=null:
		animation_tree.active=false;animation_tree.get_parent().remove_child(animation_tree);animation_tree.queue_free()
	setup_animation_tree()
	reset_combat()
	return true

func specialization_script() -> String:
	if hero_id=="Samira":return "SamiraKit3D"
	if hero_id=="Rafaelton":return "RafaeltonKit3D"
	if hero_id=="Aurora":return "AuroraKit3D"
	if hero_id=="Charger":return "ChargerKit3D"
	if hero_id=="Lulu":return "LuluKit3D"
	return "SpecializationKit3D"

func ability(id: String) -> Dictionary:
	return kit.ability(id) if kit!=null and kit.has_method("ability") else HeroCatalog3D.ability(id)

func install_build_animations() -> void:
	actor_controller.install_build_animations()

func model_key() -> String:
	if not enemy: return hero_id
	return "BronzeGladiator" if enemy_kind == "gladiator" else BossCatalog3D.definition(enemy_kind).model

func is_boss() -> bool:
	return enemy and actor_id == -1

func reference_move_speed() -> float:
	return 1.35 if is_boss() else SPEED

func support_movement_multiplier() -> float:
	var reduction=1.0;var bonus=1.0
	for ally in arena.living_players():
		if ally.kit!=null and ally.kit.has_method("movement_multiplier"):
			var factor=float(ally.kit.movement_multiplier(self));reduction=minf(reduction,factor);bonus=maxf(bonus,factor)
	return reduction*bonus

func support_attack_interval() -> float:
	var factor=1.0
	for ally in arena.living_players():
		if ally!=self and ally.kit!=null and ally.kit.has_method("attack_speed_multiplier"):factor=minf(factor,ally.kit.attack_speed_multiplier(self))
	return factor

func set_dormant(value: bool) -> void:
	dormant = value
	collision_layer = 0 if dormant else (4 if enemy else 2)
	if visual:visual.visible = not dormant
	if nameplate:nameplate.visible = not dormant

func setup_animation_tree() -> void:
	actor_controller.setup_animation_tree()

func travel_pose(value: String) -> void:
	actor_controller.travel_pose(value)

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
	actor_controller.start_pose_presentation()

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
	barriers.clear()
	for recipient in arena.actors.values():recipient.barriers.remove_source(actor_id)
	hp = max_hp
	fury = int(kit.data().start if not build.is_empty() and kit else HeroCatalog3D.HEROES[hero_id].start)
	aux_shield = 0
	aux_time = 0
	slow_time=0;slow_factor=1.0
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
	slow_time=maxf(0,slow_time-delta)
	if slow_time==0:slow_factor=1.0
	cadence_time = maxf(0, cadence_time - delta)
	if cadence_time == 0:
		cadence = 0
	guard_time = maxf(0, guard_time - delta)
	if guard_time == 0:
		shield = 0
		riposte = false
	for key in cooldowns:
		cooldowns[key] = maxf(0, float(cooldowns[key]) - delta)
	barriers.tick(delta)
	if aux_time > 0:
		aux_time = maxf(0, aux_time - delta)
		if aux_time == 0:
			aux_shield = barriers.total()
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
	velocity = direction * SPEED * support_movement_multiplier()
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
	barriers.absorb(support_absorbed)
	var guard_absorbed = mini(shield, amount - support_absorbed)
	shield -= guard_absorbed
	var absorbed = support_absorbed + guard_absorbed
	if absorbed>0:arena.effect("shield_absorb",actor_id,actor_id)
	if kit!=null and kit.has_method("on_absorb"):kit.on_absorb(guard_absorbed)
	total_absorbed += absorbed
	var health_damage = mini(hp, amount - absorbed)
	hp -= health_damage
	if kit!=null and kit.has_method("on_damage_received"):
		kit.on_damage_received(health_damage,guard_absorbed,transferred)
	if hp <= 0:
		barriers.clear()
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
	hero_id = id if HeroCatalog3D.HEROES.has(id) else HeroCatalog3D.DEFAULT_HERO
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

func apply_slow(fraction: float,duration: float) -> void:
	if not enemy or actor_id>-100:return
	slow_factor=minf(slow_factor,1.0-clampf(fraction,0,.75));slow_time=maxf(slow_time,duration)

func snapshot(include_definition: bool = true) -> Dictionary:
	var state = {"id": actor_id, "dormant": dormant, "kit": kit.pack() if kit else {}, "aux": aux_shield, "aux_time": aux_time, "healing": total_healing, "p": position, "yaw": facing_yaw,
		"hp": hp, "max_hp": max_hp, "fury": fury, "cadence": cadence, "cadence_time": cadence_time,
		"shield": shield, "guard_time": guard_time, "cd": cooldowns.duplicate(), "pose": pose,
		"pose_time": pose_time, "pose_duration": pose_duration, "pose_serial": pose_serial, "dance": dance_time, "damage": total_damage, "absorbed": total_absorbed,
		"moving": velocity.length() > 0.1, "v": velocity, "target": target_id}
	if include_definition:state.merge({"hero":hero_id,"skin":skin_id,"build":build.duplicate(true),"enemy_kind":enemy_kind,"enemy":enemy})
	return state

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
	actor_controller.update_presentation(delta)

func update_motion_style(delta: float) -> void:
	actor_controller.update_motion_style(delta)
