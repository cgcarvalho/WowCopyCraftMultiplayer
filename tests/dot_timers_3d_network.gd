extends Node

const Status = preload("res://Scripts/3D/DotStatus3D.gd")
var arena: Node3D
var server=false
var failures=0
var started=0
var renewed=false
var finished=false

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
		arena.select_arena("garden")
		arena.select_hero("Aurora")
		check(arena.host_game()==OK,"DoT timer host opens production ENet")
		arena.start_round()
		arena.encounter.cast_cooldown=999
		arena.encounter.melee_cooldown=999
		arena.rules.next_hazard=999
		check(arena.actors[1].cast("corruption",-1).is_empty() and arena.actors[1].cast("curse_of_death",-1).is_empty(),"host applies two real DoTs before the client joins")
		print("DOT_TIMERS3D_NETWORK_SERVER_READY")
	else:
		arena.select_hero("Lulu")
		check(arena.join_game("127.0.0.1")==OK,"DoT timer client joins production ENet")
		await flow()

func _process(_delta: float) -> void:
	if Time.get_ticks_msec()-started>30000:
		push_error("DoT timer network test timed out")
		get_tree().quit(1)

func until(predicate: Callable) -> void:
	var deadline=Time.get_ticks_msec()+6000
	while not predicate.call() and Time.get_ticks_msec()<deadline:
		await get_tree().create_timer(.02).timeout
	if not predicate.call():
		push_error("DoT timer synchronization timed out")
		get_tree().quit(1)

func own():
	return arena.actors.get(multiplayer.get_unique_id())

func corruption_time() -> float:
	if not arena.actors.has(1) or arena.actors[1].kit==null:return 0
	for dot in arena.actors[1].kit.dots:
		if dot.id=="corruption":return dot.time
	return 0

func flow() -> void:
	await until(func():return own()!=null and own().hero_id=="Lulu" and corruption_time()>0)
	var boss=arena.actors[-1]
	arena.actor_bars.refresh()
	check(boss.nameplate.card.dot_effects.size()==2,"late join restores both existing DoT countdowns")
	check(not boss.nameplate.card.dot_badges["1:corruption"].effect.own,"host's DoT is correctly attributed as an allied effect")
	check(boss.nameplate.card.dot_badges["1:corruption"].timer.text==Status.timer_text(corruption_time()),"displayed timer matches replicated remaining duration")
	var before=corruption_time()
	await until(func():return corruption_time()<before-.2)
	arena.actor_bars.refresh()
	check(boss.nameplate.card.dot_badges["1:corruption"].effect.remaining<before,"countdown advances with incoming authoritative frames")
	arena.local_target=-1
	arena.request_skill("poison_arrow")
	await until(func():return own().kit.dots.size()==1)
	arena.actor_bars.refresh()
	var key="%d:poison_arrow" % multiplayer.get_unique_id()
	check(boss.nameplate.card.dot_badges.has(key) and boss.nameplate.card.dot_badges[key].effect.own,"client poison timer appears after server-confirmed impact")
	await get_tree().create_timer(2.1).timeout
	before=corruption_time()
	renew.rpc_id(1)
	await until(func():return renewed and corruption_time()>before+1)
	arena.actor_bars.refresh()
	check(boss.nameplate.card.dot_badges.size()==3,"server renewal updates a timer without duplicating its icon")
	arena.disconnect_game()
	await get_tree().create_timer(.25).timeout
	check(arena.join_game("127.0.0.1")==OK,"timer client can reconnect during active effects")
	await until(func():return own()!=null and own().hero_id=="Lulu" and corruption_time()>0)
	arena.actor_bars.refresh()
	check(arena.actors[-1].nameplate.card.dot_effects.size()==2,"reconnect restores ongoing host DoTs without the departed caster's poison")
	done.rpc_id(1,failures)
	await until(func():return finished)
	print("DOT_TIMERS3D_NETWORK_CLIENT_PASS failures=",failures)
	get_tree().quit(1 if failures else 0)

@rpc("any_peer","call_remote","reliable")
func renew() -> void:
	if not server:return
	check(arena.actors[1].cast("corruption",-1).is_empty(),"host reapplication is validated by the normal skill path")
	confirm.rpc_id(multiplayer.get_remote_sender_id())

@rpc("authority","call_remote","reliable")
func confirm() -> void:
	renewed=true

@rpc("any_peer","call_remote","reliable")
func done(client_failures: int) -> void:
	if not server:return
	print("DOT_TIMERS3D_NETWORK_SERVER_PASS failures=",failures+client_failures)
	acknowledge.rpc_id(multiplayer.get_remote_sender_id())
	await get_tree().create_timer(.2).timeout
	get_tree().quit(1 if failures+client_failures else 0)

@rpc("authority","call_remote","reliable")
func acknowledge() -> void:
	finished=true
