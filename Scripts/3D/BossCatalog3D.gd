class_name BossCatalog3D
extends RefCounted

const DEFINITIONS = {
	"camp_dummy":{"name":"Manequim de treino","model":"CampDummy","color":"b8caad","height":2.05,"spells":[]},
	"boss":{"name":"Jefferson, o Arcanista","model":"Jefferson","color":"b979ff","height":2.65,"spells":["rupture","lance","channel"]},
	"colossus":{"name":"Ferreiro Colossal","model":"ForgeColossus","color":"ff984e","height":2.85,"spells":["hammer","furnace","overheat"]},
	"admiral":{"name":"Almirante da Tempestade","model":"StormAdmiral","color":"78dcff","height":2.55,"spells":["broadside","tide","storm_mark"]},
	"dummy":{"name":"Alvo de treinamento","model":"BronzeGladiator","color":"b8caad","height":1.8,"spells":[]}
}

static func definition(kind: String) -> Dictionary:
	return DEFINITIONS.get(kind,DEFINITIONS.boss)

static func for_arena(id: String) -> String:
	return "colossus" if id == "forge" else ("admiral" if id == "dock" else "boss")

static func health(players: int) -> int:
	return 600 + maxi(0,players-1)*400
