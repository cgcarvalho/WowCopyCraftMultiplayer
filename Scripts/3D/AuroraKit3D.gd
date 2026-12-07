extends "res://Scripts/3D/SpecializationKit3D.gd"

# Transient combat state is packed by SpecializationKit3D. Only the server rolls
# Trance, spends resources, changes cooldowns or applies the owner's curses.
var using_trance = false

func _init(owner_actor) -> void:
	super(owner_actor)
	proc_chance=0.10

func ability(id: String) -> Dictionary:
	var skill=TalentTree3D.build_ability(actor.build,id)
	if id=="aff_haunt" and buffs.has("haunt_proc") and cast_id!=id:skill.cast=0
	return skill

func can_move_cast() -> bool:
	return buffs.has("void_walk") and cast_id in ["dest_bolt","dest_chaos"]

func tick(delta: float) -> void:
	if not actor.multiplayer.is_server():return
	for dot in dots:dot.age=float(dot.get("age",0))+minf(delta,dot.time)
	super(delta)

func cast(id: String,target_id: int,aim: Vector3) -> String:
	# An instant cast commits synchronously. A proc arriving during a previous
	# normal cast stays available for the NEXT cast instead of being consumed.
	using_trance=id=="aff_haunt" and buffs.has("haunt_proc")
	var error=super(id,target_id,aim)
	using_trance=false
	return error

func requirement(id: String,_target_id: int) -> String:
	if id=="aff_epidemic" and not dots.any(func(dot):
		var target=actor.arena.actors.get(dot.target)
		return dot.time>0 and target!=null and target.alive()):
		return "Requer DoT ativo"
	return ""

func hit(target,power: int,guaranteed: bool = false) -> bool:
	last_critical=guaranteed
	return target!=null and actor.arena.hit(actor,target,power,guaranteed)

func projectile_style(id: String) -> String:
	return "chaos_bolt" if id=="dest_chaos" else "shadow_bolt"

func projectile_hit(projectile: Dictionary,target) -> bool:
	if projectile.id=="dest_chaos":
		var landed=false
		for other in enemies(target.position,1.6):
			landed=hit(other,int(projectile.power)) or landed
		actor.arena.effect("chaos_impact",actor.actor_id,target.actor_id)
		return landed
	if not hit(target,int(projectile.power)):return false
	if projectile.id=="aff_haunt":
		var spent=int(projectile.get("torment",0))
		if spent>0:marks[target.actor_id]={"stacks":spent,"time":6.0}
	if projectile.id=="dest_bolt":add_count("ruin",1)
	return true

func dot_interval(dot: Dictionary = {}) -> float:
	var haste=marks.get(dot.get("target",0),{})
	return 1.0/(1.0+int(haste.get("stacks",0))*0.2) if float(haste.get("time",0))>0 else 1.0

func dot_hit(dot: Dictionary,target) -> bool:
	var base=float(dot.power)
	if dot.id=="aff_agony":
		var event_age=maxf(0,float(dot.get("age",0))+minf(0,float(dot.tick)))
		base+=mini(3,floori((event_age+0.00001)/3.0))
	var multiplier=1.15 if has("aff_deep") else 1.0
	if buffs.has("epidemic"):multiplier*=float(ability("aff_epidemic").dot_bonus)+1.0
	# Carry fractional damage: +15% on a small DoT must not round away forever.
	var exact=base*multiplier+float(dot.get("fraction",0))
	var power=floori(exact+0.00001)
	dot.fraction=exact-power
	if not hit(target,power):return false
	if not buffs.has("torment_gate"):add_count("torment",1,6);buffs.torment_gate=1.0
	if has("aff_trance") and not buffs.has("trance_lock") and rng.randf()<proc_chance:
		buffs.haunt_proc=8.0;buffs.trance_lock=3.0;actor.cooldowns.aff_haunt=0
		actor.arena.effect("shadow_trance",actor.actor_id)
	if buffs.has("epidemic") and has("aff_whispers"):
		if not buffs.has("whisper_window"):
			buffs.whisper_window=1.0;counters.whisper_ticks=0
		if count("whisper_ticks")<2:
			add_count("whisper_ticks",1,2)
			actor.cooldowns.aff_haunt=maxf(0,float(actor.cooldowns.get("aff_haunt",0))-0.25)
	return true

func commit(id: String,target_id: int,aim: Vector3) -> void:
	var skill=ability(id)
	actor.fury-=int(skill.mana)
	actor.cooldowns[id]=float(skill.cd)
	if id=="aff_haunt" and buffs.has("haunt_proc") and not using_trance:actor.cooldowns[id]=0
	actor.play_action(id)
	var target=actor.arena.actors.get(target_id)
	match id:
		"aff_corruption","aff_agony":
			add_dot(id,target_id,int(skill.power),float(skill.duration))
		"aff_haunt":
			var spent=mini(3,count("torment"));add_count("torment",-spent,6)
			if using_trance:buffs.erase("haunt_proc")
			launch(id,target,int(skill.power));projectiles.back().torment=spent
		"aff_epidemic":
			for dot in dots:
				var recipient=actor.arena.actors.get(dot.target)
				if recipient!=null and recipient.alive():dot.time=float(ability(dot.id).duration)
			buffs.epidemic=8.0;counters.whisper_ticks=0;buffs.erase("whisper_window")
		"dest_bolt":
			launch(id,target,int(skill.power))
		"dest_chaos":
			var spent=count("ruin")
			var power=roundi((int(skill.power)+spent*12)*(float(skill.full_ruin_multiplier) if spent==3 else 1.0))
			if buffs.has("overflow_ruin"):buffs.erase("overflow_ruin")
			else:counters.ruin=0
			launch(id,target,power)
		"dest_veil":
			protect(int(skill.power),float(skill.duration));buffs.void_walk=float(skill.move_duration)
		"dest_cataclysm":
			area(aim,2.5,int(skill.power));counters.ruin=3
			if has("dest_overflow"):buffs.overflow_ruin=8.0
	actor.arena.effect(id,actor.actor_id,target_id,aim)

func passive_status() -> String:
	if spec()=="affliction":
		return "Tormento %d/6 • R %.1f s%s" % [count("torment"),float(buffs.get("epidemic",0)),"\nAssombrar instantâneo" if buffs.has("haunt_proc") else ""]
	return "Ruína %d/3 • Véu %.1f s%s" % [count("ruin"),float(buffs.get("void_walk",0)),"\nEsfera preserva Ruína" if buffs.has("overflow_ruin") else ""]
