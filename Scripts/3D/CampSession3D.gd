extends RefCounted
## The host owns preparation, including readiness and the selected journey.
const STATIONS = {"wardrobe":Vector3(-5.5,0,-1.6),"map":Vector3(0,0,-3.3),"fire":Vector3(0,0,0.5),"training":Vector3(5.2,0,-.6)}
var arena
var enabled = false
var revision = 0
var ready: Dictionary = {}

func _init(owner) -> void: arena=owner

func active() -> bool: return enabled and arena.phase=="lobby"

func spawn(index: int) -> Vector3:
	return [Vector3(-2.2,0,2.4),Vector3(-.7,0,3.1),Vector3(1,0,3.1),Vector3(2.4,0,2.4)][clampi(index,0,3)]

func enter() -> bool:
	if not arena.multiplayer.is_server() or arena.phase=="active": return false
	if arena.phase in ["victory","defeat"]: arena.round_id+=1 # Reject commands and projectiles from the finished encounter.
	enabled=true; arena.phase="lobby"; revision+=1; ready.clear()
	arena.aiming_skill=""; arena.local_attacking=false; arena.command_queue.clear(); arena.clear_effects()
	arena.encounter.reset(); arena.rules.stop(); arena.threat.clear(); arena.taunts.clear()
	arena.director.started=false; arena.director.completed=false; arena.director.step=0
	arena.director.blessings.clear(); arena.director.choices.clear(); arena.director.support.reset()
	for id in arena.actors.keys():
		if arena.actors[id].enemy: arena.remove_actor(id)
	var dummy=arena.spawn_actor(-1,true,STATIONS.training,HeroCatalog3D.DEFAULT_HERO,"camp_dummy")
	dummy.max_hp=1000000; dummy.hp=dummy.max_hp
	var index=0
	for actor in arena.actors.values():
		if actor.enemy: continue
		actor.position=spawn(index); index+=1; refill(actor.actor_id)
		actor.set_facing(PI,true)
	arena.local_target=-1; arena.input_seen.clear(); arena.command_seen.clear()
	arena.sync_location(); arena.camera_rig.reset(arena.zoom)
	arena.message("Acampamento • explore com WASD • E nas estações • prepare-se antes de partir")
	arena.broadcast_roster()
	return true

func plan_changed() -> void:
	if not active() or not arena.multiplayer.is_server(): return
	revision+=1; ready.clear()

func changed_player(id: int) -> void:
	if active() and arena.multiplayer.is_server(): ready.erase(id)

func ready_count() -> int:
	var count=0
	for actor in arena.actors.values():
		if not actor.enemy and ready.get(actor.actor_id,false): count+=1
	return count

func can_launch() -> bool:
	if not active() or not arena.pending_hero.is_empty(): return false
	if arena.online.active() and (arena.online.reconnecting() or not arena.online.peer.suspended.is_empty()): return false
	var players=arena.actors.values().filter(func(actor): return not actor.enemy)
	return not players.is_empty() and players.all(func(actor): return ready.get(actor.actor_id,false))

func refill(id: int) -> void:
	if not arena.actors.has(id) or arena.actors[id].enemy: return
	var actor=arena.actors[id]; actor.reset_combat(); actor.target_id=-1
	actor.fury=int(HeroCatalog3D.HEROES[actor.hero_id].cap)
	arena.command_queue.clear(id)

func command(sender: int, action: String, value: Variant, version: int) -> bool:
	if not active() or not arena.multiplayer.is_server() or sender<=0 or not arena.actors.has(sender) or version!=revision: return false
	if arena.pending_hero.has(sender): return false
	match action:
		"ready":
			if not value is bool: return false
			if value: refill(sender)
			ready[sender]=value
		"refill": refill(sender); changed_player(sender)
		"injure":
			changed_player(sender); arena.actors[sender].hp=maxi(1,roundi(arena.actors[sender].max_hp*.4))
		"training":
			changed_player(sender); refill(sender)
			arena.actors[sender].position=Vector3(4.1,0,.6); arena.actors[sender].set_facing(.7,true)
		"mode":
			if sender!=1 or not value is String or not arena.director.select_mode(value): return false
		"arena":
			if sender!=1 or not value is String or not arena.select_arena(value): return false
		"route":
			if sender!=1 or not value is String or not arena.director.select_route(value): return false
		"launch":
			if sender!=1 or not can_launch(): return false
			arena.start_round(); return true
		_: return false
	arena.broadcast_roster()
	return true

func nearest(point: Vector3) -> String:
	var found=""; var distance=2.4
	for id in STATIONS:
		var next=point.distance_to(STATIONS[id])
		if next<distance: distance=next; found=id
	return found

func pack() -> Dictionary: return {"enabled":enabled,"revision":revision,"ready":ready.duplicate()}

func unpack(data: Dictionary) -> void:
	enabled=bool(data.get("enabled",false)); revision=int(data.get("revision",0)); ready=data.get("ready",{}).duplicate()
