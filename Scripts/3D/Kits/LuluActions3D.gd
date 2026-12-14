extends RefCounted

const SKILLS = ["marks_aim", "marks_pierce", "marks_disengage", "marks_deadeye", "pack_mark", "pack_bite", "pack_recall", "pack_hunt", "pack_pounce"]

static func apply(kit, id: String, target_id: int, aim: Vector3, skill: Dictionary, target) -> void:
	match id:
		"marks_aim":
			var aim_count=kit.count("aim");kit.counters.aim=0;kit.launch(id,target,26+aim_count*7)
			if kit.has("marks_pierce") and aim_count>0:kit.line_shot(target,13,1)
		"marks_pierce":kit.launch(id,target,20);kit.line_shot(target,20,1)
		"marks_disengage":
			kit.step_to(kit.actor.position+kit.actor.visual.global_basis.z*2)
			if kit.has("marks_evade"):kit.buffs.preserve_aim=0.5;kit.add_count("aim",1)
			else:kit.counters.aim=0
			if kit.has("marks_reload"):kit.actor.gain_fury(20)
		"marks_deadeye":
			kit.launch(id,target,62)
		"pack_mark":kit.hit(target,8);kit.pet_target=target_id;kit.marks[target_id]={"time":8.0,"stacks":1}
		"pack_bite":
			var bond=kit.count("bond");kit.counters.bond=0
			kit.hit(target,14+bond*4+(8 if kit.has("pack_flank") and kit.pet_position.distance_to(kit.actor.position)>2 else 0))
		"pack_recall":
			kit.pet_recall=3;kit.protect(6*kit.count("bond"),4)
			if kit.has("pack_mend"):kit.heal(kit.actor,5*kit.count("bond"))
			kit.counters.bond=0
		"pack_hunt":kit.buffs.hunt=8.0
		"pack_pounce":
			var recipients=kit.enemies(target.position,2);recipients.erase(target);recipients.push_front(target)
			for index in mini(3,recipients.size()):kit.projectiles.append({"id":id,"target":recipients[index].actor_id,"power":22,"time":0.12+index*0.18})
			kit.buffs.pounce=0.7;kit.pet_target=target_id
