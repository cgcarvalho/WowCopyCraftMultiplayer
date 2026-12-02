extends Node

var arena
var server = false
var failures = 0
var confirmed = 0
var started = 0

func check(condition: bool, title: String) -> void:
	if condition:print("PASS: " + title)
	else:
		failures += 1
		push_error("FAIL: " + title)

func until(predicate: Callable) -> void:
	var deadline = Time.get_ticks_msec() + 6000
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		await get_tree().create_timer(0.01).timeout
	if not predicate.call():
		push_error("Gandalfalo synchronization timeout, stage " + str(confirmed))
		get_tree().quit(1)

func own():
	return arena.actors.get(multiplayer.get_unique_id())

func _ready() -> void:
	started = Time.get_ticks_msec()
	server = OS.get_cmdline_user_args().has("--server")
	arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	arena.select_arena("forge")
	arena.select_hero("Gandalfalo")
	if server:
		check(arena.host_game() == OK, "Gandalfalo host starts an ENet room")
		arena.start_round()
		arena.actors[-1].max_hp = 10000
		arena.actors[-1].hp = 10000
		var host = arena.actors[1]
		host.kit.apply_frost(-1)
		host.kit.crystals = 2
		host.kit.crystal_time = 10
		host.cast("glacial_armor", 1)
		print("GANDALFALO3D_NETWORK_SERVER_READY")
	else:
		check(arena.join_game("127.0.0.1") == OK, "second frost mage joins the current fight")
		await flow()

func _process(_delta: float) -> void:
	if Time.get_ticks_msec() - started > 40000:
		push_error("Gandalfalo network test timeout")
		get_tree().quit(1)
	if server and arena != null and arena.phase == "active":
		arena.encounter.cast_cooldown = 999
		arena.encounter.melee_cooldown = 999

func setup_stage(value: int) -> void:
	stage.rpc_id(1, value)
	await until(func(): return confirmed == value)
	await get_tree().create_timer(0.1).timeout

func flow() -> void:
	await until(func(): return own() != null and own().hero_id == "Gandalfalo" and arena.actors[1].hero_id == "Gandalfalo" and arena.phase == "active")
	check(own().max_hp == 110 and own().animation_player.has_animation("blizzard"), "client restores the actual model, health and frost clips")
	check(arena.actors[1].kit.crystals == 2 and arena.actors[1].kit.frost_marks.has(-1) and arena.actors[1].kit.focus_time > 0, "late join restores host crystals, frost and precision")
	check(own().kit.crystals == 0 and own().kit.frost_marks.is_empty(), "two mages keep independent critical resources")
	await setup_stage(1)
	arena.local_target = -1
	arena.hud.skill_buttons[0].pressed.emit()
	await until(func(): return own().kit.cast_id == "frost_lance")
	arena.hud._process(0)
	check(arena.hud.cast_bar.visible and arena.hud.cast_bar.skill_id == "frost_lance", "client HUD tracks the server-confirmed frost cast")
	await until(func(): return arena.actors[-1].hp == 9964)
	check(own().kit.crystals == 1 and own().kit.frost_marks[-1].stacks == 1, "server critical lance doubles damage and replicates rewards on impact")
	await setup_stage(2)
	arena.request_skill("ice_shatter")
	await until(func(): return arena.actors[-1].hp == 9924)
	check(own().kit.crystals == 1 and own().kit.critical_hits == 1 and own().fury >= 88, "client Shatter consumes two crystals and receives one fresh crystal")
	await setup_stage(3)
	arena.request_skill("glacial_armor")
	await until(func(): return own().shield == 24 and own().kit.focus_time > 5)
	check(own().kit.focus_time <= 6 and own().fury <= 81, "armor replicates shield, precise duration and Mana cost")
	await setup_stage(4)
	arena.send_skill("blizzard", -1, arena.actors[-1].position)
	await until(func(): return own().kit.cast_id == "blizzard")
	await until(func(): return own().kit.critical_hits >= 1)
	check(own().kit.fields.size() == 1 and own().kit.fields[0].id == "blizzard" and own().kit.fields[0].point == arena.actors[-1].position, "Blizzard field and its critical ticks agree across peers")
	var hp_before = arena.actors[-1].hp
	check(not own().kit.ice_hit(arena.actors[-1], 99999, true) and arena.actors[-1].hp == hp_before, "client cannot author critical hits locally")
	own().kit.crystals = 99
	arena.server_command.rpc_id(1, "ice_critical", -1, arena.round_id)
	arena.server_command.rpc_id(1, "ice_shatter", -1, arena.round_id - 1)
	await get_tree().create_timer(0.2).timeout
	check(own().kit.crystals <= 3 and not own().cooldowns.has("ice_critical") and not own().cooldowns.has("ice_shatter"), "server overwrites forged state and rejects invalid or stale skills")
	arena.disconnect_game()
	check(arena.actors.is_empty(), "disconnect removes local damaging fields and crit state")
	await get_tree().create_timer(0.4).timeout
	check(arena.join_game("127.0.0.1") == OK, "mage can reconnect during the fight")
	await until(func(): return own() != null and own().hero_id == "Gandalfalo" and arena.phase == "active")
	check(own().kit.crystals == 0 and own().kit.fields.is_empty() and own().kit.frost_marks.is_empty(), "reconnect cannot inherit the departed mage's crystals or Blizzard")
	done.rpc_id(1, failures)
	await until(func(): return confirmed == 99)
	print("GANDALFALO3D_NETWORK_CLIENT_PASS" if failures == 0 else "GANDALFALO3D_NETWORK_CLIENT_FAIL")
	get_tree().quit(1 if failures else 0)

@rpc("any_peer", "call_remote", "reliable")
func stage(value: int) -> void:
	if not server:return
	var peer = multiplayer.get_remote_sender_id()
	var hero = arena.actors[peer]
	hero.reset_combat()
	hero.position = Vector3.ZERO
	hero.target_id = -1
	hero.kit.base_crit_chance = 1 if value in [1, 4] else 0
	arena.actors[-1].hp = 10000
	arena.actors[-1].position = Vector3(0, 0, -1)
	if value == 2:
		hero.kit.crystals = 2
		hero.kit.crystal_time = 10
	arena.broadcast_roster()
	confirm.rpc_id(peer, value)

@rpc("authority", "call_remote", "reliable")
func confirm(value: int) -> void:
	confirmed = value

@rpc("any_peer", "call_remote", "reliable")
func done(client_failures: int) -> void:
	if not server:return
	check(arena.actors[multiplayer.get_remote_sender_id()].kit.fields.is_empty(), "server removed departed caster's damaging fields")
	check(client_failures == 0, "all four frost abilities completed real two-process verification")
	print("GANDALFALO3D_NETWORK_SERVER_PASS" if failures + client_failures == 0 else "GANDALFALO3D_NETWORK_SERVER_FAIL")
	confirm.rpc_id(multiplayer.get_remote_sender_id(), 99)
	await get_tree().create_timer(0.2).timeout
	get_tree().quit(1 if failures + client_failures else 0)
