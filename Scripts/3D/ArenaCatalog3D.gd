class_name ArenaCatalog3D
extends RefCounted

const IDS = ["ruins", "forge", "garden", "glacier", "coliseum", "dock"]
const MAPS = {
	"ruins": {"name":"Ruínas Arcanas", "description":"Desative os condutores quando Jefferson erguer a proteção rúnica.", "sun":"e8def8", "sky":"172035", "ground":"151e31", "energy":1.08, "obstacle_height":1.4,
		"objects":[{"name":"Condutor oeste", "point":Vector3(-6.8,0,-2)}, {"name":"Condutor leste", "point":Vector3(6.8,0,-2)}]},
	"forge": {"name":"Forja de Cobre", "description":"Abra válvulas para conter o vapor por 8 s e expor o núcleo do Ferreiro: +35% de dano recebido.", "sun":"ffe0b6", "sky":"30242b", "ground":"221c23", "energy":1.12, "obstacle_height":1.3,
		"objects":[{"name":"Válvula oeste", "point":Vector3(-6.4,0,4.8)}, {"name":"Válvula leste", "point":Vector3(6.4,0,4.8)}]},
	"garden": {"name":"Jardim da Lua", "description":"Espinhos ocupam setores. As flores purificam a maldição e restauram 8 PV.", "sun":"d7e4ff", "sky":"253d44", "ground":"31483e", "energy":.92, "obstacle_height":.9,
		"objects":[{"name":"Flor da Lua oeste", "point":Vector3(-7.2,0,3.7)}, {"name":"Flor da Lua leste", "point":Vector3(7.2,0,3.7)}]},
	"glacier": {"name":"Santuário Glacial", "description":"Feixes de cristais alternam corredores. Saia da faixa marcada antes do disparo.", "sun":"e8f4ff", "sky":"94b8ce", "ground":"789aae", "energy":1.03, "obstacle_height":1.3, "objects":[]},
	"coliseum": {"name":"Coliseu das Lâminas", "description":"Supere duas ondas de gladiadores e enfrente Jefferson. Desafio: interromper um Cataclismo.", "sun":"fff0d3", "sky":"9daeb9", "ground":"a38967", "energy":1.18, "obstacle_height":1.0, "objects":[]},
	"dock": {"name":"Porto da Tempestade", "description":"Desvie das descargas. Ative um para-raios para desviar o próximo raio para ele.", "sun":"c3ddf1", "sky":"304653", "ground":"142c3c", "energy":.90, "obstacle_height":1.25,
		"objects":[{"name":"Para-raios oeste", "point":Vector3(-6.8,0,-3.5)}, {"name":"Para-raios leste", "point":Vector3(6.8,0,-3.5)}]}
}

static func definition(id: String) -> Dictionary:
	return MAPS.get(id, MAPS.ruins)

static func obstacles(_id: String) -> Array:
	return [Rect2(Vector2(-4.475,-.975),Vector2(1.35,1.35)), Rect2(Vector2(3.125,-.975),Vector2(1.35,1.35))]

static func model_path(id: String) -> String:
	return "res://Art3D/Arenas/%s.glb" % id
