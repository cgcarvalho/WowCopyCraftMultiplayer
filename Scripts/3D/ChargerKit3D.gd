extends "res://Scripts/3D/SpecializationKit3D.gd"

# All three approved loadouts share the server-owned five-point resource.
# Revanche counts actual health loss plus personal absorption, never both the
# incoming hit and its components. Farol copies/HoTs never call this kit's heal.
var farols: Dictionary = {}
var hots: Array[Dictionary] = []
var debt_target = 0
var debt_time = 0.0
var debt_damage = 0.0
var using_grace = false

func _init(owner_actor) -> void:
	super(owner_actor)

func ability(id: String) -> Dictionary:
	var skill=TalentTree3D.build_ability(actor.build,id)
	if id=="holy_mend" and buffs.has("grace_proc") and cast_id!=id:skill.cast=0
	if id=="holy_communion":skill.channel=4.0
	return skill

func reset() -> void:
	super()
	farols.clear();hots.clear()
	debt_target=0;debt_time=0;debt_damage=0;using_grace=false

func cast(id: String,target_id: int,aim: Vector3) -> String:
	using_grace=id=="holy_mend" and buffs.has("grace_proc")
	var error=super(id,target_id,aim)
	using_grace=false
	return error

func can_move_cast() -> bool:
	return cast_id=="holy_mend" and has("holy_mobile")

func tick(delta: float) -> void:
	if not actor.multiplayer.is_server():return
	for id in farols.keys():
		farols[id]=maxf(0,float(farols[id])-delta)
		var target=actor.arena.actors.get(id)
		if farols[id]<=0 or target==null or not target.alive():farols.erase(id)
	for index in range(hots.size()-1,-1,-1):
		var hot=hots[index]
		var target=actor.arena.actors.get(hot.target)
		if target==null or not target.alive():hots.remove_at(index);continue
		var elapsed=minf(delta,hot.time)
		hot.time=maxf(0,hot.time-delta);hot.tick-=elapsed
		while hot.tick<=0.00001:
			actor.arena.heal(actor,target,int(hot.power));hot.tick+=1.0
		if hot.time<=0:hots.remove_at(index)
	if debt_time>0:
		debt_time=maxf(0,debt_time-delta)
		if debt_time==0:
			var target=actor.arena.actors.get(debt_target)
			if target!=null and target.alive():
				if debt_damage>0:hit(target,roundi(debt_damage))
				actor.arena.taunt(actor,target,3)
				actor.arena.effect("venge_debt_burst",actor.actor_id,debt_target)
			debt_target=0;debt_damage=0
	after_movement()
	super(delta)
	beacon_time=0
	for seconds in farols.values():beacon_time=maxf(beacon_time,seconds)
	if not farols.has(pet_target):pet_target=int(farols.keys()[0]) if not farols.is_empty() else 0

func after_movement() -> void:
	if spec()=="protection" and has("prot_moving"):
		for field in fields:
			if field.id=="prot_ground":field.point=actor.position

func revenge_cap() -> int:
	return 45 if has("venge_capacity") else 30

func revenge() -> float:
	return float(counters.get("revenge",0))

func on_damage_received(health_loss: int,personal_absorption: int,transferred: bool) -> void:
	if not actor.multiplayer.is_server() or spec()!="vengeance" or transferred:return
	var eligible=health_loss+personal_absorption
	if eligible<=0:return
	counters.revenge=minf(revenge_cap(),revenge()+eligible*(0.5 if has("venge_speed") else 0.3))
	if debt_time>0:debt_damage=minf(45,debt_damage+eligible*0.5)

func on_absorb(_amount: int) -> void:
	# Vengeance observes both eligible components together in on_damage_received.
	pass

func on_basic_hit(_target) -> void:
	if spec()=="holy":return
	add_count("holy_basics",1)
	if count("holy_basics")==3:
		counters.holy_basics=0;actor.gain_fury(1)

func launch(id: String,target,power: int,origin: Vector3 = Vector3(INF,INF,INF)) -> void:
	super(id,target,power,origin)
	if id=="basic" and spec()!="holy":projectiles.back().reach=1.8

func throw_shield(target,first: bool = true,visited: Array = [],origin: Vector3 = Vector3(INF,INF,INF)) -> void:
	var previous: Vector3=actor.weapon_position(true) if not origin.is_finite() else origin
	var duration=maxf(0.12,previous.distance_to(target.position+Vector3.UP*target.effect_height())/8.5)
	projectiles.append({"id":"prot_throw","target":target.actor_id,"power":12 if first else 6,"time":duration,"first":first,"visited":visited.duplicate()})
	actor.arena.projectile(actor.actor_id,target.actor_id,Color("ffe299"),"shield",duration,0,previous)

func projectile_hit(projectile: Dictionary,target) -> bool:
	if projectile.id!="prot_throw":return super(projectile,target)
	var first=bool(projectile.get("first",true))
	var isolated=first and has("prot_focus") and enemies(target.position,2).size()==1
	if not hit(target,18 if isolated else int(projectile.power)):return false
	if first:actor.gain_fury(2 if isolated else 1)
	var visited: Array=projectile.get("visited",[]).duplicate()
	visited.append(target.actor_id)
	if has("prot_chain") and visited.size()<3:
		var candidates=enemies(target.position,2).filter(func(other):return not visited.has(other.actor_id) and actor.arena.has_sight(target,other))
		if not candidates.is_empty():
			throw_shield(candidates[0],false,visited,target.position+Vector3.UP*target.effect_height())
			return true
	var origin: Vector3=target.position+Vector3.UP*target.effect_height()
	actor.arena.projectile(actor.actor_id,actor.actor_id,Color("ffe299"),"shield_return",maxf(.12,origin.distance_to(actor.weapon_position(true))/8.5),0,origin)
	return true

func damage_reduction() -> float:
	return maxf(0.25 if buffs.has("aegis_window") else 0.0,protection_for(actor))

func protection_for(target) -> float:
	if spec()!="protection" or not actor.alive():return 0
	var reduction=0.0
	for field in fields:
		if field.time<=0 or target.position.distance_to(field.point)>field.radius:continue
		if field.id=="prot_sanctuary":reduction=maxf(reduction,0.25)
		if field.id=="prot_ground":reduction=maxf(reduction,0.15 if target==actor else (0.10 if has("prot_shelter") else 0.0))
	return reduction

func protect(amount: int,duration: float) -> void:
	actor.shield=amount;actor.guard_time=duration;actor.riposte=false

func heal(target,power: int,mirror: bool = true) -> int:
	if target==null:return 0
	var bonus=(0.15 if has("holy_dual") else 0.20) if farols.has(target.actor_id) and mirror else 0.0
	var actual=actor.arena.heal(actor,target,roundi(power*(1+bonus)))
	if actual>0 and mirror:
		for id in farols:
			if id==target.actor_id:continue
			var marked=actor.arena.actors.get(id)
			if marked!=null and marked.alive():actor.arena.heal(actor,marked,roundi(actual*(0.20 if has("holy_dual") else 0.30)))
	return actual

func mark_farol(target) -> void:
	var limit=2 if has("holy_dual") else 1
	if not farols.has(target.actor_id) and farols.size()>=limit:
		var oldest=farols.keys()[0]
		for id in farols:
			if farols[id]<farols[oldest]:oldest=id
		farols.erase(oldest)
	farols[target.actor_id]=15.0;pet_target=target.actor_id;beacon_time=15

func add_hot(id: String,target_id: int,power: int) -> void:
	for hot in hots:
		if hot.id==id and hot.target==target_id:hot.time=4.0;return
	hots.append({"id":id,"target":target_id,"power":power,"time":4.0,"tick":1.0})

func cleanse(target) -> void:
	# Arena rule marks (for example Moon Curse) are deliberately not kit DoTs.
	for source in actor.arena.actors.values():
		if source.enemy==target.enemy or source.kit==null:continue
		for index in source.kit.dots.size():
			var dot=source.kit.dots[index]
			if dot.target==target.actor_id and dot.time>0 and dot.get("dispellable",true):
				source.kit.dots.remove_at(index);return

func field_hit(field: Dictionary,target) -> bool:
	return hit(target,int(field.power)) if field.id=="prot_ground" else false

func field_heal(field: Dictionary,target) -> void:
	if field.id=="holy_communion":actor.arena.heal(actor,target,int(field.power))

func commit(id: String,target_id: int,aim: Vector3) -> void:
	var skill=ability(id)
	actor.fury-=int(skill.mana);actor.cooldowns[id]=float(skill.cd)
	actor.play_action(id,4.0 if id=="holy_communion" else -1.0)
	var target=actor.arena.actors.get(target_id)
	match id:
		"prot_throw":throw_shield(target)
		"prot_ground":
			fields=fields.filter(func(field):return field.id!="prot_ground")
			add_field(id,actor.position if has("prot_moving") else aim,2,4,6,1)
		"prot_aegis":protect(32,5);buffs.aegis_window=2.0
		"prot_sanctuary":
			fields=fields.filter(func(field):return field.id!="prot_sanctuary")
			add_field(id,actor.position,3,0,6,1)
			for other in enemies(actor.position,3):actor.arena.taunt(actor,other,3)
			if has("prot_sanctuary"):
				for ally in allies(actor.position,3):ally.protect(15,6)
		"prot_verdict":
			var before=target.hp+target.shield+target.aux_shield
			if hit(target,48):protect(mini(32,roundi((before-target.hp-target.shield-target.aux_shield)*0.5)),5)
			actor.arena.taunt(actor,target,3)
		"venge_strike":
			if hit(target,14):actor.gain_fury(1)
		"venge_reckoning":
			var spent=revenge();counters.revenge=0.0
			var power=roundi((14+spent)*(1.5 if buffs.has("reckoning_bonus") else 1.0))
			buffs.erase("reckoning_bonus")
			var landed=hit(target,power)
			if has("venge_splash"):
				for other in enemies(target.position,2):
					if other!=target:landed=hit(other,roundi(power*0.3)) or landed
			if landed and spent>0:actor.arena.heal(actor,actor,roundi(spent*(0.75 if has("venge_recover") else 0.5)))
		"venge_penance":protect(25,5)
		"venge_judgement":
			for other in enemies(actor.position,2.5):hit(other,30);actor.arena.taunt(actor,other,3)
			counters.revenge=float(revenge_cap()) if has("venge_full") else minf(revenge_cap(),revenge()+20)
			buffs.reckoning_bonus=6.0
		"venge_debt":
			protect(15,6);debt_target=target_id;debt_time=6;debt_damage=0
		"holy_mend":
			if using_grace:buffs.erase("grace_proc")
			if heal(target,16)>0:
				actor.gain_fury(1)
				if has("holy_grace"):
					add_count("grace",1)
					if count("grace")==3:counters.grace=0;buffs.grace_proc=8.0
		"holy_beacon":actor.arena.heal(actor,target,8);mark_farol(target)
		"holy_pulse":
			heal(target,30)
			if has("holy_blessing"):add_hot("holy_blessing",target_id,4)
		"holy_dawn":
			for ally in allies(actor.position,4):
				heal(ally,32);cleanse(ally)
				if has("holy_dawn"):add_hot("holy_afterglow",ally.actor_id,3)
			if has("holy_dawn"):
				for marked in farols:farols[marked]=15.0
		"holy_communion":
			add_field(id,actor.position,4,12,4,1)
			cast_id=id;cast_remaining=4.0;cast_target=actor.actor_id
	actor.arena.effect(id,actor.actor_id,target_id,aim)

func passive_status() -> String:
	if spec()=="vengeance":return "Revanche %.0f/%d • Básicos %d/3%s" % [revenge(),revenge_cap(),count("holy_basics"),(" • Dívida %.1f s / %.0f" % [debt_time,debt_damage]) if debt_time>0 else ""]
	if spec()=="holy":return "Arauto • Graça %d/3%s • Faróis %d/%d" % [count("grace")," PRONTA" if buffs.has("grace_proc") else "",farols.size(),2 if has("holy_dual") else 1]
	return "Solo Sagrado %s • Básicos %d/3" % ["ATIVO" if protection_for(actor)>0 else "inativo",count("holy_basics")]

func pack() -> Dictionary:
	var state=super()
	state.merge({"farols":farols.duplicate(true),"hots":hots.duplicate(true),"debt_target":debt_target,"debt_time":debt_time,"debt_damage":debt_damage})
	return state

func unpack(state: Dictionary) -> void:
	super(state)
	farols=state.get("farols",{}).duplicate(true)
	hots.assign(state.get("hots",[]))
	debt_target=int(state.get("debt_target",0));debt_time=float(state.get("debt_time",0));debt_damage=float(state.get("debt_damage",0))
