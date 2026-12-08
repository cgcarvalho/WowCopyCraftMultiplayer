class_name SkinCatalog3D
extends RefCounted

const ORIGINAL = "original"
const PROFILE_PATH = "user://hero_skins_3d.cfg"
const AURORA = ["original", "scarlet", "eclipse", "explorer", "snow", "twilight"]
const SKINS = {
	"original": {"name": "Original", "description": "A roupa clássica da Aurora, com chapéu roxo e escudo de coração."},
	"scarlet": {"name": "Capuz Escarlate", "description": "Capuz vermelho, couro de aventureira e cajado rústico."},
	"eclipse": {"name": "Herdeira do Eclipse", "description": "Diadema lunar, vestido em camadas e detalhes prateados."},
	"explorer": {"name": "Exploradora Arcana", "description": "Macacão, óculos de viagem e bolsas de pergaminhos."},
	"snow": {"name": "Bruxinha das Neves", "description": "Casaco de inverno, capuz felpudo e cachecol violeta."},
	"twilight": {"name": "Feiticeira do Crepúsculo", "description": "Mangas amplas, faixa na cintura e cajado de lanterna."}
}

static func choices(hero: String) -> Array:
	return AURORA.duplicate() if hero == "Aurora" else [ORIGINAL]

static func valid(hero: String, id: String) -> bool:
	return HeroCatalog3D.HEROES.has(hero) and id in choices(hero)

static func normalize(hero: String, id: String) -> String:
	return id if valid(hero, id) else ORIGINAL

static func definition(hero: String, id: String) -> Dictionary:
	return SKINS[normalize(hero, id)].duplicate()

static func model_path(hero: String, id: String) -> String:
	var safe_id = normalize(hero, id)
	if hero == "Aurora" and safe_id != ORIGINAL:
		return "res://Art3D/Aurora/Skins/%s.glb" % safe_id
	return "res://Art3D/%s/%s.glb" % [hero, hero]

static func available(hero: String, id: String) -> bool:
	return valid(hero, id) and ResourceLoader.exists(model_path(hero, id))

static func load_choices(path: String = PROFILE_PATH) -> Dictionary:
	var config = ConfigFile.new()
	var result: Dictionary = {}
	if config.load(path) != OK:
		return result
	for hero in HeroCatalog3D.ORDER:
		var value = config.get_value("skins", hero, ORIGINAL)
		result[hero] = normalize(hero, value if value is String else ORIGINAL)
	return result

static func save_choices(values: Dictionary, path: String = PROFILE_PATH) -> Error:
	var config = ConfigFile.new()
	for hero in HeroCatalog3D.ORDER:
		var value = values.get(hero, ORIGINAL)
		config.set_value("skins", hero, normalize(hero, value if value is String else ORIGINAL))
	return config.save(path)
