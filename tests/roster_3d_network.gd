extends Node

var arena: Node3D
var server = false
var stage = 0
var failures = 0
var started = 0

func check(condition: bool, title: String) -> void:
	if condition:
		print("PASS: " + title)
	else:
		failures += 1
		push_error("FAIL: " + title)

func _ready() -> void:
	started = Time.get_ticks_msec()
	server = OS.get_cmdline_user_args().has("--server")
	arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	if server:
		arena.select_hero("Teo")
		check(arena.host_game() == OK, "mixed-class 3D host starts")
		arena.start_round()
		arena.actors[1].position = Vector3.ZERO
		arena.actors[1].hp = 50
		arena.actors[1].fury = 100
		arena.actors[1].cast("field_beacon", -1, Vector3.ZERO)
		print("ROSTER3D_NETWORK_SERVER_READY")
	else:
		arena.select_hero("Charger")
		check(arena.join_game("127.0.0.1") == OK, "class-aware client joins ENet host")
		await flow()

func _process(_delta: float) -> void:
	if Time.get_ticks_msec() - started > 40000:
		push_error("Roster network timeout at " + str(stage))
		get_tree().quit(1)
	if server and arena != null and arena.phase == "active":
		arena.encounter.cast_cooldown = 999
		arena.encounter.melee_cooldown = 999

func until(predicate: Callable) -> void:
	var deadline = Time.get_ticks_msec() + 6000
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	check(predicate.call(), "roster synchronization completed")

func pause(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func own():
	return arena.actors.get(multiplayer.get_unique_id())

func flow() -> void:
	await until(func(): return own() != null and own().hero_id == "Charger" and arena.actors[1].hero_id == "Teo")
	check(own().max_hp == 130 and arena.actors[1].max_hp == 115, "different class models and health replicate")
	# Client startup may take more than two seconds; validate the live state,
	# coordinates and paid cost rather than imposing a loading-speed threshold.
	var host=arena.actors[1]
	check(arena.phase == "active" and host.kit.beacon_time > 0 and host.kit.beacon_time <= 10 and host.kit.beacon == Vector3.ZERO and host.fury == 80, "late join restores the live Engineer beacon, coordinates and paid cost")
	setup.rpc_id(1, 1)
	await until(func(): return stage == 1)
	await pause(0.1)
	arena.local_target = 1
	arena.request_skill("holy_light")
	await until(func(): return arena.actors[1].hp == 87 and own().fury == 4)
	check(arena.actors[1].hp == 87 and own().fury == 4, "client Holy Light heals allied player with Aura bonus")
	arena.local_target = -1
	arena.request_skill("judgement")
	await until(func(): return arena.actors[-1].hp == 576 and own().fury == 5)
	check(arena.actors[-1].hp == 576 and own().fury == 5, "client Judgement generates Holy Power on server")
	var cases = [["Aurora", "shadow_bolt", 590], ["SirGura", "charge", 584], ["Lulu", "aimed_shot", 563], ["Teo", "rivet_shot", 584]]
	for index in cases.size():
		var test = cases[index]
		lobby.rpc_id(1)
		await until(func(): return arena.phase == "lobby")
		arena.select_hero(test[0])
		await until(func(): return own() != null and own().hero_id == test[0])
		setup.rpc_id(1, index + 2)
		await until(func(): return stage == index + 2)
		await pause(0.1)
		arena.local_target = -1
		arena.request_skill(test[1])
		await pause(1.5)
		check(arena.actors[-1].hp == test[2], test[0] + " skill impact agrees on both peers")
		check(own().animation_player.has_animation("cast") and own().hero_id == test[0], test[0] + " selected visual and animation remain synchronized")
	arena.request_skill("field_beacon")
	var pressure = own().fury
	check(arena.aiming_skill == "field_beacon", "Engineer key enters ground aiming mode")
	var cancel = InputEventAction.new()
	cancel.action = "ui_cancel"
	cancel.pressed = true
	arena._unhandled_input(cancel)
	check(arena.aiming_skill.is_empty() and own().fury == pressure, "cancelling ground aim spends no Pressure")
	arena.send_skill("field_beacon", -1, arena.actors[-1].position)
	await pause(0.25)
	check(own().kit.beacon_time > 9 and own().fury == 80, "client ground placement replicates beacon coordinates and cost")
	arena.request_skill("overload")
	await pause(0.9)
	check(own().kit.fields.size() == 1 and own().kit.fields[0].id == "overload", "Engineer continuous field is reconstructed from network snapshot")
	arena.choose_hero.rpc_id(1, "Aurora")
	arena.server_command.rpc_id(1, "twin_cross", -1, arena.round_id)
	await pause(0.3)
	check(own().hero_id == "Teo" and not own().cooldowns.has("twin_cross"), "server rejects combat class swaps and foreign skills")
	finish.rpc_id(1, failures)
	await pause(0.25)
	print("ROSTER3D_NETWORK_CLIENT_PASS" if failures == 0 else "ROSTER3D_NETWORK_CLIENT_FAIL")
	get_tree().quit(1 if failures else 0)

@rpc("any_peer", "call_remote", "reliable")
func lobby() -> void:
	if server:
		arena.finish_round("victory")
		arena.phase = "lobby"
		arena.broadcast_roster()

@rpc("any_peer", "call_remote", "reliable")
func setup(number: int) -> void:
	if not server:
		return
	var id = multiplayer.get_remote_sender_id()
	var hero = arena.actors[id]
	check(hero.hero_id == ["Charger", "Aurora", "SirGura", "Lulu", "Teo"][number - 1], "server confirms chosen class")
	arena.phase = "lobby"
	arena.start_round()
	var boss = arena.actors[-1]
	boss.max_hp = 600
	boss.hp = 600
	boss.position = Vector3(0, 0, -1)
	arena.actors[1].position = Vector3(0.5, 0, 0)
	arena.actors[1].hp = 50
	hero.position = Vector3.ZERO
	hero.fury = int(HeroCatalog3D.HEROES[hero.hero_id].cap)
	stage = number
	arena.broadcast_roster()
	stage_ready.rpc_id(id, number)

@rpc("authority", "call_remote", "reliable")
func stage_ready(number: int) -> void:
	stage = number

@rpc("any_peer", "call_remote", "reliable")
func finish(client_failures: int) -> void:
	if server:
		check(client_failures == 0, "all five new class kits completed client verification")
		check(arena.actors[multiplayer.get_remote_sender_id()].hero_id == "Teo", "server preserves class against live swap")
		print("ROSTER3D_NETWORK_SERVER_PASS" if failures == 0 else "ROSTER3D_NETWORK_SERVER_FAIL")
		await pause(0.5)
		get_tree().quit(1 if failures else 0)
