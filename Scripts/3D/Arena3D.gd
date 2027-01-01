extends Node3D

const Actor = preload("res://Scripts/3D/Tiagolas3D.gd")
const Scenery = preload("res://Scripts/3D/ArenaScenery3D.gd")
const Interface = preload("res://Scripts/3D/ArenaHUD3D.gd")
const Encounter = preload("res://Scripts/3D/Encounter3D.gd")
const SkillFX = preload("res://Scripts/3D/SkillFX3D.gd")
const ProjectileFX = preload("res://Scripts/3D/ProjectileFX3D.gd")
const RenderQuality = preload("res://Scripts/3D/RenderQuality3D.gd")
const Rules = preload("res://Scripts/3D/ArenaRules3D.gd")
var selected_hero = HeroCatalog3D.DEFAULT_HERO
var selected_builds: Dictionary = {}
var selected_skins: Dictionary = {}
var skin_profile_path = SkinCatalog3D.PROFILE_PATH
var threat: Dictionary = {}
var taunts: Dictionary = {}
var selected_arena = "ruins"
var arena_revision = 0
var remote_arena_revision = -1
var scenery: Node3D
var scenery_location = ""
var camp = preload("res://Scripts/3D/CampSession3D.gd").new(self)
var online = preload("res://Scripts/3D/OnlineSession3D.gd").new()
var rules: Node
var actor_bars: CanvasLayer
var dot_status = preload("res://Scripts/3D/DotStatus3D.gd").new()
var pending_hero: Dictionary = {}
var spawn_slots: Dictionary = {1:0}
var aiming_skill = ""
var ground_marker: MeshInstance3D
var selection_preview: Node3D
const PORT = 8083
const MAX_PLAYERS = 4
var director = preload("res://Scripts/3D/RunDirector3D.gd").new(self)
var command_queue = preload("res://Scripts/3D/CombatQueue3D.gd").new()
var build_library = preload("res://Scripts/3D/BuildLibrary3D.gd").new()
var actors: Dictionary = {}
var phase = "menu"
var round_id = 0
var local_target = -1
var local_attacking = false
var camera: Camera3D
var camera_focus = Vector3.ZERO
var zoom = 14.0
var camera_rig = preload("res://Scripts/3D/CameraRig3D.gd").new()
var hud: CanvasLayer
var encounter: Node
var send_time = 0.0
var input_time = 0.0
var last_input: Array = []
var snapshot_serial = 0
var roster_revision = 0
var replication = preload("res://Scripts/3D/ArenaReplication3D.gd").new()
var last_serial = -1
var input_seen: Dictionary = {}
var command_seen: Dictionary = {}
var effects: Array[Dictionary] = []
var presentation_enabled = not OS.get_cmdline_user_args().has("--no-presentation-3d")
var fx_pool = preload("res://Scripts/3D/FXPool3D.gd").new(self)
var connection_pending = false
var status_message = ""
var status_time = 0.0
var training = false
var previous_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
var previous_graphics: Dictionary = {}
var previous_server_relay = true

var arena_controller = preload("res://Scripts/3D/ArenaCombat3D.gd").new(self)

func _ready() -> void:
	name = "Arena3D"
	online.arena=self; add_child(online)
	if multiplayer is SceneMultiplayer: previous_server_relay = multiplayer.server_relay
	selected_skins = SkinCatalog3D.load_choices(skin_profile_path)
	build_library.load_library()
	camera_rig.load_preferences()
	previous_scale_mode = get_window().content_scale_mode
	previous_graphics = RenderQuality.apply(get_viewport())
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	replace_scenery()
	encounter = Encounter.new()
	encounter.arena = self
	add_child(encounter)
	rules = Rules.new()
	rules.arena = self
	add_child(rules)
	camera = Camera3D.new()
	camera.fov = 46
	camera.far = 100
	add_child(camera)
	camera.current = true
	update_camera(1)
	if presentation_enabled:
		var ping_view = preload("res://Scripts/3D/CoopPingView3D.gd").new()
		ping_view.arena = self; add_child(ping_view)
		actor_bars = preload("res://Scripts/3D/ActorBars3D.gd").new()
		actor_bars.arena = self
		add_child(actor_bars)
		hud = Interface.new()
		hud.arena = self
		add_child(hud)
	multiplayer.peer_connected.connect(peer_joined)
	multiplayer.peer_disconnected.connect(peer_left)
	multiplayer.connected_to_server.connect(connected)
	multiplayer.connection_failed.connect(func(): disconnect_game(online.error_message("Não foi possível conectar ao servidor.")))
	multiplayer.server_disconnected.connect(func(): disconnect_game(online.error_message("O anfitrião encerrou a partida.")))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--hero=") and HeroCatalog3D.is_playable(arg.trim_prefix("--hero=")):
			selected_hero = arg.trim_prefix("--hero=")
		if arg == "--3d-solo":
			start_solo.call_deferred()
	show_preview()
	preload("res://Scripts/3D/ReleaseInfo3D.gd").confirm_started(get_tree())

func replace_scenery() -> void:
	camera_rig.restore_occlusion()
	if is_instance_valid(scenery):
		remove_child(scenery)
		scenery.queue_free()
	scenery_location="camp" if camp.active() else selected_arena
	scenery = preload("res://Scripts/3D/CampScenery3D.gd").new() if camp.active() else Scenery.new()
	if not camp.active(): scenery.map_id = selected_arena
	scenery.presentation_enabled = presentation_enabled
	add_child(scenery)

func sync_location() -> void:
	if scenery_location!=("camp" if camp.active() else selected_arena): replace_scenery()

func is_simulating() -> bool: return (phase=="active" or camp.active()) and not online.reconnecting()

func request_camp(action: String, value: Variant = null) -> void:
	if multiplayer.is_server():
		if not camp.command(1,action,value,camp.revision): message("Aguardando a preparação do grupo.")
	else: camp_command.rpc_id(1,action,value,camp.revision)

@rpc("any_peer","call_remote","reliable")
func camp_command(action: String, value: Variant, revision: int) -> void:
	if multiplayer.is_server(): camp.command(multiplayer.get_remote_sender_id(),action,value,revision)

func set_graphics_quality(id: String, persist: bool = true) -> bool:
	if not RenderQuality.select(get_viewport(),id,persist):return false
	for world in scenery.find_children("*","WorldEnvironment",true,false):
		RenderQuality.configure_environment(world.environment)
	if hud!=null:hud.quality_picker.select(RenderQuality.IDS.find(id))
	return true

func select_arena(id: String) -> bool:
	if not multiplayer.is_server() or phase not in ["menu", "lobby", "victory", "defeat"] or id not in ArenaCatalog3D.IDS:
		return false
	if selected_arena == id:
		return true
	selected_arena = id
	arena_revision += 1
	camp.plan_changed()
	rules.stop()
	replace_scenery()
	broadcast_roster()
	return true

func apply_remote_arena(id: String, revision: int) -> bool:
	if id.is_empty():return true
	if id not in ArenaCatalog3D.IDS or revision < remote_arena_revision:return false
	remote_arena_revision = revision
	arena_revision = revision
	if selected_arena != id:
		rules.stop()
		selected_arena = id
		replace_scenery()
	return true

func connected() -> void:
	connection_pending = false
	if hud!=null: hud.home.remember_address()
	choose_hero.rpc_id(1, selected_hero, selected_builds.get(selected_hero,{}), skin_for(selected_hero))
	message("Conectado. Aguardando o anfitrião.")

func select_hero(id: String) -> void:
	if not HeroCatalog3D.is_playable(id) or phase not in ["menu", "lobby"]:
		return
	selected_hero = id
	if phase == "lobby":
		if multiplayer.is_server():
			apply_hero(1,id,selected_builds.get(id,{}),skin_for(id))
		else:
			choose_hero.rpc_id(1,id,selected_builds.get(id,{}),skin_for(id))
	show_preview()

func skin_for(hero: String) -> String:
	return SkinCatalog3D.normalize(hero, selected_skins.get(hero, SkinCatalog3D.ORIGINAL))

func select_skin(id: String) -> bool:
	if phase not in ["menu", "lobby", "victory", "defeat"] or not SkinCatalog3D.available(selected_hero, id):
		return false
	if phase != "menu":
		if multiplayer.is_server():
			if not apply_skin(1, id):
				return false
		else:
			choose_skin.rpc_id(1, id)
	selected_skins[selected_hero] = id
	if SkinCatalog3D.save_choices(selected_skins, skin_profile_path) != OK:
		message("Visual aplicado. Não foi possível salvar a preferência neste computador.")
	if phase == "menu":
		show_preview()
	return true

@rpc("any_peer", "call_remote", "reliable")
func choose_skin(id: String) -> void:
	if multiplayer.is_server():
		apply_skin(multiplayer.get_remote_sender_id(), id)

func apply_skin(sender: int, id: String) -> bool:
	if phase not in ["lobby", "victory", "defeat"] or sender <= 0 or not actors.has(sender):
		return false
	if not actors[sender].set_skin(id):
		return false
	camp.changed_player(sender)
	broadcast_roster()
	return true

@rpc("any_peer", "call_remote", "reliable")
func choose_hero(id: String, build: Dictionary = {}, skin_id: String = "original") -> void:
	if multiplayer.is_server():
		apply_hero(multiplayer.get_remote_sender_id(),id,build,skin_id)

func apply_hero(sender: int,id: String,build: Dictionary = {},skin_id: String = "original") -> bool:
	if not actors.has(sender) or sender <= 0 or (phase != "lobby" and not pending_hero.has(sender)):
		return false
	# An older client may still request the retired character during its first handshake.
	# Keep the party usable, but only admit an active character and its own build.
	if id in HeroCatalog3D.RETIRED and pending_hero.has(sender):
		id=HeroCatalog3D.DEFAULT_HERO; build=TalentTree3D.default_build(id); skin_id=SkinCatalog3D.ORIGINAL
	if not HeroCatalog3D.is_playable(id): return false
	if not TalentTree3D.valid(id,build):return false
	if not SkinCatalog3D.available(id,skin_id):return false
	pending_hero.erase(sender)
	if actors[sender].hero_id != id:
		var point: Vector3 = actors[sender].position
		remove_actor(sender)
		spawn_actor(sender,false,point,id,"boss",build,skin_id)
	else:
		actors[sender].set_build(build)
		actors[sender].set_skin(skin_id)
	camp.changed_player(sender)
	broadcast_roster()
	return true

func select_build(build: Dictionary) -> bool:
	if phase not in ["menu","lobby","victory","defeat"] or not TalentTree3D.valid(selected_hero,build):return false
	selected_builds[selected_hero]=build.duplicate(true)
	if phase=="menu":show_preview()
	if phase!="menu":
		if multiplayer.is_server():return apply_build(1,build)
		choose_build.rpc_id(1,build)
	return true

func prepare_build() -> void:
	if selected_builds.get(selected_hero,{}).is_empty():select_build(TalentTree3D.default_build(selected_hero))

@rpc("any_peer","call_remote","reliable")
func choose_build(build: Dictionary) -> void:
	if multiplayer.is_server():apply_build(multiplayer.get_remote_sender_id(),build)

func apply_build(sender: int,build: Dictionary) -> bool:
	if phase not in ["lobby","victory","defeat"] or sender<=0 or not actors.has(sender):return false
	if not actors[sender].set_build(build):return false
	camp.changed_player(sender)
	broadcast_roster()
	return true

func show_preview() -> void:
	if not presentation_enabled:return
	if is_instance_valid(selection_preview):
		remove_child(selection_preview)
		selection_preview.queue_free()
	selection_preview = HeroCatalog3D.instantiate_model(selected_hero, skin_for(selected_hero))
	selection_preview.position = Vector3(2.0, 0, 1)
	selection_preview.rotation.y = PI - 0.35
	selection_preview.scale = Vector3.ONE * (3.0 if selected_hero == "Aurora" else 1.8)
	add_child(selection_preview)
	var players = selection_preview.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		players[0].get_animation("idle").loop_mode = Animation.LOOP_LINEAR
		players[0].play("idle")
	if selected_builds.get(selected_hero,{}).get("spec","")=="pack" and ResourceLoader.exists("res://Art3D/PackWolf/PackWolf.glb"):
		var pet=HeroCatalog3D.instantiate_model("PackWolf")
		selection_preview.add_child(pet);pet.position=Vector3(0.85,0,0.3)
		var pet_players=pet.find_children("*","AnimationPlayer",true,false)
		if not pet_players.is_empty():pet_players[0].get_animation("idle").loop_mode=Animation.LOOP_LINEAR;pet_players[0].play("idle")

func start_solo() -> void:
	if phase != "menu":
		return
	training = true
	initialize_world()
	start_round()

func start_camp_solo() -> void:
	if phase!="menu": return
	training=true; prepare_build(); initialize_world(); camp.enter()

func host_game() -> Error:
	if phase != "menu":
		return ERR_ALREADY_IN_USE
	var peer = ENetMultiplayerPeer.new()
	var error = peer.create_server(PORT, MAX_PLAYERS - 1)
	if error != OK:
		message("Não foi possível abrir a porta UDP %d." % PORT)
		return error
	# All game messages pass through the host; direct peer relaying is unnecessary.
	if multiplayer is SceneMultiplayer: multiplayer.server_relay = false
	multiplayer.multiplayer_peer = peer
	training = false
	initialize_world()
	camp.enter()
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
	remote_arena_revision = -1
	multiplayer.multiplayer_peer = peer
	message("Conectando…")
	return OK

func initialize_world() -> void:
	spawn_actor(1,false,spawn_point(0),selected_hero,"boss",selected_builds.get(selected_hero,{}),skin_for(selected_hero))
	spawn_actor(-1, true, Vector3(0, 0, -2.0))
	actors[-1].max_hp = 600
	actors[-1].hp = 600
	local_target = -1

func spawn_point(index: int) -> Vector3:
	return [Vector3(-1.1,0,2.5),Vector3(1.1,0,2.5),Vector3(-3.0,0,4),Vector3(3.0,0,4)][clampi(index,0,3)]

func spawn_actor(id: int,is_enemy: bool,point: Vector3,hero: String = HeroCatalog3D.DEFAULT_HERO,kind: String = "boss",build: Dictionary = {},skin_id: String = "original") -> Tiagolas3D:
	var actor = Actor.new()
	actor.configure_hero(hero)
	actor.build=build.duplicate(true) if TalentTree3D.valid(hero,build) and not is_enemy else {}
	actor.name = "Actor_" + str(id)
	actor.arena = self
	actor.actor_id = id
	actor.enemy = is_enemy
	actor.enemy_kind = kind
	actor.skin_id = SkinCatalog3D.normalize(hero, skin_id) if not is_enemy else SkinCatalog3D.ORIGINAL
	actor.position = point
	add_child(actor)
	actors[id] = actor
	return actor

func remove_actor(id: int) -> void:
	if actors.has(id):
		for recipient in actors.values():recipient.barriers.remove_source(id)
		var actor = actors[id]
		remove_child(actor)
		actor.queue_free()
		actors.erase(id)

func peer_joined(id: int) -> void:
	if not multiplayer.is_server() or phase == "menu":
		return
	var occupied = actors.values().filter(func(actor): return not actor.enemy).size()
	if occupied >= MAX_PLAYERS: return
	var slot = 0
	while slot in spawn_slots.values(): slot += 1
	spawn_slots[id] = slot
	spawn_actor(id, false, camp.spawn(slot) if camp.active() else spawn_point(slot))
	if camp.active(): camp.refill(id); camp.plan_changed()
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
	spawn_slots.erase(id)
	command_queue.clear(id)
	if camp.active(): camp.plan_changed()
	director.support.rescues.erase(id)
	broadcast_roster()
	message("O aliado saiu da sala.")

func broadcast_roster() -> void:
	if has_network():
		roster_revision += 1
		snapshot_serial += 1
		var states = pack_actors()
		for id in connected_peers():
			receive_roster.rpc_id(id,states, phase, round_id, snapshot_serial, encounter.pack(), selected_arena, arena_revision, rules.pack(), roster_revision)

func connected_peers() -> Array:
	var result: Array = []
	if online.active():
		for id in multiplayer.get_peers():
			if online.peer_available(id): result.append(id)
		return result
	if not multiplayer.multiplayer_peer is ENetMultiplayerPeer: return result
	for id in multiplayer.get_peers():
		var remote = multiplayer.multiplayer_peer.get_peer(id)
		if remote != null and remote.get_state()==ENetPacketPeer.STATE_CONNECTED and remote.get_channels()>0: result.append(id)
	return result

func has_network() -> bool: return online.active() or multiplayer.multiplayer_peer is ENetMultiplayerPeer

@rpc("any_peer","call_remote","reliable")
func relay_resync() -> void:
	if online.active() and multiplayer.is_server() and actors.has(multiplayer.get_remote_sender_id()): broadcast_roster()

func pack_actors() -> Array:
	var result: Array = []
	for actor in actors.values():
		result.append(actor.snapshot())
	return result

@rpc("authority", "call_remote", "reliable")
func receive_roster(states: Array, new_phase: String, new_round: int, serial: int, boss_state: Dictionary, map_id: String = "", revision: int = -1, map_state: Dictionary = {}, definition_revision: int = 0) -> void:
	if new_round < round_id or (new_round == round_id and serial < last_serial):
		return
	if not apply_remote_arena(map_id, revision):return
	replication.accept_roster(states,definition_revision)
	apply_actor_states(states, true)
	phase = new_phase
	round_id = new_round
	last_serial = serial
	encounter.unpack(boss_state)
	sync_location()
	rules.unpack(map_state)
	select_valid_target()

func apply_actor_states(states: Array, immediate: bool) -> void:
	var ids: Array = []
	for state in states:
		var id = int(state.id)
		ids.append(id)
		if actors.has(id) and (actors[id].hero_id != state.get("hero", HeroCatalog3D.DEFAULT_HERO) or actors[id].enemy_kind != state.get("enemy_kind", "boss")):
			remove_actor(id)
		if not actors.has(id):
			spawn_actor(id, bool(state.enemy), state.p, state.get("hero", HeroCatalog3D.DEFAULT_HERO), state.get("enemy_kind", "boss"), {}, state.get("skin", "original"))
		actors[id].apply_snapshot(state, immediate)
	for id in actors.keys():
		if not ids.has(id):
			remove_actor(id)

func select_valid_target() -> void:
	if actors.has(local_target) and actors[local_target].alive():return
	local_target = 0
	for actor in actors.values():
		if actor.enemy and actor.alive():
			local_target = actor.actor_id
			break

@rpc("authority", "call_remote", "unreliable_ordered", 1)
func receive_snapshot(states: Array, new_phase: String, new_round: int, serial: int, boss_state: Dictionary, map_id: String = "", revision: int = -1, map_state: Dictionary = {}) -> void:
	if new_round < round_id or serial <= last_serial:
		return
	if not apply_remote_arena(map_id, revision):return
	last_serial = serial
	round_id = new_round
	phase = new_phase
	apply_actor_states(states, false)
	encounter.unpack(boss_state)
	sync_location()
	rules.unpack(map_state)
	select_valid_target()

func snapshot_packet() -> PackedByteArray:
	return replication.encode(self)

func decode_frame(packet: PackedByteArray) -> void:
	replication.decode(self,packet)

@rpc("authority","call_remote","unreliable_ordered",1)
func receive_frame(packet: PackedByteArray) -> void:
	decode_frame(packet)

@rpc("authority","call_remote","reliable",1)
func receive_large_frame(packet: PackedByteArray) -> void:
	decode_frame(packet)

@rpc("authority","call_remote","unreliable",3)
func receive_frame_chunk(serial: int, part: int, count: int, bytes: PackedByteArray) -> void:
	replication.receive_chunk(self,serial,part,count,bytes)

func start_round() -> void:
	if not multiplayer.is_server() or phase not in ["menu", "lobby", "victory", "defeat"]:
		return
	if not director.prepare_round(): return
	command_queue.clear()
	round_id += 1
	threat.clear();taunts.clear()
	phase = "active"
	camp.enabled=false; camp.ready.clear(); sync_location()
	input_seen.clear()
	last_input.clear()
	input_time = 0
	command_seen.clear()
	local_attacking = false
	var slot = 0
	for actor in actors.values():
		if actor.enemy:
			actor.max_hp = director.boss_health()
			actor.position = Vector3(0, 0, -2)
		else:
			actor.position = spawn_point(slot)
			slot += 1
		actor.reset_combat()
	encounter.reset()
	clear_effects()
	rules.start_round()
	director.begin_round()
	broadcast_roster()

func finish_round(result: String) -> void:
	if phase != "active" or not multiplayer.is_server():
		return
	phase = result
	director.finish(result)
	command_queue.clear()
	director.support.rescues.clear()
	threat.clear();taunts.clear()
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
	rules.stop()
	broadcast_roster()

func _physics_process(delta: float) -> void:
	status_time = maxf(0, status_time - delta)
	if online.reconnecting():
		for actor in actors.values():
			actor.move_input=Vector2.ZERO; actor.auto_attack=false; actor.velocity=Vector3.ZERO
		return
	if multiplayer.is_server():
		for id in taunts.keys():
			taunts[id].time-=delta
			if taunts[id].time<=0:taunts.erase(id)
	if is_simulating():
		input_time -= delta
		var direction = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if not presentation_enabled or (hud!=null and hud.has_text_focus()):
			direction = Vector2.ZERO
		var current_input = [direction, local_target, local_attacking and aiming_skill.is_empty() and (hud==null or not hud.has_text_focus()), round_id]
		if multiplayer.is_server():
			accept_input(1, direction, local_target, current_input[2], round_id)
		elif input_time <= 0 or current_input != last_input:
			input_time = 0.05
			server_input.rpc_id(1, direction, local_target, current_input[2], round_id)
		last_input = current_input
		if multiplayer.is_server():
			for actor in actors.values():
				if not actor.enemy and Time.get_ticks_msec() - int(input_seen.get(actor.actor_id, 0)) > 350:
					actor.move_input = Vector2.ZERO
					actor.auto_attack = false
				actor.server_tick(delta)
			command_queue.tick(self,delta)
			if phase=="active":
				director.tick(delta)
				if director.mode != "practice" and not director.is_event(): encounter.server_tick(delta)
				if director.mode != "practice": rules.tick(delta)
				if not actors[-1].alive() and rules.stage != "waves" and not director.is_event():
					finish_round("victory")
				elif living_players().is_empty():
					finish_round("defeat")
	if multiplayer.is_server() and phase != "menu":
		send_time -= delta
		if send_time <= 0:
			send_time = 0.05
			snapshot_serial += 1
			if has_network():
				replication.send(self)

@rpc("any_peer", "call_remote", "unreliable_ordered", 2)
func server_input(direction: Vector2, target: int, attacking: bool, token: int) -> void:
	if multiplayer.is_server():
		accept_input(multiplayer.get_remote_sender_id(), direction, target, attacking, token)

func accept_input(sender: int, direction: Vector2, target: int, attacking: bool, token: int) -> bool:
	if not is_simulating() or token != round_id or not actors.has(sender) or sender <= 0 or not direction.is_finite():
		return false
	var actor = actors[sender]
	if not actor.alive():
		return false
	actor.move_input = direction.limit_length(1.0)
	actor.target_id = target if actors.has(target) else 0
	actor.auto_attack = attacking and not (camp.active() and camp.ready.get(sender,false))
	input_seen[sender] = Time.get_ticks_msec()
	return true

func request_skill(skill: String) -> void:
	if not is_simulating():
		return
	var actor = actors.get(multiplayer.get_unique_id())
	if actor == null or skill not in actor.skill_ids() + ["interrupt"]:
		return
	aiming_skill = ""
	if actor.ability(skill).get("mode", "") == "GROUND":
		aiming_skill = skill
		message("Escolha a área • clique confirma • Esc / botão direito cancela")
		return
	var chosen = actor.actor_id if actor.ability(skill).get("mode","")=="ALLY" and Input.is_action_pressed("self_cast") else local_target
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
	if not is_simulating() or token != round_id or sender <= 0 or not actors.has(sender):
		return "Comando fora da partida"
	if camp.active() and camp.ready.get(sender,false): return "Desmarque pronto para treinar."
	var now = Time.get_ticks_msec()
	if now - int(command_seen.get(sender, -1000)) < 100:
		return ""
	command_seen[sender] = now
	director.support.rescues.erase(sender)
	if skill == "interrupt":
		if camp.active(): return "O manequim não conjura habilidades."
		return encounter.interrupt(actors[sender])
	if command_queue.offer(actors[sender],skill,target,point,token): return "Próxima habilidade preparada"
	var result: String = actors[sender].cast(skill, target, point)
	if result.is_empty() and phase=="active": director.metrics.cast(actors[sender],skill)
	return result

@rpc("authority", "call_remote", "reliable")
func command_result(result: String) -> void:
	message(result)

func hit(source: Tiagolas3D,target: Tiagolas3D,amount: int,critical: bool = false,redirected: bool = false,blockable: bool = true) -> bool:
	return arena_controller.hit(source, target, amount, critical, redirected,blockable)

func has_aura(recipient: Tiagolas3D) -> bool:
	return arena_controller.has_aura(recipient)

func heal(source: Tiagolas3D, recipient: Tiagolas3D, amount: int) -> int:
	return arena_controller.heal(source, recipient, amount)

func add_threat(source: Tiagolas3D,target: Tiagolas3D,amount: float) -> void:
	arena_controller.add_threat(source, target, amount)

func taunt(source: Tiagolas3D,target: Tiagolas3D,duration: float) -> void:
	arena_controller.taunt(source, target, duration)

func pick_target(enemy: Tiagolas3D,players: Array):
	return arena_controller.pick_target(enemy, players)

func group_reduction(target: Tiagolas3D) -> float:
	return arena_controller.group_reduction(target)

func has_sight(source: Tiagolas3D, target: Tiagolas3D) -> bool:
	return arena_controller.has_sight(source, target)

func projectile(source: int,target: int,color: Color,kind: String = "shadow_bolt",duration: float = 0.3,windup: float = 0.0,origin: Vector3 = Vector3(INF,INF,INF)) -> void:
	if not origin.is_finite():origin=actors[source].weapon_position()
	projectile_event(source, target, color, kind, duration, origin, round_id, windup)
	if has_network():
		projectile_event.rpc(source, target, color, kind, duration, origin, round_id, windup)

@rpc("authority", "call_remote", "unreliable")
func projectile_event(source: int, target: int, color: Color, kind: String = "shadow_bolt", duration: float = 0.3, origin: Vector3 = Vector3(INF, INF, INF), token: int = -1, windup: float = 0.0) -> void:
	if not presentation_enabled:return
	if DisplayServer.get_name() == "headless" or not is_simulating() or (token >= 0 and token != round_id) or not actors.has(source) or not actors.has(target):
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
func damage_event(point: Vector3, amount: int, enemy_hit: bool, healing: bool = false, critical: bool = false) -> void:
	if not presentation_enabled:return
	var controlled = actors.get(multiplayer.get_unique_id())
	if controlled != null and not healing and amount >= 20 and controlled.position.distance_to(point) < (4.0 if enemy_hit else 0.6):
		camera_rig.impact(0.048 if critical else 0.030)
	if DisplayServer.get_name() == "headless":
		return
	var label = Label3D.new()
	label.text = ("+" if healing else "") + str(amount) + ("!" if critical else "")
	label.font_size = 64 if critical else 52
	label.pixel_size = 0.009
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = Color("8cf0ac") if healing else (Color("ffd28a") if enemy_hit else Color("ff7975"))
	if critical:
		label.modulate = Color("c1f5ff")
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

func request_interaction() -> void:
	if camp.active():
		if hud!=null: hud.camp_ui.interact()
		return
	if phase != "active":return
	if multiplayer.is_server():
		message(interact_or_rescue(1))
	else:
		server_interaction.rpc_id(1, round_id)

@rpc("any_peer", "call_remote", "reliable")
func server_interaction(token: int) -> void:
	if not multiplayer.is_server() or token != round_id:return
	var sender = multiplayer.get_remote_sender_id()
	command_result.rpc_id(sender, interact_or_rescue(sender))

func interact_or_rescue(sender: int) -> String:
	if director.support.begin_rescue(sender): return "Resgatando aliado • permaneça parado por 3 s"
	return rules.interact(sender)

func request_ping(point: Vector3) -> void:
	if multiplayer.is_server(): director.support.ping(1,point,round_id)
	else: server_ping.rpc_id(1,point,round_id)

@rpc("any_peer","call_remote","reliable")
func server_ping(point: Vector3, token: int) -> void:
	if multiplayer.is_server(): director.support.ping(multiplayer.get_remote_sender_id(),point,token)

@rpc("any_peer","call_local","reliable")
func choose_blessing(id: String, token: int) -> void:
	if multiplayer.is_server():
		var sender = multiplayer.get_remote_sender_id()
		director.choose_blessing(sender if sender != 0 else 1,id,token)

func request_blessing(id: String) -> void:
	if multiplayer.is_server(): director.choose_blessing(1,id,round_id)
	else: choose_blessing.rpc_id(1,id,round_id)

func steer(origin: Vector3, destination: Vector3) -> Vector3:
	var from = Vector2(origin.x,origin.z)
	var to = Vector2(destination.x,destination.z)
	var obstacles: Array = []
	for shape in ArenaCatalog3D.obstacles(selected_arena):obstacles.append(shape.grow(.58))
	for rect in obstacles:
		if rect.has_point(from):
			var exits = [Vector2(rect.position.x-.07,from.y),Vector2(rect.end.x+.07,from.y),Vector2(from.x,rect.position.y-.07),Vector2(from.x,rect.end.y+.07)]
			exits.sort_custom(func(a,b): return a.distance_squared_to(from)<b.distance_squared_to(from))
			return Vector3(exits[0].x-from.x,0,exits[0].y-from.y).normalized()
	if path_clear(from,to,obstacles):return origin.direction_to(destination)
	var nodes: Array = [from,to]
	for rect in obstacles:
		for point in [rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)]:
			nodes.append(point+(point-rect.get_center()).normalized()*.08)
	var distances = [];var previous = [];var visited = []
	for index in nodes.size():
		distances.append(0.0 if index==0 else INF);previous.append(-1);visited.append(false)
	for iteration in nodes.size():
		var current = -1
		for index in nodes.size():
			if not visited[index] and (current<0 or distances[index]<distances[current]):current=index
		if current<0 or is_inf(distances[current]) or current==1:break
		visited[current]=true
		for next in nodes.size():
			if visited[next] or not path_clear(nodes[current],nodes[next],obstacles):continue
			var cost = distances[current]+nodes[current].distance_to(nodes[next])
			if cost<distances[next]:distances[next]=cost;previous[next]=current
	var step = 1
	while previous[step]>0:step=previous[step]
	var point: Vector2 = nodes[step]
	return Vector3(point.x-from.x,0,point.y-from.y).normalized()

func path_clear(from: Vector2, to: Vector2, obstacles: Array) -> bool:
	var direction = to-from
	for rect in obstacles:
		var low = 0.0;var high = 1.0
		for axis in 2:
			if absf(direction[axis])<.00001:
				if from[axis]<rect.position[axis] or from[axis]>rect.end[axis]:low=2;break
			else:
				var first = (rect.position[axis]-from[axis])/direction[axis]
				var last = (rect.end[axis]-from[axis])/direction[axis]
				low=maxf(low,minf(first,last));high=minf(high,maxf(first,last))
		if low<=high:return false
	return true

func effect(skill: String, id: int, target: int = 0, point: Vector3 = Vector3(INF, INF, INF)) -> void:
	visual_effect(skill, id, target, point, round_id)
	if has_network():
		visual_effect.rpc(skill, id, target, point, round_id)

@rpc("authority", "call_remote", "unreliable")
func visual_effect(skill: String, id: int, target: int = 0, point: Vector3 = Vector3(INF, INF, INF), token: int = -1) -> void:
	if not presentation_enabled or effects.size()>=RenderQuality.settings().effects:return
	if not actors.has(id) or not is_simulating() or (token >= 0 and token != round_id):
		return
	var actor = actors[id]
	if skill=="aff_epidemic":target=id
	var color = Color("ff8473") if actor.enemy else Color(HeroCatalog3D.HEROES[actor.hero_id].color)
	if skill.begins_with("blood_"):color=Color("c83758")
	if skill.begins_with("storm_"):color=Color("8be1ff")
	var original=skill
	if id == multiplayer.get_unique_id() and original in ["twin_cross", "fury_slam", "blade_dance", "bladestorm", "divine_dawn", "holy_dawn", "art_rocket", "storm_tempest", "blizzard", "marks_rain"]:
		camera_rig.impact(0.045)
	if skill in ["pack_bite","pack_pounce"]:return # The wolf animates the command when it reaches its victim.
	if skill=="pack_impact":skill="impact"
	if skill=="venge_debt_burst":skill="ice_shatter"
	if TalentTree3D.SKILLS.has(skill) and actor.hero_id not in ["Samira","Rafaelton"]:
		var aliases={"aff_corruption":"corruption","aff_agony":"curse_of_death","aff_haunt":"shadow_bolt","aff_epidemic":"soul_reap","dest_bolt":"shadow_bolt","dest_chaos":"shadow_bolt","dest_cataclysm":"valve_burst","dest_veil":"blade_guard","guard_taunt":"blade_guard","guard_wall":"arrow_rain","prot_ground":"arrow_rain","holy_beacon":"holy_light","holy_pulse":"divine_dawn","holy_dawn":"divine_dawn","holy_communion":"holy_light","blood_rend":"twin_cross","blood_leech":"second_wind","blood_hemorrhage":"twin_cross","blood_dance":"blade_dance","marks_disengage":"steel_step","storm_bolt":"frost_lance","storm_chain":"lightning_impact","storm_step":"steel_step","storm_tempest":"storm_tempest","storm_judgment":"lightning_impact"}
		skill=aliases.get(skill,TalentTree3D.ability(skill).animation)
		if original in ["fury_slam","art_grenade","art_rocket"]:skill="valve_burst"
		if original=="marks_rain":skill="arrow_rain"
		if original=="prot_ground":
			skill="consecration"
			if actor.ability(original).mode=="SELF":point=actor.position
		if original in ["pack_recall","pack_hunt"]:skill="blade_guard";target=id
	var boss_aliases = {"jefferson_hammer":"valve_burst","jefferson_furnace":"jefferson_lance","jefferson_overheat":"valve_burst","jefferson_broadside":"jefferson_lance","jefferson_tide":"storm_tempest","jefferson_storm_mark":"storm_tempest","jefferson_rift":"jefferson_rupture","jefferson_arcane_storm":"storm_tempest"}
	if boss_aliases.has(skill):
		skill = boss_aliases[skill]
		color = Color(BossCatalog3D.definition(actor.enemy_kind).color)
	if skill.begins_with("jefferson_"):
		color = Color("7ddcff") if skill == "jefferson_lance" else Color("bc73ff")
	elif skill == "second_wind":
		color = Color("a1efb5")
	elif actor.hero_id == "Charger":
		color = Color("ffe6a1")
	if original.begins_with("guard_"):color=Color("8bc4ed")
	if original.begins_with("blood_"):color=Color("c83758")
	var profile = EffekseerVFX3D.event_asset(original,"Jefferson" if actor.enemy and actor.enemy_kind=="boss" else actor.hero_id,actor.build.get("spec",""))
	var node = fx_pool.acquire(skill, color,profile)
	if node.native_vfx!=null and original in ["impact","healing_received","shield_absorb"]:node.native_vfx.scale=Vector3.ONE*(.85 if original=="impact" else .95)
	var recipient = actors.get(target, actor)
	if skill in ["raider_cut","raider_slash","virt_note","virt_chord","virt_crescendo","virt_echo","virt_repeat","maestro_mend","maestro_guard","jarl_strike","jarl_block","jarl_challenge"]:
		recipient.add_child(node);node.position.y=recipient.effect_height()*.65
	elif skill in ["raider_banner","jarl_palisade","maestro_refrain","maestro_stage"] and point.is_finite():
		add_child(node);node.position=point
	elif skill in ["impact", "holy_light", "corruption", "curse_of_death", "soul_reap", "ice_shatter", "ice_critical", "lightning_impact","chaos_impact","shield_absorb","healing_received"]:
		recipient.add_child(node)
		if skill in ["impact", "ice_shatter", "ice_critical", "lightning_impact","shield_absorb","healing_received"]:
			node.position.y = recipient.effect_height()
	elif skill == "jefferson_lance" and point.is_finite():
		add_child(node)
		node.position = actor.position
		var direction = actor.position.direction_to(point)
		node.rotation.y = atan2(-direction.x, -direction.z)
	elif skill in ["field_beacon", "valve_burst", "consecration", "arrow_rain", "jefferson_rupture", "blizzard", "storm_tempest"] and point.is_finite():
		add_child(node)
		node.position = point
	elif skill == "overload" and actor.kit:
		add_child(node)
		node.position = actor.kit.beacon
	elif skill in ["shadow_bolt", "judgement", "aimed_shot", "poison_arrow", "multishot", "rivet_shot", "twin_cross", "cleave", "frost_lance"]:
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
			fx_pool.release(item.node)
	effects.clear()

func _process(delta: float) -> void:
	sync_location()
	var controlled = actors.get(multiplayer.get_unique_id())
	if not is_simulating() or (controlled != null and not controlled.alive()):
		aiming_skill = ""
	if is_instance_valid(selection_preview):
		selection_preview.visible = phase == "menu"
	for actor in actors.values():
		actor.update_presentation(delta)
	if presentation_enabled:
		update_camera(delta)
		update_ground_marker()
	for index in range(effects.size() - 1, -1, -1):
		var item = effects[index]
		item.time -= delta
		if not is_instance_valid(item.node) or item.time <= 0 or not is_simulating() or not actors.has(item.owner) or not actors[item.owner].alive():
			if is_instance_valid(item.node):
				fx_pool.release(item.node)
			effects.remove_at(index)
		else:
			item.node.advance(delta)

func update_camera(delta: float) -> void:
	camera_rig.update(self, delta)

func _unhandled_input(event: InputEvent) -> void:
	if not presentation_enabled:return
	if event.is_action_pressed("ui_cancel") and hud.home.online_panel.visible:
		hud.home.close_online(); get_viewport().set_input_as_handled(); return
	if event.is_action_pressed("ui_cancel") and hud.home.join_panel.visible:
		hud.home.close_join()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel") and hud.camp_ui.has_modal():
		hud.camp_ui.close_plan(); get_viewport().set_input_as_handled(); return
	if event.is_action_pressed("ui_cancel") and aiming_skill.is_empty():
		hud.adventure.toggle_settings()
		get_viewport().set_input_as_handled()
		return
	if hud.has_text_focus(): return
	if event.is_action_pressed("party_ping") and not event.is_echo() and not hud.has_text_focus():
		request_ping(ground_point(get_viewport().get_mouse_position()))
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E and not hud.has_text_focus():
		request_interaction()
		return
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
	ground_marker.visible = not aiming_skill.is_empty() and is_simulating()
	if ground_marker.visible:
		var point = ground_point(get_viewport().get_mouse_position())
		if point.is_finite():
			ground_marker.position = point + Vector3.UP * 0.04
			var controlled=actors.get(multiplayer.get_unique_id())
			var radius = float(controlled.ability(aiming_skill).radius if controlled!=null else HeroCatalog3D.ability(aiming_skill).radius) * 0.01
			ground_marker.scale = Vector3(radius, 1, radius)

func message(value: String) -> void:
	if not value.is_empty():
		status_message = value
		status_time = 5.0

func disconnect_game(reason: String = "") -> void:
	online.close()
	command_queue.clear()
	camp.enabled=false; camp.ready.clear(); camp.revision+=1
	spawn_slots = {1:0}
	director.started = false; director.completed = false; director.step = 0
	director.blessings.clear(); director.choices.clear(); director.support.reset(); director.metrics.report.clear()
	replication.reset()
	roster_revision = 0
	camera_rig.reset(zoom)
	last_input.clear()
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	for actor in actors.values():
		actor.queue_free()
	actors.clear()
	phase = "menu"
	sync_location()
	connection_pending = false
	last_serial = -1
	local_attacking = false
	aiming_skill = ""
	pending_hero.clear()
	encounter.reset()
	rules.stop()
	remote_arena_revision = -1
	clear_effects()
	message(reason)


func _exit_tree() -> void:
	online.close()
	camera_rig.restore_occlusion()
	RenderQuality.restore(get_viewport(), previous_graphics)
	get_window().content_scale_mode = previous_scale_mode
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if multiplayer is SceneMultiplayer: multiplayer.server_relay = previous_server_relay
