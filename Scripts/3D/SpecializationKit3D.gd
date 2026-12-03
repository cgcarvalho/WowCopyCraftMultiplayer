extends "res://Scripts/3D/ClassKit3D.gd"

var counters: Dictionary = {}
var buffs: Dictionary = {}
var marks: Dictionary = {}
var crystals = 0
var crystal_time = 0.0
var focus_time = 0.0
var device = Vector3.ZERO
var device_time = 0.0
var device_tick = 0.0
var pet_position = Vector3.ZERO
var pet_target = 0
var pet_tick = 0.0
var pet_recall = 0.0
var rng = RandomNumberGenerator.new()
var last_critical = false

func _init(owner_actor) -> void:
	super(owner_actor)
	rng.randomize()
	pet_position = actor.position + Vector3(0.7,0,0.5)

func spec() -> String:
	return actor.build.get("spec", "")

func has(id: String) -> bool:
	return TalentTree3D.has(actor.build,id)

func data() -> Dictionary:
	var result: Dictionary = HeroCatalog3D.HEROES[actor.hero_id].duplicate(true)
	result.merge(TalentTree3D.TREES[spec()].stats,true)
	result.skills = actor.skill_ids()
	if buffs.has("rage") or buffs.has("hunt"):result.interval=float(result.interval)*0.65
	return result

func ability(id: String) -> Dictionary:
	var skill = HeroCatalog3D.ability(id).duplicate(true)
	if skill.is_empty():return skill
	if id=="aff_drain" and buffs.get("drain_proc",0)>0:skill.cast=0
	if id=="dest_bolt" and count("ruin")>=3:skill.cast=0
	if id=="holy_mend" and buffs.get("grace_proc",0)>0:skill.cast=0
	if id=="marks_aim" and has("marks_mobile") and count("aim")>=3:skill.cast=0
	if id=="holy_communion":skill.channel=4.0
	return skill

func count(id: String) -> int:
	return int(counters.get(id,0))

func add_count(id: String, amount: int, cap: int = 3) -> void:
	counters[id] = clampi(count(id)+amount,0,cap)

func reset() -> void:
	super()
	counters.clear(); buffs.clear(); marks.clear()
	crystals=0; crystal_time=0; focus_time=0
	device_time=0; device_tick=0; pet_target=0; pet_tick=0; pet_recall=0
	pet_position=actor.position+Vector3(0.7,0,0.5)

func can_move_cast() -> bool:
	return (cast_id=="dest_bolt" and has("dest_mobile")) or (cast_id=="holy_mend" and has("holy_mobile"))

func tick(delta: float) -> void:
	if not actor.multiplayer.is_server():return
	for key in buffs.keys():
		buffs[key]=maxf(0,float(buffs[key])-delta)
		if buffs[key]==0:buffs.erase(key)
	focus_time=maxf(0,focus_time-delta)
	crystal_time=maxf(0,crystal_time-delta)
	if crystal_time==0:crystals=0
	for key in marks.keys():
		marks[key].time=maxf(0,marks[key].time-delta)
		if marks[key].time==0 or not actor.arena.actors.has(key) or not actor.arena.actors[key].alive():marks.erase(key)
	if actor.move_input.length_squared()>0.01:
		if spec()=="precision" and not buffs.has("preserve_aim"):counters.aim=0
		fields=fields.filter(func(field):return field.id!="holy_communion")
	if (spec()=="affliction" and has("aff_spread")) or (spec()=="blood" and has("blood_spread")):
		spread_dead_dots()
	super(delta)
	after_tick()
	if spec()=="pack":tick_pet(delta)
	if device_time>0:
		device_time=maxf(0,device_time-delta)
		device_tick-=delta
		if device_tick<=0:
			device_tick=0.45 if buffs.has("overdrive") or (has("mech_fast") and in_beacon(device)) else 1.0
			var targets=enemies(device,6)
			if not targets.is_empty():
				hit(targets[0],11 if buffs.has("overdrive") else 7)
				actor.arena.projectile(actor.actor_id,targets[0].actor_id,Color("ffbd73"),"rivet_shot",0.2,0,device+Vector3.UP*0.65)
				if has("mech_pierce") and targets.size()>1 and targets[0].position.distance_to(targets[1].position)<1.7:hit(targets[1],4)

func basic_attack() -> bool:
	if fields.any(func(field):return field.id=="holy_communion"):return false
	if actor.hero_id!="Tiagolas":return super()
	if not cast_id.is_empty() or not actor.alive() or actor.attack_time>0:return false
	var target=actor.arena.actors.get(actor.target_id)
	if target==null or not target.alive() or not target.enemy or actor.position.distance_to(target.position)>1.65 or not actor.arena.has_sight(actor,target):return false
	actor.attack_time=0.65 if buffs.has("flurry") else 1.0
	actor.face_action(target.actor_id); actor.play_action("attack",0.72)
	projectiles.append({"id":"basic","target":target.actor_id,"power":int(data().damage),"time":0.12,"reach":1.8})
	projectiles.append({"id":"offhand","target":target.actor_id,"power":int(data().damage),"time":0.30,"reach":1.8})
	return true

func launch(id: String,target,power: int,origin: Vector3 = Vector3(INF,INF,INF)) -> void:
	var time=0.12 if spec()=="storm" else maxf(0.12,actor.position.distance_to(target.position)/8.5)
	projectiles.append({"id":id,"target":target.actor_id,"power":power,"time":time})
	if id=="basic" and actor.hero_id in ["SirGura","Charger"] and spec()!="holy":return
	var style=projectile_style(id)
	actor.arena.projectile(actor.actor_id,target.actor_id,Color(data().color),style,time,0.065 if id=="basic" else 0.0,origin)

func projectile_style(id: String) -> String:
	if id=="prot_throw":return "shield"
	if spec()=="storm":return "lightning"
	if actor.hero_id=="Aurora":return "shadow_bolt"
	if actor.hero_id=="Gandalfalo":return "frost_lance"
	if actor.hero_id=="Lulu":return "arrow"
	if actor.hero_id=="Teo":return "rivet_shot"
	return "judgement"

func projectile_hit(projectile: Dictionary,target) -> bool:
	if projectile.has("reach") and actor.position.distance_to(target.position)>projectile.reach:return false
	var power=int(projectile.power)
	if projectile.id=="duel_execution" and projectile.get("final",false) and has("duel_execution") and target.hp<float(target.max_hp)*0.35:power*=2
	if projectile.id in ["basic","offhand"]:
		if buffs.has("rage"):power+=4
		if projectile.id=="offhand":
			actor.gain_fury(5);add_count("cadence",2 if buffs.has("flurry") else 1)
			if spec()=="blood":
				for dot in dots:
					if dot.target==target.actor_id:dot.time=minf(10,dot.time+0.5)
	var landed=hit(target,power)
	if not landed:return false
	match projectile.id:
		"offhand":pass
		"aff_drain":
			heal(actor,8)
			if has("aff_siphon"):heal(lowest_ally(actor.position,3),6)
		"dest_bolt":
			if projectile.get("empowered",false) and has("dest_cleave"):
				for other in enemies(target.position,1.8):
					if other!=target:hit(other,power/2);break
		"frost_lance":
			if last_critical and has("frost_echo"):
				for other in enemies(target.position,1.8):
					if other!=target:actor.arena.hit(actor,other,9);break
			apply_mark(target.actor_id)
		"storm_bolt":add_count("charge",1,4)
		"art_repeater":actor.gain_fury(5 if has("art_burst") else 15);add_count("heat",5 if has("art_burst") else 15,100)
		"prot_throw":actor.gain_fury(2 if has("prot_focus") and enemies(target.position,1.8).size()==1 else 1)
		"duel_execution":pass
		"marks_deadeye":
			if has("marks_deadeye") and not target.alive():actor.cooldowns.marks_deadeye=17.5
		"pack_pounce":
			marks[target.actor_id]={"time":8.0,"stacks":1}
			pet_position=target.position+Vector3(0.7,0,0)
	return true

func on_basic_hit(target) -> void:
	match actor.hero_id:
		"SirGura":
			actor.gain_fury(12)
			if buffs.has("rage"):
				if has("fury_chain"):
					var extension=minf(0.3,3.0-float(counters.get("rage_extra",0)))
					buffs.rage+=extension;counters.rage_extra=float(counters.get("rage_extra",0))+extension
				if has("fury_recovery"):heal(actor,2)
		"Charger":actor.gain_fury(1)
		"Tiagolas":actor.gain_fury(5)
		"Lulu":
			if spec()=="precision" and actor.move_input.length_squared()<0.01:add_count("aim",1)
			if spec()=="pack" and buffs.has("hunt") and has("pack_hunt"):add_count("bond",1,5)
		"Teo":actor.gain_fury(10 if in_beacon(actor.position) else 7);add_count("heat",5,100)
	if spec()=="berserker" and buffs.has("rage"):actor.attack_time=minf(actor.attack_time,0.55)

func hit(target,power: int, guaranteed: bool = false) -> bool:
	if target==null:return false
	var critical=guaranteed
	if spec()=="frost":critical=guaranteed or rng.randf()<0.2+marks.get(target.actor_id,{}).get("stacks",0)*0.1+(0.25 if focus_time>0 else 0)
	last_critical=critical
	var before=target.hp+target.shield+target.aux_shield
	if not actor.arena.hit(actor,target,power,critical):return false
	if spec()=="destruction":add_count("ruin",1)
	if spec()=="frost" and critical:
		crystals=mini(3,crystals+1);crystal_time=10;actor.gain_fury(3)
		if has("frost_focus") and focus_time>0:
			var extension=minf(0.5,3.0-float(counters.get("focus_extra",0)))
			focus_time+=extension;counters.focus_extra=float(counters.get("focus_extra",0))+extension
		actor.arena.effect("ice_critical",actor.actor_id,target.actor_id)
	return before>target.hp+target.shield+target.aux_shield

func heal(target,power: int, mirror: bool = true) -> int:
	if target==null:return 0
	var actual=actor.arena.heal(actor,target,power)
	if actual>0 and spec()=="holy":
		add_count("grace",1)
		if has("holy_grace") and count("grace")>=3:counters.grace=0;buffs.grace_proc=8.0
		if mirror and beacon_time>0 and pet_target!=target.actor_id:heal(actor.arena.actors.get(pet_target),maxi(1,roundi(actual*0.35)),false)
	return actual

func dot_hit(dot: Dictionary,target) -> bool:
	var power=int(dot.power)*int(dot.get("stacks",1))
	if dot.id=="aff_agony":
		dot.age=int(dot.get("age",0))+1;power+=mini(3,dot.age/3)
	var landed=actor.arena.hit(actor,target,power)
	if landed and spec()=="affliction":
		add_count("torment",1,6)
		add_count("ticks",1,4)
		if count("ticks")>=4:
			counters.ticks=0
			if has("aff_quicken"):buffs.drain_proc=8.0
	return landed

func dot_interval() -> float:
	return 0.5 if buffs.has("epidemic") else 1.0

func field_hit(field: Dictionary,target) -> bool:
	if field.id in ["holy_communion","holy_afterglow","guard_wall"]:return false
	if field.id=="blood_dance":add_bleed(target.actor_id);return true
	var landed=hit(target,int(field.power))
	if landed:
		if field.id=="blizzard":
			apply_mark(target.actor_id)
			if has("frost_storm") and not field.get("seen",[]).has(target.actor_id):
				apply_mark(target.actor_id)
				var seen=field.get("seen",[]);seen.append(target.actor_id);field.seen=seen
		if field.id=="fury_storm" and has("fury_storm"):actor.gain_fury(5)
		if field.id=="art_barrage" and has("art_barrage"):add_count("heat",5,100)
	return landed

func field_heal(field: Dictionary,target) -> void:
	if field.id in ["holy_communion","holy_afterglow"]:heal(target,int(field.power))

func damage_multiplier() -> float:
	return 1.0

func damage_reduction() -> float:
	var reduction=0.20 if spec() in ["guardian","protection"] else 0.0
	if buffs.has("last_stand"):reduction+=0.20
	if buffs.has("sanctuary"):reduction+=0.20
	if spec()=="pack" and has("pack_guard") and pet_position.distance_to(actor.position)<2:reduction+=0.10
	return minf(0.6,reduction)

func on_absorb(amount: int) -> void:
	if amount<=0:return
	if spec()=="guardian":add_count("blocks",1);actor.gain_fury(5)
	if spec()=="protection" and has("prot_resolve") and not buffs.has("resolve_spent"):actor.gain_fury(1);buffs.resolve_spent=5.0
	if spec()=="frost" and has("frost_shield") and not buffs.has("frost_spent"):crystals=mini(3,crystals+1);crystal_time=10;buffs.frost_spent=5.0

func validate(id: String,target_id: int,aim: Vector3) -> String:
	if fields.any(func(field):return field.id=="holy_communion"):return "Movimente-se para cancelar Comunhão"
	var error=super(id,target_id,aim)
	if not error.is_empty():return error
	return requirement(id,target_id)

func requirement(id: String,target_id: int) -> String:
	if id in ["aff_epidemic","aff_reap","blood_hemorrhage"] and not dots.any(func(dot):return dot.target==target_id and dot.time>0):return "Requer efeito periódico"
	if id=="pack_bite":
		var target=actor.arena.actors.get(target_id)
		if target!=null and pet_position.distance_to(target.position)>1.6:return "O lobo precisa alcançar o alvo"
	if id in ["mech_repair","mech_overdrive"]:
		if device_time<=0:return "Requer torreta"
		if actor.position.distance_to(device)>4.8:return "Torreta distante"
	return ""

func cast(id: String,target_id: int,aim: Vector3) -> String:
	if ability(id).get("mode","")=="ALLY":
		var target=actor.arena.actors.get(target_id)
		if target==null or target.enemy:target_id=actor.actor_id
	return super(id,target_id,aim)

func commit(id: String,target_id: int,aim: Vector3) -> void:
	var skill=ability(id)
	actor.fury-=int(skill.mana);actor.cooldowns[id]=float(skill.cd)
	actor.play_action(id,float(skill.duration) if id in ["holy_communion","fury_storm","duel_blades","blood_dance"] else -1)
	var target=actor.arena.actors.get(target_id)
	match id:
		"aff_corruption","aff_agony":
			add_dot(id,target_id,int(skill.power),float(skill.duration),3 if id=="aff_corruption" and has("aff_stack") else 1)
		"aff_drain":buffs.erase("drain_proc");launch(id,target,int(skill.power))
		"aff_epidemic":
			buffs.epidemic=4.0
			var extension=count("torment")*0.5 if has("aff_epidemic") else 0.0
			for dot in dots:
				if dot.target==target_id:dot.time+=extension
			for dot in dots.duplicate(true):
				if dot.target==target_id:
					for other in enemies(target.position,2.3):
						if other!=target:copy_dot(dot,other.actor_id,dot.time)
			counters.torment=0
		"aff_reap","blood_hemorrhage":
			var power=consume_dots(target_id)
			if power>0:hit(target,power)
			if id=="blood_hemorrhage" and has("blood_burst") and target.alive():actor.gain_fury(15)
		"dest_bolt":
			var empowered=count("ruin")>=3
			if empowered:counters.ruin=1 if has("dest_ruin") else 0
			launch(id,target,int(skill.power)+(15 if empowered else 0));projectiles.back().empowered=empowered
		"dest_wave":area(target.position,1.5,int(skill.power))
		"dest_pact":
			actor.hp=maxi(1,actor.hp-10);actor.gain_fury(25)
			if has("dest_pact"):protect(18,5)
		"dest_cataclysm":
			area(aim,2,int(skill.power)+(count("ruin")*10 if has("dest_meteor") else 0));counters.ruin=0
		"dest_rift","fury_storm","duel_blades","blood_dance","marks_rain","blizzard","storm_tempest","art_barrage":
			var point: Vector3=actor.position if skill.mode=="SELF" else aim
			var power=int(skill.power)
			if id=="storm_tempest":
				if has("storm_tempest"):power+=count("charge")*2
				counters.charge=0
			add_field(id,point,float(skill.radius)*0.01,power,float(skill.duration),0.5 if id=="duel_blades" else 1.0)
		"fury_execute":
			var wounded=target.hp<float(target.max_hp)*0.35
			hit(target,24+(18 if wounded else 0))
			if wounded and has("fury_execute"):actor.gain_fury(15)
			if has("fury_sweep"):
				for other in enemies(target.position,1.5):
					if other!=target:hit(other,12);break
		"fury_cleave":area(actor.position,1.6,18)
		"fury_rage":buffs.rage=6.0;counters.rage_extra=0.0
		"fury_slam":step_to(aim);area(actor.position,1.8,42)
		"guard_bash":
			var blocks=count("blocks");counters.blocks=0
			if has("guard_sweep"):area(target.position,1.4,12+blocks*8)
			else:hit(target,12+blocks*8)
			if has("guard_recover"):heal(actor,blocks*4)
		"guard_taunt":
			for other in enemies(target.position,2 if has("guard_challenge") else 0.05):actor.arena.taunt(actor,other,5)
		"guard_block":protect(32,5);buffs.block=5.0
		"guard_last":
			protect(45,6);buffs.last_stand=6.0
			if has("guard_last"):
				for ally in allies(actor.position,3):ally.protect(20,6)
		"guard_wall":add_field(id,aim,2.3,0,6,1)
		"prot_throw":
			var recipients=chain_targets(target,3 if has("prot_chain") else 1,1.8)
			for index in recipients.size():launch(id,recipients[index],14)
		"prot_ground":add_field(id,aim,2,4,6,1)
		"prot_aegis":
			protect(32,5);buffs.erase("resolve_spent")
			if has("prot_share"):
				for ally in allies(actor.position,2.5):
					if ally!=actor:ally.protect(12,5)
		"prot_sanctuary":
			protect(30,6);buffs.sanctuary=6.0
			for other in enemies(actor.position,3):actor.arena.taunt(actor,other,5)
		"prot_verdict":
			var before=target.hp+target.shield+target.aux_shield
			hit(target,36);protect(before-target.hp-target.shield-target.aux_shield,5);actor.arena.taunt(actor,target,5)
		"holy_mend":
			buffs.erase("grace_proc")
			if heal(target,16)>0:actor.gain_fury(1)
		"holy_beacon":
			if pet_target==target_id and beacon_time>0 and has("holy_beacon"):heal(target,10)
			pet_target=target_id;beacon_time=10
		"holy_pulse","holy_dawn":
			for ally in allies(actor.position,float(skill.radius)*0.01):
				heal(ally,int(skill.power))
				if id=="holy_pulse" and has("holy_shield"):ally.protect(8,3)
			if id=="holy_dawn" and has("holy_dawn"):add_field("holy_afterglow",actor.position,4,3,4,1)
		"holy_communion":
			add_field(id,actor.position,4,12,4,1);cast_id=id;cast_remaining=4.0
		"duel_cross":
			var cadence=count("cadence");counters.cadence=1 if cadence==3 and has("duel_refund") else 0
			if has("duel_cleave"):area(target.position,1.4,9+cadence*3);hit(target,9+cadence*3)
			else:hit(target,18+cadence*6)
			actor.gain_fury(10)
		"duel_step","blood_step":
			actor.dash_target=target_id;actor.dash_time=1.0;actor.dash_damage=int(skill.power);actor.dash_gain=10
			buffs[id]=1.2
		"duel_flurry":buffs.flurry=5.0
		"duel_execution":
			for index in 4:projectiles.append({"id":id,"target":target_id,"power":16,"final":index==3,"time":0.12+index*0.18,"reach":1.8})
		"blood_rend":hit(target,4);add_bleed(target_id)
		"blood_leech":
			for other in enemies(actor.position,2):
				for dot in dots:
					if dot.target==other.actor_id:
						dot_hit(dot,other);heal(actor,4)
						if has("blood_heal"):heal(lowest_ally(actor.position,3),4)
		"marks_aim":
			var aim_count=count("aim");counters.aim=0;launch(id,target,26+aim_count*7)
			if has("marks_pierce") and aim_count>0:line_shot(target,13,1)
		"marks_pierce":launch(id,target,20);line_shot(target,20,1)
		"marks_disengage":
			step_to(actor.position+actor.visual.global_basis.z*2)
			if has("marks_evade"):buffs.preserve_aim=0.5;add_count("aim",1)
			else:counters.aim=0
			if has("marks_reload"):actor.gain_fury(20)
		"marks_deadeye":
			launch(id,target,62)
		"pack_mark":hit(target,8);pet_target=target_id;marks[target_id]={"time":8.0,"stacks":1}
		"pack_bite":
			var bond=count("bond");counters.bond=0
			hit(target,14+bond*4+(8 if has("pack_flank") and pet_position.distance_to(actor.position)>2 else 0))
		"pack_recall":
			pet_recall=3;protect(6*count("bond"),4)
			if has("pack_mend"):heal(actor,5*count("bond"))
			counters.bond=0
		"pack_hunt":buffs.hunt=8.0
		"pack_pounce":
			var recipients=enemies(target.position,2);recipients.erase(target);recipients.push_front(target)
			for index in mini(3,recipients.size()):projectiles.append({"id":id,"target":recipients[index].actor_id,"power":22,"time":0.12+index*0.18})
			buffs.pounce=0.7;pet_target=target_id
		"frost_lance":launch(id,target,18)
		"ice_shatter":
			var spent=crystals;crystals=1 if spent==3 and has("frost_store") else 0
			hit(target,22+spent*8,spent>=2)
		"glacial_armor":protect(24,5);focus_time=6;counters.focus_extra=0.0;buffs.erase("frost_spent")
		"frost_glacier":
			for other in enemies(actor.position,3):
				var stacks=int(marks.get(other.actor_id,{}).get("stacks",0));marks.erase(other.actor_id);hit(other,18+stacks*12)
		"storm_bolt":launch(id,target,16)
		"storm_chain":
			var charge=count("charge");counters.charge=0
			var recipients=chain_targets(target,5 if has("storm_chain") else 3,2.3)
			for index in recipients.size():
				var origin: Vector3=actor.weapon_position() if index==0 else recipients[index-1].position+Vector3.UP*recipients[index-1].effect_height()
				launch(id,recipients[index],14+charge*4,origin)
			if has("storm_return") and recipients.size()==1:launch(id,target,10+charge*2)
		"storm_step":
			var origin: Vector3=actor.position;step_to(actor.position-actor.visual.global_basis.z*2)
			if has("storm_shield"):protect(count("charge")*6,4);counters.charge=0
			if has("storm_trail"):add_field("storm_trail",origin,1.5,5,3,1)
		"storm_judgment":launch(id,target,40+count("charge")*12);counters.charge=0
		"art_repeater":
			if has("art_burst"):
				for index in 3:launch(id,target,6)
			else:launch(id,target,16)
		"art_grenade","art_rocket":
			area(aim,float(skill.radius)*0.01,int(skill.power)+count("heat")/(5 if id=="art_grenade" else 2));counters.heat=0
			if id=="art_grenade" and has("art_shrapnel"):add_field("art_shrapnel",aim,1.7,4,3,1)
		"art_vent":
			if has("art_cooling"):actor.gain_fury(count("heat")/2)
			if has("art_armor"):protect(count("heat")/2,4)
			counters.heat=0
		"mech_turret":device=aim;device_time=16;device_tick=0.4
		"mech_beacon":beacon=aim;beacon_time=12
		"mech_repair":
			device_time=minf(16,device_time+6);heal(actor,12)
			if has("mech_repair"):
				for ally in allies(device,2):
					if ally!=actor:heal(ally,12)
		"mech_overdrive":
			buffs.overdrive=6.0
			if has("mech_overdrive"):device_time=16;beacon_time=12
		"mech_drone":buffs.drone=6.0;buffs.drone_tick=0.1
	actor.arena.effect(id,actor.actor_id,target_id,aim)

func after_tick() -> void:
	if buffs.has("drone") and not buffs.has("drone_tick"):
		buffs.drone_tick=0.7
		var targets=enemies(actor.position,6)
		if not targets.is_empty():hit(targets[0],8);actor.arena.projectile(actor.actor_id,targets[0].actor_id,Color("ffbd73"),"rivet_shot",0.2,0,actor.position+Vector3.UP*1.65)

func on_dash_hit(target) -> void:
	if spec()=="blood":
		add_bleed(target.actor_id)
		if has("blood_hunt"):
			for dot in dots:
				if dot.target==target.actor_id:dot.time=8
	if has("duel_rush"):actor.attack_time=0;basic_attack()
	if has("duel_parry"):protect(12,3)

func add_dot(id: String,target_id: int,power: int,duration: float,cap: int = 1) -> void:
	for dot in dots:
		if dot.id==id and dot.target==target_id:
			dot.time=duration;dot.stacks=mini(cap,int(dot.get("stacks",1))+1);return
	dots.append({"id":id,"target":target_id,"power":power,"time":duration,"tick":1.0,"stacks":1})

func add_bleed(target_id: int) -> void:
	add_dot("blood_rend",target_id,2,8,4 if has("blood_stack") else 3)

func consume_dots(target_id: int) -> int:
	var power=0
	for index in range(dots.size()-1,-1,-1):
		var dot=dots[index]
		if dot.target!=target_id:continue
		var ticks=maxi(0,1+floori((float(dot.time)-float(dot.tick)+0.00001)))
		var age=int(dot.get("age",0))
		for index2 in ticks:power+=(int(dot.power)+(mini(3,(age+index2+1)/3) if dot.id=="aff_agony" else 0))*int(dot.get("stacks",1))
		dots.remove_at(index)
	return power

func copy_dot(dot: Dictionary,target_id: int,duration: float) -> void:
	for existing in dots:
		if existing.id==dot.id and existing.target==target_id:
			existing.time=maxf(existing.time,duration);existing.stacks=maxi(int(existing.get("stacks",1)),int(dot.get("stacks",1)));return
	var copy=dot.duplicate(true);copy.target=target_id;copy.time=duration;copy.tick=dot_interval();dots.append(copy)

func spread_dead_dots() -> void:
	for dot in dots.duplicate(true):
		var source=actor.arena.actors.get(dot.target)
		if source==null or source.alive():continue
		var targets=enemies(source.position,2)
		for index in mini(2,targets.size()):copy_dot(dot,targets[index].actor_id,minf(8,dot.time))

func apply_mark(target_id: int) -> void:
	marks[target_id]={"stacks":mini(3,int(marks.get(target_id,{}).get("stacks",0))+1),"time":8.0}

func protect(amount: int,duration: float) -> void:
	actor.shield=maxi(actor.shield,amount);actor.guard_time=duration;actor.riposte=false

func enemies(point: Vector3,radius: float) -> Array:
	var result=actor.arena.actors.values().filter(func(other):return other.enemy and other.alive() and other.position.distance_to(point)<=radius)
	result.sort_custom(func(a,b):return a.position.distance_squared_to(point)<b.position.distance_squared_to(point))
	return result

func allies(point: Vector3,radius: float) -> Array:
	return actor.arena.living_players().filter(func(other):return other.position.distance_to(point)<=radius)

func lowest_ally(point: Vector3,radius: float):
	var result=allies(point,radius)
	result.sort_custom(func(a,b):return float(a.hp)/a.max_hp<float(b.hp)/b.max_hp)
	return result[0] if not result.is_empty() else null

func area(point: Vector3,radius: float,power: int) -> void:
	for other in enemies(point,radius):hit(other,power)

func chain_targets(first,limit: int,radius: float) -> Array:
	var result=[first]
	while result.size()<limit:
		var previous=result.back()
		var candidates=enemies(previous.position,radius).filter(func(other):return not result.has(other) and actor.arena.has_sight(previous,other))
		if candidates.is_empty():break
		result.append(candidates[0])
	return result

func step_to(point: Vector3) -> void:
	var offset: Vector3=point-actor.position
	actor.move_and_collide(offset)
	actor.position.x=clampf(actor.position.x,-10.5,10.5);actor.position.z=clampf(actor.position.z,-7.5,7.5);actor.position.y=0

func line_shot(target,power: int,limit: int) -> void:
	var direction: Vector3=actor.position.direction_to(target.position)
	var found=0
	for other in enemies(actor.position,8):
		if other==target:continue
		var offset: Vector3=other.position-actor.position
		var distance=offset.dot(direction)
		if distance>actor.position.distance_to(target.position) and (offset-direction*distance).length()<0.7 and actor.arena.has_sight(actor,other):
			launch("marks_pierce",other,power);found+=1
			if found>=limit:break

func tick_pet(delta: float) -> void:
	pet_recall=maxf(0,pet_recall-delta);pet_tick=maxf(0,pet_tick-delta)
	if buffs.has("pounce"):return
	var target=actor.arena.actors.get(pet_target if marks.has(pet_target) else actor.target_id)
	var destination: Vector3=actor.position+Vector3(0.7,0,0.5)
	if pet_recall<=0 and target!=null and target.enemy and target.alive() and actor.position.distance_to(target.position)<=8:destination=target.position+Vector3(0.7,0,0)
	if pet_position.distance_to(destination)>0.15:
		pet_position+=actor.arena.steer(pet_position,destination)*minf(4.5*delta,pet_position.distance_to(destination))
	if pet_recall<=0 and target!=null and target.alive() and target.enemy and pet_position.distance_to(target.position)<1.5 and pet_tick==0 and actor.arena.has_sight(actor,target):
		pet_tick=0.7 if buffs.has("hunt") or (has("pack_frenzy") and marks.has(target.actor_id)) else 1.1
		if hit(target,10 if buffs.has("hunt") else 6):add_count("bond",1,5)

func passive_status() -> String:
	if spec()=="frost":return "Gelo • Crítico %d%% • Cristais %d/3" % [roundi((0.2+marks.get(actor.target_id,{}).get("stacks",0)*0.1+(0.25 if focus_time>0 else 0))*100),crystals]
	if spec()=="holy":return "Luz • Graça %d/3 • Farol %.0f s" % [count("grace"),beacon_time]
	if spec()=="berserker":return "Berserker • Enfurecer %.1f s" % float(buffs.get("rage",0))
	var states={"affliction":"Tormento %d/6" % count("torment"),"destruction":"Ruína %d/3" % count("ruin"),"guardian":"Bloqueios %d/3" % count("blocks"),"duelist":"Cadência %d/3" % count("cadence"),"blood":"Sangramentos ativos: %d" % dots.size(),"precision":"Mira %d/3" % count("aim"),"pack":"Vínculo %d/5" % count("bond"),"frost":"Cristais %d/3" % crystals,"storm":"Carga %d/4" % count("charge"),"artillery":"Calor %d/100" % count("heat"),"mechanist":"Torreta %.0f s" % device_time}
	return TalentTree3D.title(actor.build)+" • "+states.get(spec(),data().resource+" %d" % actor.fury)

func pack() -> Dictionary:
	var state=super()
	state.merge({"counters":counters.duplicate(true),"buffs":buffs.duplicate(true),"marks":marks.duplicate(true),"crystals":crystals,"crystal_time":crystal_time,"focus_time":focus_time,"device":device,"device_time":device_time,"pet_position":pet_position,"pet_target":pet_target,"pet_recall":pet_recall})
	return state

func unpack(state: Dictionary) -> void:
	super(state)
	counters=state.get("counters",{}).duplicate(true);buffs=state.get("buffs",{}).duplicate(true);marks=state.get("marks",{}).duplicate(true)
	crystals=state.get("crystals",0);crystal_time=state.get("crystal_time",0);focus_time=state.get("focus_time",0)
	device=state.get("device",Vector3.ZERO);device_time=state.get("device_time",0)
	pet_position=state.get("pet_position",actor.position);pet_target=state.get("pet_target",0);pet_recall=state.get("pet_recall",0)
