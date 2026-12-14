extends RefCounted

const SKILLS = ["blood_hemorrhage", "duel_cross", "duel_step", "blood_step", "duel_flurry", "duel_execution", "blood_rend", "blood_leech"]

static func apply(kit, id: String, target_id: int, aim: Vector3, skill: Dictionary, target) -> void:
	match id:
		"blood_hemorrhage":
			var power=kit.consume_dots(target_id)
			if power>0:kit.hit(target,power)
			if kit.has("blood_burst") and target.alive():kit.actor.gain_fury(15)
		"duel_cross":
			var cadence=kit.count("cadence");kit.counters.cadence=1 if cadence==3 and kit.has("duel_refund") else 0
			if kit.has("duel_cleave"):kit.area(target.position,1.4,9+cadence*3);kit.hit(target,9+cadence*3)
			else:kit.hit(target,18+cadence*6)
			kit.actor.gain_fury(10)
		"duel_step","blood_step":
			kit.actor.dash_target=target_id;kit.actor.dash_time=1.0;kit.actor.dash_damage=int(skill.power);kit.actor.dash_gain=10
			kit.buffs[id]=1.2
		"duel_flurry":kit.buffs.flurry=5.0
		"duel_execution":
			for index in 4:kit.projectiles.append({"id":id,"target":target_id,"power":16,"final":index==3,"time":0.12+index*0.18,"reach":1.8})
		"blood_rend":kit.hit(target,4);kit.add_bleed(target_id)
		"blood_leech":
			for other in kit.enemies(kit.actor.position,2):
				for dot in kit.dots:
					if dot.target==other.actor_id:
						kit.dot_hit(dot,other);kit.heal(kit.actor,4)
						if kit.has("blood_heal"):kit.heal(kit.lowest_ally(kit.actor.position,3),4)
