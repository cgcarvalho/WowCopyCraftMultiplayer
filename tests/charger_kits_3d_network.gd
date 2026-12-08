extends Node

var arena
var server=false
var failures=0
var confirmed=false
var started=0
var profile="user://charger-kits-network-%d.cfg" % OS.get_process_id()

func check(value: bool,title: String) -> void:
	if value:print("PASS: "+title)
	else:failures+=1;push_error("FAIL: "+title)

func until(predicate: Callable) -> void:
	var deadline=Time.get_ticks_msec()+7500
	while not predicate.call() and Time.get_ticks_msec()<deadline:await get_tree().create_timer(.02).timeout
	if not predicate.call():push_error("Charger kit network timeout");get_tree().quit(1)

func own():return arena.actors.get(multiplayer.get_unique_id())

func use_skill(id: String,target: int) -> void:
	# Respect the production command throttle instead of racing the snapshot.
	await get_tree().create_timer(.12).timeout
	arena.local_target=target;arena.request_skill(id)

func _ready() -> void:
	started=Time.get_ticks_msec();server=OS.get_cmdline_user_args().has("--server")
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate();arena.skin_profile_path=profile;add_child(arena)
	arena.select_arena("forge");arena.select_hero("Charger")
	if server:
		arena.select_build({"spec":"protection","choices":[0,1,0]})
		check(arena.host_game()==OK,"Bastion hosts an authoritative room")
		arena.start_round();setup_round()
		var host=arena.actors[1];host.fury=5
		host.cast("prot_ground",-1,Vector3.ZERO);host.cast("prot_aegis",1)
		print("CHARGER_KITS_NETWORK_SERVER_READY")
	else:
		arena.select_build({"spec":"holy","choices":[0,0,0]})
		check(arena.join_game("127.0.0.1")==OK,"Arauto joins the running Bastion encounter")
		await flow()

func _process(_delta: float) -> void:
	if Time.get_ticks_msec()-started>50000:push_error("Charger network deadline exceeded");get_tree().quit(1)
	if server and arena!=null and arena.phase=="active":
		arena.encounter.cast_cooldown=999;arena.encounter.melee_cooldown=999;arena.rules.next_hazard=999

func setup_round() -> void:
	var boss=arena.actors[-1];boss.max_hp=10000;boss.hp=10000;boss.position=Vector3(0,0,-1)
	for id in arena.actors:
		if not arena.actors[id].enemy:arena.actors[id].position=Vector3.ZERO if id==1 else Vector3(1,0,0)

func flow() -> void:
	await until(func():return own()!=null and own().build.get("spec","")=="holy" and arena.phase=="active")
	check(arena.actors[1].kit.fields.any(func(field):return field.id=="prot_ground") and arena.actors[1].shield>0,"late join reconstructs Bastion's live zone and personal shield")
	check(own().max_hp==110 and arena.actors[1].max_hp==180,"the three-kit system preserves distinct healer and tank profiles")
	prepare_light.rpc_id(1,false)
	await until(func():return own().fury==0 and own().hp==50)
	await use_skill("holy_beacon",1)
	await until(func():return own().kit.farols.has(1))
	prepare_light.rpc_id(1,true)
	await until(func():return own().cooldowns.get("holy_beacon",0)==0)
	await use_skill("holy_beacon",multiplayer.get_unique_id())
	await until(func():return own().kit.farols.size()==2)
	check(own().kit.farols.has(1) and own().kit.farols.has(multiplayer.get_unique_id()),"two Farols belong to the healer and replicate with independent targets")
	await use_skill("holy_mend",multiplayer.get_unique_id())
	await until(func():return own().fury==1)
	check(own().hp==76 and arena.actors[1].hp==62 and own().kit.count("grace")==1,"dual Farol heals and resource generation agree exactly on the client")
	arena.choose_build.rpc_id(1,{"spec":"vengeance","choices":[0,0,1]})
	arena.server_command.rpc_id(1,"venge_strike",-1,arena.round_id,Vector3.ZERO)
	await get_tree().create_timer(.15).timeout
	check(own().build.spec=="holy" and not own().cooldowns.has("venge_strike"),"the host rejects a live respec and foreign skill injection")
	lobby.rpc_id(1)
	await until(func():return arena.phase=="lobby")
	check(arena.select_build({"spec":"vengeance","choices":[0,0,1]}),"the healer may switch to Vengeance between rounds")
	await until(func():return own().build.spec=="vengeance")
	restart.rpc_id(1)
	await until(func():return arena.phase=="active" and own().fury==5)
	await use_skill("venge_debt",-1)
	await until(func():return own().kit.debt_target==-1)
	strike.rpc_id(1)
	await until(func():return own().kit.debt_damage==20)
	check(own().kit.revenge()==12 and own().hp==155 and own().fury==2,"Vengeance replicates health loss, personal absorption, Revanche and paid cost")
	await until(func():return own().kit.debt_time==0 and arena.actors[-1].hp==9980)
	check(own().kit.debt_target==0 and arena.actors[-1].hp==9980,"the delayed Debt detonates only once on the authoritative enemy")
	lobby.rpc_id(1)
	await until(func():return arena.phase=="lobby")
	arena.select_build({"spec":"holy","choices":[0,1,1]})
	await until(func():return own().build.spec=="holy" and own().skill_ids()[3]=="holy_communion")
	restart.rpc_id(1)
	await until(func():return arena.phase=="active" and own().fury==5)
	await use_skill("holy_communion",multiplayer.get_unique_id())
	await until(func():return own().kit.cast_id=="holy_communion" and own().kit.fields.size()==1)
	check(own().ability("holy_communion").channel==4 and own().fury==1,"the real channel duration and Holy Power cost reach the client")
	cancel_channel.rpc_id(1)
	await until(func():return own().kit.cast_id.is_empty() and own().kit.fields.is_empty())
	check(own().fury==1 and own().cooldowns.holy_communion>40,"movement cancellation does not refund the channel or restart its cooldown")
	lobby.rpc_id(1)
	await until(func():return arena.phase=="lobby")
	host_debt.rpc_id(1)
	await until(func():return arena.phase=="active" and arena.actors[1].build.spec=="vengeance" and arena.actors[1].kit.debt_damage==20)
	arena.disconnect_game();await get_tree().create_timer(.25).timeout
	check(arena.join_game("127.0.0.1")==OK,"the healer reconnects while another Charger holds a live Debt")
	await until(func():return own()!=null and own().build.get("spec","")=="holy" and arena.actors[1].kit.get_script()==preload("res://Scripts/3D/ChargerKit3D.gd"))
	check(arena.actors[1].kit.debt_time>0 and arena.actors[1].kit.debt_damage==20 and arena.actors[1].kit.revenge()==12,"late snapshots restore another player's in-progress Debt and Revanche")
	check(own().kit.farols.is_empty() and own().kit.hots.is_empty() and own().kit.cast_id.is_empty() and own().fury==2,"a reconnected healer starts without departed Farols, HoTs, channels or resource")
	done.rpc_id(1,failures);await until(func():return confirmed)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile))
	print("CHARGER_KITS_NETWORK_CLIENT_PASS" if failures==0 else "CHARGER_KITS_NETWORK_CLIENT_FAIL")
	get_tree().quit(1 if failures else 0)

@rpc("any_peer","call_remote","reliable")
func prepare_light(second: bool) -> void:
	if not server:return
	var hero=arena.actors[multiplayer.get_remote_sender_id()]
	if second:hero.cooldowns.erase("holy_beacon")
	else:hero.hp=50;hero.fury=0;arena.actors[1].hp=50

@rpc("any_peer","call_remote","reliable")
func lobby() -> void:
	if server:arena.finish_round("victory");arena.phase="lobby";arena.broadcast_roster()

@rpc("any_peer","call_remote","reliable")
func restart() -> void:
	if not server:return
	arena.start_round();setup_round()
	var hero=arena.actors[multiplayer.get_remote_sender_id()];hero.fury=5;hero.position=Vector3.ZERO
	arena.actors[1].position=Vector3(1,0,0)

@rpc("any_peer","call_remote","reliable")
func strike() -> void:
	if server:arena.hit(arena.actors[-1],arena.actors[multiplayer.get_remote_sender_id()],40)

@rpc("any_peer","call_remote","reliable")
func cancel_channel() -> void:
	if not server:return
	var hero=arena.actors[multiplayer.get_remote_sender_id()]
	hero.move_input=Vector2.RIGHT;hero.server_tick(.05);hero.move_input=Vector2.ZERO

@rpc("any_peer","call_remote","reliable")
func host_debt() -> void:
	if not server:return
	check(arena.select_build({"spec":"vengeance","choices":[0,0,1]}),"the host independently selects its own Vengeance talents")
	arena.start_round();setup_round()
	var host=arena.actors[1];host.fury=5;host.cast("venge_debt",-1)
	arena.hit(arena.actors[-1],host,40)

@rpc("any_peer","call_remote","reliable")
func done(client_failures: int) -> void:
	if not server:return
	check(client_failures==0,"both peers complete all three approved loadouts and reconnect cases")
	confirm.rpc_id(multiplayer.get_remote_sender_id())
	print("CHARGER_KITS_NETWORK_SERVER_PASS" if failures+client_failures==0 else "CHARGER_KITS_NETWORK_SERVER_FAIL")
	await get_tree().create_timer(.2).timeout
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile))
	get_tree().quit(1 if failures+client_failures else 0)

@rpc("authority","call_remote","reliable")
func confirm() -> void:confirmed=true
