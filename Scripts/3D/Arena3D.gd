extends Node3D

const Actor = preload("res://Scripts/3D/Tiagolas3D.gd")
const Scenery = preload("res://Scripts/3D/ArenaScenery3D.gd")
const Interface = preload("res://Scripts/3D/ArenaHUD3D.gd")
const Encounter = preload("res://Scripts/3D/Encounter3D.gd")
const SkillFX = preload("res://Scripts/3D/SkillFX3D.gd")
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

func _ready() -> void:
	name = "Arena3D"
	previous_scale_mode = get_window().content_scale_mode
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
	multiplayer.connected_to_server.connect(func(): connection_pending = false; message("Conectado. Aguardando o anfitrião."))
	multiplayer.connection_failed.connect(func(): disconnect_game("Não foi possível conectar ao servidor."))
	multiplayer.server_disconnected.connect(func(): disconnect_game("O anfitrião encerrou a partida."))
	for arg in OS.get_cmdline_user_args():
		if arg == "--3d-solo":
			start_solo.call_deferred()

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
	spawn_actor(1, false, spawn_point(0))
	spawn_actor(-1, true, Vector3(0, 0, -2.0))
	actors[-1].max_hp = 600
	actors[-1].hp = 600
	local_target = -1

func spawn_point(index: int) -> Vector3:
	return Vector3(-1.1 if index == 0 else 1.1, 0, 2.5)

func spawn_actor(id: int, is_enemy: bool, point: Vector3) -> Tiagolas3D:
	var actor = Actor.new()
	actor.name = "Actor_" + str(id)
	actor.arena = self
	actor.actor_id = id
	actor.enemy = is_enemy
	actor.position = point
	add_child(actor)
	actors[id] = actor
	return actor

func peer_joined(id: int) -> void:
	if not multiplayer.is_server() or phase == "menu":
		return
	spawn_actor(id, false, spawn_point(1))
	# A late arrival joins the current fight without resetting the boss or existing players.
	broadcast_roster()
	message("Aliado conectado.")

func peer_left(id: int) -> void:
	if not multiplayer.is_server():
		return
	if actors.has(id):
		actors[id].queue_free()
		actors.erase(id)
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
	var ids: Array = []
	for state in states:
		var id = int(state.id)
		ids.append(id)
		if not actors.has(id):
			spawn_actor(id, bool(state.enemy), state.p)
		actors[id].apply_snapshot(state, true)
	for id in actors.keys():
		if not ids.has(id):
			actors[id].queue_free()
			actors.erase(id)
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
		if actors.has(int(state.id)):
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
	message("Derrote a sentinela. Clique no alvo e use o botão direito para atacar.")

func finish_round(result: String) -> void:
	if phase != "active" or not multiplayer.is_server():
		return
	phase = result
	for actor in actors.values():
		actor.pending.clear()
		actor.dash_time = 0
		actor.dance_time = 0
		actor.move_input = Vector2.ZERO
		actor.auto_attack = false
		actor.velocity = Vector3.ZERO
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
				accept_input(1, direction, local_target, local_attacking, round_id)
			else:
				server_input.rpc_id(1, direction, local_target, local_attacking, round_id)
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
	actor.target_id = target if actors.has(target) and actors[target].enemy else 0
	actor.auto_attack = attacking
	input_seen[sender] = Time.get_ticks_msec()
	return true

func request_skill(skill: String) -> void:
	if phase != "active":
		return
	if multiplayer.is_server():
		message(accept_command(1, skill, local_target, round_id))
	else:
		server_command.rpc_id(1, skill, local_target, round_id)

@rpc("any_peer", "call_remote", "reliable", 0)
func server_command(skill: String, target: int, token: int) -> void:
	if multiplayer.is_server():
		var sender = multiplayer.get_remote_sender_id()
		command_result.rpc_id(sender, accept_command(sender, skill, target, token))

func accept_command(sender: int, skill: String, target: int, token: int) -> String:
	if phase != "active" or token != round_id or sender <= 0 or not actors.has(sender):
		return "Comando fora da partida"
	var now = Time.get_ticks_msec()
	if now - int(command_seen.get(sender, -1000)) < 100:
		return ""
	command_seen[sender] = now
	if skill == "interrupt":
		return encounter.interrupt(actors[sender])
	return actors[sender].cast(skill, target)

@rpc("authority", "call_remote", "reliable")
func command_result(result: String) -> void:
	message(result)

func hit(source: Tiagolas3D, target: Tiagolas3D, amount: int) -> bool:
	if not multiplayer.is_server() or phase != "active" or not source.alive() or not target.alive() or source.enemy == target.enemy:
		return false
	var actual = target.receive_damage(amount)
	source.total_damage += actual
	if actual > 0:
		damage_event(target.position, actual, target.enemy)
		if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
			damage_event.rpc(target.position, actual, target.enemy)
	return actual > 0

@rpc("authority", "call_remote", "unreliable", 1)
func damage_event(point: Vector3, amount: int, enemy_hit: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var label = Label3D.new()
	label.text = str(amount)
	label.font_size = 52
	label.pixel_size = 0.009
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = Color("ffd28a") if enemy_hit else Color("ff7975")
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

func effect(skill: String, id: int) -> void:
	visual_effect(skill, id)
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		visual_effect.rpc(skill, id)

@rpc("authority", "call_remote", "unreliable")
func visual_effect(skill: String, id: int) -> void:
	if not actors.has(id) or skill == "blade_guard":
		return
	var ring = SkillFX.new()
	ring.build(skill)
	actors[id].add_child(ring)
	effects.append({"node": ring, "time": 4.0 if skill == "blade_dance" else 0.55, "spin": skill == "blade_dance"})

func clear_effects() -> void:
	for item in effects:
		if is_instance_valid(item.node):
			item.node.queue_free()
	effects.clear()

func _process(delta: float) -> void:
	for actor in actors.values():
		actor.update_presentation(delta)
	update_camera(delta)
	for index in range(effects.size() - 1, -1, -1):
		var item = effects[index]
		item.time -= delta
		if not is_instance_valid(item.node) or item.time <= 0 or phase != "active":
			if is_instance_valid(item.node):
				item.node.queue_free()
			effects.remove_at(index)
		else:
			item.node.rotation.z = sin(item.time * 12) * 0.12
			item.node.rotation.y += delta * 8

func update_camera(delta: float) -> void:
	var actor = actors.get(multiplayer.get_unique_id())
	var destination = Vector3.ZERO if actor == null else actor.position * 0.55
	camera_focus = camera_focus.lerp(destination, minf(1, delta * 5))
	camera.position = camera_focus + Vector3(0, zoom, zoom * 0.8)
	camera.look_at(camera_focus)

func _unhandled_input(event: InputEvent) -> void:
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
			var query = PhysicsRayQueryParameters3D.create(origin, end, 4)
			var result = get_world_3d().direct_space_state.intersect_ray(query)
			if not result.is_empty() and result.collider is Tiagolas3D:
				local_target = result.collider.actor_id
	for index in 4:
		if event.is_action_pressed("skill_" + str(index + 1)):
			request_skill(Actor.SKILLS[index])
	if event.is_action_pressed("interrupt"):
		request_skill("interrupt")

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
	encounter.reset()
	clear_effects()
	message(reason)

func return_to_2d() -> void:
	disconnect_game()
	get_tree().change_scene_to_file("res://Main.tscn")

func _exit_tree() -> void:
	get_window().content_scale_mode = previous_scale_mode
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
