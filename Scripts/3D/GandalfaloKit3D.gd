extends "res://Scripts/3D/ClassKit3D.gd"

const MARK_SECONDS = 8.0
const CRYSTAL_SECONDS = 10.0
var base_crit_chance = 0.20
var critical_rng = RandomNumberGenerator.new()
var frost_marks: Dictionary = {}
var crystals = 0
var crystal_time = 0.0
var focus_time = 0.0
var critical_hits = 0

func _init(owner_actor) -> void:
	super(owner_actor)
	critical_rng.randomize()

func reset() -> void:
	super()
	frost_marks.clear()
	crystals = 0
	crystal_time = 0
	focus_time = 0
	critical_hits = 0

func tick(delta: float) -> void:
	if not actor.multiplayer.is_server():
		return
	focus_time = maxf(0, focus_time - delta)
	crystal_time = maxf(0, crystal_time - delta)
	if crystal_time == 0:
		crystals = 0
	for target_id in frost_marks.keys():
		var target = actor.arena.actors.get(target_id)
		frost_marks[target_id].time = maxf(0, frost_marks[target_id].time - delta)
		if target == null or not target.alive() or frost_marks[target_id].time == 0:
			frost_marks.erase(target_id)
	super(delta)

func critical_chance(target_id: int) -> float:
	var stacks = int(frost_marks.get(target_id, {}).get("stacks", 0))
	return clampf(base_crit_chance + stacks * 0.10 + (0.25 if focus_time > 0 else 0.0), 0, 1)

func apply_frost(target_id: int) -> void:
	var target = actor.arena.actors.get(target_id)
	if target == null or not target.alive():
		return
	frost_marks[target_id] = {"stacks": mini(3, int(frost_marks.get(target_id, {}).get("stacks", 0)) + 1), "time": MARK_SECONDS}

func ice_hit(target, power: int, guaranteed: bool = false) -> bool:
	if not actor.multiplayer.is_server():
		return false
	var critical = guaranteed or critical_rng.randf() < critical_chance(target.actor_id)
	if not actor.arena.hit(actor, target, power, critical):
		return false
	if critical:
		critical_hits += 1
		crystals = mini(3, crystals + 1)
		crystal_time = CRYSTAL_SECONDS
		actor.gain_fury(3)
		actor.arena.effect("ice_critical", actor.actor_id, target.actor_id)
	return true

func projectile_hit(projectile: Dictionary, target) -> bool:
	var hit = ice_hit(target, int(projectile.power))
	if hit and projectile.id == "frost_lance":
		apply_frost(target.actor_id)
	return hit

func field_hit(field: Dictionary, target) -> bool:
	var hit = ice_hit(target, int(field.power))
	if hit:
		apply_frost(target.actor_id)
	return hit

func commit(id: String, target_id: int, aim: Vector3) -> void:
	var skill = HeroCatalog3D.ability(id)
	actor.fury -= int(skill.mana)
	actor.cooldowns[id] = float(skill.cd)
	actor.play_action(id)
	var target = actor.arena.actors.get(target_id)
	match id:
		"frost_lance":
			launch(id, target, int(skill.power))
		"ice_shatter":
			var spent = crystals
			crystals = 0
			crystal_time = 0
			ice_hit(target, int(skill.power) + spent * 8, spent >= 2)
		"glacial_armor":
			# Keep personal armor separate from allied protection and its lifetime.
			actor.shield = int(skill.power)
			actor.guard_time = float(skill.duration)
			actor.riposte = false
			focus_time = 6
		"blizzard":
			add_field(id, aim, float(skill.radius) * 0.01, int(skill.power), float(skill.duration), 1.0)
	actor.arena.effect(id, actor.actor_id, target_id, aim)

func passive_status() -> String:
	return "Crítico %d%% • Cristais %d/3%s" % [roundi(critical_chance(actor.target_id) * 100), crystals, " • Precisão %.1f s" % focus_time if focus_time > 0 else ""]

func pack() -> Dictionary:
	var state = super()
	state.merge({"frost_marks": frost_marks.duplicate(true), "crystals": crystals, "crystal_time": crystal_time, "focus_time": focus_time, "critical_hits": critical_hits})
	return state

func unpack(state: Dictionary) -> void:
	super(state)
	frost_marks = state.get("frost_marks", {}).duplicate(true)
	crystals = state.get("crystals", 0)
	crystal_time = state.get("crystal_time", 0)
	focus_time = state.get("focus_time", 0)
	critical_hits = state.get("critical_hits", 0)
