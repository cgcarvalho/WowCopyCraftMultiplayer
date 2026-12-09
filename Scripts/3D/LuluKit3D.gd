extends "res://Scripts/3D/SpecializationKit3D.gd"

# The host owns Aim, Bond, critical rolls and the wolf's real travel/commands.
var aim_time = 0.0
var bond_time = 0.0
var bond_gate = 0.0
var command_id = ""
var command_targets: Array[int] = []
var command_time = 0.0
var command_gate = 0.0
var pet_returning = false
var pet_action_time = 0.0
var pet_action_serial = 0
var pet_action_target = 0

func _init(owner_actor) -> void:
	super(owner_actor)

func data() -> Dictionary:
	var result: Dictionary=HeroCatalog3D.HEROES[actor.hero_id].duplicate(true)
	result.merge(TalentTree3D.TREES[spec()].stats,true)
	result.skills=actor.skill_ids()
	if buffs.has("hunt"):result.interval=float(result.interval)/1.3
	return result

func ability(id: String) -> Dictionary:
	var skill=TalentTree3D.build_ability(actor.build,id)
	if id=="marks_aim" and has("marks_mobile") and count("aim")==3 and cast_id!=id:skill.cast=0
	return skill

func reset() -> void:
	super()
	aim_time=0;bond_time=0;bond_gate=0
	cancel_command()
	command_gate=0;pet_returning=false
	pet_action_time=0;pet_action_serial=0;pet_action_target=0

func tick(delta: float) -> void:
	if not actor.multiplayer.is_server():return
	aim_time=maxf(0,aim_time-delta);bond_time=maxf(0,bond_time-delta)
	bond_gate=maxf(0,bond_gate-delta);command_gate=maxf(0,command_gate-delta)
	pet_action_time=maxf(0,pet_action_time-delta)
	if aim_time==0 or actor.move_input.length_squared()>0.01:counters.aim=0;aim_time=0
	if bond_time==0:counters.bond=0
	if not command_targets.is_empty():
		command_time=maxf(0,command_time-delta)
		if command_time==0:cancel_command()
	super(delta)

func launch(id: String,target,power: int,origin: Vector3 = Vector3(INF,INF,INF)) -> void:
	super(id,target,power,origin)
	if id=="basic":projectiles.back().stationary=actor.move_input.length_squared()<0.01

func on_basic_hit(_target) -> void:
	# Aim is awarded by projectile_hit using both the release and impact states.
	pass

func projectile_style(id: String) -> String:
	return "aimed_shot" if id in ["marks_aim","marks_deadeye"] else ("multishot" if id=="marks_pierce" else "arrow")

func projectile_hit(projectile: Dictionary,target) -> bool:
	var landed=hit(target,int(projectile.power),bool(projectile.get("guaranteed",false)))
	if landed and projectile.id=="basic" and spec()=="precision" and projectile.get("stationary",false) and actor.move_input.length_squared()<0.01:
		add_count("aim",1);aim_time=8.0
	return landed

func hit(target,power: int,guaranteed: bool = false) -> bool:
	last_critical=guaranteed or (spec()=="precision" and rng.randf()<0.2)
	return actor.arena.hit(actor,target,power,last_critical) if target!=null else false

func field_hit(field: Dictionary,target) -> bool:
	# Arrow Rain is periodic damage, never a critical or an Aim generator.
	return actor.arena.hit(actor,target,int(field.power)) if field.id=="marks_rain" else false

func damage_reduction() -> float:
	return 0.10 if spec()=="pack" and has("pack_guard") and pet_position.distance_to(actor.position)<=2 else 0.0

func requirement(id: String,_target_id: int) -> String:
	if id in ["pack_bite","pack_pounce"]:
		if pet_recall>0 or pet_returning:return "O lobo está retornando"
		if not command_targets.is_empty():return "O lobo está executando um comando"
	return ""

func cancel_command() -> void:
	command_id="";command_targets.clear();command_time=0

func start_command(id: String,targets: Array) -> void:
	command_id=id;command_targets.clear();command_time=8.0
	for target in targets:command_targets.append(target.actor_id)
	if not command_targets.is_empty():try_command(actor.arena.actors.get(command_targets[0]))

func pet_sight(target) -> bool:
	var query=PhysicsRayQueryParameters3D.create(pet_position+Vector3.UP*.5,target.position+Vector3.UP*.5,1)
	return actor.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func active_pet_target():
	if not command_targets.is_empty():return actor.arena.actors.get(command_targets[0])
	return actor.arena.actors.get(pet_target if marks.has(pet_target) else actor.target_id)

func wolf_hit(target,power: float) -> bool:
	if marks.has(target.actor_id):power*=1.2
	if buffs.has("hunt"):power*=1.25
	pet_action_time=.35;pet_action_serial+=1;pet_action_target=target.actor_id
	actor.arena.effect("pack_impact",actor.actor_id,target.actor_id)
	return hit(target,roundi(power))

func try_command(target) -> bool:
	if target==null or not target.alive() or not target.enemy:return false
	if command_gate>0 or pet_recall>0 or pet_returning or pet_position.distance_to(target.position)>1.25 or not pet_sight(target):return false
	if command_id=="pack_bite":
		var spent=count("bond");counters.bond=0;bond_time=0
		wolf_hit(target,(16+5*spent)*(1.25 if spent==5 and has("pack_sync") else 1.0))
	else:
		if wolf_hit(target,22):marks[target.actor_id]={"time":8.0,"stacks":1}
	command_targets.pop_front();command_gate=.22;pet_tick=maxf(pet_tick,.35)
	if command_targets.is_empty():cancel_command()
	return true

func tick_pet(delta: float) -> void:
	pet_recall=maxf(0,pet_recall-delta);pet_tick=maxf(0,pet_tick-delta)
	if pet_position.distance_to(actor.position)>10:pet_returning=true;cancel_command()
	if pet_returning and pet_position.distance_to(actor.position)<=2:pet_returning=false
	while not command_targets.is_empty():
		var pending=actor.arena.actors.get(command_targets[0])
		if pending!=null and pending.alive() and actor.position.distance_to(pending.position)<=10:break
		command_targets.pop_front()
	if command_targets.is_empty():cancel_command()
	var target=active_pet_target()
	var attacking=pet_recall<=0 and not pet_returning and target!=null and target.alive() and target.enemy and actor.position.distance_to(target.position)<=10
	var destination: Vector3=target.position if attacking else actor.position
	var stop=1.0 if attacking else .75
	if pet_position.distance_to(destination)>stop:
		var direction: Vector3=actor.arena.steer(pet_position,destination)
		pet_position+=direction*minf(4.5*delta,maxf(0,pet_position.distance_to(destination)-stop))
		pet_position.x=clampf(pet_position.x,-10.5,10.5);pet_position.z=clampf(pet_position.z,-7.5,7.5)
	if not attacking or pet_position.distance_to(target.position)>1.25 or not pet_sight(target):return
	if not command_targets.is_empty():try_command(target);return
	if pet_tick>0:return
	pet_tick=(.85 if has("pack_frenzy") and marks.has(target.actor_id) else 1.1)/(1.3 if buffs.has("hunt") else 1.0)
	if wolf_hit(target,4) and target.actor_id==actor.target_id and bond_gate==0:
		add_count("bond",1,5);bond_time=8.0;bond_gate=1.0

func piercing_shot(target) -> void:
	launch("marks_pierce",target,18)
	var direction: Vector3=actor.position.direction_to(target.position)
	var first_distance: float=actor.position.distance_to(target.position)
	var found=0
	for other in enemies(actor.position,7.5):
		if other==target:continue
		var offset: Vector3=other.position-actor.position
		var distance=offset.dot(direction)
		if distance>first_distance and (offset-direction*distance).length()<.7 and actor.arena.has_sight(actor,other):
			launch("marks_pierce",other,18);found+=1
			if found==2:break

func commit(id: String,target_id: int,aim: Vector3) -> void:
	var skill=ability(id)
	actor.fury-=int(skill.mana);actor.cooldowns[id]=float(skill.cd);actor.play_action(id)
	var target=actor.arena.actors.get(target_id)
	match id:
		"marks_aim":
			var spent=count("aim");counters.aim=0;aim_time=0
			launch(id,target,24+8*spent);projectiles.back().guaranteed=spent==3 and has("marks_critical")
		"marks_pierce":piercing_shot(target)
		"marks_disengage":
			step_to(actor.position+actor.visual.global_basis.z*2)
			if has("marks_evade"):add_count("aim",1);aim_time=8.0
			else:counters.aim=0;aim_time=0
			if has("marks_reload"):actor.gain_fury(25)
		"marks_deadeye":
			var spent=count("aim") if has("marks_deadeye") else 0
			if has("marks_deadeye"):counters.aim=0;aim_time=0
			launch(id,target,60+10*spent)
		"marks_rain":add_field(id,aim,2.2,10,6,1)
		"pack_mark":
			hit(target,8);marks.clear();marks[target_id]={"time":8.0,"stacks":1};pet_target=target_id
		"pack_bite":start_command(id,[target])
		"pack_recall":
			cancel_command();pet_recall=3
			var spent=count("bond");counters.bond=0;bond_time=0
			actor.shield=8+4*spent;actor.guard_time=4;actor.riposte=false
			if has("pack_mend"):actor.arena.heal(actor,actor,5*spent)
		"pack_hunt":
			buffs.hunt=8.0
			if has("pack_hunt"):add_count("bond",3,5);bond_time=8;actor.cooldowns.pack_bite=0
		"pack_pounce":
			var targets=[target]
			for other in enemies(target.position,2.5):
				if other!=target and targets.size()<3:targets.append(other)
			pet_target=target_id;start_command(id,targets)
	actor.arena.effect(id,actor.actor_id,target_id,aim)

func passive_status() -> String:
	if spec()=="precision":return "Mira %d/3 • %.1f s • Crítico 20%%%s" % [count("aim"),aim_time," • TIRO INSTANTÂNEO" if has("marks_mobile") and count("aim")==3 else ""]
	return "Vínculo %d/5 • %.1f s%s" % [count("bond"),bond_time," • Lobo a caminho" if not command_targets.is_empty() else (" • Reunir %.1f s" % pet_recall if pet_recall>0 else "")]

func pack() -> Dictionary:
	var state=super()
	state.merge({"aim_time":aim_time,"bond_time":bond_time,"bond_gate":bond_gate,"command":command_id,"command_targets":command_targets.duplicate(),"command_time":command_time,"command_gate":command_gate,"pet_returning":pet_returning,"pet_action_time":pet_action_time,"pet_action_serial":pet_action_serial,"pet_action_target":pet_action_target,"pet_tick":pet_tick})
	return state

func unpack(state: Dictionary) -> void:
	super(state)
	aim_time=float(state.get("aim_time",0));bond_time=float(state.get("bond_time",0));bond_gate=float(state.get("bond_gate",0))
	command_id=state.get("command","");command_targets.assign(state.get("command_targets",[]))
	command_time=float(state.get("command_time",0));command_gate=float(state.get("command_gate",0))
	pet_returning=bool(state.get("pet_returning",false));pet_action_time=float(state.get("pet_action_time",0))
	pet_action_serial=int(state.get("pet_action_serial",0));pet_action_target=int(state.get("pet_action_target",0));pet_tick=float(state.get("pet_tick",0))
