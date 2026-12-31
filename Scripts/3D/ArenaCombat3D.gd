extends RefCounted

var arena

func _init(owner) -> void:
	arena = owner

func hit(source: Tiagolas3D,target: Tiagolas3D,amount: int,critical: bool = false,redirected: bool = false,blockable: bool = true) -> bool:
	var environment_source = source.actor_id == -1 and arena.director.is_event()
	if not arena.multiplayer.is_server() or not arena.is_simulating() or (not source.alive() and not environment_source) or not target.alive() or source.enemy == target.enemy:
		return false
	if arena.camp.active() and (source.enemy or target.enemy_kind!="camp_dummy"): return false
	var multiplier = source.kit.damage_multiplier() if source.kit else 1.0
	if critical:
		multiplier *= 2.0
	var reduction=0.0
	if target.kit!=null and target.kit.has_method("damage_reduction"):
		reduction=target.kit.damage_reduction()
		if target.kit.buffs.has("rage"):multiplier*=1.15
	if not target.enemy:
		for paladin in arena.living_players():
			if paladin.kit!=null and paladin.kit.has_method("protection_for"):
				reduction=maxf(reduction,paladin.kit.protection_for(target))
	multiplier*=1.0-reduction
	if not target.enemy:multiplier*=1.0-arena.group_reduction(target)
	if not target.enemy and arena.has_aura(target):
		multiplier *= 0.95
	var power = arena.rules.filter_damage(target, maxi(1, roundi(amount * multiplier)))
	if blockable and source.enemy and target.kit!=null and target.kit.has_method("modify_incoming"):power=target.kit.modify_incoming(source,power)
	if arena.camp.active(): power=mini(power,maxi(0,target.hp-1))
	if power <= 0:return false
	if not target.enemy and not redirected:
		for guardian in arena.living_players():
			if guardian!=target and not guardian.build.is_empty() and TalentTree3D.has(guardian.build,"guard_intercept") and guardian.kit.buffs.has("block") and guardian.position.distance_to(target.position)<=2.5:
				var shared=floori(power*0.25)
				if shared>0:arena.hit(source,guardian,shared,false,true);power-=shared
				break
	var before_hp: int = target.hp
	var before_shield: int = target.shield+target.aux_shield
	var actual = target.receive_damage(power,redirected)
	var health_damage = before_hp-target.hp
	var absorbed = before_shield-target.shield-target.aux_shield
	if source.enemy and target.kit!=null and target.kit.has_method("on_enemy_hit"):target.kit.on_enemy_hit(source,health_damage,absorbed)
	if arena.phase=="active":
		arena.director.metrics.damage(source,target,health_damage,absorbed,before_hp>0 and target.hp<=0)
		arena.director.after_hit(source,target,health_damage,absorbed)
	if actual>0 and not source.enemy:arena.add_threat(source,target,actual)
	source.total_damage += actual
	if actual > 0:
		arena.effect("impact", source.actor_id, target.actor_id)
		arena.damage_event(target.position, actual, target.enemy, false, critical)
		if arena.has_network():
			arena.damage_event.rpc(target.position, actual, target.enemy, false, critical)
	return actual > 0

func has_aura(recipient: Tiagolas3D) -> bool:
	return arena.actors.values().any(func(actor): return not actor.enemy and actor.alive() and actor.hero_id == "Charger" and actor.build.is_empty() and actor.position.distance_to(recipient.position) <= 2.2)

func heal(source: Tiagolas3D, recipient: Tiagolas3D, amount: int) -> int:
	if not arena.multiplayer.is_server() or not arena.is_simulating() or not source.alive() or not recipient.alive() or source.enemy != recipient.enemy:
		return 0
	var actual = recipient.receive_heal(roundi(amount * (1.15 if arena.has_aura(recipient) else 1.0)))
	if arena.phase=="active": arena.director.metrics.healing(source,actual,roundi(amount*(1.15 if arena.has_aura(recipient) else 1.0)))
	source.total_healing += actual
	if actual>0:
		for enemy in arena.actors.values():
			if enemy.enemy and enemy.alive():arena.add_threat(source,enemy,actual*0.5)
	if actual > 0:
		arena.effect("healing_received",source.actor_id,recipient.actor_id)
		arena.damage_event(recipient.position, actual, false, true)
		if arena.has_network():
			arena.damage_event.rpc(recipient.position, actual, false, true)
	return actual

func add_threat(source: Tiagolas3D,target: Tiagolas3D,amount: float) -> void:
	if not target.enemy or source.enemy:return
	if not arena.threat.has(target.actor_id):arena.threat[target.actor_id]={}
	var multiplier=3.0 if source.build.get("spec","") in ["guardian","protection","vengeance","jarl"] else 1.0
	arena.threat[target.actor_id][source.actor_id]=float(arena.threat[target.actor_id].get(source.actor_id,0))+amount*multiplier

func taunt(source: Tiagolas3D,target: Tiagolas3D,duration: float) -> void:
	if target==null or not target.alive() or not target.enemy:return
	arena.taunts[target.actor_id]={"id":source.actor_id,"time":duration}
	var highest=0.0
	for value in arena.threat.get(target.actor_id,{}).values():highest=maxf(highest,float(value))
	arena.add_threat(source,target,highest+30)

func pick_target(enemy: Tiagolas3D,players: Array):
	if players.is_empty():return null
	var forced=arena.actors.get(arena.taunts.get(enemy.actor_id,{}).get("id",0))
	if forced!=null and forced.alive() and players.has(forced):return forced
	players.sort_custom(func(a,b):
		var scores=arena.threat.get(enemy.actor_id,{})
		var a_score=float(scores.get(a.actor_id,0));var b_score=float(scores.get(b.actor_id,0))
		return a_score>b_score if not is_equal_approx(a_score,b_score) else enemy.position.distance_squared_to(a.position)<enemy.position.distance_squared_to(b.position))
	return players[0]

func group_reduction(target: Tiagolas3D) -> float:
	var reduction=0.0
	for ally in arena.living_players():
		if ally.build.is_empty():continue
		if TalentTree3D.has(ally.build,"mech_link") and ally.kit.in_beacon(target.position):reduction=maxf(reduction,0.1)
		for field in ally.kit.fields:
			if field.id=="guard_wall" and target.position.distance_to(field.point)<=field.radius:reduction=maxf(reduction,0.25)
	return reduction

func has_sight(source: Tiagolas3D, target: Tiagolas3D) -> bool:
	if source == target:
		return true
	var query = PhysicsRayQueryParameters3D.create(source.position + Vector3.UP, target.position + Vector3.UP, 1)
	return arena.get_world_3d().direct_space_state.intersect_ray(query).is_empty()
