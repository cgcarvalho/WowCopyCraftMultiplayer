extends RefCounted
## Only the server records events; snapshots of the report are read-only on clients.
var elapsed = 0.0
var players: Dictionary = {}
var report: Dictionary = {}
var skill_context: Dictionary = {}

func begin(arena) -> void:
	elapsed = 0
	players.clear()
	report.clear()
	skill_context.clear()
	for actor in arena.actors.values():
		if not actor.enemy: ensure_player(actor)

func ensure_player(actor) -> void:
	if players.has(actor.actor_id): return
	players[actor.actor_id] = {"name":HeroCatalog3D.HEROES[actor.hero_id].name,"damage":0,"healing":0,"overheal":0,"absorbed":0,"received":0,"deaths":0,"interrupts":0,"mechanics":0,"skills":{},"casts":{},"dot_time":0.0,"alive_time":0.0,"resource_full":0.0}

func tick(arena, delta: float) -> void:
	elapsed += delta
	for actor in arena.actors.values():
		if actor.enemy: continue
		ensure_player(actor)
		if not actor.alive(): continue
		var entry: Dictionary = players[actor.actor_id]
		entry.alive_time += delta
		if actor.fury >= int(HeroCatalog3D.HEROES[actor.hero_id].cap): entry.resource_full += delta
		if actor.kit != null and actor.kit.dots.any(func(dot): return float(dot.get("time",0))>0): entry.dot_time += delta

func cast(actor, skill: String) -> void:
	ensure_player(actor)
	var casts: Dictionary = players[actor.actor_id].casts
	casts[skill] = int(casts.get(skill,0))+1

func damage(source, target, actual: int, absorbed: int, died: bool) -> void:
	if not source.enemy:
		ensure_player(source)
		var entry: Dictionary = players[source.actor_id]
		entry.damage += actual
		var key = str(skill_context.get(source.actor_id,"attack"))
		entry.skills[key] = int(entry.skills.get(key,0))+actual
	if not target.enemy:
		ensure_player(target)
		players[target.actor_id].received += actual
		players[target.actor_id].absorbed += absorbed
		if died: players[target.actor_id].deaths += 1

func healing(source, amount: int, requested: int) -> void:
	if source.enemy: return
	ensure_player(source)
	players[source.actor_id].healing += amount
	players[source.actor_id].overheal += maxi(0,requested-amount)

func mechanic(actor, interrupted: bool = false) -> void:
	ensure_player(actor)
	players[actor.actor_id]["interrupts" if interrupted else "mechanics"] += 1

func finish(result: String) -> void:
	report = {"result":result,"duration":elapsed,"players":players.duplicate(true)}
