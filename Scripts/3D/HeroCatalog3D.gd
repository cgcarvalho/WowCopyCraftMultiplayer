class_name HeroCatalog3D
extends RefCounted

const ORDER = ["Tiagolas", "Aurora", "SirGura", "Charger", "Lulu", "Teo"]
const MODEL_HEIGHTS = {"Tiagolas": 1.80, "Aurora": 1.18, "SirGura": 1.80, "Charger": 1.85, "Lulu": 1.75, "Teo": 1.78, "Jefferson": 2.65, "BronzeGladiator": 1.85}
const HEROES = {
	"Tiagolas": {"name": "Tiagolas", "class": "DualWarrior", "role": "Guerreiro • duas espadas", "hp": 140, "damage": 5, "reach": 1.55, "interval": 1.0, "resource": "Fúria", "cap": 100, "start": 0, "regen": 0, "color": "e5bb85", "skills": ["twin_cross", "steel_step", "blade_guard", "blade_dance"]},
	"Aurora": {"name": "Aurora", "class": "Warlock", "role": "Bruxa • maldições e dano contínuo", "hp": 100, "damage": 6, "reach": 6.5, "interval": 1.3, "resource": "Mana", "cap": 100, "start": 100, "regen": 3, "color": "b979ff", "skills": ["shadow_bolt", "corruption", "curse_of_death", "soul_reap"]},
	"SirGura": {"name": "Sir Gura", "class": "Warrior", "role": "Guerreiro • ímpeto e combate próximo", "hp": 150, "damage": 10, "reach": 1.6, "interval": 0.9, "resource": "Raiva", "cap": 100, "start": 0, "regen": 0, "color": "ffad68", "skills": ["charge", "cleave", "second_wind", "bladestorm"]},
	"Charger": {"name": "Charger", "class": "Paladin", "role": "Paladino • cura e proteção do grupo", "hp": 130, "damage": 8, "reach": 1.6, "interval": 1.1, "resource": "Poder sagrado", "cap": 5, "start": 2, "regen": 0, "color": "ffe299", "skills": ["holy_light", "judgement", "consecration", "divine_dawn"]},
	"Lulu": {"name": "Luluzinha", "class": "Hunter", "role": "Arqueira • precisão, veneno e áreas", "hp": 100, "damage": 8, "reach": 7.0, "interval": 1.15, "resource": "Foco", "cap": 100, "start": 100, "regen": 8, "color": "92deae", "skills": ["aimed_shot", "poison_arrow", "multishot", "arrow_rain"]},
	"Teo": {"name": "Téo", "class": "Engineer", "role": "Engenheiro • baliza e circuitos", "hp": 115, "damage": 7, "reach": 5.2, "interval": 1.1, "resource": "Pressão", "cap": 100, "start": 20, "regen": 0, "color": "ffa965", "skills": ["rivet_shot", "field_beacon", "valve_burst", "overload"]}
}
const SHADOW = {
	"shadow_bolt": {"name": "Shadow Bolt", "cd": 4, "mana": 10, "cast": 1.0, "mode": "ENEMY", "range": 650, "power": 10, "radius": 0, "duration": 0, "color": "b979ff", "description": "Projétil sombrio: 10 de dano. Dot Master pode liberar um lançamento instantâneo."},
	"corruption": {"name": "Corruption", "cd": 2, "mana": 5, "cast": 0, "mode": "ENEMY", "range": 650, "power": 2, "radius": 0, "duration": 10, "color": "b979ff", "description": "Aplica 2 de dano por segundo por 10 s. Reaplicar renova seu próprio efeito."},
	"curse_of_death": {"name": "Curse of Death", "cd": 2, "mana": 5, "cast": 0, "mode": "ENEMY", "range": 650, "power": 2, "radius": 0, "duration": 10, "color": "cf86ff", "description": "Maldição: 2 de dano por segundo por 10 s. Combina com Corruption e Soul Reap."}
}

static func ability(id: String) -> Dictionary:
	if SHADOW.has(id):
		return SHADOW[id]
	if DualWarriorAbility.MOVES.has(id):
		return DualWarriorAbility.MOVES[id]
	return HeroAbility.DEFINITIONS.get(id, {})

static func model_path(id: String) -> String:
	return "res://Art3D/%s/%s.glb" % [id, id]

static func model_height(id: String) -> float:
	return MODEL_HEIGHTS.get(id, 1.8)

static func instantiate_model(id: String) -> Node3D:
	var model = load(model_path(id)).instantiate()
	# Dedicated servers use the dummy renderer and need no texture sampling overrides.
	if DisplayServer.get_name() == "headless":
		return model
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var source = mesh.get_active_material(surface) as BaseMaterial3D
			if source == null:
				continue
			var material = source.duplicate() as BaseMaterial3D
			material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			mesh.set_surface_override_material(surface, material)
	return model

static func passive(id: String) -> Dictionary:
	var result = ClassPassives.definition(HEROES[id]["class"])
	if id == "Charger":
		result.summary = "Aura de 2,2 m: +15% de cura recebida e −5% de dano para você e aliados."
	return result

static func description(id: String) -> String:
	var text: String = ability(id).get("description", "")
	for units in [750, 700, 650, 590, 550, 500, 480, 360, 240, 210, 185, 180, 175, 165, 155, 150, 140, 130, 125, 120, 115]:
		text = text.replace(str(units) + " unidades", "%.2f m" % (units * 0.01))
		text = text.replace(str(units), "%.2f m" % (units * 0.01))
	return text
