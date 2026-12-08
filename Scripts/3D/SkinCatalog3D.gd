class_name SkinCatalog3D
extends RefCounted

const ORIGINAL = "original"
const PROFILE_PATH = "user://hero_skins_3d.cfg"
const AURORA = ["original", "scarlet", "eclipse", "explorer", "snow", "twilight"]
const CHARGER = ["original", "gladiator", "winter", "dunes", "brewmaster", "noble"]
const SKINS = {
	"original": {"name": "Original", "description": "A roupa clássica da Aurora, com chapéu roxo e escudo de coração."},
	"scarlet": {"name": "Capuz Escarlate", "description": "Capuz vermelho, couro de aventureira e cajado rústico."},
	"eclipse": {"name": "Herdeira do Eclipse", "description": "Diadema lunar, vestido em camadas e detalhes prateados."},
	"explorer": {"name": "Exploradora Arcana", "description": "Macacão, óculos de viagem e bolsas de pergaminhos."},
	"snow": {"name": "Bruxinha das Neves", "description": "Casaco de inverno, capuz felpudo e cachecol violeta."},
	"twilight": {"name": "Feiticeira do Crepúsculo", "description": "Mangas amplas, faixa na cintura e cajado de lanterna."},
	"gladiator": {"name": "Gladiador Solar", "description": "Couro e bronze, braços livres, martelo de arena e escudo de leão."},
	"winter": {"name": "Explorador do Inverno", "description": "Parka acolchoada, peles, luvas de lã e equipamento de gelo."},
	"dunes": {"name": "Andarilho das Dunas", "description": "Turbante, tecidos soltos, areia mágica e escudo de vime."},
	"brewmaster": {"name": "Mestre Cervejeiro", "description": "Avental de trabalho, martelo de barril e escudo com torneira."},
	"noble": {"name": "Nobre da Corte", "description": "Veludo bordado, mangas bufantes, boina e escudo de grifo."}
}

static func choices(hero: String) -> Array:
	if hero == "Aurora": return AURORA.duplicate()
	if hero == "Charger": return CHARGER.duplicate()
	return [ORIGINAL]

static func valid(hero: String, id: String) -> bool:
	return HeroCatalog3D.HEROES.has(hero) and id in choices(hero)

static func normalize(hero: String, id: String) -> String:
	return id if valid(hero, id) else ORIGINAL

static func definition(hero: String, id: String) -> Dictionary:
	if hero == "Charger" and normalize(hero, id) == ORIGINAL:
		return {"name": "Original", "description": "Armadura clássica do Charger, martelo de guerra e escudo do sol."}
	return SKINS[normalize(hero, id)].duplicate()

static func model_path(hero: String, id: String) -> String:
	var safe_id = normalize(hero, id)
	if hero in ["Aurora", "Charger"] and safe_id != ORIGINAL:
		return "res://Art3D/%s/Skins/%s.glb" % [hero, safe_id]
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
