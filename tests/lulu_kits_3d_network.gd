extends Node

# Isolate the actual cost of Recuar from passive, time-based Focus regeneration.
# Only this fixture uses the alternate stat resolver; skills and the real kit
# still run through the host's normal authoritative command path.
class RetreatDefinitions extends "res://Scripts/3D/ResolvedBuild3D.gd":
	func data(actor, interval_multiplier: float = 1.0) -> Dictionary:
		var stats: Dictionary = super(actor, interval_multiplier).duplicate()
		stats.regen = 0
		stats.make_read_only()
		return stats

var arena
var server=false
var failures=0
var confirmed=false
var started=0
var retreat_original_definitions
var profile="user://lulu-kits-network-%d.cfg" % OS.get_process_id()

func check(value: bool,title: String) -> void:
	if value:print("PASS: "+title)
	else:failures+=1;push_error("FAIL: "+title)

func until(predicate: Callable) -> void:
	var deadline=Time.get_ticks_msec()+7500
	while not predicate.call() and Time.get_ticks_msec()<deadline:await get_tree().create_timer(.02).timeout
	if not predicate.call():
		var actor=own()
		push_error("Lulu network timeout: cast=%s aim=%d fury=%d movement=%s input=%s" % [actor.kit.cast_id,actor.kit.count("aim"),actor.fury,str(actor.velocity),str(Input.get_vector("move_left","move_right","move_up","move_down"))] if actor!=null else "Lulu network timeout before actor")
		get_tree().quit(1)

func own():return arena.actors.get(multiplayer.get_unique_id())

func use_skill(id: String,target: int) -> void:
	await get_tree().create_timer(.12).timeout
	arena.local_target=target;arena.request_skill(id)

func _ready() -> void:
	started=Time.get_ticks_msec();server=OS.get_cmdline_user_args().has("--server")
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate();arena.skin_profile_path=profile;add_child(arena)
	arena.select_arena("forge");arena.select_hero("Lulu")
	if server:
		arena.select_build({"spec":"pack","choices":[1,1,0]})
		check(arena.host_game()==OK,"Pack hosts an authoritative ENet room")
		arena.start_round();setup()
		var host=arena.actors[1];host.cast("pack_mark",-1);host.kit.counters.bond=5;host.kit.bond_time=8
		host.cast("pack_recall",1);host.kit.counters.bond=5;host.kit.bond_time=8
		print("LULU_KITS_NETWORK_SERVER_READY")
	else:
		arena.select_build({"spec":"precision","choices":[1,0,0]})
		check(arena.join_game("127.0.0.1")==OK,"Precision joins the live Pack encounter")
		await flow()

func _process(_delta: float) -> void:
	if Time.get_ticks_msec()-started>50000:push_error("Lulu network deadline exceeded");get_tree().quit(1)
	if server and arena!=null and arena.phase=="active":
		arena.encounter.cast_cooldown=999;arena.encounter.melee_cooldown=999;arena.rules.next_hazard=999
		var host=arena.actors.get(1)
		if host!=null and host.kit!=null and host.build.get("spec","")=="pack":host.kit.pet_recall=3;host.kit.bond_time=8

func setup() -> void:
	var boss=arena.actors[-1];boss.max_hp=10000;boss.hp=10000;boss.position=Vector3(0,0,-1)
	for id in arena.actors:
		if not arena.actors[id].enemy:arena.actors[id].position=Vector3.ZERO if id==1 else Vector3(1,0,0)

func flow() -> void:
	await until(func():return own()!=null and own().build.get("spec","")=="precision" and arena.phase=="active")
	check(own().max_hp==100 and arena.actors[1].max_hp==110,"the two Lulu health profiles replicate independently")
	check(arena.actors[1].kit.marks.has(-1) and arena.actors[1].kit.count("bond")==5 and arena.actors[1].shield==28,"late join restores the wolf's mark, Bond and Recall shield")
	prepare.rpc_id(1,1)
	await until(func():return own().kit.count("aim")==3)
	var before=arena.actors[-1].hp
	await use_skill("marks_aim",-1)
	await until(func():return own().kit.cast_id=="marks_aim")
	check(own().kit.cast_remaining>0 and own().fury==100 and not own().cooldowns.has("marks_aim"),"the critical Aimed Shot displays its real cast before paying on completion")
	await until(func():return arena.actors[-1].hp==before-96)
	check(own().kit.count("aim")==0 and own().cooldowns.marks_aim>3 and own().fury<90,"the server delivers the guaranteed critical and replicates its cost and consumed Aim")
	prepare.rpc_id(1,2)
	await until(func():return own().kit.count("aim")==3 and own().cooldowns.get("marks_aim",0)==0)
	await use_skill("marks_aim",-1)
	await until(func():return own().kit.cast_id=="marks_aim")
	# Drive the real input stream. A server-side temporary move_input write can
	# be overwritten by the client's next idle heartbeat before a physics tick.
	Input.action_press("move_right")
	await until(func():return own().kit.cast_id.is_empty() and own().kit.count("aim")==0)
	Input.action_release("move_right")
	await until(func():return own().velocity.length_squared()<.001)
	check(own().fury==100 and own().cooldowns.get("marks_aim",0)==0,"moving cancels the cast and Aim without paying or starting cooldown")
	prepare.rpc_id(1,3)
	await until(func():return own().kit.count("aim")==2 and own().fury==0)
	await use_skill("marks_disengage",multiplayer.get_unique_id())
	await until(func():return own().cooldowns.get("marks_disengage",0)>0)
	check(own().kit.count("aim")==3 and own().fury==0,"the free retreat adds Aim and does not consume or restore Focus on the client")
	arena.choose_build.rpc_id(1,{"spec":"pack","choices":[0,0,0]})
	arena.server_command.rpc_id(1,"pack_bite",-1,arena.round_id,Vector3.ZERO)
	await get_tree().create_timer(.15).timeout
	check(own().build.spec=="precision" and not own().cooldowns.has("pack_bite"),"the host rejects live specialization changes and foreign wolf commands")
	lobby.rpc_id(1);await until(func():return arena.phase=="lobby")
	check(arena.select_build({"spec":"pack","choices":[1,1,0]}),"Lulu can switch to Pack between rounds")
	await until(func():return own().build.spec=="pack")
	restart.rpc_id(1);await until(func():return arena.phase=="active" and own().kit.count("bond")==5)
	before=arena.actors[-1].hp
	await use_skill("pack_bite",-1)
	await until(func():return own().kit.command_id=="pack_bite")
	check(own().kit.command_targets==[-1] and own().kit.count("bond")==5 and arena.actors[-1].hp==before,"the client sees physical wolf travel with unspent Bond and no premature damage")
	await until(func():return own().kit.command_targets.is_empty() and own().kit.count("bond")==0)
	check(arena.actors[-1].hp==before-41,"the normal commanded bite deals the same forty-one damage on host and client")
	prepare.rpc_id(1,4);await until(func():return own().hp==60 and own().kit.count("bond")==3)
	await use_skill("pack_recall",multiplayer.get_unique_id())
	await until(func():return own().hp==75 and own().shield==20)
	check(own().kit.pet_recall>2.5 and own().kit.count("bond")==0,"Recall replicates the twenty-point shield, fifteen healing and pause")
	prepare.rpc_id(1,5);await until(func():return own().kit.count("bond")==2 and own().cooldowns.get("pack_bite",0)>0)
	await use_skill("pack_hunt",multiplayer.get_unique_id())
	await until(func():return own().kit.buffs.has("hunt"))
	check(own().kit.count("bond")==5 and own().cooldowns.pack_bite==0 and is_equal_approx(own().kit.data().interval,1.15/1.3),"Alpha Leadership replicates capped Bond, one reset and thirty-percent attack acceleration")
	refresh_host.rpc_id(1)
	await until(func():return arena.actors[1].kit.marks.has(-1) and arena.actors[1].kit.count("bond")==4)
	arena.disconnect_game();await get_tree().create_timer(.25).timeout
	check(arena.join_game("127.0.0.1")==OK,"Lulu reconnects while another player's Pack remains active")
	await until(func():return own()!=null and own().build.get("spec","")=="pack" and arena.actors[1].kit.count("bond")==4)
	check(arena.actors[1].kit.marks.has(-1) and arena.actors[1].kit.bond_time>0 and arena.actors[1].kit.pet_recall>0,"reconnect reconstructs another archer's live marks, Bond timer and returning wolf")
	check(own().kit.count("bond")==0 and own().kit.command_targets.is_empty() and own().kit.marks.is_empty() and own().fury==100,"a reconnected archer starts without departed marks, commands or Bond")
	done.rpc_id(1,failures);await until(func():return confirmed)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile))
	print("LULU_KITS_NETWORK_CLIENT_PASS" if failures==0 else "LULU_KITS_NETWORK_CLIENT_FAIL")
	get_tree().quit(1 if failures else 0)

@rpc("any_peer","call_remote","reliable")
func prepare(stage: int) -> void:
	if not server:return
	var hero=arena.actors[multiplayer.get_remote_sender_id()]
	hero.move_input=Vector2.ZERO;hero.cooldowns.clear()
	if stage in [1,2,3]:
		hero.kit.counters.aim=2 if stage==3 else 3;hero.kit.aim_time=8
		hero.fury=0 if stage==3 else 100
		if stage==3:
			retreat_original_definitions=hero.kit.definitions
			hero.kit.definitions=RetreatDefinitions.new()
			hero.kit.regen_fraction=0.0
	else:
		hero.kit.counters.bond=3 if stage==4 else 2;hero.kit.bond_time=8;hero.kit.pet_tick=100
		if stage==4:hero.hp=60
		else:hero.cooldowns.pack_bite=5
	arena.broadcast_roster()

@rpc("any_peer","call_remote","reliable")
func lobby() -> void:
	if not server:return
	var hero=arena.actors[multiplayer.get_remote_sender_id()]
	check(hero.kit.count("aim")==3 and hero.fury==0 and hero.cooldowns.get("marks_disengage",0)>0,"the host applies free retreat, adds Aim and starts cooldown at zero Focus")
	hero.kit.definitions=retreat_original_definitions
	retreat_original_definitions=null
	arena.finish_round("victory");arena.phase="lobby";arena.broadcast_roster()

@rpc("any_peer","call_remote","reliable")
func restart() -> void:
	if not server:return
	arena.start_round();setup()
	var hero=arena.actors[multiplayer.get_remote_sender_id()]
	arena.actors[-1].position=Vector3(0,0,-6);hero.position=Vector3.ZERO
	hero.kit.pet_position=Vector3(.7,0,.5);hero.kit.counters.bond=5;hero.kit.bond_time=8
	arena.broadcast_roster()

@rpc("any_peer","call_remote","reliable")
func refresh_host() -> void:
	if not server:return
	var host=arena.actors[1];host.cooldowns.clear();host.fury=100
	host.cast("pack_mark",-1);host.kit.counters.bond=4;host.kit.bond_time=8
	arena.broadcast_roster()

@rpc("authority","call_remote","reliable")
func confirm() -> void:confirmed=true

@rpc("any_peer","call_remote","reliable")
func done(client_failures: int) -> void:
	if not server:return
	check(client_failures==0,"both Lulu kits completed authoritative two-process verification")
	print("LULU_KITS_NETWORK_SERVER_PASS" if failures+client_failures==0 else "LULU_KITS_NETWORK_SERVER_FAIL")
	confirm.rpc_id(multiplayer.get_remote_sender_id())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile))
	await get_tree().create_timer(.2).timeout;get_tree().quit(1 if failures+client_failures else 0)
