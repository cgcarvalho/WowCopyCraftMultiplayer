extends RefCounted

var actor
var definitions = preload("res://Scripts/3D/ResolvedBuild3D.gd").new()
var cast_id = ""
var cast_remaining = 0.0
var cast_target = 0
var cast_point = Vector3.ZERO
var momentum = 0
var momentum_time = 0.0
var steady_time = 0.0
var shadow_ready = false
var proc_chance = preload("res://Scripts/Data/PassiveDefinitions.gd").DOT_CHANCE
var regen_fraction = 0.0
var projectiles: Array[Dictionary] = []
var dots: Array[Dictionary] = []
var fields: Array[Dictionary] = []
var beacon = Vector3.ZERO
var beacon_time = 0.0
var circuit = 0

func _init(owner_actor) -> void:
	actor = owner_actor

func reset() -> void:
	cast_id = ""
	cast_remaining = 0
	momentum = 0
	momentum_time = 0
	steady_time = 0
	shadow_ready = false
	regen_fraction = 0
	projectiles.clear()
	dots.clear()
	fields.clear()
	beacon_time = 0
	circuit = 0

func data() -> Dictionary:
	return definitions.data(actor)

func ability(id: String) -> Dictionary:
	return definitions.ability(actor, id)

func tick(delta: float) -> void:
	if not actor.multiplayer.is_server():
		return
	momentum_time = maxf(0, momentum_time - delta)
	if momentum_time == 0:
		momentum = 0
	steady_time = minf(2, steady_time + delta) if actor.move_input.length_squared() < 0.000001 and actor.dash_time <= 0 else 0.0
	regen_fraction += float(data().regen) * delta
	if regen_fraction >= 1:
		actor.gain_fury(int(regen_fraction))
		regen_fraction -= floorf(regen_fraction)
	if actor.fury >= int(data().cap):
		regen_fraction = 0
	if beacon_time > 0:
		beacon_time = maxf(0, beacon_time - delta)
		if beacon_time == 0:
			circuit = 0
	if not cast_id.is_empty():
		if actor.move_input.length_squared() > 0.01 and not can_move_cast():
			actor.arena.command_queue.clear(actor.actor_id)
			cast_id = ""
			cast_remaining = 0
			actor.pose_time = 0
		else:
			cast_remaining = maxf(0, cast_remaining - delta)
			if cast_remaining == 0:
				var id = cast_id
				cast_id = ""
				if validate(id, cast_target, cast_point).is_empty():
					actor.arena.director.metrics.skill_context[actor.actor_id] = id
					commit(id, cast_target, cast_point)
					actor.arena.director.metrics.skill_context.erase(actor.actor_id)
	for index in range(projectiles.size() - 1, -1, -1):
		projectiles[index].time -= delta
		if projectiles[index].time > 0:
			continue
		var projectile = projectiles[index]
		projectiles.remove_at(index)
		var target = actor.arena.actors.get(projectile.target)
		if target == null or not target.alive():
			continue
		actor.arena.director.metrics.skill_context[actor.actor_id] = projectile.id
		var hit = projectile_hit(projectile, target)
		actor.arena.director.metrics.skill_context.erase(actor.actor_id)
		if not hit:
			continue
		match projectile.id:
			"basic":
				on_basic_hit(target)
			"judgement":
				actor.gain_fury(1)
			"poison_arrow":
				apply_dot("poison_arrow", target.actor_id, 4, 8)
			"rivet_shot":
				actor.gain_fury(18)
	for index in range(dots.size() - 1, -1, -1):
		var dot = dots[index]
		var target = actor.arena.actors.get(dot.target)
		if target == null or not target.alive():
			dots.remove_at(index)
			continue
		var elapsed = minf(delta, dot.time)
		dot.time = maxf(0, dot.time - delta)
		dot.tick -= elapsed
		while dot.tick <= 0.00001:
			actor.arena.director.metrics.skill_context[actor.actor_id] = dot.id
			if dot_hit(dot,target) and actor.hero_id == "Aurora" and actor.build.is_empty() and randf() < proc_chance:
				shadow_ready = true
			actor.arena.director.metrics.skill_context.erase(actor.actor_id)
			dot.tick += dot_interval(dot)
		if dot.time <= 0:
			dots.remove_at(index)
	for index in range(fields.size() - 1, -1, -1):
		var field = fields[index]
		if field.id in ["bladestorm","fury_storm","duel_blades","blood_dance","holy_communion"]:
			field.point = actor.position
		var elapsed = minf(delta, field.time)
		field.time = maxf(0, field.time - delta)
		field.tick -= elapsed
		while field.tick <= 0.00001:
			for target in actor.arena.actors.values():
				if not target.alive() or target.position.distance_to(field.point) > field.radius:
					continue
				if target.enemy:
					actor.arena.director.metrics.skill_context[actor.actor_id] = field.id
					field_hit(field, target)
					actor.arena.director.metrics.skill_context.erase(actor.actor_id)
				elif field.id == "consecration":
					actor.arena.heal(actor, target, 3)
				else:
					field_heal(field,target)
			field.tick += field.interval
		if field.time <= 0:
			fields.remove_at(index)

func can_move_cast() -> bool:
	return false

func dot_hit(dot: Dictionary,target) -> bool:
	return actor.arena.hit(actor,target,dot.power)

func dot_interval(_dot: Dictionary = {}) -> float:
	return 1.0

func field_heal(_field: Dictionary,_target) -> void:
	pass

func projectile_hit(projectile: Dictionary, target) -> bool:
	return actor.arena.hit(actor, target, projectile.power)

func field_hit(field: Dictionary, target) -> bool:
	return actor.arena.hit(actor, target, field.power)

func basic_attack() -> bool:
	if not cast_id.is_empty() or not actor.alive() or actor.attack_time > 0:
		return false
	var target = actor.arena.actors.get(actor.target_id)
	if target == null or not target.alive() or not target.enemy or actor.position.distance_to(target.position) > float(data().reach) or not actor.arena.has_sight(actor, target):
		return false
	actor.attack_time = float(data().interval)*actor.support_attack_interval()
	actor.face_action(actor.target_id)
	actor.play_action("attack", 0.72)
	launch("basic", target, int(data().damage))
	return true

func on_basic_hit(target) -> void:
	match actor.hero_id:
		"SirGura":
			actor.gain_fury(12)
			momentum = mini(5, momentum + 1)
			momentum_time = 4
		"Charger":
			actor.gain_fury(1)
		"Teo":
			actor.gain_fury(7)
			if in_beacon(target.position):
				circuit += 1
				if circuit >= 3:
					circuit = 0
					actor.arena.hit(actor, target, 14)
					actor.gain_fury(5)

func damage_multiplier() -> float:
	if actor.hero_id == "SirGura":
		return 1.0 + momentum * 0.03
	if actor.hero_id == "Lulu" and steady_time >= 1:
		return 1.15
	return 1.0

func validate(id: String, target_id: int, aim: Vector3) -> String:
	if not actor.alive() or id not in actor.skill_ids() or not actor.arena.is_simulating():
		return "Habilidade indisponível"
	var skill = actor.ability(id)
	var proc = id == "shadow_bolt" and shadow_ready
	if float(actor.cooldowns.get(id, 0)) > 0 and not proc:
		return "Em recarga"
	if actor.fury < int(skill.mana):
		return data().resource + " insuficiente"
	if actor.dash_time > 0 or fields.any(func(field): return field.id == "bladestorm"):
		return "Aguarde a habilidade atual"
	if skill.mode in ["ENEMY", "ALLY"]:
		var target = actor.arena.actors.get(target_id)
		if target == null or not target.alive() or target.enemy != (skill.mode == "ENEMY"):
			return "Alvo inválido"
		if actor.position.distance_to(target.position) > float(skill.range) * 0.01:
			return "Fora de alcance"
		if not actor.arena.has_sight(actor, target):
			return "Alvo atrás de obstáculo"
	elif skill.mode == "GROUND":
		if not aim.is_finite() or absf(aim.y) > 0.1 or absf(aim.x) > 10.5 or absf(aim.z) > 7.5 or actor.position.distance_to(aim) > float(skill.range) * 0.01:
			return "Área fora de alcance"
	if id == "overload" and (beacon_time <= 0 or actor.position.distance_to(beacon) > 4.8):
		return "Instale uma Baliza próxima antes da Sobrecarga"
	return ""

func cast(id: String, target_id: int, aim: Vector3) -> String:
	if not actor.multiplayer.is_server():
		return "Comando reservado ao servidor"
	if not cast_id.is_empty():
		return "Já está conjurando"
	if id == "holy_light":
		var candidate = actor.arena.actors.get(target_id)
		if candidate == null or candidate.enemy:
			target_id = actor.actor_id
	var error = validate(id, target_id, aim)
	if not error.is_empty():
		return error
	var skill = actor.ability(id)
	var duration = 0.0 if id == "shadow_bolt" and shadow_ready else float(skill.cast)
	actor.face_action(target_id, aim)
	if duration > 0:
		cast_id = id
		cast_target = target_id
		cast_point = aim
		cast_remaining = duration
		actor.play_action("prepare_" + id, duration)
	else:
		actor.arena.director.metrics.skill_context[actor.actor_id] = id
		commit(id, target_id, aim)
		actor.arena.director.metrics.skill_context.erase(actor.actor_id)
	return ""

func commit(id: String, target_id: int, aim: Vector3) -> void:
	var skill = HeroCatalog3D.ability(id)
	actor.fury -= int(skill.mana)
	actor.cooldowns[id] = float(skill.cd)
	actor.play_action(id)
	var target = actor.arena.actors.get(target_id)
	match id:
		"shadow_bolt":
			shadow_ready = false
			launch(id, target, 10)
		"corruption", "curse_of_death":
			apply_dot(id, target_id, 2, 10)
		"soul_reap":
			var power = 45 + 12 * dots.filter(func(dot): return dot.target == target_id and dot.time > 0).size()
			area_damage(target.position, 1.3, power)
		"charge":
			actor.dash_target = target_id
			actor.dash_time = 1.0
			actor.dash_damage = 16
			actor.dash_gain = 15
			actor.play_action(id, 1.0)
		"cleave":
			area_damage(target.position, 1.2, 24)
		"second_wind":
			actor.arena.heal(actor, actor, 30)
			actor.protect(15)
		"bladestorm":
			add_field(id, actor.position, 1.4, 12, 6, 1)
			actor.play_action(id, 6)
		"holy_light":
			actor.arena.heal(actor, target, 32)
		"judgement":
			launch(id, target, 24)
		"consecration":
			add_field(id, actor.position, 1.55, 7, 8, 1)
		"divine_dawn":
			for recipient in actor.arena.actors.values():
				if not recipient.alive() or actor.position.distance_to(recipient.position) > 2.4:
					continue
				if recipient.enemy:
					actor.arena.hit(actor, recipient, 35)
				else:
					actor.arena.heal(actor, recipient, 40)
					recipient.protect(35)
		"aimed_shot":
			launch(id, target, 32)
		"poison_arrow":
			launch(id, target, 8)
		"multishot":
			var candidates = actor.arena.actors.values().filter(func(other): return other.enemy and other.alive() and other.position.distance_to(target.position) <= 2.1)
			candidates.erase(target)
			candidates.push_front(target)
			for index in mini(3, candidates.size()):
				launch(id, candidates[index], 18)
		"arrow_rain":
			add_field(id, aim, 1.85, 12, 7, 1)
		"rivet_shot":
			launch(id, target, 16)
		"field_beacon":
			beacon = aim
			beacon_time = 10
			circuit = 0
		"valve_burst":
			area_damage(aim, 1.25, 31 if in_beacon(aim) else 23)
		"overload":
			add_field(id, beacon, 1.75, 12, 5, 1.25)
	actor.arena.effect(id, actor.actor_id, target_id, aim)

func launch(id: String, target, power: int) -> void:
	var travel = maxf(0.12, actor.position.distance_to(target.position) / 8.5)
	projectiles.append({"id": id, "target": target.actor_id, "power": power, "time": travel})
	if id == "basic" and actor.hero_id in ["SirGura", "Charger"]:
		return
	var style = id if id != "basic" else {"Aurora": "shadow_bolt", "Lulu": "arrow", "Teo": "rivet_shot", "Gandalfalo": "ice_bolt"}.get(actor.hero_id, "arrow")
	var tint = Color("73ef9d") if style == "poison_arrow" else Color(data().color)
	if style in ["arrow", "aimed_shot", "multishot"]:
		tint = Color("ffe8bd")
	actor.arena.projectile(actor.actor_id, target.actor_id, tint, style, travel, 0.065 if id == "basic" else 0.0)

func apply_dot(id: String, target: int, power: int, duration: float) -> void:
	for dot in dots:
		if dot.id == id and dot.target == target:
			dot.time = duration
			return
	dots.append({"id": id, "target": target, "power": power, "time": duration, "tick": 1.0})

func add_field(id: String, point: Vector3, radius: float, power: int, duration: float, interval: float) -> void:
	fields.append({"id": id, "point": point, "radius": radius, "power": power, "time": duration, "tick": interval, "interval": interval})

func area_damage(point: Vector3, radius: float, power: int) -> void:
	for target in actor.arena.actors.values():
		if target.enemy and target.alive() and target.position.distance_to(point) <= radius:
			actor.arena.hit(actor, target, power)

func in_beacon(point: Vector3) -> bool:
	return beacon_time > 0 and beacon.distance_to(point) <= 1.65

func passive_status() -> String:
	match actor.hero_id:
		"Aurora": return "Dot Master: PRONTO" if shadow_ready else "Dot Master • 5% por tick"
		"SirGura": return "Ímpeto %d/5" % momentum
		"Charger": return "Aura Sagrada • 2,2 m"
		"Lulu": return "Mira firme: ATIVA" if steady_time >= 1 else "Mira firme: %.1f s" % steady_time
		"Teo": return "Circuito %d/3 • Baliza %.1f s" % [circuit, beacon_time]
	return ""

func pack() -> Dictionary:
	return {"cast": cast_id, "cast_target": cast_target, "cast_time": cast_remaining, "momentum": momentum, "steady": steady_time, "shadow": shadow_ready, "beacon": beacon, "beacon_time": beacon_time, "circuit": circuit, "fields": fields.duplicate(true), "dots": dots.duplicate(true)}

func unpack(state: Dictionary) -> void:
	cast_id = state.get("cast", "")
	cast_target = state.get("cast_target", 0)
	cast_remaining = state.get("cast_time", 0)
	momentum = state.get("momentum", 0)
	steady_time = state.get("steady", 0)
	shadow_ready = state.get("shadow", false)
	beacon = state.get("beacon", Vector3.ZERO)
	beacon_time = state.get("beacon_time", 0)
	circuit = state.get("circuit", 0)
	fields.assign(state.get("fields", []))
	dots.assign(state.get("dots", []))
