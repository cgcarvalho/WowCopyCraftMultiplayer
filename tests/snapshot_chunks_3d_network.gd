extends Node

var arena
var server=false
var failures=0
var stage=0
var started=0
var remote_id=0

func check(value: bool,title: String) -> void:
	if value:print("PASS: "+title)
	else:failures+=1;push_error("FAIL: "+title)

func _ready() -> void:
	started=Time.get_ticks_msec()
	server=OS.get_cmdline_user_args().has("--server")
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	arena.selected_hero="Aurora"
	arena.selected_builds.Aurora=TalentTree3D.default_build("Aurora")
	add_child(arena)
	if server:
		check(arena.host_game()==OK,"fragment test opens an actual ENet host")
		arena.start_round()
		arena.encounter.cast_cooldown=999;arena.encounter.melee_cooldown=999
		var rng=RandomNumberGenerator.new();rng.seed=7319
		for index in 250:
			arena.actors[1].kit.buffs["probe_%d_%d" % [index,rng.randi()]]=10000.0+rng.randf()*1000
		check(arena.snapshot_packet().size()>1200,"loaded frame actually enters the fragmented transport path")
		print("CHUNKS3D_NETWORK_SERVER_READY")
	else:
		check(arena.join_game("127.0.0.1")==OK,"fragment client connects")

func _process(_delta: float) -> void:
	if Time.get_ticks_msec()-started>14000:
		check(false,"fragmented snapshots complete within the timeout")
		get_tree().quit(1);return
	if server:return
	if stage==0 and arena.actors.has(1) and arena.actors[1].kit!=null and arena.actors[1].kit.buffs.size()>=250:
		stage=1
		check(arena.actors[1].hero_id=="Aurora" and arena.actors[1].build.spec=="affliction","reliable baseline identifies the hero and build")
		ready_for_updates.rpc_id(1)
	elif stage in [1,2] and arena.actors[1].kit.count("transport_probe")==stage:
		check(arena.last_serial>0,"large transient frame advances the client's authoritative state")
		check(arena.actors[1].kit.buffs.size()>=250,"fragment reassembly preserves the complete kit state")
		acknowledge.rpc_id(1,stage)
		stage+=1
	elif stage==3:
		stage=4
		print("CHUNKS3D_NETWORK_CLIENT_PASS" if failures==0 else "CHUNKS3D_NETWORK_CLIENT_FAIL")

@rpc("any_peer","call_remote","reliable")
func ready_for_updates() -> void:
	if not server:return
	remote_id=multiplayer.get_remote_sender_id()
	arena.actors[1].kit.counters.transport_probe=1

@rpc("any_peer","call_remote","reliable")
func acknowledge(value: int) -> void:
	if not server or multiplayer.get_remote_sender_id()!=remote_id:return
	check(arena.snapshot_packet().size()>1200,"updates still exceed one safe datagram")
	if value==1:arena.actors[1].kit.counters.transport_probe=2
	elif value==2:
		print("CHUNKS3D_NETWORK_SERVER_PASS" if failures==0 else "CHUNKS3D_NETWORK_SERVER_FAIL")
		finish.rpc_id(remote_id)
		await get_tree().create_timer(.4).timeout
		get_tree().quit(1 if failures else 0)

@rpc("authority","call_remote","reliable")
func finish() -> void:
	await get_tree().create_timer(.2).timeout
	get_tree().quit(1 if failures else 0)
