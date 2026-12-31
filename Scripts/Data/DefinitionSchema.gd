extends RefCounted

const REQUIRED = ["name","cd","mana","cast","mode","range","power","radius","duration","description","color"]

static func validate_ability(id: String, skill: Dictionary) -> Array[String]:
	var errors: Array[String]=[]
	for key in REQUIRED:
		if not skill.has(key):errors.append(id+": missing "+key)
	for key in ["cd","mana","cast","range","power","radius","duration"]:
		var value=skill.get(key)
		if not (value is int or value is float) or not is_finite(float(value)) or float(value)<0:
			errors.append(id+": invalid "+key)
	if skill.get("mode","") not in ["ENEMY","ALLY","GROUND","SELF"]:errors.append(id+": invalid mode")
	return errors

static func validate_catalog() -> Array[String]:
	var errors: Array[String]=[]
	var ids: Dictionary={}
	for hero in HeroCatalog3D.ORDER:
		for id in HeroCatalog3D.HEROES[hero].skills:ids[id]=true
	for spec in TalentTree3D.TREES:
		var tree: Dictionary=TalentTree3D.TREES[spec]
		if not HeroCatalog3D.HEROES.has(tree.hero) or tree.skills.size()!=4 or tree.nodes.size()!=3:errors.append(spec+": invalid tree")
		for pair in tree.nodes:
			if pair.size()!=2:errors.append(spec+": invalid talent pair")
		for id in tree.skills:ids[id]=true
		if not tree.alternate.is_empty():ids[tree.alternate]=true
		if tree.hero not in ["Aurora","Charger","Lulu"]:
			var dedicated={"Samira":preload("res://Scripts/3D/SamiraKit3D.gd").SKILLS,"Rafaelton":preload("res://Scripts/3D/RafaeltonKit3D.gd").SKILLS}
			var actions=dedicated[tree.hero] if dedicated.has(tree.hero) else preload("res://Scripts/3D/SpecializationKit3D.gd").ACTIONS[tree.hero].SKILLS
			var fields=["fury_storm","duel_blades","blood_dance","marks_rain","blizzard","storm_tempest","art_barrage"]
			for id in tree.skills+([tree.alternate] if not tree.alternate.is_empty() else []):
				if id not in actions and id not in fields:errors.append(spec+": no action executor for "+id)
	for id in ids:errors.append_array(validate_ability(id,HeroCatalog3D.ability(id)))
	return errors
