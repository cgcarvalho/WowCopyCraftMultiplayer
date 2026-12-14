extends RefCounted

const SKILLS = ["art_repeater", "art_grenade", "art_rocket", "art_vent", "mech_turret", "mech_beacon", "mech_repair", "mech_overdrive", "mech_drone"]

static func apply(kit, id: String, target_id: int, aim: Vector3, skill: Dictionary, target) -> void:
	match id:
		"art_repeater":
			if kit.has("art_burst"):
				for index in 3:kit.launch(id,target,6)
			else:kit.launch(id,target,16)
		"art_grenade","art_rocket":
			kit.area(aim,float(skill.radius)*0.01,int(skill.power)+kit.count("heat")/(5 if id=="art_grenade" else 2));kit.counters.heat=0
			if id=="art_grenade" and kit.has("art_shrapnel"):kit.add_field("art_shrapnel",aim,1.7,4,3,1)
		"art_vent":
			if kit.has("art_cooling"):kit.actor.gain_fury(kit.count("heat")/2)
			if kit.has("art_armor"):kit.protect(kit.count("heat")/2,4)
			kit.counters.heat=0
		"mech_turret":kit.device=aim;kit.device_time=16;kit.device_tick=0.4
		"mech_beacon":kit.beacon=aim;kit.beacon_time=12
		"mech_repair":
			kit.device_time=minf(16,kit.device_time+6);kit.heal(kit.actor,12)
			if kit.has("mech_repair"):
				for ally in kit.allies(kit.device,2):
					if ally!=kit.actor:kit.heal(ally,12)
		"mech_overdrive":
			kit.buffs.overdrive=6.0
			if kit.has("mech_overdrive"):kit.device_time=16;kit.beacon_time=12
		"mech_drone":kit.buffs.drone=6.0;kit.buffs.drone_tick=0.1