extends RefCounted

const SKILLS = ["prot_throw", "prot_ground", "prot_aegis", "prot_sanctuary", "prot_verdict", "holy_mend", "holy_beacon", "holy_pulse", "holy_dawn", "holy_communion"]

static func apply(kit, id: String, target_id: int, aim: Vector3, skill: Dictionary, target) -> void:
	match id:
		"prot_throw":
			var recipients=kit.chain_targets(target,3 if kit.has("prot_chain") else 1,1.8)
			for index in recipients.size():kit.launch(id,recipients[index],14)
		"prot_ground":kit.add_field(id,aim,2,4,6,1)
		"prot_aegis":
			kit.protect(32,5);kit.buffs.erase("resolve_spent")
			if kit.has("prot_share"):
				for ally in kit.allies(kit.actor.position,2.5):
					if ally!=kit.actor:ally.protect(12,5)
		"prot_sanctuary":
			kit.protect(30,6);kit.buffs.sanctuary=6.0
			for other in kit.enemies(kit.actor.position,3):kit.actor.arena.taunt(kit.actor,other,5)
		"prot_verdict":
			var before=target.hp+target.shield+target.aux_shield
			kit.hit(target,36);kit.protect(before-target.hp-target.shield-target.aux_shield,5);kit.actor.arena.taunt(kit.actor,target,5)
		"holy_mend":
			kit.buffs.erase("grace_proc")
			if kit.heal(target,16)>0:kit.actor.gain_fury(1)
		"holy_beacon":
			if kit.pet_target==target_id and kit.beacon_time>0 and kit.has("holy_beacon"):kit.heal(target,10)
			kit.pet_target=target_id;kit.beacon_time=10
		"holy_pulse","holy_dawn":
			for ally in kit.allies(kit.actor.position,float(skill.radius)*0.01):
				kit.heal(ally,int(skill.power))
				if id=="holy_pulse" and kit.has("holy_shield"):ally.protect(8,3)
			if id=="holy_dawn" and kit.has("holy_dawn"):kit.add_field("holy_afterglow",kit.actor.position,4,3,4,1)
		"holy_communion":
			kit.add_field(id,kit.actor.position,4,12,4,1);kit.cast_id=id;kit.cast_remaining=4.0
