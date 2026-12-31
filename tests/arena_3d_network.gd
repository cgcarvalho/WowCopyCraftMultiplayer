extends Node

var arena: Node3D
var failures = 0
var stage = 0
var remote_id = 0
var started_at = 0
var server = false
var previous_peer = 0

func check(condition: bool, title: String) -> void:
	if condition:
		print("PASS: " + title)
	else:
		failures += 1
		push_error("FAIL: " + title)

func _ready() -> void:
	started_at = Time.get_ticks_msec()
	server = OS.get_cmdline_user_args().has("--server")
	arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	if server: arena.selected_hero="Tiagolas" # Internal combat fixture; never selected through the game UI or RPC.
	add_child(arena)
	if server:
		check(arena.host_game() == OK, "3D host opens ENet UDP 8083")
		arena.start_round()
		var hero = arena.actors[1]
		hero.position = Vector3(-5, 0, 4)
		hero.fury = 100
		hero.cadence = 2
		hero.cadence_time = 30
		hero.cast("blade_guard", 1)
		arena.actors[-1].hp = 573
		print("ARENA3D_NETWORK_SERVER_READY")
	else:
		check(arena.join_game("127.0.0.1") == OK, "second Godot process connects")
		await client_flow()

func _process(_delta: float) -> void:
	if Time.get_ticks_msec() - started_at > 45000:
		push_error("3D network test timeout at stage " + str(stage))
		get_tree().quit(1)
	if server and arena != null and arena.phase == "active":
		# Keep damage deterministic while exercising the production network and physics paths.
		arena.encounter.melee_cooldown = 999
		arena.encounter.cast_cooldown = 999

func client_flow() -> void:
	await wait_for(func(): return arena.actors.size() == 3)
	var own_id = multiplayer.get_unique_id()
	previous_peer = own_id
	check(arena.phase == "active" and arena.round_id == 1, "late join enters active round")
	check(arena.actors[-1].hp == 573 and arena.actors[-1].max_hp == 600, "late join preserves existing boss health")
	check(arena.actors[1].fury == 70 and arena.actors[1].cadence == 2 and arena.actors[1].shield == 24, "late join receives host Fury, Cadence and active guard")
	check(float(arena.actors[1].cooldowns.get("blade_guard", 0)) > 12, "late join receives live cooldown")
	await request_stage(1)
	var start = arena.actors[own_id].position
	Input.action_press("move_right")
	await get_tree().create_timer(0.35).timeout
	check(arena.actors[own_id].velocity.x > 2.5 and absf(arena.actors[own_id].velocity.z) < 0.1, "client receives the real movement vector for directional footwork")
	Input.action_release("move_right")
	await get_tree().create_timer(0.25).timeout
	var moved = arena.actors[own_id].position.x - start.x
	check(moved > 0.65 and moved < 1.4, "client WASD input moves on server and returns in snapshots")
	await request_stage(2)
	arena.local_attacking = true
	await get_tree().create_timer(1.5).timeout
	arena.local_attacking = false
	await get_tree().create_timer(0.2).timeout
	check(arena.actors[-1].hp == 580, "network basic attack resolves two pairs without duplicate hits")
	check(arena.actors[own_id].fury == 20 and arena.actors[own_id].cadence == 2, "network basic hits synchronize Fury and Cadence")
	await request_stage(3)
	arena.request_skill("twin_cross")
	await get_tree().create_timer(0.25).timeout
	arena.request_skill("twin_cross")
	await get_tree().create_timer(0.2).timeout
	check(arena.actors[-1].hp == 570 and arena.actors[own_id].cadence == 0, "client Corte consumes stacks and deals thirty damage once")
	check(float(arena.actors[own_id].cooldowns.get("twin_cross", 0)) > 5, "repeated client cast cannot bypass cooldown")
	await request_stage(4)
	arena.request_skill("blade_guard")
	await get_tree().create_timer(0.25).timeout
	check(arena.actors[own_id].fury == 70 and arena.actors[own_id].shield == 24, "client guard request spends resource on server")
	await request_stage(5)
	check(arena.actors[own_id].shield == 8 and arena.actors[own_id].fury == 82 and arena.actors[-1].hp == 592, "guard absorption and one riposte agree on both peers")
	await request_stage(6)
	arena.request_skill("steel_step")
	await get_tree().create_timer(1.15).timeout
	check(arena.actors[-1].hp == 590 and arena.actors[own_id].fury == 10, "client dash generates one authoritative impact")
	check(arena.actors[own_id].position.distance_to(arena.actors[-1].position) < 1.3, "server dash position is replicated to client")
	await request_stage(7)
	arena.request_skill("blade_dance")
	await get_tree().create_timer(0.3).timeout
	check(arena.actors[own_id].fury == 35 and arena.actors[own_id].pose == "blade_dance" and arena.actors[own_id].pose_serial > 0, "ultimate resource and dedicated animation state synchronize")
	await get_tree().create_timer(4.0).timeout
	check(arena.actors[-1].hp == 552, "network ultimate produces exactly eight pulses")
	await request_stage(8)
	check(arena.encounter.kind == "channel", "boss telegraph and cast timer reach client")
	check(arena.actors[-1].pose == "prepare_channel" and arena.actors[-1].skeleton.get_bone_count() == 20, "Jefferson model and Cataclysm preparation synchronize")
	arena.request_skill("interrupt")
	await get_tree().create_timer(0.25).timeout
	check(arena.encounter.kind.is_empty() and float(arena.encounter.interrupts.get(own_id, 0)) > 15, "client F interrupts channel on server")
	check(arena.actors[-1].pose == "interrupted", "boss interruption animation reaches client")
	var old_round = arena.round_id
	await request_stage(9)
	check(arena.round_id == old_round + 1 and arena.actors[own_id].hp == 140 and arena.actors[own_id].fury == 0 and arena.actors[own_id].cooldowns.is_empty(), "reset is synchronized to client")
	arena.server_command.rpc_id(1, "twin_cross", -1, old_round)
	arena.server_input.rpc_id(1, Vector2(NAN, INF), -1, true, arena.round_id)
	await get_tree().create_timer(0.2).timeout
	check(arena.actors[-1].hp == 1000 and arena.actors[own_id].cooldowns.is_empty(), "stale command and nonfinite movement do not alter new round")
	arena.disconnect_game()
	await get_tree().create_timer(0.4).timeout
	check(arena.phase == "menu" and arena.actors.is_empty(), "client disconnect clears local session")
	check(arena.join_game("127.0.0.1") == OK, "client reconnects without restarting Godot")
	await wait_for(func(): return arena.actors.size() == 3 and arena.phase == "active")
	own_id = multiplayer.get_unique_id()
	check(arena.round_id == 2 and arena.actors[-1].hp == 1000 and arena.actors[own_id].hero_id==HeroCatalog3D.DEFAULT_HERO, "reconnect receives current round and an active roster hero")
	check(arena.actors[own_id].fury == 0 and arena.actors[own_id].cooldowns.is_empty(), "reconnect has no stale resources or cooldowns")
	finish.rpc_id(1, failures)
	await get_tree().create_timer(0.25).timeout
	print("ARENA3D_NETWORK_CLIENT_PASS" if failures == 0 else "ARENA3D_NETWORK_CLIENT_FAIL")
	get_tree().quit(1 if failures else 0)

func request_stage(number: int) -> void:
	prepare.rpc_id(1, number)
	await wait_for(func(): return stage >= number)
	await get_tree().create_timer(0.08).timeout

func wait_for(predicate: Callable) -> void:
	var deadline = Time.get_ticks_msec() + 6000
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	check(predicate.call(), "network stage completed")

@rpc("any_peer", "call_remote", "reliable")
func prepare(number: int) -> void:
	if not server:
		return
	remote_id = multiplayer.get_remote_sender_id()
	check(arena.actors.has(remote_id) and arena.actors.size() == 3, "server recognizes exactly two player actors")
	if number==1:
		# This suite isolates the legacy dual-hit simulation and wire format. The
		# production selection handshake still admits only the six active heroes.
		var point: Vector3=arena.actors[remote_id].position
		arena.remove_actor(remote_id); arena.spawn_actor(remote_id,false,point,"Tiagolas")
	var hero = arena.actors[remote_id]
	var host = arena.actors[1]
	var boss = arena.actors[-1]
	if number == 3:
		check(boss.hp == 580 and hero.fury == 20 and hero.cadence == 2, "server confirms basic attack state")
	if number == 4:
		check(boss.hp == 570 and hero.cadence == 0, "server confirms empowered Corte and cooldown rejection")
	if number == 5:
		check(hero.shield == 24 and hero.fury == 70, "server owns guard activation")
		arena.hit(boss, hero, 8)
		arena.hit(boss, hero, 8)
	elif number == 8:
		check(boss.hp == 552 and hero.fury == 35, "server confirms eight-pulse ultimate")
		arena.encounter.begin_cast("channel", boss, hero)
	elif number == 9:
		check(arena.encounter.kind.is_empty() and arena.encounter.interrupts.has(remote_id), "server confirms interruption")
		arena.finish_round("defeat")
		arena.start_round()
	else:
		for actor in [hero, host, boss]:
			actor.reset_combat()
		boss.position = Vector3(0, 0, -1)
		hero.position = Vector3(0.6, 0, 0)
		host.position = Vector3(-0.6, 0, 0)
		arena.encounter.reset()
		if number in [3, 4, 7]:
			hero.fury = 100
		if number == 3:
			hero.cadence = 3
			hero.cadence_time = 4
		if number == 6:
			hero.position = Vector3(0, 0, 2)
			host.position = Vector3(-5, 0, 5)
	stage = number
	arena.broadcast_roster()
	stage_ready.rpc_id(remote_id, number)

@rpc("authority", "call_remote", "reliable")
func stage_ready(number: int) -> void:
	stage = number

@rpc("any_peer", "call_remote", "reliable")
func finish(client_failures: int) -> void:
	if not server:
		return
	check(arena.actors.size() == 3 and arena.round_id == 2, "server removes disconnected actor and admits reconnect")
	check(client_failures == 0, "client verification completed without failures")
	print("ARENA3D_NETWORK_SERVER_PASS" if failures == 0 else "ARENA3D_NETWORK_SERVER_FAIL")
	await get_tree().create_timer(0.5).timeout
	get_tree().quit(1 if failures else 0)
