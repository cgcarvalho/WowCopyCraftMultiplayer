extends Node
var arena
var server=false
var relay=false
var room=""
var failures=0
var confirmed=0
var started=Time.get_ticks_msec()

func check(value: bool,title: String) -> void:
	if value:print("PASS: "+title)
	else:failures+=1;push_error("FAIL: "+title)

func until(predicate: Callable) -> void:
	var deadline=Time.get_ticks_msec()+10000
	while not predicate.call():
		if Time.get_ticks_msec()>deadline:
			push_error("Frontier wait exceeded at stage %d, phase %s, cast %s, last %s" % [confirmed,arena.phase,own().kit.cast_id if own()!=null else "missing",str(own().kit.last_record) if own()!=null and own().hero_id=="Rafaelton" else "missing"])
			get_tree().quit(1);return
		await get_tree().process_frame

func own():
	return arena.actors.get(multiplayer.get_unique_id())

func _ready() -> void:
	server="--server" in OS.get_cmdline_user_args()
	relay="--relay" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--room="):room=arg.trim_prefix("--room=")
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate();add_child(arena);arena.select_arena("forge")
	if server:
		arena.select_hero("Samira");arena.select_build({"spec":"jarl","choices":[0,1,0]})
		check((arena.online.start(true) if relay else arena.host_game())==OK,"Samira hosts the party through the selected production transport")
		if relay:
			while not arena.camp.active():await get_tree().process_frame
			print("RELAY_ROOM_CODE:"+arena.online.room_code)
		arena.start_round();prepare()
		print("FRONTIER3D_NETWORK_SERVER_READY")
	else:
		arena.select_hero("Rafaelton");arena.select_build({"spec":"maestro","choices":[0,0,0]})
		check((arena.online.start(false,room) if relay else arena.join_game("127.0.0.1"))==OK,"Rafaelton joins as the supporting bard")
		await flow()

func prepare() -> void:
	var boss=arena.actors[-1];boss.max_hp=10000;boss.hp=10000;boss.position=Vector3(0,0,-1)
	for actor in arena.living_players():
		actor.position=Vector3(.5 if actor.actor_id!=1 else 0,0,0);actor.fury=100;actor.hp=50;actor.auto_attack=false

func _process(_delta: float) -> void:
	if Time.get_ticks_msec()-started>(240000 if relay else 60000):push_error("Frontier network deadline exceeded");get_tree().quit(1)
	if server and arena!=null and arena.phase=="active":
		arena.encounter.cast_cooldown=999;arena.encounter.melee_cooldown=999;arena.rules.next_hazard=999

func flow() -> void:
	await until(func():return own()!=null and own().build.get("spec","")=="maestro" and arena.phase=="active")
	check(own().hero_id=="Rafaelton" and own().max_hp==120,"Maestro's actual health and model replicate on late join")
	check(arena.actors[1].hero_id=="Samira" and arena.actors[1].max_hp==195,"the host remains the Jarl rather than a placeholder character")
	stage.rpc_id(1,1);await until(func():return confirmed==1)
	arena.local_target=1;arena.request_skill("maestro_mend")
	await until(func():return arena.actors[1].hp>50)
	check(own().kit.last_record.get("id","")=="maestro_mend","completed supporting cast replicates its eligible Bis history")
	arena.request_skill("maestro_guard");await until(func():return arena.actors[1].aux_shield==18)
	check(own().kit.count("harmony")==0,"an unabsorbed shield does not award a network resource charge")
	stage.rpc_id(1,2);await until(func():return own().kit.count("harmony")==1)
	check(arena.actors[1].aux_shield==13,"host damage spends exactly five points of the bard-owned shield")
	check(own().kit.count("harmony")==1,"first absorption credits the owning bard once and replicates Harmony")
	stage.rpc_id(1,3);await until(func():return confirmed==3 and arena.phase=="lobby")
	arena.select_build({"spec":"virtuoso","choices":[1,0,0]})
	await until(func():return own()!=null and own().build.get("spec","")=="virtuoso")
	stage.rpc_id(1,4);await until(func():return confirmed==4 and arena.phase=="active" and arena.actors[1].hero_id=="Samira")
	check(arena.actors[1].build.spec=="raider" and own().kit.last_record.is_empty(),"lobby changes replace both specializations and clear previous support history")
	await until(func():return not arena.actors[1].kit.dots.is_empty())
	check(arena.actors[1].kit.dots[0].id=="raider_cut" and arena.actors[1].kit.dots[0].target==-1,"Samira's owned wounds replicate with their target and timer")
	for number in 4:
		var id="virt_note" if number%2==0 else "virt_chord"
		stage.rpc_id(1,10+number);await until(func():return confirmed==10+number)
		await get_tree().create_timer(.15).timeout
		arena.local_target=-1;arena.request_skill(id)
		await until(func():return own().kit.last_record.get("id","")==id and own().cooldowns.has(id) and own().kit.cast_id.is_empty())
		await until(func():return own().kit.count("harmony")==number)
	check(own().kit.count("harmony")==3,"real alternating client commands build exactly three Harmonies")
	stage.rpc_id(1,20);await until(func():return confirmed==20)
	await get_tree().create_timer(.15).timeout
	arena.request_skill("virt_crescendo");await until(func():return own().kit.last_record.get("id","")=="virt_crescendo")
	check(own().kit.count("harmony")==0 and own().kit.last_record.power in [42,84],"three charges are spent on the authoritative empowered Crescendo")
	var before=arena.actors[-1].hp
	await get_tree().create_timer(.15).timeout
	arena.request_skill("virt_encore")
	await until(func():return own().cooldowns.has("virt_encore") and own().kit.echoes.any(func(e):return e.kind=="copy"))
	check(own().kit.echoes.filter(func(e):return e.kind=="copy").size()==2,"both paid Bis copies replicate as pending authoritative events")
	await until(func():return not own().kit.echoes.any(func(e):return e.kind=="copy"))
	check(arena.actors[-1].hp<before and own().kit.count("harmony")==0,"Bis damage reaches the same enemy state without regenerating charges")
	check(own().kit.last_record.id=="virt_crescendo" and own().cooldowns.virt_encore>0,"copies preserve the original cast record and the ultimate cooldown")
	done.rpc_id(1,failures);await until(func():return confirmed==99)
	print("FRONTIER3D_NETWORK_CLIENT_PASS" if failures==0 else "FRONTIER3D_NETWORK_CLIENT_FAIL");get_tree().quit(1 if failures else 0)

@rpc("any_peer","call_remote","reliable")
func stage(number: int) -> void:
	if not server:return
	var sender=multiplayer.get_remote_sender_id()
	match number:
		1:prepare()
		2:arena.hit(arena.actors[-1],arena.actors[1],5)
		3:arena.phase="lobby"
		4:
			arena.apply_hero(1,"Samira",{"spec":"raider","choices":[0,0,0]})
			arena.start_round();prepare();arena.actors[1].target_id=-1;arena.actors[1].cast("raider_cut",-1)
		_:
			arena.actors[sender].cooldowns.clear();arena.actors[sender].fury=100
	confirm.rpc_id(sender,number)

@rpc("authority","call_remote","reliable")
func confirm(number: int) -> void:
	confirmed=number

@rpc("any_peer","call_remote","reliable")
func done(client_failures: int) -> void:
	if not server:return
	check(client_failures==0,"Samira and Rafaelton complete the production command and snapshot flow")
	print("FRONTIER3D_NETWORK_SERVER_PASS" if failures+client_failures==0 else "FRONTIER3D_NETWORK_SERVER_FAIL")
	confirm.rpc_id(multiplayer.get_remote_sender_id(),99);await get_tree().create_timer(.2).timeout;get_tree().quit(1 if failures+client_failures else 0)
