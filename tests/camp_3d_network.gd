extends Node
const HEROES=["SirGura","Aurora","Charger","Gandalfalo"]
const SPECS=["guardian","affliction","holy","frost"]
var arena
var server=false
var slot=0
var stage=0
var failures=0
var registered: Dictionary={}
var acknowledgements: Dictionary={}
var began=0
var profile="user://camp-network-%d.cfg" % OS.get_process_id()
var relay=false
var code=""

func check(value: bool, text: String) -> void:
	if value: print("PASS: "+text)
	else: failures+=1; push_error("FAIL: "+text)

func until(predicate: Callable) -> void:
	var deadline=Time.get_ticks_msec()+10000
	while not predicate.call() and Time.get_ticks_msec()<deadline: await get_tree().process_frame
	check(predicate.call(),"camp network stage %d completes" % stage)

func _ready() -> void:
	began=Time.get_ticks_msec(); get_window().size=Vector2i(1280,720)
	server="--server" in OS.get_cmdline_user_args()
	relay="--relay" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--slot="): slot=int(arg.trim_prefix("--slot="))
		if arg.begins_with("--room="): code=arg.trim_prefix("--room=")
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate(); arena.skin_profile_path=profile; add_child(arena)
	arena.hud.choose_hero(HEROES[slot]); arena.select_build({"spec":SPECS[slot],"choices":[0,0,0]})
	if server:
		check((arena.online.start(true) if relay else arena.host_game())==OK,"production host creates the party")
		if relay:
			await until(func(): return arena.camp.active())
			print("RELAY_ROOM_CODE:"+arena.online.room_code)
		print("CAMP3D_NETWORK_SERVER_READY"); await server_flow()
	else:
		check((arena.online.start(false,code) if relay else arena.join_game("127.0.0.1"))==OK,"client joins the camp through the selected transport")
		await until(func(): return arena.camp.active() and own()!=null and own().hero_id==HEROES[slot] and arena.pending_hero.is_empty())
		check(arena.scenery_location=="camp" and arena.actors[-1].enemy_kind=="camp_dummy","client receives camp scenery and the same training dummy")
		announce.rpc_id(1,slot); await client_flow()

func own(): return arena.actors.get(multiplayer.get_unique_id())

func _process(_delta: float) -> void:
	if began>0 and Time.get_ticks_msec()-began>(240000 if relay else 52000): push_error("Camp network timeout at "+str(stage)); get_tree().quit(1)
	if server and arena!=null and arena.phase=="active": arena.encounter.cast_cooldown=999; arena.encounter.melee_cooldown=999; arena.rules.next_hazard=999

func server_flow() -> void:
	await until(func(): return registered.size()==2 and arena.pending_hero.is_empty())
	arena.request_camp("ready",true); advance(1)
	await until(func(): return arena.camp.ready_count()==3)
	print("CAMP3D_NETWORK_LATE_READY")
	await until(func(): return registered.size()==3 and arena.pending_hero.is_empty())
	check(arena.actors.size()==5 and arena.camp.ready.is_empty(),"late arrival preserves all members and invalidates the earlier ready checks")
	var previous=arena.camp.revision
	arena.request_camp("mode","expedition"); arena.request_camp("route","frost")
	check(not arena.camp.command(1,"ready",true,previous),"a ready message from the earlier party cannot confirm the new route")
	arena.request_camp("ready",true); advance(2)
	await until(func(): return acknowledgements.values().filter(func(value): return value==2).size()==3 and arena.camp.ready_count()==4)
	check(arena.actors[-1].hp<1000000 and arena.actors[-1].hp>0,"remote skills damage the shared dummy on the server")
	check(arena.director.route_id=="frost" and arena.director.mode=="expedition","client attempts cannot overwrite the host's journey")
	check(arena.director.metrics.elapsed==0 and arena.rules.hazards.is_empty(),"training cannot advance the expedition or environmental simulation")
	advance(3)
	await until(func(): return arena.actors[registered[1]].build.spec=="destruction")
	check(not arena.camp.can_launch() and not arena.camp.command(1,"launch",null,arena.camp.revision),"a remote talent change blocks departure until that player confirms again")
	advance(4); await until(func(): return arena.camp.can_launch())
	arena.request_camp("launch"); advance(5)
	await until(func(): return acknowledgements.values().filter(func(value): return value==5).size()==3)
	check(arena.selected_arena=="glacier" and arena.actors[-1].max_hp==2430,"four prepared players depart to the correct route and boss health")
	arena.finish_round("defeat"); arena.camp.enter(); advance(6)
	await until(func(): return acknowledgements.values().filter(func(value): return value==6).size()==3)
	check(arena.actors.size()==5 and arena.camp.ready.is_empty(),"returning from a result keeps all four connections and clears confirmations")
	if relay:
		var recoveries=[]
		arena.online.peer.peer_recovered.connect(func(id): recoveries.append(id))
		drop_transport.rpc_id(registered[2])
		await until(func(): return not recoveries.is_empty())
		check(arena.actors.size()==5 and arena.actors[registered[2]].hero_id==HEROES[2],"brief WebSocket drop restores the same player without replacing the actor")
		if "--deployed-relay" not in OS.get_cmdline_user_args():
			var identity=arena.online.room_code; var dummy=arena.actors[-1]
			print("RELAY_RESTART_READY")
			await until(func(): return arena.online.reconnecting())
			await until(func(): return not arena.online.reconnecting() and arena.connected_peers().size()==3)
			check(arena.online.room_code==identity and arena.actors[-1]==dummy and arena.actors.size()==5,"relay process restart preserves room code, all actors and camp progress")
			arena.broadcast_roster(); resume_probe.rpc()
			await until(func(): return acknowledgements.values().filter(func(value): return value==66).size()==3)
	advance(7)
	await until(func(): return not arena.actors.has(registered[3]))
	check(arena.actors.values().filter(func(actor): return not actor.enemy).size()==3 and not arena.camp.can_launch(),"disconnect releases a party slot and does not leave stale ready state")
	finish_event.rpc(failures); await get_tree().create_timer(.3).timeout
	if relay: arena.disconnect_game(); await get_tree().create_timer(.3).timeout
	print("CAMP3D_NETWORK_SERVER_PASS" if failures==0 else "CAMP3D_NETWORK_SERVER_FAIL"); cleanup(); get_tree().quit(1 if failures else 0)

func client_flow() -> void:
	if slot<3:
		await until(func(): return stage>=1); arena.request_camp("ready",true)
		await until(func(): return arena.camp.ready.get(multiplayer.get_unique_id(),false))
	await until(func(): return stage>=2 and arena.director.route_id=="frost")
	check(arena.actors.size()==5 and not arena.camp.ready.get(multiplayer.get_unique_id(),false),"all clients see four heroes and the invalidation caused by late arrival")
	check(not arena.camp.command(multiplayer.get_unique_id(),"ready",true,arena.camp.revision),"a client cannot modify authoritative readiness locally")
	var start=own().position.x; Input.action_press("move_right"); await get_tree().create_timer(.3).timeout; Input.action_release("move_right")
	await get_tree().create_timer(.2).timeout
	if relay: await until(func(): return own().position.x>start+.4) # Public WSS traverses the relay twice; wait for the authoritative snapshot.
	check(own().position.x>start+.4,"client WASD is simulated by the host and returns through snapshots in camp")
	arena.request_camp("route","arcane"); arena.request_camp("training")
	await until(func(): return own().position.distance_to(arena.actors[-1].position)<2.2)
	if slot==2:
		arena.request_camp("injure"); await until(func(): return own().hp<own().max_hp); arena.local_target=multiplayer.get_unique_id()
	else: arena.local_target=-1
	var skill=["","aff_corruption","holy_mend","frost_lance"][slot]
	arena.request_skill(skill)
	await until(func(): return own().cooldowns.has(skill) or not own().kit.cast_id.is_empty())
	await get_tree().create_timer(1.6).timeout
	if slot==2: check(own().hp>roundi(own().max_hp*.4),"the healer can restore real missing health during camp practice")
	arena.request_camp("ready",true)
	await until(func(): return arena.camp.ready.get(multiplayer.get_unique_id(),false))
	check(own().cooldowns.is_empty() and own().kit.cast_id.is_empty(),"ready clears the player's remaining practice cast and cooldowns on every peer")
	ack.rpc_id(1,2)
	await until(func(): return stage>=3)
	if slot==1: arena.select_build({"spec":"destruction","choices":[0,0,0]})
	await until(func(): return stage>=4)
	if slot==1: arena.request_camp("ready",true)
	await until(func(): return stage>=5 and arena.phase=="active" and not arena.hud.camp_ui.visible)
	check(arena.scenery_location=="glacier" and not arena.camp.enabled and not arena.hud.camp_ui.visible,"departure synchronizes arena, camera context and camp overlay removal")
	check(arena.director.route_id=="frost" and own().hero_id==HEROES[slot],"journey and each player's identity survive departure")
	ack.rpc_id(1,5)
	await until(func(): return stage>=6 and arena.camp.active())
	check(arena.scenery_location=="camp" and arena.camp.ready.is_empty() and arena.actors[-1].enemy_kind=="camp_dummy","the same connected group returns to a clean camp")
	ack.rpc_id(1,6)
	await until(func(): return stage>=7)
	if slot==3:
		arena.disconnect_game(); print("CAMP3D_NETWORK_CLIENT_PASS" if failures==0 else "CAMP3D_NETWORK_CLIENT_FAIL"); cleanup(); get_tree().quit(1 if failures else 0)

func advance(value: int) -> void: stage=value; stage_event.rpc(value)

@rpc("authority","call_remote","reliable")
func drop_transport() -> void: arena.online.peer.socket.close(1001,"test interruption")

@rpc("authority","call_remote","reliable")
func resume_probe() -> void:
	check(arena.camp.active() and own()!=null and own().hero_id==HEROES[slot] and arena.actors.size()==5,"client receives the full roster and keeps its identity after relay restart")
	ack.rpc_id(1,66)
func cleanup() -> void: DirAccess.remove_absolute(ProjectSettings.globalize_path(profile))

@rpc("any_peer","call_remote","reliable")
func announce(index: int) -> void:
	if server and index in [1,2,3]: registered[index]=multiplayer.get_remote_sender_id()

@rpc("any_peer","call_remote","reliable")
func ack(value: int) -> void:
	if server and multiplayer.get_remote_sender_id() in registered.values(): acknowledgements[multiplayer.get_remote_sender_id()]=value

@rpc("authority","call_remote","reliable")
func stage_event(value: int) -> void: stage=value

@rpc("authority","call_remote","reliable")
func finish_event(server_failures: int) -> void:
	check(server_failures==0,"authoritative camp checks succeeded")
	if relay:
		await until(func(): return arena.phase=="menu" and not arena.online.active())
		check(arena.status_message.contains("anfitrião"),"host exit ends the online room and restores a usable client menu")
	print("CAMP3D_NETWORK_CLIENT_PASS" if failures==0 else "CAMP3D_NETWORK_CLIENT_FAIL"); cleanup(); get_tree().quit(1 if failures else 0)
