extends RefCounted

const SKILLS = ["fury_execute", "fury_cleave", "fury_rage", "fury_slam", "guard_bash", "guard_taunt", "guard_block", "guard_last", "guard_wall"]

static func apply(kit, id: String, target_id: int, aim: Vector3, skill: Dictionary, target) -> void:
	match id:
		"fury_execute":
			var wounded=target.hp<float(target.max_hp)*0.35
			kit.hit(target,24+(18 if wounded else 0))
			if wounded and kit.has("fury_execute"):kit.actor.gain_fury(15)
			if kit.has("fury_sweep"):
				for other in kit.enemies(target.position,1.5):
					if other!=target:kit.hit(other,12);break
		"fury_cleave":kit.area(kit.actor.position,1.6,18)
		"fury_rage":kit.buffs.rage=6.0;kit.counters.rage_extra=0.0
		"fury_slam":kit.step_to(aim);kit.area(kit.actor.position,1.8,42)
		"guard_bash":
			var blocks=kit.count("blocks");kit.counters.blocks=0
			if kit.has("guard_sweep"):kit.area(target.position,1.4,12+blocks*8)
			else:kit.hit(target,12+blocks*8)
			if kit.has("guard_recover"):kit.heal(kit.actor,blocks*4)
		"guard_taunt":
			for other in kit.enemies(target.position,2 if kit.has("guard_challenge") else 0.05):kit.actor.arena.taunt(kit.actor,other,5)
		"guard_block":kit.protect(32,5);kit.buffs.block=5.0
		"guard_last":
			kit.protect(45,6);kit.buffs.last_stand=6.0
			if kit.has("guard_last"):
				for ally in kit.allies(kit.actor.position,3):ally.protect(20,6)
		"guard_wall":kit.add_field(id,aim,2.3,0,6,1)
