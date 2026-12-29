extends Node
var arena
var server = false
var slot = 0
var failures = 0
var stage = 0
var registered: Dictionary = {}
var acknowledgements: Dictionary = {}
var began = 0
const HEROES = ["SirGura","Aurora","Charger","Gandalfalo"]
const BUILDS = ["guardian","affliction","holy","frost"]

func check(value: bool, title: String) -> void:
	if value: print("PASS: "+title)
	else: failures += 1; push_error("FAIL: "+title)

func until(predicate: Callable) -> void:
	var deadline = Time.get_ticks_msec()+10000
	while not predicate.call() and Time.get_ticks_msec()<deadline: await get_tree().process_frame
	check(predicate.call(),"network stage %d completes" % stage)

func _ready() -> void:
	began = Time.get_ticks_msec()
	server = "--server" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--slot="): slot = int(arg.trim_prefix("--slot="))
	arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate(); add_child(arena)
	arena.select_hero(HEROES[slot]); arena.select_build({"spec":BUILDS[slot],"choices":[0,0,0]})
	if server:
		check(arena.host_game()==OK,"four-player host opens ENet")
		arena.director.select_mode("expedition")
		print("ADVENTURE3D_NETWORK_SERVER_READY")
		await server_flow()
	else:
		check(arena.join_game("127.0.0.1")==OK,"party slot %d starts connection" % slot)
		await until(func(): return arena.actors.has(multiplayer.get_unique_id()) and arena.actors[multiplayer.get_unique_id()].hero_id==HEROES[slot])
		announce.rpc_id(1,slot)
		await client_flow()

func _process(_delta: float) -> void:
	if Time.get_ticks_msec()-began>50000: push_error("Adventure network timeout"); get_tree().quit(1)
	if server and arena!=null:
		arena.encounter.cast_cooldown = 999; arena.encounter.melee_cooldown = 999; arena.rules.next_hazard=999

func own(): return arena.actors.get(multiplayer.get_unique_id())

func server_flow() -> void:
	await until(func(): return registered.size()>=2 and arena.pending_hero.is_empty())
	arena.start_round(); arena.actors[-1].hp-=7
	var late_hp: int = arena.actors[-1].hp
	print("ADVENTURE3D_NETWORK_LATE_READY")
	await until(func(): return registered.size()==3 and arena.pending_hero.is_empty())
	check(arena.actors.size()==5,"all four players and boss coexist on the server")
	check(arena.actors[-1].hp==late_hp,"fourth player's late entry preserves the ongoing boss health")
	var index = 0
	for actor in arena.actors.values():
		if actor.enemy: continue
		actor.position = Vector3(-2+index,0,1); actor.hp = maxi(1,actor.max_hp-30); actor.fury = int(HeroCatalog3D.HEROES[actor.hero_id].cap); index+=1
	arena.actors[-1].position = Vector3(0,0,-1)
	arena.broadcast_roster(); stage=1; stage_event.rpc(1)
	await until(func(): return acknowledgements.values().filter(func(value): return value==1).size()==3)
	check(arena.director.metrics.players.size()==4,"server tracks all four combatants")
	check(arena.director.support.pings.size()>=3,"three independent client markers reach the authoritative server")
	arena.finish_round("victory"); arena.director.choose_blessing(1,"echo",arena.round_id)
	await until(func(): return arena.director.can_continue())
	check(arena.director.choices.size()==4,"all four reward choices are server-owned")
	arena.start_round()
	check(arena.actors[-1].enemy_kind=="colossus" and arena.actors[-1].max_hp==2700,"four-player forge scales health and changes boss")
	var rescuer = arena.actors[registered[1]]; var fallen = arena.actors[registered[3]]
	rescuer.position = Vector3(0,0,3); fallen.position = Vector3(.5,0,3)
	arena.hit(arena.actors[-1],fallen,99999)
	arena.broadcast_roster(); stage=3; stage_event.rpc(3)
	await until(func(): return fallen.alive())
	check(fallen.hp==roundi(fallen.max_hp*.35),"client's rescue restores the fallen caster on the server")
	arena.actors[-1].hp = roundi(arena.actors[-1].max_hp*.3)
	await until(func(): return arena.encounter.boss_phase==3)
	stage=4; stage_event.rpc(4)
	await until(func(): return acknowledgements.values().filter(func(value): return value==4).size()==3)
	check(arena.director.support.rescued.has(fallen.actor_id),"rescue allowance is synchronized without resetting the round")
	finish_event.rpc(failures)
	await get_tree().create_timer(.35).timeout
	print("ADVENTURE3D_NETWORK_SERVER_PASS" if failures==0 else "ADVENTURE3D_NETWORK_SERVER_FAIL")
	get_tree().quit(1 if failures else 0)

func client_flow() -> void:
	await until(func(): return stage==1 and arena.phase=="active" and arena.actors.size()==5)
	check(own().hero_id==HEROES[slot] and own().build.spec==BUILDS[slot],"slot %d retains its own hero and specialization" % slot)
	check(arena.director.mode=="expedition" and arena.director.step==0,"client receives active expedition route")
	arena.local_target = 1 if slot==2 else -1
	var skill = ["","aff_corruption","holy_mend","frost_lance"][slot]
	arena.request_skill(skill); arena.request_ping(own().position)
	await until(func(): return own().cooldowns.has(skill) or own().kit.cast_id==skill)
	await until(func(): return arena.director.support.pings.any(func(ping): return ping.owner==multiplayer.get_unique_id()))
	check(arena.director.support.pings.any(func(ping): return ping.owner==multiplayer.get_unique_id()),"client sees its authoritative ground marker")
	ack.rpc_id(1,1)
	await until(func(): return arena.phase=="victory" and not arena.director.metrics.report.is_empty())
	check(arena.director.metrics.report.players.size()==4,"all clients receive the same four-player report")
	arena.request_blessing("echo")
	await until(func(): return stage>=3 and arena.phase=="active" and arena.actors[-1].enemy_kind=="colossus")
	check(arena.director.step==1 and arena.director.blessings.size()==4,"route and all earned modifiers survive transition")
	if slot==1:
		await until(func(): return arena.actors.values().any(func(actor): return not actor.enemy and not actor.alive()))
		check(not arena.director.support.begin_rescue(multiplayer.get_unique_id()),"client cannot create an authoritative rescue locally")
		arena.request_interaction()
	await until(func(): return stage>=4 and arena.encounter.boss_phase==3)
	var caster = arena.actors.values().filter(func(actor): return not actor.enemy and actor.hero_id=="Gandalfalo")
	check(caster.size()==1 and caster[0].alive(),"every peer sees the revived caster")
	check(arena.encounter.boss_phase==3 and arena.actors.has(-303),"final phase and supporting construct replicate")
	ack.rpc_id(1,4)

@rpc("any_peer","call_remote","reliable")
func announce(index: int) -> void:
	if not server or index not in [1,2,3]: return
	registered[index] = multiplayer.get_remote_sender_id()

@rpc("any_peer","call_remote","reliable")
func ack(value: int) -> void:
	if server and multiplayer.get_remote_sender_id() in registered.values(): acknowledgements[multiplayer.get_remote_sender_id()]=value

@rpc("authority","call_remote","reliable")
func stage_event(value: int) -> void: stage = value

@rpc("authority","call_remote","reliable")
func finish_event(server_failures: int) -> void:
	check(server_failures==0,"authoritative four-player checks succeeded")
	print("ADVENTURE3D_NETWORK_CLIENT_PASS" if failures==0 else "ADVENTURE3D_NETWORK_CLIENT_FAIL")
	get_tree().quit(1 if failures else 0)
