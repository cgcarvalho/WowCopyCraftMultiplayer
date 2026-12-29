extends Node

var arena: Node3D
var server = false
var stage = 0
var failures = 0
var started = 0

func check(value: bool, title: String) -> void:
	if value:print("PASS: "+title)
	else:
		failures+=1
		push_error("FAIL: "+title)

func _ready() -> void:
	started=Time.get_ticks_msec()
	server=OS.get_cmdline_user_args().has("--server")
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	if server:
		arena.select_arena("forge")
		check(arena.host_game()==OK,"arena host opens the production ENet server")
		arena.start_round()
		print("ARENAS3D_NETWORK_SERVER_READY")
	else:
		check(arena.join_game("127.0.0.1")==OK,"arena client joins production ENet")
		await client_flow()

func _process(_delta: float) -> void:
	if Time.get_ticks_msec()-started>45000:
		push_error("Arena network timeout at stage "+str(stage))
		get_tree().quit(1)
	if server and arena!=null and arena.phase=="active":
		arena.encounter.cast_cooldown=999
		arena.encounter.melee_cooldown=999
		arena.rules.next_hazard=999

func wait_for(predicate: Callable, description: String = "arena network condition") -> void:
	var deadline=Time.get_ticks_msec()+10000
	while not predicate.call() and Time.get_ticks_msec()<deadline:
		await get_tree().create_timer(.02).timeout
	if not predicate.call():
		push_error("%s timed out (round=%d, serial=%d, status=%s)" % [description, arena.round_id, arena.last_serial, arena.status_message])
		get_tree().quit(1)

func request_stage(number: int) -> void:
	prepare.rpc_id(1,number)
	await wait_for(func():return stage==number)
	await get_tree().create_timer(.12).timeout

func client_flow() -> void:
	await wait_for(func():return arena.actors.size()==3 and arena.phase=="active")
	var id=multiplayer.get_unique_id()
	check(arena.selected_arena=="forge" and arena.arena_revision==1,"late join receives the host's selected arena")
	check(not arena.select_arena("garden") and arena.selected_arena=="forge","client cannot change the host's arena")
	await request_stage(1)
	var valve_serial = arena.last_serial
	arena.request_interaction()
	await wait_for(func():return arena.last_serial>valve_serial and arena.rules.valves[0]>arena.rules.clock+6, "valve snapshot")
	check(arena.rules.valves[0]>arena.rules.clock+6,"client E activates a valve on the server and receives its cooldown")
	await request_stage(2)
	arena.server_interaction.rpc_id(1,arena.round_id-1)
	await get_tree().create_timer(.15).timeout
	check(arena.rules.valves[1]==0,"stale-round interaction cannot activate the other valve")
	await request_stage(3)
	check(arena.selected_arena=="garden" and arena.rules.marks.has(id),"arena swap carries the new scene and live curse state")
	var flower_serial = arena.last_serial
	arena.request_interaction()
	# Command replies and disposable state snapshots arrive independently.
	# Wait for the post-interaction snapshot, not a fixed wall-clock delay.
	await wait_for(func():return arena.last_serial>flower_serial and not arena.rules.marks.has(id) and arena.actors[id].hp==58 and arena.rules.flowers[0]>arena.rules.clock+10, "flower snapshot")
	check(not arena.rules.marks.has(id) and arena.actors[id].hp==58,"client flower interaction purifies and heals authoritatively")
	check(arena.rules.flowers[0]>arena.rules.clock+10,"flower reuse timer is replicated")
	var serial=arena.last_serial
	arena.receive_snapshot(arena.pack_actors(),arena.phase,arena.round_id,serial+100,arena.encounter.pack(),"forge",1,{})
	check(arena.selected_arena=="garden" and arena.last_serial==serial,"reordered snapshots cannot revert to an old arena revision")
	await request_stage(4)
	check(arena.selected_arena=="coliseum" and arena.rules.stage=="waves","Coliseum wave stage reaches the client")
	check(arena.actors[-1].dormant and arena.actors[-1].collision_layer==0,"hidden boss state and untargetability are replicated")
	var enemies=arena.actors.values().filter(func(actor):return actor.actor_id<=-100 and actor.alive())
	check(enemies.size()==2 and enemies[0].enemy_kind=="gladiator" and enemies[0].skeleton!=null,"both cooperative wave enemies spawn with their own rig")
	check(arena.local_target<=-100,"client automatically selects a live gladiator")
	await request_stage(5)
	enemies=arena.actors.values().filter(func(actor):return actor.actor_id<=-100 and actor.alive())
	check(arena.rules.wave_index==2 and enemies.size()==3,"second cooperative wave and new enemy identities synchronize")
	await request_stage(6)
	check(arena.rules.stage=="boss" and arena.actors[-1].alive(),"clearing waves reveals Jefferson on both peers")
	arena.local_target=-1
	arena.request_skill("interrupt")
	await wait_for(func():return arena.rules.interrupts==1 and arena.encounter.kind.is_empty())
	check(arena.rules.interrupts==1 and arena.encounter.kind.is_empty(),"real client interruption completes the Coliseum challenge")
	await request_stage(7)
	check(arena.rules.wave_index==1 and arena.rules.interrupts==0 and arena.actors[-1].dormant,"new round resets waves, challenge and boss visibility")
	arena.disconnect_game()
	await get_tree().create_timer(.3).timeout
	check(arena.join_game("127.0.0.1")==OK,"client reconnects after changing arenas")
	await wait_for(func():return arena.phase=="active" and arena.actors.size()==5)
	check(arena.selected_arena=="coliseum" and arena.rules.wave_index==1 and arena.actors[-1].dormant,"reconnect restores ongoing wave without restarting it")
	finish.rpc_id(1,failures)
	print("ARENAS3D_NETWORK_CLIENT_PASS" if failures==0 else "ARENAS3D_NETWORK_CLIENT_FAIL")
	await get_tree().create_timer(.3).timeout
	get_tree().quit(1 if failures else 0)

@rpc("any_peer","call_remote","reliable")
func prepare(number: int) -> void:
	if not server:return
	var id=multiplayer.get_remote_sender_id()
	if not arena.actors.has(id):return
	var hero=arena.actors[id]
	if number==1:hero.position=Vector3(-6.4,0,4.8)
	elif number==2:hero.position=Vector3(6.4,0,4.8)
	elif number in [3,4]:
		arena.finish_round("defeat")
		check(arena.select_arena("garden" if number==3 else "coliseum"),"host changes arena between cooperative attempts")
		arena.start_round()
		if number==3:
			hero.position=Vector3(-7.2,0,3.7)
			hero.hp=50
			arena.rules.marks[id]=6.0
	elif number in [5,6]:
		for actor in arena.actors.values():
			if actor.actor_id<=-100:actor.receive_damage(999)
		arena.rules.tick(2.1)
		if number==5:check(arena.snapshot_packet().size()<=1200,"cooperative wave snapshot fits the safe datagram budget")
		if number==6:
			hero.position=Vector3(0,0,-1)
			arena.actors[-1].position=Vector3.ZERO
			arena.encounter.begin_cast("channel",arena.actors[-1],hero)
	elif number==7:
		arena.finish_round("defeat")
		arena.start_round()
	arena.broadcast_roster()
	stage=number
	stage_ready.rpc_id(id,number)

@rpc("authority","call_remote","reliable")
func stage_ready(number: int) -> void:
	stage=number

@rpc("any_peer","call_remote","reliable")
func finish(client_failures: int) -> void:
	if not server:return
	check(client_failures==0,"all arena interactions completed on the remote peer")
	print("ARENAS3D_NETWORK_SERVER_PASS" if failures==0 else "ARENAS3D_NETWORK_SERVER_FAIL")
	await get_tree().create_timer(.5).timeout
	get_tree().quit(1 if failures else 0)
