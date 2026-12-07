extends Node

var arena
var server=false
var failures=0
var confirmed=false
var started=0

func check(value: bool,title: String) -> void:
	if value:print("PASS: "+title)
	else:failures+=1;push_error("FAIL: "+title)

func until(predicate: Callable) -> void:
	var deadline=Time.get_ticks_msec()+7000
	while not predicate.call() and Time.get_ticks_msec()<deadline:await get_tree().create_timer(.01).timeout
	if not predicate.call():push_error("Aurora network timeout");get_tree().quit(1)

func own():return arena.actors.get(multiplayer.get_unique_id())

func _ready() -> void:
	started=Time.get_ticks_msec();server=OS.get_cmdline_user_args().has("--server")
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate();add_child(arena)
	if server:
		arena.select_arena("forge");arena.select_hero("Aurora");arena.select_build({"spec":"affliction","choices":[0,0,1]})
		check(arena.host_game()==OK,"Affliction hosts the Aurora verification room")
		arena.start_round();prepare_boss()
		var host=arena.actors[1];host.position=Vector3.ZERO;host.target_id=-1
		host.kit.proc_chance=1;host.cooldowns.aff_haunt=6
		host.cast("aff_corruption",-1);host.cast("aff_agony",-1)
		print("AURORA_NETWORK_SERVER_READY")
	else:
		arena.select_hero("Aurora");arena.select_build({"spec":"destruction","choices":[0,0,0]})
		check(arena.join_game("127.0.0.1")==OK,"Destruction joins the active fight")
		await flow()

func prepare_boss() -> void:
	arena.actors[-1].max_hp=10000;arena.actors[-1].hp=10000;arena.actors[-1].position=Vector3(0,0,-1)

func _process(_delta: float) -> void:
	if Time.get_ticks_msec()-started>60000:push_error("Aurora network deadline exceeded");get_tree().quit(1)
	if server and arena!=null and arena.phase=="active":
		arena.encounter.cast_cooldown=999;arena.encounter.melee_cooldown=999;arena.rules.next_hazard=999

func flow() -> void:
	await until(func():return own()!=null and own().build.get("spec","")=="destruction" and arena.actors[1].kit.buffs.has("haunt_proc"))
	check(own().skill_ids()==["dest_bolt","dest_chaos","dest_veil","dest_cataclysm"],"client receives the approved Destruction loadout")
	var host=arena.actors[1]
	check(host.skill_ids()==["aff_haunt","aff_corruption","aff_agony","aff_epidemic"],"late join receives the approved Affliction loadout")
	check(host.kit.dots.size()==2 and host.kit.count("torment")>0,"late join reconstructs both owned curses and Torment")
	check(host.ability("aff_haunt").cast==0 and host.cooldowns.aff_haunt==0,"the server's ready Trance replicates its instant cast and reset cooldown")
	arena.local_target=-1;arena.send_skill("aff_haunt",-1)
	await get_tree().create_timer(.15).timeout
	check(not own().cooldowns.has("aff_haunt"),"the server rejects an Affliction command from a Destruction client")
	for index in 3:
		await until(func():return own().cooldowns.get("dest_bolt",0)<=0)
		arena.hud.skill_buttons[0].pressed.emit()
		await until(func():return own().kit.count("ruin")==index+1)
	check(own().ability("dest_bolt").cast==.6,"the talent's cast time matches on the network client at three Ruins")
	arena.request_skill("dest_chaos")
	await until(func():return own().cooldowns.get("dest_chaos",0)>0 and own().kit.count("ruin")==0)
	check(own().kit.dots.is_empty(),"Chaos spends Ruin without adding Affliction curses")
	arena.send_skill("dest_cataclysm",-1,arena.actors[-1].position)
	await until(func():return own().cooldowns.get("dest_cataclysm",0)>0 and own().kit.count("ruin")==3)
	check(own().kit.count("ruin")==3,"Cataclysm restores three Ruins through the real client command")
	arena.request_skill("dest_veil")
	await until(func():return own().kit.buffs.has("void_walk") and own().shield>0)
	check(own().kit.buffs.void_walk<=3 and own().shield==24,"Veil's personal shield and movement window replicate")
	epidemic.rpc_id(1)
	await until(func():return host.kit.buffs.has("epidemic"))
	check(host.kit.dots.all(func(dot):return dot.time>11.5),"Epidemic renewal is authoritative and visible remotely")
	check(host.kit.dots.any(func(dot):return dot.id=="aff_agony" and dot.age>=6),"Agony's ramp survives renewal and snapshot replication")
	fire_haunt.rpc_id(1)
	await until(func():return host.kit.marks.has(-1))
	check(not host.kit.buffs.has("haunt_proc") and host.kit.cast_id.is_empty(),"the proc is consumed as an instant cast on both peers")
	check(is_equal_approx(host.kit.dot_interval({"target":-1}),.625),"the target's Torment haste reconstructs from its snapshot")
	lobby.rpc_id(1)
	await until(func():return arena.phase=="lobby")
	arena.select_build({"spec":"affliction","choices":[1,1,0]})
	await until(func():return own().build=={"spec":"affliction","choices":[1,1,0]})
	restart.rpc_id(1)
	await until(func():return arena.phase=="active")
	arena.request_skill("aff_corruption")
	await get_tree().create_timer(.15).timeout
	arena.request_skill("aff_agony")
	await until(func():return own().kit.dots.size()==2 and host.kit.dots.size()==2)
	check(own().ability("aff_haunt").cd==4,"the client can switch to the alternative fixed-cooldown talent in the lobby")
	await get_tree().create_timer(.15).timeout
	arena.request_skill("aff_epidemic")
	await until(func():return own().kit.buffs.has("epidemic"))
	check(not host.kit.buffs.has("epidemic") and host.kit.dots.all(func(dot):return dot.time<11),"one Aurora's renewal and bonus do not alter the other author's effects")
	check(preload("res://Scripts/3D/DotStatus3D.gd").for_actor(arena.actors[-1]).size()==4,"four independent owner-keyed curse badges survive the two-player snapshot")
	var saved=own().build.duplicate(true)
	arena.disconnect_game();await get_tree().create_timer(.3).timeout
	check(arena.join_game("127.0.0.1")==OK,"Aurora reconnects to the running encounter")
	await until(func():return own()!=null and own().build==saved)
	check(own().kit.dots.is_empty() and own().kit.marks.is_empty() and own().kit.buffs.is_empty(),"reconnect restores talents while clearing the departed caster's combat effects")
	done.rpc_id(1,failures);await until(func():return confirmed)
	print("AURORA_NETWORK_CLIENT_PASS" if failures==0 else "AURORA_NETWORK_CLIENT_FAIL")
	get_tree().quit(1 if failures else 0)

@rpc("any_peer","call_remote","reliable")
func epidemic() -> void:
	if not server:return
	arena.actors[1].kit.proc_chance=0;arena.actors[1].fury=100
	arena.actors[1].cast("aff_epidemic",1)

@rpc("any_peer","call_remote","reliable")
func fire_haunt() -> void:
	if not server:return
	var host=arena.actors[1]
	host.kit.buffs.haunt_proc=8;host.kit.counters.torment=6;host.cooldowns.aff_haunt=0
	var before=host.fury
	check(host.cast("aff_haunt",-1).is_empty() and host.fury==before-12,"server instant Haunt still spends exactly twelve Mana")
	host.kit.proc_chance=0

@rpc("any_peer","call_remote","reliable")
func lobby() -> void:
	if server:arena.finish_round("victory");arena.phase="lobby";arena.broadcast_roster()

@rpc("any_peer","call_remote","reliable")
func restart() -> void:
	if not server:return
	arena.start_round();prepare_boss()
	arena.actors[1].kit.proc_chance=0
	arena.actors[1].cast("aff_corruption",-1);arena.actors[1].cast("aff_agony",-1)

@rpc("any_peer","call_remote","reliable")
func done(client_failures: int) -> void:
	if not server:return
	check(client_failures==0,"both approved Aurora trees pass two-process verification")
	confirm.rpc_id(multiplayer.get_remote_sender_id())
	print("AURORA_NETWORK_SERVER_PASS" if failures+client_failures==0 else "AURORA_NETWORK_SERVER_FAIL")
	await get_tree().create_timer(.2).timeout;get_tree().quit(1 if failures+client_failures else 0)

@rpc("authority","call_remote","reliable")
func confirm() -> void:confirmed=true
