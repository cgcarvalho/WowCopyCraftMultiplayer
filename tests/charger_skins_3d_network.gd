extends Node

var arena
var server = false
var failures = 0
var confirmed = false
var started = 0
var profile = "user://charger-skin-network-%d.cfg" % OS.get_process_id()

func check(value: bool, title: String) -> void:
	if value: print("PASS: " + title)
	else: failures += 1; push_error("FAIL: " + title)

func until(predicate: Callable) -> void:
	var deadline = Time.get_ticks_msec() + 7000
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		await get_tree().create_timer(.02).timeout
	if not predicate.call():
		push_error("Charger skin network timeout")
		get_tree().quit(1)

func own(): return arena.actors.get(multiplayer.get_unique_id())

func _ready() -> void:
	started = Time.get_ticks_msec()
	server = OS.get_cmdline_user_args().has("--server")
	arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	arena.skin_profile_path = profile
	add_child(arena)
	arena.select_hero("Charger")
	arena.select_build(TalentTree3D.default_build("Charger"))
	if server:
		check(arena.select_skin("gladiator") and arena.host_game() == OK, "host starts a room wearing Gladiador Solar")
		arena.start_round()
		arena.actors[-1].max_hp = 10000; arena.actors[-1].hp = 10000
		print("CHARGER_SKINS_NETWORK_SERVER_READY")
	else:
		check(arena.select_skin("winter") and arena.join_game("127.0.0.1") == OK, "client joins wearing Explorador do Inverno")
		await flow()

func _process(_delta: float) -> void:
	if Time.get_ticks_msec() - started > 50000:
		push_error("Charger skin network deadline exceeded")
		get_tree().quit(1)
	if server and arena != null and arena.phase == "active":
		arena.encounter.cast_cooldown = 999
		arena.encounter.melee_cooldown = 999
		arena.rules.next_hazard = 999

func flow() -> void:
	await until(func(): return own() != null and own().hero_id == "Charger" and own().skin_id == "winter" and arena.phase == "active")
	check(arena.actors[1].skin_id == "gladiator", "late join reconstructs the host's selected costume")
	check(own().visual.get_child(0).scene_file_path == SkinCatalog3D.model_path("Charger", "winter"), "the client renders the winter model rather than a palette override")
	check(own().animation_player.has_animation("prot_throw") and own().animation_tree.active, "skin snapshots retain specialization animations")
	arena.choose_skin.rpc_id(1, "noble")
	await get_tree().create_timer(.2).timeout
	check(own().skin_id == "winter", "the server rejects a client's costume command during active combat")
	lobby.rpc_id(1)
	await until(func(): return arena.phase == "lobby")
	await get_tree().process_frame
	check(arena.hud.lobby_skin_picker.visible, "the lobby exposes the cosmetic selector")
	var saved_hp = own().hp
	var saved_build: Dictionary = own().build.duplicate(true)
	check(arena.select_skin("dunes"), "the client can select Andarilho das Dunas in the lobby")
	await until(func(): return own().skin_id == "dunes")
	check(own().hp == saved_hp and own().build == saved_build, "a network appearance change preserves combat stats and talents")
	check(arena.actors[1].skin_id == "gladiator", "a client cannot change the host's costume")
	arena.choose_skin.rpc_id(1, "../Jefferson")
	await get_tree().create_timer(.2).timeout
	check(own().skin_id == "dunes", "the authoritative server rejects invalid asset identifiers")
	arena.select_hero("Teo")
	await until(func(): return own().hero_id == "Teo")
	arena.choose_skin.rpc_id(1, "winter")
	await get_tree().create_timer(.2).timeout
	check(own().skin_id == "original", "Charger costumes cannot be equipped by another hero over RPC")
	arena.select_hero("Charger")
	await until(func(): return own().hero_id == "Charger" and own().skin_id == "dunes")
	check(arena.skin_for("Charger") == "dunes", "changing heroes preserves Charger's personal cosmetic choice")
	host_skin.rpc_id(1)
	await until(func(): return arena.actors[1].skin_id == "noble")
	check(arena.actors[1].visual.get_child(0).scene_file_path == SkinCatalog3D.model_path("Charger", "noble"), "the host's costume change replaces its visible model on the client")
	restart.rpc_id(1)
	await until(func(): return arena.phase == "active")
	check(own().skin_id == "dunes" and arena.actors[1].skin_id == "noble", "both costumes survive the next round")
	arena.disconnect_game()
	await get_tree().create_timer(.3).timeout
	check(SkinCatalog3D.load_choices(profile).Charger == "dunes", "the client's cosmetic preference persists locally")
	check(arena.join_game("127.0.0.1") == OK, "the client reconnects to the running encounter")
	await until(func(): return own() != null and own().hero_id == "Charger" and own().skin_id == "dunes" and arena.actors[1].skin_id == "noble")
	check(own().visual.get_child_count() == 1 and arena.actors[1].visual.get_child_count() == 1, "reconnect reconstructs both costumes without duplicate models")
	done.rpc_id(1, failures)
	await until(func(): return confirmed)
	print("CHARGER_SKINS_NETWORK_CLIENT_PASS" if failures == 0 else "CHARGER_SKINS_NETWORK_CLIENT_FAIL")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile))
	get_tree().quit(1 if failures else 0)

@rpc("any_peer", "call_remote", "reliable")
func lobby() -> void:
	if server:
		arena.finish_round("victory")
		arena.phase = "lobby"
		arena.broadcast_roster()

@rpc("any_peer", "call_remote", "reliable")
func host_skin() -> void:
	if server:
		check(arena.select_skin("noble"), "host changes its own appearance between rounds")

@rpc("any_peer", "call_remote", "reliable")
func restart() -> void:
	if server:
		arena.start_round()
		arena.actors[-1].max_hp = 10000; arena.actors[-1].hp = 10000

@rpc("any_peer", "call_remote", "reliable")
func done(client_failures: int) -> void:
	if not server: return
	check(client_failures == 0, "both peers pass cosmetic synchronization and reconnect checks")
	confirm.rpc_id(multiplayer.get_remote_sender_id())
	print("CHARGER_SKINS_NETWORK_SERVER_PASS" if failures + client_failures == 0 else "CHARGER_SKINS_NETWORK_SERVER_FAIL")
	await get_tree().create_timer(.2).timeout
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile))
	get_tree().quit(1 if failures + client_failures else 0)

@rpc("authority", "call_remote", "reliable")
func confirm() -> void: confirmed = true
