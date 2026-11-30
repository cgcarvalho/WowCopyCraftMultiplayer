extends Node3D

const Actor = preload("res://Scripts/3D/Tiagolas3D.gd")
const Scenery = preload("res://Scripts/3D/ArenaScenery3D.gd")
const Interface = preload("res://Scripts/3D/ArenaHUD3D.gd")
const Encounter = preload("res://Scripts/3D/Encounter3D.gd")
const SkillFX = preload("res://Scripts/3D/SkillFX3D.gd")
const ProjectileFX = preload("res://Scripts/3D/ProjectileFX3D.gd")
const RenderQuality = preload("res://Scripts/3D/RenderQuality3D.gd")
var selected_hero = "Tiagolas"
var pending_hero: Dictionary = {}
var aiming_skill = ""
var ground_marker: MeshInstance3D
var selection_preview: Node3D
const PORT = 8083
const MAX_PLAYERS = 2
var actors: Dictionary = {}
var phase = "menu"
var round_id = 0
var local_target = -1
var local_attacking = false
var camera: Camera3D
var camera_focus = Vector3.ZERO
var zoom = 14.0
var hud: CanvasLayer
var encounter: Node
var send_time = 0.0
var input_time = 0.0
var snapshot_serial = 0
var last_serial = -1
var input_seen: Dictionary = {}
var command_seen: Dictionary = {}
var effects: Array[Dictionary] = []
var connection_pending = false
var status_message = ""
var status_time = 0.0
var training = false
var previous_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
var previous_graphics: Dictionary = {}

func _ready() -> void:
	name = "Arena3D"
	previous_scale_mode = get_window().content_scale_mode
	previous_graphics = RenderQuality.apply(get_viewport())
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	add_child(Scenery.new())
	encounter = Encounter.new()
	encounter.arena = self
	add_child(encounter)
	camera = Camera3D.new()
	camera.fov = 46
	camera.far = 100
	add_child(camera)
	camera.current = true
	update_camera(1)
	hud = Interface.new()
	hud.arena = self
	add_child(hud)
	multiplayer.peer_connected.connect(peer_joined)
	multiplayer.peer_disconnected.connect(peer_left)
	multiplayer.connected_to_server.connect(connected)
	multiplayer.connection_failed.connect(func(): disconnect_game("Não foi possível conectar ao servidor."))
	multiplayer.server_disconnected.connect(func(): disconnect_game("O anfitrião encerrou a partida."))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--hero=") and HeroCatalog3D.HEROES.has(arg.trim_prefix("--hero=")):
			selected_hero = arg.trim_prefix("--hero=")
		if arg == "--3d-solo":
			start_solo.call_deferred()
	show_preview()

func connected() -> void:
	connection_pending = false
	choose_hero.rpc_id(1, selected_hero)
	message("Conectado. Aguardando o anfitrião.")

func select_hero(id: String) -> void:
	if not HeroCatalog3D.HEROES.has(id) or phase not in ["menu", "lobby"]:
		return
	selected_hero = id
	if phase == "lobby":
		if multiplayer.is_server():
			apply_hero(1, id)
		else:
			choose_hero.rpc_id(1, id)
	show_preview()

@rpc("any_peer", "call_remote", "reliable")
func choose_hero(id: String) -> void:
	if multiplayer.is_server():
		apply_hero(multiplayer.get_remote_sender_id(), id)

func apply_hero(sender: int, id: String) -> bool:
	if not actors.has(sender) or sender <= 0 or not HeroCatalog3D.HEROES.has(id) or (phase != "lobby" and not pending_hero.has(sender)):
		return false
	pending_hero.erase(sender)
	if actors[sender].hero_id != id:
		var point: Vector3 = actors[sender].position
		remove_actor(sender)
		spawn_actor(sender, false, point, id)
	broadcast_roster()
	return true

func show_preview() -> void:
	if is_instance_valid(selection_preview):
		selection_preview.queue_free()
	selection_preview = HeroCatalog3D.instantiate_model(selected_hero)
	selection_preview.position = Vector3(3.1, 0, 1)
	selection_preview.rotation.y = PI - 0.35
	selection_preview.scale = Vector3.ONE * 1.8
	add_child(selection_preview)
	var players = selection_preview.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		players[0].get_animation("idle").loop_mode = Animation.LOOP_LINEAR
		players[0].play("idle")

func start_solo() -> void:
	if phase != "menu":
		return
	training = true
	initialize_world()
	start_round()

func host_game() -> Error:
	if phase != "menu":
		return ERR_ALREADY_IN_USE
	var peer = ENetMultiplayerPeer.new()
	var error = peer.create_server(PORT, MAX_PLAYERS - 1)
	if error != OK:
		message("Não foi possível abrir a porta UDP %d." % PORT)
		return error
	multiplayer.multiplayer_peer = peer
	training = false
	initialize_world()
	phase = "lobby"
	message("Sala criada • UDP %d. Convide um aliado pelo seu IP." % PORT)
	return OK

func join_game(address: String) -> Error:
	if phase != "menu" or connection_pending:
		return ERR_ALREADY_IN_USE
	if address.strip_edges().is_empty():
		message("Informe o endereço do anfitrião.")
		return ERR_INVALID_PARAMETER
	var peer = ENetMultiplayerPeer.new()
	var error = peer.create_client(address.strip_edges(), PORT)
	if error != OK:
		message("Não foi possível iniciar a conexão.")
		return error
	connection_pending = true
	multiplayer.multiplayer_peer = peer
	message("Conectando…")
	return OK

func initialize_world() -> void:
	spawn_actor(1, false, spawn_point(0), selected_hero)
	spawn_actor(-1, true, Vector3(0, 0, -2.0))
	actors[-1].max_hp = 600
	actors[-1].hp = 600
	local_target = -1

func spawn_point(index: int) -> Vector3:
	return Vector3(-1.1 if index == 0 else 1.1, 0, 2.5)

func spawn_actor(id: int, is_enemy: bool, point: Vector3, hero: String = "Tiagolas") -> Tiagolas3D:
	var actor = Actor.new()
	actor.configure_hero(hero)
	actor.name = "Actor_" + str(id)
	actor.arena = self
	actor.actor_id = id
	actor.enemy = is_enemy
	actor.position = point
	add_child(actor)
	actors[id] = actor
	return actor

func remove_actor(id: int) -> void:
	if actors.has(id):
		var actor = actors[id]
		remove_child(actor)
		actor.queue_free()
		actors.erase(id)

func peer_joined(id: int) -> void:
	if not multiplayer.is_server() or phase == "menu":
		return
	spawn_actor(id, false, spawn_point(1))
	pending_hero[id] = true
	# A late arrival joins the current fight without resetting the boss or existing players.
	broadcast_roster()
	message("Aliado conectado.")

func peer_left(id: int) -> void:
	if not multiplayer.is_server():
		return
	if actors.has(id):
		remove_actor(id)
	pending_hero.erase(id)
	input_seen.erase(id)
	command_seen.erase(id)
	broadcast_roster()
	message("O aliado saiu da sala.")

func broadcast_roster() -> void:
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		receive_roster.rpc(pack_actors(), phase, round_id, snapshot_serial, encounter.pack())

func pack_actors() -> Array:
	var result: Array = []
	for actor in actors.values():
		result.append(actor.snapshot())
	return result

@rpc("authority", "call_remote", "reliable")
func receive_roster(states: Array, new_phase: String, new_round: int, serial: int, boss_state: Dictionary) -> void:
	if new_round < round_id:
		return
	var ids: Array = []
	for state in states:
		var id = int(state.id)
		ids.append(id)
		if actors.has(id) and actors[id].hero_id != state.get("hero", "Tiagolas"):
			remove_actor(id)
		if not actors.has(id):
			spawn_actor(id, bool(state.enemy), state.p, state.get("hero", "Tiagolas"))
		actors[id].apply_snapshot(state, true)
	for id in actors.keys():
		if not ids.has(id):
			remove_actor(id)
	phase = new_phase
	round_id = new_round
	last_serial = serial
	encounter.unpack(boss_state)
	if not actors.has(local_target) or not actors[local_target].alive():
		local_target = -1

@rpc("authority", "call_remote", "unreliable_ordered", 1)
func receive_snapshot(states: Array, new_phase: String, new_round: int, serial: int, boss_state: Dictionary) -> void:
	if new_round < round_id or serial <= last_serial:
		return
	last_serial = serial
	round_id = new_round
	phase = new_phase
	for state in states:
		if actors.has(int(state.id)) and actors[int(state.id)].hero_id == state.get("hero", "Tiagolas"):
			actors[int(state.id)].apply_snapshot(state)
	encounter.unpack(boss_state)

func start_round() -> void:
	if not multiplayer.is_server() or phase not in ["menu", "lobby", "victory", "defeat"]:
		return
	round_id += 1
	phase = "active"
	input_seen.clear()
	command_seen.clear()
	local_attacking = false
	var slot = 0
	for actor in actors.values():
		if actor.enemy:
			actor.max_hp = 600 if actors.size() <= 2 else 1000
			actor.position = Vector3(0, 0, -2)
		else:
			actor.position = spawn_point(slot)
			slot += 1
		actor.reset_combat()
	encounter.reset()
	clear_effects()
	broadcast_roster()
	message("Derrote Jefferson. Clique no alvo e use o botão direito para atacar.")

func finish_round(result: String) -> void:
	if phase != "active" or not multiplayer.is_server():
		return
	phase = result
	aiming_skill = ""
	for actor in actors.values():
		actor.pending.clear()
		actor.dash_time = 0
		actor.dance_time = 0
		actor.move_input = Vector2.ZERO
		actor.auto_attack = false
		actor.velocity = Vector3.ZERO
		if actor.kit:
			actor.kit.reset()
	encounter.reset()
	broadcast_roster()

func _physics_process(delta: float) -> void:
	status_time = maxf(0, status_time - delta)
	if phase == "active":
		input_time -= delta
		if input_time <= 0:
			input_time = 0.05
			var direction = Input.get_vector("move_left", "move_right", "move_up", "move_down")
			if hud.has_text_focus():
				direction = Vector2.ZERO
			if multiplayer.is_server():
				accept_input(1, direction, local_target, local_attacking and aiming_skill.is_empty(), round_id)
			else:
				server_input.rpc_id(1, direction, local_target, local_attacking and aiming_skill.is_empty(), round_id)
		if multiplayer.is_server():
			for actor in actors.values():
				if not actor.enemy and Time.get_ticks_msec() - int(input_seen.get(actor.actor_id, 0)) > 350:
					actor.move_input = Vector2.ZERO
					actor.auto_attack = false
				actor.server_tick(delta)
			encounter.server_tick(delta)
			if not actors[-1].alive():
				finish_round("victory")
			elif living_players().is_empty():
				finish_round("defeat")
	if multiplayer.is_server() and phase != "menu":
		send_time -= delta
		if send_time <= 0:
			send_time = 0.05
			snapshot_serial += 1
			if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
				receive_snapshot.rpc(pack_actors(), phase, round_id, snapshot_serial, encounter.pack())

@rpc("any_peer", "call_remote", "unreliable_ordered", 2)
func server_input(direction: Vector2, target: int, attacking: bool, token: int) -> void:
	if multiplayer.is_server():
		accept_input(multiplayer.get_remote_sender_id(), direction, target, attacking, token)

func accept_input(sender: int, direction: Vector2, target: int, attacking: bool, token: int) -> bool:
	if phase != "active" or token != round_id or not actors.has(sender) or sender <= 0 or not direction.is_finite():
		return false
	var actor = actors[sender]
	if not actor.alive():
		return false
	actor.move_input = direction.limit_length(1.0)
	actor.target_id = target if actors.has(target) else 0
	actor.auto_attack = attacking
	input_seen[sender] = Time.get_ticks_msec()
	return true

func request_skill(skill: String) -> void:
	if phase != "active":
		return
	var actor = actors.get(multiplayer.get_unique_id())
	if actor == null or skill not in actor.skill_ids() + ["interrupt"]:
		return
	aiming_skill = ""
	if HeroCatalog3D.ability(skill).get("mode", "") == "GROUND":
		aiming_skill = skill
		message("Escolha a área • clique confirma • Esc / botão direito cancela")
		return
	var chosen = actor.actor_id if skill == "holy_light" and Input.is_action_pressed("self_cast") else local_target
	send_skill(skill, chosen)

func send_skill(skill: String, target: int, point: Vector3 = Vector3(INF, INF, INF)) -> void:
	if multiplayer.is_server():
		message(accept_command(1, skill, target, round_id, point))
	else:
		server_command.rpc_id(1, skill, target, round_id, point)

@rpc("any_peer", "call_remote", "reliable", 0)
func server_command(skill: String, target: int, token: int, point: Vector3 = Vector3(INF, INF, INF)) -> void:
	if multiplayer.is_server():
		var sender = multiplayer.get_remote_sender_id()
		command_result.rpc_id(sender, accept_command(sender, skill, target, token, point))

func accept_command(sender: int, skill: String, target: int, token: int, point: Vector3 = Vector3(INF, INF, INF)) -> String:
	if phase != "active" or token != round_id or sender <= 0 or not actors.has(sender):
		return "Comando fora da partida"
	var now = Time.get_ticks_msec()
	if now - int(command_seen.get(sender, -1000)) < 100:
		return ""
	command_seen[sender] = now
	if skill == "interrupt":
		return encounter.interrupt(actors[sender])
	return actors[sender].cast(skill, target, point)

@rpc("authority", "call_remote", "reliable")
func command_result(result: String) -> void:
	message(result)

func hit(source: Tiagolas3D, target: Tiagolas3D, amount: int) -> bool:
	if not multiplayer.is_server() or phase != "active" or not source.alive() or not target.alive() or source.enemy == target.enemy:
		return false
	var multiplier = source.kit.damage_multiplier() if source.kit else 1.0
	if not target.enemy and has_aura(target):
		multiplier *= 0.95
	var actual = target.receive_damage(maxi(1, roundi(amount * multiplier)))
	source.total_damage += actual
	if actual > 0:
		effect("impact", source.actor_id, target.actor_id)
		damage_event(target.position, actual, target.enemy)
		if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
			damage_event.rpc(target.position, actual, target.enemy)
	return actual > 0

func has_aura(recipient: Tiagolas3D) -> bool:
	return actors.values().any(func(actor): return not actor.enemy and actor.alive() and actor.hero_id == "Charger" and actor.position.distance_to(recipient.position) <= 2.2)

func heal(source: Tiagolas3D, recipient: Tiagolas3D, amount: int) -> int:
	if not multiplayer.is_server() or phase != "active" or not source.alive() or not recipient.alive() or source.enemy != recipient.enemy:
		return 0
	var actual = recipient.receive_heal(roundi(amount * (1.15 if has_aura(recipient) else 1.0)))
	source.total_healing += actual
	if actual > 0:
		damage_event(recipient.position, actual, false, true)
		if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
			damage_event.rpc(recipient.position, actual, false, true)
	return actual

func has_sight(source: Tiagolas3D, target: Tiagolas3D) -> bool:
	if source == target:
		return true
	var query = PhysicsRayQueryParameters3D.create(source.position + Vector3.UP, target.position + Vector3.UP, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func projectile(source: int, target: int, color: Color, kind: String = "shadow_bolt", duration: float = 0.3, windup: float = 0.0) -> void:
	var origin: Vector3 = actors[source].weapon_position()
	projectile_event(source, target, color, kind, duration, origin, round_id, windup)
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		projectile_event.rpc(source, target, color, kind, duration, origin, round_id, windup)

@rpc("authority", "call_remote", "unreliable")
func projectile_event(source: int, target: int, color: Color, kind: String = "shadow_bolt", duration: float = 0.3, origin: Vector3 = Vector3(INF, INF, INF), token: int = -1, windup: float = 0.0) -> void:
	if DisplayServer.get_name() == "headless" or phase != "active" or (token >= 0 and token != round_id) or not actors.has(source) or not actors.has(target):
		return
	var effect = ProjectileFX.new()
	effect.arena = self
	effect.source_id = source
	effect.target_id = target
	effect.color = color
	effect.kind = kind
	effect.duration = duration
	effect.windup = minf(windup, duration * 0.6)
	effect.token = round_id
	effect.position = origin if origin.is_finite() else actors[source].weapon_position()
	add_child(effect)

@rpc("authority", "call_remote", "unreliable", 1)
func damage_event(point: Vector3, amount: int, enemy_hit: bool, healing: bool = false) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var label = Label3D.new()
	label.text = ("+" if healing else "") + str(amount)
	label.font_size = 52
	label.pixel_size = 0.009
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = Color("8cf0ac") if healing else (Color("ffd28a") if enemy_hit else Color("ff7975"))
	label.no_depth_test = true
	label.position = point + Vector3(randf_range(-0.2, 0.2), 1.6, 0)
	add_child(label)
	var tween = label.create_tween().set_parallel()
	tween.tween_property(label, "position:y", label.position.y + 0.8, 0.65)
	tween.tween_property(label, "modulate:a", 0.0, 0.65)
	tween.chain().tween_callback(label.queue_free)

func enemies_near(caster: Tiagolas3D, radius: float) -> Array:
	var result: Array = []
	for actor in actors.values():
		if actor.alive() and actor.enemy != caster.enemy and actor.position.distance_to(caster.position) <= radius:
			result.append(actor)
	result.sort_custom(func(a, b): return caster.position.distance_squared_to(a.position) < caster.position.distance_squared_to(b.position))
	return result

func living_players() -> Array:
	return actors.values().filter(func(actor): return not actor.enemy and actor.alive())

func effect(skill: String, id: int, target: int = 0, point: Vector3 = Vector3(INF, INF, INF)) -> void:
	visual_effect(skill, id, target, point, round_id)
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		visual_effect.rpc(skill, id, target, point, round_id)

@rpc("authority", "call_remote", "unreliable")
func visual_effect(skill: String, id: int, target: int = 0, point: Vector3 = Vector3(INF, INF, INF), token: int = -1) -> void:
	if not actors.has(id) or phase != "active" or (token >= 0 and token != round_id):
		return
	var actor = actors[id]
	var color = Color("ff8473") if actor.enemy else Color(HeroCatalog3D.HEROES[actor.hero_id].color)
	if skill.begins_with("jefferson_"):
		color = Color("7ddcff") if skill == "jefferson_lance" else Color("bc73ff")
	elif skill == "second_wind":
		color = Color("a1efb5")
	elif actor.hero_id == "Charger":
		color = Color("ffe6a1")
	var node = SkillFX.new()
	node.build(skill, color)
	var recipient = actors.get(target, actor)
	if skill in ["impact", "holy_light", "corruption", "curse_of_death", "soul_reap"]:
		recipient.add_child(node)
		if skill == "impact":
			node.position.y = recipient.effect_height()
	elif skill == "jefferson_lance" and point.is_finite():
		add_child(node)
		node.position = actor.position
		var direction = actor.position.direction_to(point)
		node.rotation.y = atan2(-direction.x, -direction.z)
	elif skill in ["field_beacon", "valve_burst", "arrow_rain", "jefferson_rupture"] and point.is_finite():
		add_child(node)
		node.position = point
	elif skill == "overload" and actor.kit:
		add_child(node)
		node.position = actor.kit.beacon
	elif skill in ["shadow_bolt", "judgement", "aimed_shot", "poison_arrow", "multishot", "rivet_shot", "twin_cross", "cleave"]:
		add_child(node)
		node.global_position = actor.weapon_position()
	else:
		actor.add_child(node)
	effects.append({"node": node, "owner": id, "target": target, "point": point, "time": node.lifetime})

func clear_effects() -> void:
	for projectile_node in get_tree().get_nodes_in_group("combat_projectiles_3d"):
		if is_ancestor_of(projectile_node):
			projectile_node.queue_free()
	for item in effects:
		if is_instance_valid(item.node):
			item.node.queue_free()
	effects.clear()

func _process(delta: float) -> void:
	var controlled = actors.get(multiplayer.get_unique_id())
	if phase != "active" or (controlled != null and not controlled.alive()):
		aiming_skill = ""
	if is_instance_valid(selection_preview):
		selection_preview.visible = phase == "menu"
	for actor in actors.values():
		actor.update_presentation(delta)
	update_camera(delta)
	update_ground_marker()
	for index in range(effects.size() - 1, -1, -1):
		var item = effects[index]
		item.time -= delta
		if not is_instance_valid(item.node) or item.time <= 0 or phase != "active" or not actors.has(item.owner) or not actors[item.owner].alive():
			if is_instance_valid(item.node):
				item.node.queue_free()
			effects.remove_at(index)
		else:
			item.node.advance(delta)

func update_camera(delta: float) -> void:
	if phase == "menu":
		camera.position = Vector3(0, 5.5, 9)
		camera.look_at(Vector3(0, 1, 1))
		return
	var actor = actors.get(multiplayer.get_unique_id())
	var destination = Vector3.ZERO if actor == null else actor.position * 0.55
	camera_focus = camera_focus.lerp(destination, minf(1, delta * 5))
	camera.position = camera_focus + Vector3(0, zoom, zoom * 0.8)
	camera.look_at(camera_focus)

func _unhandled_input(event: InputEvent) -> void:
	if not aiming_skill.is_empty():
		if event.is_action_pressed("ui_cancel") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT):
			aiming_skill = ""
			return
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var point = ground_point(event.position)
			var skill = aiming_skill
			aiming_skill = ""
			send_skill(skill, local_target, point)
			return
	if event.is_action_pressed("change_target"):
		var candidates = actors.values().filter(func(a): return a.enemy and a.alive())
		if not candidates.is_empty():
			local_target = candidates[0].actor_id
	if event.is_action_pressed("attack"):
		local_attacking = not local_attacking
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = clampf(zoom - 1, 8, 19)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = clampf(zoom + 1, 8, 19)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			var origin = camera.project_ray_origin(event.position)
			var end = origin + camera.project_ray_normal(event.position) * 100
			var query = PhysicsRayQueryParameters3D.create(origin, end, 6)
			var result = get_world_3d().direct_space_state.intersect_ray(query)
			if not result.is_empty() and result.collider is Tiagolas3D:
				local_target = result.collider.actor_id
	for index in 4:
		if event.is_action_pressed("skill_" + str(index + 1)):
			var actor = actors.get(multiplayer.get_unique_id())
			if actor:
				request_skill(actor.skill_ids()[index])
	if event.is_action_pressed("interrupt"):
		request_skill("interrupt")

func ground_point(screen: Vector2) -> Vector3:
	var ray = camera.project_ray_normal(screen)
	var origin = camera.project_ray_origin(screen)
	if absf(ray.y) < 0.0001:
		return Vector3(INF, INF, INF)
	return origin + ray * (-origin.y / ray.y)

func update_ground_marker() -> void:
	if not is_instance_valid(ground_marker):
		ground_marker = Actor.torus(1.0, Color("9de7bd"))
		add_child(ground_marker)
	ground_marker.visible = not aiming_skill.is_empty() and phase == "active"
	if ground_marker.visible:
		var point = ground_point(get_viewport().get_mouse_position())
		if point.is_finite():
			ground_marker.position = point + Vector3.UP * 0.04
			var radius = float(HeroCatalog3D.ability(aiming_skill).radius) * 0.01
			ground_marker.scale = Vector3(radius, 1, radius)

func message(value: String) -> void:
	if not value.is_empty():
		status_message = value
		status_time = 5.0

func disconnect_game(reason: String = "") -> void:
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	for actor in actors.values():
		actor.queue_free()
	actors.clear()
	phase = "menu"
	connection_pending = false
	last_serial = -1
	local_attacking = false
	aiming_skill = ""
	pending_hero.clear()
	encounter.reset()
	clear_effects()
	message(reason)

func return_to_2d() -> void:
	disconnect_game()
	get_tree().change_scene_to_file("res://Main.tscn")

func _exit_tree() -> void:
	RenderQuality.restore(get_viewport(), previous_graphics)
	get_window().content_scale_mode = previous_scale_mode
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
