extends Node

var arena
var server=false
var failures=0
var confirmed=0
var started=0

func check(value: bool,title: String) -> void:
	if value:print("PASS: "+title)
	else:failures+=1;push_error("FAIL: "+title)

func until(predicate: Callable) -> void:
	var deadline=Time.get_ticks_msec()+6000
	while not predicate.call() and Time.get_ticks_msec()<deadline:await get_tree().create_timer(.01).timeout
	if not predicate.call():push_error("Specialization network timeout at stage "+str(confirmed));get_tree().quit(1)

func own():return arena.actors.get(multiplayer.get_unique_id())

func _ready() -> void:
	started=Time.get_ticks_msec();server=OS.get_cmdline_user_args().has("--server")
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate();add_child(arena)
	if server:
		arena.select_arena("forge");arena.select_hero("SirGura");arena.select_build({"spec":"guardian","choices":[0,1,0]})
		check(arena.host_game()==OK,"specialized tank hosts a real ENet room")
		arena.start_round();arena.actors[-1].max_hp=10000;arena.actors[-1].hp=10000;arena.actors[-1].position=Vector3(0,0,-1)
		var host=arena.actors[1];host.position=Vector3.ZERO;host.hp=100;host.fury=100;host.cast("guard_block",1);host.kit.counters.blocks=2
		print("SPECS3D_NETWORK_SERVER_READY")
	else:
		arena.select_hero("Charger");arena.select_build({"spec":"holy","choices":[0,0,0]})
		check(arena.join_game("127.0.0.1")==OK,"specialized healer joins the active fight")
		await flow()

func _process(_delta: float) -> void:
	if Time.get_ticks_msec()-started>65000:push_error("Specialization network deadline exceeded");get_tree().quit(1)
	if server and arena!=null and arena.phase=="active":
		arena.encounter.cast_cooldown=999;arena.encounter.melee_cooldown=999;arena.rules.next_hazard=999

func flow() -> void:
	await until(func():return own()!=null and own().build.get("spec","")=="holy" and arena.phase=="active")
	check(own().max_hp==110 and arena.actors[1].max_hp==195,"tank and healer health profiles replicate independently")
	check(arena.actors[1].build.spec=="guardian" and arena.actors[1].kit.count("blocks")==2 and arena.actors[1].shield>0,"late join restores the tank's actual talents, charges and protection")
	arena.local_target=1;arena.request_skill("holy_mend")
	await until(func():return arena.actors[1].hp>100)
	check(own().fury==3,"client healing generates Holy Power on the server")
	var available=TalentTree3D.TREES.keys().filter(func(id): return HeroCatalog3D.is_playable(TalentTree3D.TREES[id].hero))
	for index in available.size():
		var spec=available[index]
		lobby.rpc_id(1)
		await until(func():return arena.phase=="lobby")
		arena.select_hero(TalentTree3D.TREES[spec].hero)
		arena.select_build({"spec":spec,"choices":[index%2,(index+1)%2,index%2]})
		await until(func():return own()!=null and own().build.get("spec","")==spec)
		check(own().skill_ids()==TalentTree3D.skills(own().build),spec+" changes the client's four-slot loadout")
		stage.rpc_id(1,index+1)
		await until(func():return confirmed==index+1 and arena.phase=="active")
		var id=own().skill_ids()[0]
		arena.local_target=multiplayer.get_unique_id() if own().ability(id).mode=="ALLY" else -1
		if own().ability(id).mode=="GROUND":arena.send_skill(id,-1,Vector3.ZERO)
		else:arena.hud.skill_buttons[0].pressed.emit()
		await until(func():return own().cooldowns.has(id))
		await get_tree().create_timer(.35).timeout
		check(own().kit.cast_id.is_empty() and own().cooldowns[id]>0,spec+" primary skill commits through the normal client command")
		if spec=="affliction":
			arena.request_skill("aff_corruption")
			await until(func():return own().kit.dots.size()==1)
			check(own().kit.dots[0].id=="aff_corruption","Affliction ownership and DoT timer replicate after its separate curse command")
		elif spec=="pack":check(own().kit.pet_target==-1 and own().kit.pet_position.distance_to(own().position)>.2,"Matilha replicates its selected target and wolf position")
		elif spec=="mechanist":check(own().kit.device_time>14,"Mechanist reconstructs the deployed turret")
		elif spec in ["holy","maestro"]:check(own().hp>50,"healer primary restores real health on both peers")
		else:check(arena.actors[-1].hp<10000,spec+" damage agrees with the authoritative enemy state")
	var saved=own().build.duplicate(true)
	arena.choose_build.rpc_id(1,{"spec":"berserker","choices":[0,0,0]})
	arena.choose_build.rpc_id(1,{"spec":"mechanist","choices":[9,0,0],"hp":99999})
	arena.server_command.rpc_id(1,"dest_cataclysm",-1,arena.round_id,Vector3.ZERO)
	await get_tree().create_timer(.2).timeout
	check(own().build==saved and not own().cooldowns.has("dest_cataclysm"),"server rejects live respecs, injected stats and foreign abilities")
	arena.disconnect_game();await get_tree().create_timer(.3).timeout
	check(arena.join_game("127.0.0.1")==OK,"specialized client reconnects")
	await until(func():return own()!=null and own().build.get("spec","")=="mechanist" and arena.phase=="active")
	check(own().build==saved and own().kit.device_time==0 and own().kit.counters.is_empty(),"reconnect restores chosen talents without inheriting departed devices or counters")
	done.rpc_id(1,failures);await until(func():return confirmed==99)
	print("SPECS3D_NETWORK_CLIENT_PASS" if failures==0 else "SPECS3D_NETWORK_CLIENT_FAIL")
	get_tree().quit(1 if failures else 0)

@rpc("any_peer","call_remote","reliable")
func lobby() -> void:
	if not server:return
	arena.finish_round("victory");arena.phase="lobby";arena.broadcast_roster()

@rpc("any_peer","call_remote","reliable")
func stage(number: int) -> void:
	if not server:return
	var peer=multiplayer.get_remote_sender_id();var hero=arena.actors[peer]
	arena.start_round();arena.actors[-1].max_hp=10000;arena.actors[-1].hp=10000;arena.actors[-1].position=Vector3(0,0,-1)
	hero.position=Vector3.ZERO;hero.hp=50;hero.fury=int(hero.kit.data().cap)
	arena.actors[1].position=Vector3(1.5,0,0)
	arena.broadcast_roster();confirm.rpc_id(peer,number)

@rpc("authority","call_remote","reliable")
func confirm(number: int) -> void:confirmed=number

@rpc("any_peer","call_remote","reliable")
func done(client_failures: int) -> void:
	if not server:return
	check(client_failures==0,"all seventeen active specializations completed two-process verification")
	print("SPECS3D_NETWORK_SERVER_PASS" if failures+client_failures==0 else "SPECS3D_NETWORK_SERVER_FAIL")
	confirm.rpc_id(multiplayer.get_remote_sender_id(),99)
	await get_tree().create_timer(.2).timeout;get_tree().quit(1 if failures+client_failures else 0)
