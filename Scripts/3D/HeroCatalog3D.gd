class_name HeroCatalog3D
extends RefCounted

const ORDER = preload("res://Scripts/Data/CharacterProfiles.gd").PLAYERS
const DEFAULT_HERO = preload("res://Scripts/Data/CharacterProfiles.gd").DEFAULT_PLAYER
const RETIRED = preload("res://Scripts/Data/CharacterProfiles.gd").RETIRED_PLAYERS
const RIG_PARENTS = {"Neck":"Spine2", "Head":"Neck", "LeftClavicle":"Spine2", "RightClavicle":"Spine2",
	"LeftArm":"LeftClavicle", "RightArm":"RightClavicle", "LeftUpperArmTwist":"LeftArm", "RightUpperArmTwist":"RightArm",
	"LeftForeArmTwist":"LeftForeArm", "RightForeArmTwist":"RightForeArm", "LeftPalm":"LeftHand", "RightPalm":"RightHand"}
const MODEL_HEIGHTS = preload("res://Scripts/Data/CharacterProfiles.gd").HEIGHTS
static var sampling_materials: Dictionary = {}
const HEROES = {
	"Samira": {"name": "Samira Jarn", "class": "Viking", "role": "Viking • machado, feridas e escudo", "hp": 145, "damage": 8, "reach": 1.8, "interval": 1.0, "resource": "Valor", "cap": 100, "start": 0, "regen": 0, "color": "df995c", "skills": ["raider_cut", "raider_axe", "raider_cry", "raider_incursion"]},
	"Rafaelton": {"name": "Rafaelton John", "class": "Bard", "role": "Bardo • harmonia, ecos e apoio", "hp": 110, "damage": 6, "reach": 7.0, "interval": 1.2, "resource": "Mana", "cap": 100, "start": 100, "regen": 4, "color": "dfbf77", "skills": ["virt_note", "virt_chord", "virt_crescendo", "virt_encore"]},

	"Tiagolas": {"name": "Tiagolas", "class": "DualWarrior", "role": "Guerreiro • duas espadas", "hp": 140, "damage": 5, "reach": 1.55, "interval": 1.0, "resource": "Fúria", "cap": 100, "start": 0, "regen": 0, "color": "e5bb85", "skills": ["twin_cross", "steel_step", "blade_guard", "blade_dance"]},
	"Aurora": {"name": "Aurora", "class": "Warlock", "role": "Bruxa • maldições e dano contínuo", "hp": 100, "damage": 6, "reach": 6.5, "interval": 1.3, "resource": "Mana", "cap": 100, "start": 100, "regen": 3, "color": "b979ff", "skills": ["shadow_bolt", "corruption", "curse_of_death", "soul_reap"]},
	"SirGura": {"name": "Sir Gura", "class": "Warrior", "role": "Guerreiro • ímpeto e combate próximo", "hp": 150, "damage": 10, "reach": 1.6, "interval": 0.9, "resource": "Raiva", "cap": 100, "start": 0, "regen": 0, "color": "ffad68", "skills": ["charge", "cleave", "second_wind", "bladestorm"]},
	"Charger": {"name": "Charger", "class": "Paladin", "role": "Paladino • cura e proteção do grupo", "hp": 130, "damage": 8, "reach": 1.6, "interval": 1.1, "resource": "Poder sagrado", "cap": 5, "start": 2, "regen": 0, "color": "ffe299", "skills": ["holy_light", "judgement", "consecration", "divine_dawn"]},
	"Lulu": {"name": "Luluzinha", "class": "Hunter", "role": "Arqueira • precisão, veneno e áreas", "hp": 100, "damage": 8, "reach": 7.0, "interval": 1.15, "resource": "Foco", "cap": 100, "start": 100, "regen": 8, "color": "92deae", "skills": ["aimed_shot", "poison_arrow", "multishot", "arrow_rain"]},
	"Teo": {"name": "Téo", "class": "Engineer", "role": "Engenheiro • baliza e circuitos", "hp": 115, "damage": 7, "reach": 5.2, "interval": 1.1, "resource": "Pressão", "cap": 100, "start": 20, "regen": 0, "color": "ffa965", "skills": ["rivet_shot", "field_beacon", "valve_burst", "overload"]},
	"Gandalfalo": {"name": "Gandalfalo", "class": "IceMage", "role": "Mago de gelo • críticos e estilhaços", "hp": 110, "damage": 7, "reach": 6.5, "interval": 1.15, "resource": "Mana", "cap": 100, "start": 100, "regen": 4, "color": "7bd8f2", "skills": ["frost_lance", "ice_shatter", "glacial_armor", "blizzard"]}
}
const SHADOW = {
	"shadow_bolt": {"name": "Shadow Bolt", "cd": 4, "mana": 10, "cast": 1.0, "mode": "ENEMY", "range": 650, "power": 10, "radius": 0, "duration": 0, "color": "b979ff", "description": "Projétil sombrio: 10 de dano. Dot Master pode liberar um lançamento instantâneo."},
	"corruption": {"name": "Corruption", "cd": 2, "mana": 5, "cast": 0, "mode": "ENEMY", "range": 650, "power": 2, "radius": 0, "duration": 10, "color": "b979ff", "description": "Aplica 2 de dano por segundo por 10 s. Reaplicar renova seu próprio efeito."},
	"curse_of_death": {"name": "Curse of Death", "cd": 2, "mana": 5, "cast": 0, "mode": "ENEMY", "range": 650, "power": 2, "radius": 0, "duration": 10, "color": "cf86ff", "description": "Maldição: 2 de dano por segundo por 10 s. Combina com Corruption e Soul Reap."}
}
const FROST = {
	"frost_lance": {"name": "Lança de Gelo", "cd": 2, "mana": 10, "cast": 0.9, "mode": "ENEMY", "range": 650, "power": 18, "radius": 0, "duration": 0, "color": "7bd8f2", "description": "Projétil: 18 de dano. Ao acertar, aplica Resfriamento por 8 s: +10 pontos de chance de crítico por acúmulo, até 3. Críticos causam o dobro."},
	"ice_shatter": {"name": "Estilhaçar", "cd": 7, "mana": 15, "cast": 0, "mode": "ENEMY", "range": 650, "power": 22, "radius": 0, "duration": 0, "color": "c5f5ff", "description": "Instantâneo: 22 de dano +8 por Cristal de Gelo consumido. Consome até 3 cristais; com 2 ou mais, o crítico é garantido. Um novo crítico pode gerar outro cristal."},
	"glacial_armor": {"name": "Armadura Glacial", "cd": 18, "mana": 20, "cast": 0, "mode": "SELF", "range": 0, "power": 24, "radius": 0, "duration": 5, "color": "93cfff", "description": "Recebe 24 de escudo por 5 s e Precisão Glacial por 6 s: +25 pontos de chance de crítico. Use para preparar sua sequência de dano."},
	"blizzard": {"name": "Nevasca", "cd": 40, "mana": 35, "cast": 1.2, "mode": "GROUND", "range": 650, "power": 8, "radius": 220, "duration": 6, "color": "7bd8f2", "description": "Área de 2,2 m por 6 s: 8 de dano por segundo. Cada pulso pode critar e aplica Resfriamento. Críticos geram cristais e recuperam 3 Mana por alvo atingido."}
}

static func is_playable(id: String) -> bool: return id in ORDER

static func ability(id: String) -> Dictionary:
	if TalentTree3D.SKILLS.has(id):return TalentTree3D.ability(id)
	if FROST.has(id):
		return FROST[id]
	if SHADOW.has(id):
		return SHADOW[id]
	if preload("res://Scripts/Data/AbilityDefinitions.gd").MOVES.has(id):
		return preload("res://Scripts/Data/AbilityDefinitions.gd").MOVES[id]
	return preload("res://Scripts/Data/AbilityDefinitions.gd").DEFINITIONS.get(id, {})

static func model_path(id: String) -> String:
	return "res://Art3D/%s/%s.glb" % [id, id]

static func model_height(id: String) -> float:
	for definition in BossCatalog3D.DEFINITIONS.values():
		if definition.model==id and not MODEL_HEIGHTS.has(id): return float(definition.height)
	return MODEL_HEIGHTS.get(id, 1.8)

static func has_deformation_rig(skeleton: Skeleton3D) -> bool:
	if skeleton == null:return false
	for name in RIG_PARENTS:
		var bone = skeleton.find_bone(name)
		var parent = skeleton.find_bone(RIG_PARENTS[name])
		if bone < 0 or parent < 0 or skeleton.get_bone_parent(bone) != parent:return false
	return true

static func instantiate_model(id: String, skin_id: String = "original", render_meshes: bool = true) -> Node3D:
	var path = SkinCatalog3D.model_path(id, skin_id) if HEROES.has(id) else model_path(id)
	if not ResourceLoader.exists(path):
		path = model_path(id)
	var model = load(path).instantiate()
	if not render_meshes:
		# Keep the animated skeleton and sockets: projectile timing still uses
		# the same bones as a visible host. Only presentation nodes are removed.
		for mesh in model.find_children("*","MeshInstance3D",true,false):mesh.free()
		return model
	# Dedicated servers use the dummy renderer and need no texture sampling overrides.
	if DisplayServer.get_name() == "headless":
		return model
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var source = mesh.get_active_material(surface) as BaseMaterial3D
			if source == null:
				continue
			# Share immutable sampling overrides across previews and actors. Keeping
			# these resources alive also avoids GPU material churn on rapid swaps.
			var key = str(source.get_instance_id())
			if not sampling_materials.has(key):
				var material = source.duplicate() as BaseMaterial3D
				material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				preload("res://Scripts/3D/CharacterFinish3D.gd").finish(material)
				sampling_materials[key] = material
			mesh.set_surface_override_material(surface, sampling_materials[key])
	return model

static func passive(id: String) -> Dictionary:
	if id=="Samira":return {"name":"Valor do Fiorde","summary":"Básicos geram Valor; três cortes aplicam Feridas.","description":"Valor até 100. Saqueadora mantém Feridas próprias; Jarl bloqueia um cone frontal e gera ameaça tripla."}
	if id=="Rafaelton":return {"name":"Harmonia","summary":"Alterne 1 e 2 para reunir até 3 Harmonias.","description":"Harmonia dura 10 s. Bis repete ações elegíveis sem gerar recursos nem novas cópias. Maestro exige cura efetiva ou primeira absorção própria."}
	if id == "Gandalfalo":
		return {"name": "Zero Absoluto", "summary": "20% de crítico base; críticos dobram o dano, geram 1 cristal e recuperam 3 Mana.", "description": "Resfriamento aumenta em 10 pontos a chance de crítico por acúmulo, até 3, durante 8 s. Cada crítico efetivo gera 1 Cristal de Gelo (máx. 3, duram 10 s) e recupera 3 Mana. Estilhaçar consome cristais para ganhar dano e, com pelo menos 2, garantir um crítico. Marcas e cristais pertencem a cada Gandalfalo."}
	var result = preload("res://Scripts/Data/PassiveDefinitions.gd").definition(HEROES[id]["class"])
	if id == "Charger":
		result.summary = "Aura de 2,2 m: +15% de cura recebida e −5% de dano para você e aliados."
	return result

static func description(id: String) -> String:
	return preload("res://Scripts/3D/AbilityText3D.gd").description(id,ability(id))
