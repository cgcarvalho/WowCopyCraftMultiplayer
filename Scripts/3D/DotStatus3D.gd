extends RefCounted

const Icons=preload("res://Scripts/3D/SkillIcons3D.gd")

const EFFECTS = {
	"raider_cut":{"name":"Feridas do Fiorde","color":Color("e38d94"),"order":2},
	"corruption": {"name":"Corruption","color":Color("b99be6"),"order":0},
	"curse_of_death": {"name":"Curse of Death","color":Color("dc9ac5"),"order":1},
	"poison_arrow": {"name":"Poison Arrow","color":Color("97dca7"),"order":2},
	"aff_corruption":{"name":"Corrupção","color":Color("b99be6"),"order":0},
	"aff_agony":{"name":"Agonia","color":Color("dc9ac5"),"order":1},
	"blood_rend":{"name":"Dilacerar","color":Color("e38d94"),"order":2},
	"moon_curse": {"name":"Maldição da Lua","icon":null,"color":Color("b8caff"),"order":3}
}

var frame = -1
var phase = ""
var round_token = -1
var index: Dictionary = {}

func refresh(arena, force: bool = false) -> void:
	if not force and frame == Engine.get_process_frames() and phase==arena.phase and round_token==arena.round_id:return
	frame = Engine.get_process_frames()
	phase = arena.phase
	round_token = arena.round_id
	index = collect(arena)

func for_target(id: int) -> Array:
	return index.get(id, [])

static func collect(arena) -> Dictionary:
	var result: Dictionary = {}
	if not arena.is_simulating():return result
	for source in arena.actors.values():
		if source.kit==null or not source.alive():continue
		for dot in source.kit.dots:
			var target = arena.actors.get(dot.target)
			if target==null or not target.alive() or dot.time<=0 or not EFFECTS.has(dot.id):continue
			var status=entry(dot.id,source.actor_id,float(dot.time),target)
			status.stacks=int(dot.get("stacks",1))
			if not result.has(dot.target):result[dot.target]=[]
			result[dot.target].append(status)
	if arena.selected_arena=="garden":
		for id in arena.rules.marks:
			var target=arena.actors.get(id)
			if target==null or not target.alive() or arena.rules.marks[id]<=0:continue
			if not result.has(id):result[id]=[]
			result[id].append(entry("moon_curse",-1,float(arena.rules.marks[id]),target))
	for effects in result.values():sort_effects(effects)
	return result

static func sort_effects(effects: Array) -> void:
	effects.sort_custom(func(a,b):
		if a.own!=b.own:return a.own
		if a.order!=b.order:return a.order<b.order
		return a.source<b.source)
	var counts: Dictionary = {}
	for effect in effects:counts[effect.id]=int(counts.get(effect.id,0))+1
	for effect in effects:effect.duplicate_source=counts[effect.id]>1

# Standalone callers receive fresh data; frame caching is scoped to a UI batch.
static func for_actor(target: Node3D) -> Array:
	return collect(target.arena).get(target.actor_id, [])

static func entry(id: String, source: int, seconds: float, target: Node3D) -> Dictionary:
	var result = EFFECTS[id].duplicate()
	result.icon=Icons.icon(id) if id!="moon_curse" else null
	result.merge({"id":id,"source":source,"key":"%d:%s" % [source,id],"remaining":seconds,"own":source==target.multiplayer.get_unique_id()})
	return result

static func timer_text(seconds: float) -> String:
	return "%.1fs" % (maxf(.1,ceilf(seconds*10)/10)) if seconds<=3.0 else "%ds" % ceili(seconds)
