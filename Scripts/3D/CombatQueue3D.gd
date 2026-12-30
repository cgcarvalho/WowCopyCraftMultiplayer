extends RefCounted
## One server-owned intent per player. It never pays costs before execution.
const WINDOW = 0.20
var entries: Dictionary = {}

func clear(id: int = 0) -> void:
	if id == 0: entries.clear()
	else: entries.erase(id)

func offer(actor, skill: String, target: int, point: Vector3, token: int) -> bool:
	if not actor.alive() or skill not in actor.skill_ids() or actor.kit == null: return false
	var remaining = float(actor.kit.cast_remaining)
	if remaining <= 0 or remaining > WINDOW: return false
	entries[actor.actor_id] = {"skill":skill,"target":target,"point":point,"token":token,"time":WINDOW + 0.05}
	return true

func tick(arena, delta: float) -> void:
	for id in entries.keys():
		var intent: Dictionary = entries[id]
		intent.time -= delta
		var actor = arena.actors.get(id)
		if not arena.is_simulating() or intent.token != arena.round_id or actor == null or not actor.alive() or intent.time < 0:
			entries.erase(id)
			continue
		if actor.kit != null and not actor.kit.cast_id.is_empty(): continue
		entries.erase(id)
		var result: String = actor.cast(intent.skill, intent.target, intent.point)
		if result.is_empty() and arena.phase=="active": arena.director.metrics.cast(actor, intent.skill)
		if id == arena.multiplayer.get_unique_id(): arena.message(result)
		elif id in arena.multiplayer.get_peers(): arena.command_result.rpc_id(id,result)
