class_name Tiagolas3D
extends CharacterBody3D

const MODEL = preload("res://Art3D/Tiagolas/Tiagolas.glb")
const MOVES = preload("res://Scripts/Skills/DualWarriorAbility.gd").MOVES
const SKILLS = ["twin_cross", "steel_step", "blade_guard", "blade_dance"]
const SPEED = 3.0
const MELEE = 1.55
var hero_id = "Tiagolas"
var kit: RefCounted
var aux_shield = 0
var aux_time = 0.0
var dash_damage = 10
var dash_gain = 10
var total_healing = 0
var arena: Node3D
var actor_id = 1
var enemy = false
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
var total_damage = 0
var total_absorbed = 0
var visual: Node3D
var animation_player: AnimationPlayer
var animation_tree: AnimationTree
var playback: AnimationNodeStateMachinePlayback
var ring: MeshInstance3D
var guard_mesh: MeshInstance3D
var nameplate: Label3D
var net_position = Vector3.ZERO
var net_yaw = 0.0

func _ready() -> void:
	collision_layer = 4 if enemy else 2
	collision_mask = 1
	var shape = CollisionShape3D.new()
	var capsule = CapsuleShape3D.new()
	var model_height = 1.8 if enemy else HeroCatalog3D.model_height(hero_id)
	capsule.radius = 0.3 if not enemy else 0.5
	capsule.height = model_height
	shape.shape = capsule
	shape.position.y = model_height * 0.5
	add_child(shape)
	visual = Node3D.new()
	add_child(visual)
	if enemy:
		build_sentinel()
	else:
		var model = load(HeroCatalog3D.model_path(hero_id)).instantiate()
		visual.add_child(model)
		var players = model.find_children("*", "AnimationPlayer", true, false)
		if not players.is_empty():
			animation_player = players[0]
			setup_animation_tree()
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
	nameplate = Label3D.new()
	nameplate.font_size = 32
	nameplate.pixel_size = 0.007
	nameplate.position.y = model_height + 0.35 if not enemy else 2.6
	nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	nameplate.no_depth_test = true
	add_child(nameplate)
	if not enemy and hero_id != "Tiagolas":
		kit = load("res://Scripts/3D/ClassKit3D.gd").new(self)
		var presentation = load("res://Scripts/3D/ClassPresentation3D.gd").new()
		add_child(presentation)
	net_position = position
	net_yaw = visual.rotation.y
	update_presentation(0)

func setup_animation_tree() -> void:
	var machine = AnimationNodeStateMachine.new()
	var available: Array = []
	for clip in ["idle", "run", "dual_attack", "cross", "dash", "guard", "spin", "hit", "death", "cast", "shoot"]:
		if not animation_player.has_animation(clip):
			continue
		available.append(clip)
		var animation = animation_player.get_animation(clip)
		animation.loop_mode = Animation.LOOP_LINEAR if clip in ["idle", "run", "dash", "spin"] else Animation.LOOP_NONE
		var node = AnimationNodeAnimation.new()
		node.animation = clip
		machine.add_node(clip, node)
	for from in available:
		for to in available:
			if from == to:
				continue
			var transition = AnimationNodeStateMachineTransition.new()
			transition.xfade_time = 0.07
			machine.add_transition(from, to, transition)
	animation_tree = AnimationTree.new()
	animation_player.get_parent().add_child(animation_tree)
	animation_tree.anim_player = animation_tree.get_path_to(animation_player)
	animation_tree.root_node = animation_tree.get_path_to(animation_player.get_node(animation_player.root_node))
	animation_tree.tree_root = machine
	animation_tree.active = true
	playback = animation_tree.get("parameters/playback")
	playback.start("idle")

func effect_height() -> float:
	return 1.0 if enemy else HeroCatalog3D.model_height(hero_id) * 0.56

func build_sentinel() -> void:
	for part in [Vector4(0, 1.1, 0, 0.7), Vector4(0, 2.0, 0, 0.4), Vector4(-0.65, 1.3, 0, 0.3), Vector4(0.65, 1.3, 0, 0.3)]:
		var mesh = MeshInstance3D.new()
		var box = BoxMesh.new()
		box.size = Vector3(part.w, part.w * 1.3, part.w)
		mesh.mesh = box
		mesh.position = Vector3(part.x, part.y, part.z)
		var material = StandardMaterial3D.new()
		material.albedo_color = Color("535972")
		material.metallic = 0.65
		material.roughness = 0.35
		mesh.material_override = material
		visual.add_child(mesh)
	var core = torus(0.24, Color("be90ff"))
	core.position = Vector3(0, 1.35, -0.4)
	core.rotation.x = PI / 2
	visual.add_child(core)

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
	hp = max_hp
	fury = int(HeroCatalog3D.HEROES[hero_id].start)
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
	auto_attack = false
	pose = "idle"
	pose_time = 0
	total_damage = 0
	total_absorbed = 0
	if playback:
		playback.start("idle", true)

func alive() -> bool:
	return hp > 0

func play_pose(value: String, duration: float) -> void:
	pose = value
	pose_time = duration
	if playback and playback.get_current_node() == value:
		playback.start(value, true)

func server_tick(delta: float) -> void:
	if not alive():
		pending.clear()
		dance_time = 0
		dash_time = 0
		return
	pose_time = maxf(0, pose_time - delta)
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
				dash_time = 0
			else:
				direction = position.direction_to(target.position) * 3.0
	velocity = direction * SPEED
	move_and_slide()
	position.x = clampf(position.x, -10.5, 10.5)
	position.z = clampf(position.z, -7.5, 7.5)
	position.y = 0
	if direction.length_squared() > 0.01:
		visual.rotation.y = atan2(-direction.x, -direction.z)
	else:
		var target = arena.actors.get(target_id)
		if target != null and target.alive():
			var aim = position.direction_to(target.position)
			visual.rotation.y = atan2(-aim.x, -aim.z)
	for index in range(pending.size() - 1, -1, -1):
		pending[index].time -= delta
		if pending[index].time > 0:
			continue
		var hit_data = pending[index]
		pending.remove_at(index)
		var target = arena.actors.get(hit_data.target)
		if target != null and target.alive() and position.distance_to(target.position) <= MELEE:
			if arena.hit(self, target, int(hit_data.damage)):
				arena.effect("basic_hit", actor_id)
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
	play_pose("dual_attack", 0.72)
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
	match skill_id:
		"twin_cross":
			var stacks = cadence
			if arena.hit(self, target, 18 + stacks * 4):
				cadence = 0
				cadence_time = 0
				gain_fury(10)
			play_pose("cross", 0.68)
		"steel_step":
			dash_target = chosen_target
			dash_time = 0.8
			play_pose("dash", 0.8)
		"blade_guard":
			shield = 24
			guard_time = 3.0
			riposte = true
			play_pose("guard", 0.8)
		"blade_dance":
			dance_time = 4.0
			dance_tick = 0.5
			play_pose("spin", 4.0)
	arena.effect(skill_id, actor_id)
	return ""

func gain_fury(amount: int) -> void:
	fury = clampi(fury + amount, 0, int(HeroCatalog3D.HEROES[hero_id].cap))

func receive_damage(amount: int) -> int:
	if not alive():
		return 0
	var support_absorbed = mini(aux_shield, amount)
	aux_shield -= support_absorbed
	var guard_absorbed = mini(shield, amount - support_absorbed)
	shield -= guard_absorbed
	var absorbed = support_absorbed + guard_absorbed
	total_absorbed += absorbed
	var health_damage = mini(hp, amount - absorbed)
	hp -= health_damage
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
	return {"id": actor_id, "hero": hero_id, "kit": kit.pack() if kit else {}, "aux": aux_shield, "aux_time": aux_time, "healing": total_healing, "enemy": enemy, "p": position, "yaw": visual.rotation.y,
		"hp": hp, "max_hp": max_hp, "fury": fury, "cadence": cadence, "cadence_time": cadence_time,
		"shield": shield, "guard_time": guard_time, "cd": cooldowns.duplicate(), "pose": pose,
		"pose_time": pose_time, "dance": dance_time, "damage": total_damage, "absorbed": total_absorbed,
		"moving": velocity.length() > 0.1, "target": target_id}

func apply_snapshot(data: Dictionary, immediate: bool = false) -> void:
	aux_shield = data.get("aux", 0)
	aux_time = data.get("aux_time", 0)
	total_healing = data.get("healing", 0)
	if kit:
		kit.unpack(data.get("kit", {}))
	net_position = data.p
	net_yaw = data.yaw
	if immediate:
		position = net_position
		visual.rotation.y = net_yaw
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
	dance_time = data.dance
	total_damage = data.damage
	total_absorbed = data.absorbed
	velocity = Vector3.FORWARD if data.moving else Vector3.ZERO
	target_id = data.target

func update_presentation(delta: float) -> void:
	if not multiplayer.is_server():
		position = position.lerp(net_position, minf(1, delta * 18))
		visual.rotation.y = lerp_angle(visual.rotation.y, net_yaw, minf(1, delta * 18))
	guard_mesh.visible = shield + aux_shield > 0 and alive()
	ring.visible = arena.local_target == actor_id or (not enemy and actor_id == multiplayer.get_unique_id())
	nameplate.text = ("Sentinela • Jefferson" if enemy else HeroCatalog3D.HEROES[hero_id].name + " • " + ("Você" if actor_id == multiplayer.get_unique_id() else "Aliado")) + "\n%d / %d" % [hp, max_hp]
	nameplate.modulate = Color("efb1a1") if enemy else Color("dddfd8")
	if playback:
		var desired = "death" if not alive() else (pose if pose_time > 0 else ("run" if velocity.length() > 0.1 else "idle"))
		if playback.get_current_node() != desired:
			playback.travel(desired)
	elif enemy:
		visual.rotation.z = lerpf(visual.rotation.z, 1.45 if not alive() else 0, minf(1, delta * 3))
