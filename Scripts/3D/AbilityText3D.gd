extends RefCounted

# Explicit distance substitutions preserve unrelated numbers such as damage,
# duration, costs and stack limits. New descriptions should format units directly.
const DISTANCES = {
	"steel_step":{"360 unidades":"3,60 m"},
	"blade_guard":{"até 180 por":"até 1,80 m por"},
	"blade_dance":{"até 150 a":"até 1,50 m a"},
	"field_beacon":{"raio 165":"raio 1,65 m"},
	"valve_burst":{"raio 125":"raio 1,25 m"},
	"overload":{"até 480":"até 4,80 m","raio 175":"raio 1,75 m"}
}

static func description(id: String, skill: Dictionary) -> String:
	var text: String=skill.get("description","")
	for phrase in DISTANCES.get(id,{}):text=text.replace(phrase,DISTANCES[id][phrase])
	return text
