extends Node

var arena
var server = false
var failures = 0
var confirmed = false
var started = 0
var profile = "user://aurora-skin-network-%d.cfg" % OS.get_process_id()

func check(value: bool, title: String) -> void:
	if value: print("PASS: " + title)
	else: failures += 1; push_error("FAIL: " + title)

func until(predicate: Callable) -> void:
	var deadline = Time.get_ticks_msec() + 7000
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		await get_tree().create_timer(.02).timeout
	if not predicate.call():
		push_error("Aurora skin network timeout")
		get_tree().quit(1)

func own(): return arena.actors.get(multiplayer.get_unique_id())

func _ready() -> void:
	started = Time.get_ticks_msec()
	server = OS.get_cmdline_user_args().has("--server")
	arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	arena.skin_profile_path = profile
	add_child(arena)
	arena.select_hero("Aurora")
	arena.select_build(TalentTree3D.default_build("Aurora"))
	if server:
		check(arena.select_skin("scarlet") and arena.host_game() == OK, "host starts a room wearing Capuz Escarlate")
		arena.start_round()
		arena.actors[-1].max_hp = 10000; arena.actors[-1].hp = 10000
		print("AURORA_SKINS_NETWORK_SERVER_READY")
	else:
		check(arena.select_skin("snow") and arena.join_game("127.0.0.1") == OK, "client joins wearing Bruxinha das Neves")
		await flow()

func _process(_delta: float) -> void:
	if Time.get_ticks_msec() - started > 50000:
		push_error("Aurora skin network deadline exceeded")
		get_tree().quit(1)
	if server and arena != null and arena.phase == "active":
		arena.encounter.cast_cooldown = 999
		arena.encounter.melee_cooldown = 999
		arena.rules.next_hazard = 999

func flow() -> void:
	await until(func(): return own() != null and own().hero_id == "Aurora" and own().skin_id == "snow" and arena.phase == "active")
	check(arena.actors[1].skin_id == "scarlet", "late join reconstructs the host's selected costume")
	check(own().visual.get_child(0).scene_file_path == SkinCatalog3D.model_path("Aurora", "snow"), "the client renders the snow model rather than a palette override")
	check(own().animation_player.has_animation("aff_haunt") and own().animation_tree.active, "skin snapshots retain specialization animations")
	arena.choose_skin.rpc_id(1, "twilight")
	await get_tree().create_timer(.2).timeout
	check(own().skin_id == "snow", "the server rejects a client's costume command during active combat")
	lobby.rpc_id(1)
	await until(func(): return arena.phase == "lobby")
	await get_tree().process_frame
	check(arena.hud.lobby_skin_picker.visible, "the lobby exposes the cosmetic selector")
	var saved_hp = own().hp
	var saved_build: Dictionary = own().build.duplicate(true)
	check(arena.select_skin("eclipse"), "the client can select Herdeira do Eclipse in the lobby")
	await until(func(): return own().skin_id == "eclipse")
	check(own().hp == saved_hp and own().build == saved_build, "a network appearance change preserves combat stats and talents")
	check(arena.actors[1].skin_id == "scarlet", "a client cannot change the host's costume")
	arena.choose_skin.rpc_id(1, "../Jefferson")
	await get_tree().create_timer(.2).timeout
	check(own().skin_id == "eclipse", "the authoritative server rejects invalid asset identifiers")
	arena.select_hero("Teo")
	await until(func(): return own().hero_id == "Teo")
	arena.choose_skin.rpc_id(1, "snow")
	await get_tree().create_timer(.2).timeout
	check(own().skin_id == "original", "Aurora costumes cannot be equipped by another hero over RPC")
	arena.select_hero("Aurora")
	await until(func(): return own().hero_id == "Aurora" and own().skin_id == "eclipse")
	check(arena.skin_for("Aurora") == "eclipse", "changing heroes preserves Aurora's personal cosmetic choice")
	host_skin.rpc_id(1)
	await until(func(): return arena.actors[1].skin_id == "twilight")
	check(arena.actors[1].visual.get_child(0).scene_file_path == SkinCatalog3D.model_path("Aurora", "twilight"), "the host's costume change replaces its visible model on the client")
	restart.rpc_id(1)
	await until(func(): return arena.phase == "active")
	check(own().skin_id == "eclipse" and arena.actors[1].skin_id == "twilight", "both costumes survive the next round")
	arena.disconnect_game()
	await get_tree().create_timer(.3).timeout
	check(SkinCatalog3D.load_choices(profile).Aurora == "eclipse", "the client's cosmetic preference persists locally")
	check(arena.join_game("127.0.0.1") == OK, "the client reconnects to the running encounter")
	await until(func(): return own() != null and own().hero_id == "Aurora" and own().skin_id == "eclipse" and arena.actors[1].skin_id == "twilight")
	check(own().visual.get_child_count() == 1 and arena.actors[1].visual.get_child_count() == 1, "reconnect reconstructs both costumes without duplicate models")
	done.rpc_id(1, failures)
	await until(func(): return confirmed)
	print("AURORA_SKINS_NETWORK_CLIENT_PASS" if failures == 0 else "AURORA_SKINS_NETWORK_CLIENT_FAIL")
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
		check(arena.select_skin("twilight"), "host changes its own appearance between rounds")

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
	print("AURORA_SKINS_NETWORK_SERVER_PASS" if failures + client_failures == 0 else "AURORA_SKINS_NETWORK_SERVER_FAIL")
	await get_tree().create_timer(.2).timeout
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile))
	get_tree().quit(1 if failures + client_failures else 0)

@rpc("authority", "call_remote", "reliable")
func confirm() -> void: confirmed = true
