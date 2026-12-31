extends "res://Scripts/3D/SpecializationKit3D.gd"
const SKILLS=["raider_cut","raider_axe","raider_cry","raider_incursion","raider_banner","jarl_strike","jarl_wall","jarl_challenge","jarl_oath","jarl_palisade"]

var valor_window=0.0
var valor_received=0
var idle_time=0.0
var decay_fraction=0.0
var wall_budget=0
var oath_absorbed: Dictionary={}
var attacks: Array[Dictionary]=[]

func _init(owner_actor) -> void:
	super(owner_actor)

func spec() -> String:
	return actor.build.get("spec","raider")

func reset() -> void:
	super()
	valor_window=0;valor_received=0;idle_time=0;decay_fraction=0;wall_budget=0
	oath_absorbed.clear();attacks.clear()
	if actor.arena!=null:
		for ally in actor.arena.actors.values():ally.barriers.remove_source(actor.actor_id)

func data() -> Dictionary:
	return definitions.data(actor,attack_speed_multiplier(actor))

func attack_speed_multiplier(recipient) -> float:
	var bonus=0.30 if recipient==actor and buffs.has("raider_cry") else 0.0
	for field in fields:
		if field.id=="raider_banner" and field.time>0 and recipient.position.distance_to(field.point)<=field.radius:bonus=maxf(bonus,0.15)
	return 1.0/(1.0+bonus)

func movement_multiplier(recipient) -> float:
	return 0.7 if recipient==actor and buffs.has("jarl_wall") and not has("jarl_stride") else 1.0

func on_enemy_hit(_source,health_loss: int,_absorbed: int) -> void:
	if health_loss+_absorbed<=0 or actor.arena.phase!="active" or not actor.alive():return
	idle_time=0
	if health_loss<=0:return
	var gain=mini(10-valor_received,maxi(1,ceili(health_loss/4.0)))
	actor.gain_fury(gain);valor_received+=gain

func on_basic_hit(target) -> void:
	idle_time=0;actor.gain_fury(6)
	if buffs.has("jarl_counter"):hit(target,18);buffs.erase("jarl_counter")
	if spec()!="raider":return
	add_count("axe_basics",1)
	if count("axe_basics")==3:counters.axe_basics=0;wound(target.actor_id)
	if fields.any(func(field):return field.id=="raider_banner" and actor.position.distance_to(field.point)<=field.radius):wound(target.actor_id)
	if buffs.has("raider_cry"):
		for dot in dots:
			if dot.target==target.actor_id:dot.time=minf(8,float(dot.time)+.5)

func wound(target_id: int) -> void:
	add_dot("raider_cut",target_id,2,6,3)

func wound_stacks(target_id: int) -> int:
	for dot in dots:
		if dot.target==target_id:return int(dot.get("stacks",1))
	return 0

func dot_hit(dot: Dictionary,target) -> bool:
	var landed=hit(target,roundi(int(dot.power)*int(dot.get("stacks",1))*(1.25 if has("raider_wounds") else 1.0)))
	if landed:idle_time=0
	if landed and has("raider_reset") and not buffs.has("raider_reset_lock") and rng.randf()<.15:
		actor.cooldowns.raider_axe=maxf(0,float(actor.cooldowns.get("raider_axe",0))-3);buffs.raider_reset_lock=8.0
	return landed

func launch(id: String,target,power: int,origin: Vector3 = Vector3(INF,INF,INF)) -> void:
	if id!="basic":super(id,target,power,origin);return
	projectiles.append({"id":"basic","target":target.actor_id,"power":power,"time":.16,"reach":1.8})

func modify_incoming(source,power: int) -> int:
	if spec()!="jarl" or not buffs.has("jarl_wall") or wall_budget<=0:return power
	var direction: Vector3=actor.position.direction_to(source.position)
	var forward=Vector3(-sin(actor.facing_yaw),0,-cos(actor.facing_yaw))
	if direction.dot(forward)<.5:return power
	var blocked=mini(wall_budget,floori(power*.5));wall_budget-=blocked
	if blocked>0:
		actor.total_absorbed+=blocked;actor.arena.effect("jarl_block",actor.actor_id,source.actor_id)
		if has("jarl_perfect") and float(buffs.get("jarl_wall",0))>=1.6 and not buffs.has("jarl_counter_spent"):
			buffs.jarl_counter=5.0;buffs.jarl_counter_spent=2.0
	if wall_budget==0:buffs.erase("jarl_wall")
	return power-blocked

func damage_reduction() -> float:
	return maxf(.20 if buffs.has("raider_incursion") else 0.0,protection_for(actor))

func protection_for(recipient) -> float:
	var result=0.0
	for field in fields:
		if field.time<=0:continue
		var point: Vector3=actor.position if field.id=="jarl_oath" else field.point
		if recipient.position.distance_to(point)<=field.radius:
			if field.id=="jarl_oath":result=maxf(result,.15)
			if field.id=="jarl_palisade":result=maxf(result,.20)
	return result

func on_barrier_absorb(recipient,tag: String,amount: int,_metadata: Dictionary) -> void:
	if tag=="jarl_oath" and has("jarl_queen"):oath_absorbed[recipient.actor_id]=int(oath_absorbed.get(recipient.actor_id,0))+amount

func tick(delta: float) -> void:
	if not actor.multiplayer.is_server():return
	valor_window+=delta
	if valor_window>=1:valor_window=fmod(valor_window,1.0);valor_received=0
	idle_time+=delta
	if idle_time>=5 and not actor.arena.camp.active():
		decay_fraction+=10*delta
		if decay_fraction>=1:actor.fury=maxi(0,actor.fury-int(decay_fraction));decay_fraction-=floorf(decay_fraction)
	for field in fields:
		if field.id=="jarl_oath":
			field.point=actor.position
			if field.time<=delta and has("jarl_queen"):
				for id in oath_absorbed:
					var ally=actor.arena.actors.get(id)
					if ally!=null and ally.alive():heal(ally,mini(15,roundi(int(oath_absorbed[id])*.25)))
				oath_absorbed.clear()
	for index in range(attacks.size()-1,-1,-1):
		attacks[index].time-=delta
		if attacks[index].time>0:continue
		var entry=attacks[index];attacks.remove_at(index)
		var target=actor.arena.actors.get(entry.target)
		if target==null or not target.alive() or not actor.arena.has_sight(actor,target):continue
		if entry.id=="axe_return":
			if actor.position.distance_to(target.position)>6:continue
			if hit(target,15 if has("raider_return") else 10) and has("raider_return"):wound(target.actor_id)
			continue
		if actor.position.distance_to(target.position)>2.4:continue
		var power=12
		if entry.final and wound_stacks(target.actor_id)>=3:power+=20
		for other in enemies(target.position,2):hit(other,power if other==target else roundi(power*.5))
		actor.arena.effect("raider_slash",actor.actor_id,target.actor_id)
		if entry.final and has("raider_feast"):
			var recovered=0
			for other in enemies(target.position,2):
				if wound_stacks(other.actor_id)>0:
					hit(other,roundi(consume_dots(other.actor_id)*.6));recovered+=10
			heal(actor,mini(20,recovered))
	super(delta)

func field_hit(_field: Dictionary,_target) -> bool:
	return false

func field_heal(_field: Dictionary,_target) -> void:
	pass

func commit(id: String,target_id: int,aim: Vector3) -> void:
	var skill=ability(id);var target=actor.arena.actors.get(target_id)
	actor.fury-=int(skill.mana);actor.cooldowns[id]=float(skill.cd);idle_time=0
	actor.play_action(id,.9 if id=="raider_incursion" else -1.0)
	match id:
		"raider_cut":
			if hit(target,16):
				actor.gain_fury(12)
				if has("raider_valor") and wound_stacks(target_id)>=3 and not buffs.has("raider_valor_lock"):
					actor.gain_fury(6);buffs.raider_valor_lock=4.0
				wound(target_id)
		"raider_axe":
			var travel=maxf(.15,actor.position.distance_to(target.position)/10);buffs.axe_away=travel+.35
			projectiles.append({"id":id,"target":target_id,"power":16,"time":travel})
			actor.arena.projectile(actor.actor_id,target_id,Color("df995c"),"axe",travel)
		"raider_cry":buffs.raider_cry=5.0
		"raider_incursion":
			var landing: Vector3=target.position+target.position.direction_to(actor.position)*1.1
			step_to(landing);buffs.raider_incursion=.9
			for index in 4:attacks.append({"id":id,"target":target_id,"time":.12+index*.2,"final":index==3})
		"raider_banner":
			fields=fields.filter(func(field):return field.id!="raider_banner")
			add_field(id,aim,3,0,7,1)
		"jarl_strike":
			if hit(target,20 if has("jarl_threat") else 14):
				actor.gain_fury(10);protect(12 if has("jarl_carving") else 8,6)
				if has("jarl_threat"):actor.arena.add_threat(actor,target,8)
				if buffs.has("jarl_counter"):hit(target,18);buffs.erase("jarl_counter")
		"jarl_wall":wall_budget=80;buffs.jarl_wall=2.0;buffs.erase("jarl_counter_spent")
		"jarl_challenge":
			actor.arena.taunt(actor,target,4)
			for ally in allies(actor.position,3):ally.barriers.grant(actor.actor_id,id,10,5)
		"jarl_oath","jarl_palisade":
			fields=fields.filter(func(field):return field.id not in ["jarl_oath","jarl_palisade"])
			var point: Vector3=actor.position if id=="jarl_oath" else aim
			add_field(id,point,3.5,0,float(skill.duration),1);oath_absorbed.clear()
			for ally in allies(point,3.5):ally.barriers.grant(actor.actor_id,id,int(skill.power),float(skill.duration))
	actor.arena.effect(id,actor.actor_id,target_id,aim)

func projectile_hit(projectile: Dictionary,target) -> bool:
	if projectile.id!="raider_axe":return super(projectile,target)
	if actor.position.distance_to(target.position)>6 or not actor.arena.has_sight(actor,target):return false
	if not hit(target,16):return false
	wound(target.actor_id);actor.gain_fury(8)
	target.apply_slow(.25,2.0)
	attacks.append({"id":"axe_return","target":target.actor_id,"time":.35})
	actor.arena.projectile(actor.actor_id,actor.actor_id,Color("df995c"),"axe_return",.35,0,target.position+Vector3.UP*target.effect_height())
	return true

func passive_status() -> String:
	return "Feridas %d/3 • Brado %.1f s" % [wound_stacks(actor.target_id),float(buffs.get("raider_cry",0))] if spec()=="raider" else "Muralha %.1f s • Bloqueio %d/80%s" % [float(buffs.get("jarl_wall",0)),wall_budget," • CONTRA-ATAQUE" if buffs.has("jarl_counter") else ""]

func pack() -> Dictionary:
	var state=super();state.merge({"wall_budget":wall_budget,"attacks":attacks.duplicate(true)})
	return state

func unpack(state: Dictionary) -> void:
	super(state);wall_budget=int(state.get("wall_budget",0));attacks.assign(state.get("attacks",[]))
