extends RefCounted

const SKILLS = ["frost_lance", "ice_shatter", "glacial_armor", "frost_glacier", "storm_bolt", "storm_chain", "storm_step", "storm_judgment"]

static func apply(kit, id: String, target_id: int, aim: Vector3, skill: Dictionary, target) -> void:
	match id:
		"frost_lance":kit.launch(id,target,18)
		"ice_shatter":
			var spent=kit.crystals;kit.crystals=1 if spent==3 and kit.has("frost_store") else 0
			kit.hit(target,22+spent*8,spent>=2)
		"glacial_armor":kit.protect(24,5);kit.focus_time=6;kit.counters.focus_extra=0.0;kit.buffs.erase("frost_spent")
		"frost_glacier":
			for other in kit.enemies(kit.actor.position,3):
				var stacks=int(kit.marks.get(other.actor_id,{}).get("stacks",0));kit.marks.erase(other.actor_id);kit.hit(other,18+stacks*12)
		"storm_bolt":kit.launch(id,target,16)
		"storm_chain":
			var charge=kit.count("charge");kit.counters.charge=0
			var recipients=kit.chain_targets(target,5 if kit.has("storm_chain") else 3,2.3)
			for index in recipients.size():
				var origin: Vector3=kit.actor.weapon_position() if index==0 else recipients[index-1].position+Vector3.UP*recipients[index-1].effect_height()
				kit.launch(id,recipients[index],14+charge*4,origin)
			if kit.has("storm_return") and recipients.size()==1:kit.launch(id,target,10+charge*2)
		"storm_step":
			var origin: Vector3=kit.actor.position;kit.step_to(kit.actor.position-kit.actor.visual.global_basis.z*2)
			if kit.has("storm_shield"):kit.protect(kit.count("charge")*6,4);kit.counters.charge=0
			if kit.has("storm_trail"):kit.add_field("storm_trail",origin,1.5,5,3,1)
		"storm_judgment":kit.launch(id,target,40+kit.count("charge")*12);kit.counters.charge=0
