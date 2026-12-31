extends "res://Scripts/3D/SpecializationKit3D.gd"
const SKILLS=["virt_note","virt_chord","virt_crescendo","virt_encore","virt_solo","maestro_mend","maestro_guard","maestro_refrain","maestro_hope","maestro_stage"]

var harmony_time=0.0
var last_eligible=""
var last_eligible_serial=0
var cast_serial=0
var last_record: Dictionary={}
var echoes: Array[Dictionary]=[]
var solo_pulses=0
var solo_tick=0.0
var solo_harmony=0

func _init(owner_actor) -> void:
	super(owner_actor)

func spec() -> String:
	return actor.build.get("spec","virtuoso")

func reset() -> void:
	super()
	harmony_time=0;last_eligible="";last_eligible_serial=0;cast_serial=0
	last_record.clear();echoes.clear();solo_pulses=0;solo_tick=0;solo_harmony=0
	if actor.arena!=null:
		for ally in actor.arena.actors.values():ally.barriers.remove_source(actor.actor_id)

func ability(id: String) -> Dictionary:
	var instant=(id=="virt_crescendo" and has("virt_instant") and count("harmony")==3) or (id=="maestro_mend" and has("maestro_instant") and count("harmony")==3)
	return definitions.ability(actor,id,instant)

func can_move_cast() -> bool:
	return cast_id=="maestro_refrain" and has("maestro_mobile")

func movement_multiplier(recipient) -> float:
	if recipient==actor and cast_id=="maestro_refrain" and has("maestro_mobile"):return .75
	for field in fields:
		if field.id=="maestro_stage" and field.time>0 and recipient.position.distance_to(field.point)<=field.radius:return 1.15
	return 1.0

func harmony_event(id: String,serial: int) -> void:
	if serial<last_eligible_serial:return
	if not last_eligible.is_empty() and last_eligible!=id:
		add_count("harmony",1);harmony_time=10.0
	last_eligible=id;last_eligible_serial=serial

func spend_harmony() -> int:
	var spent=count("harmony");counters.harmony=0;harmony_time=0
	return spent

func on_barrier_absorb(_recipient,tag: String,_amount: int,metadata: Dictionary) -> void:
	if tag!="maestro_guard" or bool(metadata.get("credited",false)) or not bool(metadata.get("eligible",false)):return
	metadata.credited=true;harmony_event("maestro_guard",int(metadata.get("serial",0)))

func requirement(id: String,target_id: int) -> String:
	if id=="virt_encore":
		if last_record.is_empty() or last_record.get("round",-1)!=actor.arena.round_id:return "Use uma skill ofensiva antes do Bis"
		var target=actor.arena.actors.get(int(last_record.get("target",0)))
		if not valid_recipient(last_record,target):return "O alvo do Bis está indisponível ou fora de alcance"
	return super(id,target_id)

func valid_recipient(record: Dictionary,target) -> bool:
	if target==null or not target.alive() or not target.enemy or record.get("round",-1)!=actor.arena.round_id:return false
	return actor.position.distance_to(target.position)<=float(record.get("range",6)) and actor.arena.has_sight(actor,target)

func sonic_hit(target,power: int,critical_chance: float = 0.0) -> int:
	var critical=critical_chance>0 and rng.randf()<critical_chance
	var raw=power*(2 if critical else 1)
	var adjusted=roundi(power*(1.08 if marks.has(target.actor_id) else 1.0))
	return raw if hit(target,adjusted,critical) else 0

func launch(id: String,target,power: int,origin: Vector3 = Vector3(INF,INF,INF)) -> void:
	var duration=maxf(.12,actor.position.distance_to(target.position)/9)
	projectiles.append({"id":id,"target":target.actor_id,"power":power,"time":duration})
	actor.arena.projectile(actor.actor_id,target.actor_id,Color("edc879"),"sonic_note",duration,0,origin if origin.is_finite() else actor.weapon_position(true))

func projectile_hit(projectile: Dictionary,target) -> bool:
	if actor.position.distance_to(target.position)>7 or not actor.arena.has_sight(actor,target):return false
	if projectile.id!="virt_note":return sonic_hit(target,int(projectile.power),.15 if spec()=="virtuoso" else 0.0)>0
	var power=sonic_hit(target,16,.30 if has("virt_note_power") else .15)
	if power<=0:return false
	harmony_event("virt_note",int(projectile.serial))
	last_record={"id":"virt_note","target":target.actor_id,"power":power,"range":7.0,"round":actor.arena.round_id}
	return true

func remember(id: String,target_id: int,power: int,range_: float,extra: Dictionary = {}) -> void:
	last_record={"id":id,"target":target_id,"power":power,"range":range_,"round":actor.arena.round_id}
	last_record.merge(extra)

func perform_copy(record: Dictionary,scale_: float) -> void:
	var target=actor.arena.actors.get(int(record.get("target",0)))
	if not valid_recipient(record,target):return
	var power=roundi(int(record.power)*scale_)
	if record.id=="virt_crescendo":
		for other in enemies(target.position,2.2):
			if actor.arena.has_sight(actor,other):sonic_hit(other,power)
	else:
		sonic_hit(target,power)
		if record.id=="virt_chord":echoes.append({"kind":"damage","record":record.duplicate(true),"power":roundi(int(record.echo)*scale_),"time":2.0})
	actor.arena.effect("virt_repeat",actor.actor_id,target.actor_id)

func tick(delta: float) -> void:
	if not actor.multiplayer.is_server():return
	harmony_time=maxf(0,harmony_time-delta)
	if harmony_time==0:counters.harmony=0
	if solo_pulses>0 and (actor.move_input.length_squared()>.01 or cast_id!="virt_solo"):
		solo_pulses=0;cast_id="";cast_remaining=0;actor.pose_time=0
	if solo_pulses>0:
		solo_tick-=delta
		while solo_tick<=0 and solo_pulses>0:
			var power=12+(8*solo_harmony if solo_pulses==1 else 0)
			for target in enemies(actor.position,3):
				if actor.arena.has_sight(actor,target):sonic_hit(target,power)
			actor.arena.effect("virt_solo_pulse",actor.actor_id,actor.actor_id)
			solo_pulses-=1;solo_tick+=.5
	for index in range(echoes.size()-1,-1,-1):
		echoes[index].time-=delta
		if echoes[index].time>0:continue
		var echo=echoes[index];echoes.remove_at(index)
		if echo.kind=="copy":perform_copy(echo.record,float(echo.scale));continue
		var target=actor.arena.actors.get(int(echo.record.get("target",0)))
		if valid_recipient(echo.record,target):
			sonic_hit(target,int(echo.power));actor.arena.effect("virt_echo",actor.actor_id,target.actor_id)
	super(delta)

func field_hit(_field: Dictionary,_target) -> bool:
	return false

func field_heal(field: Dictionary,target) -> void:
	if field.id in ["maestro_refrain","maestro_stage"]:actor.arena.heal(actor,target,int(field.power))

func cleanse(target) -> void:
	for source in actor.arena.actors.values():
		if source.enemy==target.enemy or source.kit==null:continue
		for index in source.kit.dots.size():
			var dot=source.kit.dots[index]
			if dot.target==target.actor_id and dot.time>0 and dot.get("dispellable",true):source.kit.dots.remove_at(index);return

func commit(id: String,target_id: int,aim: Vector3) -> void:
	var skill=ability(id);var target=actor.arena.actors.get(target_id)
	actor.fury-=int(skill.mana);actor.cooldowns[id]=float(skill.cd);cast_serial+=1
	actor.play_action(id,2.5 if id=="virt_solo" else -1.0)
	match id:
		"virt_note":
			launch(id,target,16);projectiles.back().serial=cast_serial
		"virt_chord":
			var power=sonic_hit(target,12,.15)
			if power>0:
				marks[target_id]={"time":2.0,"stacks":1}
				harmony_event(id,cast_serial)
				remember(id,target_id,power,6,{"echo":12 if has("virt_echo_power") else 8})
				echoes.append({"kind":"damage","record":last_record.duplicate(true),"power":int(last_record.echo),"time":2.0})
		"virt_crescendo":
			var power=12+10*spend_harmony()
			var recorded_power=power
			for other in enemies(target.position,2.2):
				if actor.arena.has_sight(actor,other):
					var actual=sonic_hit(other,power,.15)
					if other==target and actual>0:recorded_power=actual
			if has("virt_counterpoint") and marks.has(target_id):actor.cooldowns.virt_chord=maxf(0,float(actor.cooldowns.get("virt_chord",0))-3)
			remember(id,target_id,recorded_power,6)
		"virt_encore":
			for index in 2:echoes.append({"kind":"copy","record":last_record.duplicate(true),"scale":1.0 if has("virt_grand_encore") else .75,"time":.35*(index+1)})
		"virt_solo":
			solo_harmony=spend_harmony();solo_pulses=6;solo_tick=0
			cast_id=id;cast_remaining=2.5;cast_target=actor.actor_id
		"maestro_mend":
			if has("maestro_instant") and count("harmony")==3:counters.harmony=2
			var power=26 if has("maestro_mend_power") else 22
			if actor.arena.heal(actor,target,power)>0:harmony_event(id,cast_serial)
			remember(id,target_id,power,7)
		"maestro_guard":
			var power=23 if has("maestro_guard_power") else 18
			var duration=8.0 if has("maestro_guard_power") else 6.0
			target.barriers.grant(actor.actor_id,id,power,duration,{"eligible":true,"serial":cast_serial,"credited":false})
			remember(id,target_id,power,7,{"duration":duration})
		"maestro_refrain":
			fields=fields.filter(func(field):return field.id!=id)
			add_field(id,aim,3,6+spend_harmony(),4,1)
		"maestro_hope":
			var power=20+4*spend_harmony()
			if has("maestro_cleanse"):power=roundi(power*1.25)
			for ally in allies(actor.position,3.5):
				actor.arena.heal(actor,ally,power)
				if has("maestro_cleanse"):cleanse(ally)
				if last_record.get("round",-1)!=actor.arena.round_id:continue
				if last_record.get("id","")=="maestro_mend":actor.arena.heal(actor,ally,roundi(int(last_record.power)*.6))
				elif last_record.get("id","")=="maestro_guard":ally.barriers.grant(actor.actor_id,"maestro_hope",roundi(int(last_record.power)*.6),float(last_record.duration))
		"maestro_stage":
			spend_harmony();fields=fields.filter(func(field):return field.id!=id)
			add_field(id,aim,3.5,7,6,1)
	actor.arena.effect(id,actor.actor_id,target_id,aim)

func passive_status() -> String:
	return "Harmonia %d/3 • %.1f s • Bis: %s" % [count("harmony"),harmony_time,str(ability(last_record.id).name) if not last_record.is_empty() else "prepare um acorde"]

func pack() -> Dictionary:
	var state=super();state.merge({"harmony_time":harmony_time,"last_record":last_record.duplicate(true),"echoes":echoes.duplicate(true),"solo_pulses":solo_pulses})
	return state

func unpack(state: Dictionary) -> void:
	super(state);harmony_time=float(state.get("harmony_time",0));last_record=state.get("last_record",{}).duplicate(true)
	echoes.assign(state.get("echoes",[]));solo_pulses=int(state.get("solo_pulses",0))
