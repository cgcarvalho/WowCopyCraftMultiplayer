extends Node

var arena: Node3D
var server = false
var failures = 0
var started = 0
var confirmed = 0

func check(value: bool, title: String) -> void:
	if value:print("PASS: "+title)
	else:
		failures += 1
		push_error("FAIL: "+title)

func _ready() -> void:
	started = Time.get_ticks_msec()
	server = OS.get_cmdline_user_args().has("--server")
	arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	if server:
		arena.select_hero("Aurora")
		check(arena.host_game()==OK,"cast bar host opens production ENet")
		arena.start_round()
		arena.encounter.cast_cooldown = 999
		arena.encounter.melee_cooldown = 999
		arena.rules.next_hazard = 999
		print("CAST_BAR3D_NETWORK_SERVER_READY")
	else:
		arena.select_hero("Lulu")
		check(arena.join_game("127.0.0.1")==OK,"cast bar client joins production ENet")
		await flow()

func _process(_delta: float) -> void:
	if Time.get_ticks_msec()-started>30000:
		push_error("Cast bar network test timed out")
		get_tree().quit(1)

func until(predicate: Callable) -> void:
	var deadline = Time.get_ticks_msec()+6000
	while not predicate.call() and Time.get_ticks_msec()<deadline:
		await get_tree().create_timer(.01).timeout
	if not predicate.call():
		push_error("Cast bar synchronization timed out")
		get_tree().quit(1)

func own():
	return arena.actors.get(multiplayer.get_unique_id())

func request_stage(value: int) -> void:
	stage.rpc_id(1,value)
	await until(func():return confirmed==value)

func flow() -> void:
	await until(func():return own()!=null and own().hero_id=="Lulu" and arena.phase=="active")
	var bar = arena.hud.cast_bar
	await request_stage(1)
	await until(func():return not arena.actors[1].kit.cast_id.is_empty())
	arena.hud._process(0)
	check(not bar.visible,"host casting does not appear on the client's local cast bar")
	arena.local_target = -1
	arena.hud.skill_buttons[0].pressed.emit()
	await until(func():return own().kit.cast_id=="aimed_shot")
	arena.hud._process(0)
	check(bar.visible and bar.skill_id=="aimed_shot" and bar.name_label.text=="Aimed Shot","client HUD appears after the normal skill RPC is accepted")
	check(bar.accent==Color(HeroCatalog3D.HEROES.Lulu.color) and is_equal_approx(bar.duration,1),"replicated cast retains local class identity and real duration")
	var authoritative = own().kit.cast_remaining
	var before = bar.remaining
	bar.refresh(own(),.01,true)
	check(bar.remaining<before and own().kit.cast_remaining==authoritative,"client countdown interpolates between packets without changing authoritative gameplay state")
	bar.refresh(own(),10,true)
	check(bar.visible and bar.ratio<1 and bar.time_label.text=="0,1 s","a delayed completion snapshot cannot falsely finish or hide the cast")
	Input.action_press("move_right")
	await until(func():return own().kit.cast_id.is_empty())
	Input.action_release("move_right")
	arena.hud._process(0)
	check(not bar.visible and float(own().cooldowns.get("aimed_shot",0))<=0,"server-confirmed movement cancellation clears the client bar without a cooldown")
	await get_tree().create_timer(.25).timeout
	await request_stage(2)
	arena.hud.skill_buttons[0].pressed.emit()
	await until(func():return own().kit.cast_id=="aimed_shot")
	await until(func():return own().kit.cast_remaining<.7)
	arena.hud._process(0)
	check(bar.visible and bar.ratio>.25 and bar.ratio<1,"client progress advances with live server snapshots")
	await until(func():return own().kit.cast_id.is_empty() and float(own().cooldowns.get("aimed_shot",0))>0)
	arena.hud._process(0)
	check(not bar.visible,"successful server completion hides the client bar")
	await request_stage(3)
	arena.hud.skill_buttons[0].pressed.emit()
	await until(func():return own().kit.cast_id=="aimed_shot")
	arena.disconnect_game()
	arena.hud._process(0)
	check(not bar.visible and bar.skill_id.is_empty(),"disconnect during a live network cast removes its identity")
	await get_tree().create_timer(.25).timeout
	check(arena.join_game("127.0.0.1")==OK,"cast bar client reconnects")
	await until(func():return own()!=null and own().hero_id=="Lulu" and arena.phase=="active")
	arena.hud._process(0)
	check(not bar.visible,"reconnect starts without a departed player's cast")
	done.rpc_id(1,failures)
	await until(func():return confirmed==99)
	print("CAST_BAR3D_NETWORK_CLIENT_PASS failures=",failures)
	get_tree().quit(1 if failures else 0)

@rpc("any_peer","call_remote","reliable")
func stage(value: int) -> void:
	if not server:return
	var peer = multiplayer.get_remote_sender_id()
	var hero = arena.actors[peer]
	hero.reset_combat()
	hero.position = Vector3(1,0,1)
	hero.fury = 100
	if value==1:
		arena.actors[1].position = Vector3(-1,0,1)
		check(arena.actors[1].cast("shadow_bolt",-1).is_empty(),"host starts a real concurrent cast")
		arena.hud._process(0)
		check(arena.hud.cast_bar.visible and arena.hud.cast_bar.skill_id=="shadow_bolt","host HUD displays its own authoritative cast")
	arena.broadcast_roster()
	confirm.rpc_id(peer,value)

@rpc("authority","call_remote","reliable")
func confirm(value: int) -> void:
	confirmed = value

@rpc("any_peer","call_remote","reliable")
func done(client_failures: int) -> void:
	if not server:return
	print("CAST_BAR3D_NETWORK_SERVER_PASS failures=",failures+client_failures)
	confirm.rpc_id(multiplayer.get_remote_sender_id(),99)
	await get_tree().create_timer(.2).timeout
	get_tree().quit(1 if failures+client_failures else 0)
