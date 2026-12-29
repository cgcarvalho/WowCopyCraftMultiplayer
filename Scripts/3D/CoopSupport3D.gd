extends RefCounted
var arena
var pings: Array = []
var ping_cooldowns: Dictionary = {}
var rescues: Dictionary = {}
var rescued: Dictionary = {}
var clock = 0.0

func _init(owner) -> void: arena = owner

func reset() -> void:
	pings.clear(); rescues.clear(); rescued.clear(); ping_cooldowns.clear(); clock = 0

func ping(sender: int, point: Vector3, token: int) -> bool:
	if not arena.multiplayer.is_server() or arena.phase != "active" or token != arena.round_id: return false
	var actor = arena.actors.get(sender)
	if actor == null or not actor.alive() or not point.is_finite() or absf(point.x)>10.5 or absf(point.z)>7.5: return false
	if clock < float(ping_cooldowns.get(sender,-1)): return false
	ping_cooldowns[sender] = clock + 1.0
	pings = pings.filter(func(entry): return entry.owner != sender)
	pings.append({"owner":sender,"point":Vector3(point.x,0.04,point.z),"time":4.0})
	return true

func begin_rescue(sender: int) -> bool:
	if not arena.multiplayer.is_server(): return false
	var actor = arena.actors.get(sender)
	if actor == null or not actor.alive() or arena.phase != "active": return false
	if actor.kit != null and not actor.kit.cast_id.is_empty(): return false
	var nearest = 0
	var distance = 1.8
	for ally in arena.actors.values():
		if ally.enemy or ally.actor_id == sender or ally.alive() or rescued.has(ally.actor_id): continue
		var d: float = actor.position.distance_to(ally.position)
		if d < distance and arena.has_sight(actor,ally): nearest = ally.actor_id; distance = d
	if nearest == 0: return false
	if rescues.values().any(func(entry): return int(entry.target)==nearest): return false
	rescues[sender] = {"target":nearest,"time":0.0,"start":actor.position,"hp":actor.hp}
	actor.auto_attack = false
	actor.play_pose("guard",3.0)
	return true

func tick(delta: float) -> void:
	clock += delta
	for index in range(pings.size()-1,-1,-1):
		pings[index].time -= delta
		if pings[index].time <= 0: pings.remove_at(index)
	for sender in rescues.keys():
		var entry: Dictionary = rescues[sender]
		var actor = arena.actors.get(sender)
		var ally = arena.actors.get(entry.target)
		if actor == null or ally == null or not actor.alive() or ally.alive() or actor.hp < entry.hp or actor.position.distance_to(entry.start)>.20 or actor.position.distance_to(ally.position)>1.8:
			rescues.erase(sender)
			continue
		actor.auto_attack = false
		entry.time += delta
		if entry.time < 3.0: continue
		var cooldowns: Dictionary = ally.cooldowns.duplicate()
		ally.reset_combat()
		ally.cooldowns = cooldowns
		ally.hp = maxi(1,roundi(ally.max_hp*.35))
		ally.fury = 0
		ally.protect(15,3)
		rescued[ally.actor_id] = true
		rescues.erase(sender)
		arena.director.metrics.mechanic(actor)
		arena.broadcast_roster()

func pack() -> Dictionary:
	return {"pings":pings.duplicate(true),"rescues":rescues.duplicate(true),"rescued":rescued.duplicate()}

func unpack(data: Dictionary) -> void:
	pings = data.get("pings",[]).duplicate(true)
	rescues = data.get("rescues",{}).duplicate(true)
	rescued = data.get("rescued",{}).duplicate()
