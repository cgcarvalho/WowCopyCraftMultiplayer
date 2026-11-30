extends RefCounted

const EFFECTS = {
	"corruption": {"name":"Corruption","icon":preload("res://Art/Skills/Corruption Icon.png"),"color":Color("b99be6"),"order":0},
	"curse_of_death": {"name":"Curse of Death","icon":preload("res://Art/Skills/Curse of Death Icon.png"),"color":Color("dc9ac5"),"order":1},
	"poison_arrow": {"name":"Poison Arrow","icon":preload("res://Art/Skills/Classes/poison_arrow.tres"),"color":Color("97dca7"),"order":2},
	"moon_curse": {"name":"Maldição da Lua","icon":null,"color":Color("b8caff"),"order":3}
}

static func for_actor(target: Node3D) -> Array:
	var result: Array = []
	var arena = target.arena
	if arena.phase!="active" or not target.alive():return result
	for source in arena.actors.values():
		if source.kit==null or not source.alive():continue
		for dot in source.kit.dots:
			if dot.target!=target.actor_id or dot.time<=0 or not EFFECTS.has(dot.id):continue
			result.append(entry(dot.id,source.actor_id,float(dot.time),target))
	if arena.selected_arena=="garden" and arena.rules.marks.get(target.actor_id,0)>0:
		result.append(entry("moon_curse",-1,float(arena.rules.marks[target.actor_id]),target))
	result.sort_custom(func(a,b):
		if a.own!=b.own:return a.own
		if a.order!=b.order:return a.order<b.order
		return a.source<b.source)
	var counts: Dictionary = {}
	for effect in result:counts[effect.id]=int(counts.get(effect.id,0))+1
	for effect in result:effect.duplicate_source=counts[effect.id]>1
	return result

static func entry(id: String, source: int, seconds: float, target: Node3D) -> Dictionary:
	var result = EFFECTS[id].duplicate()
	result.merge({"id":id,"source":source,"key":"%d:%s" % [source,id],"remaining":seconds,"own":source==target.multiplayer.get_unique_id()})
	return result

static func timer_text(seconds: float) -> String:
	return "%.1fs" % (maxf(.1,ceilf(seconds*10)/10)) if seconds<=3.0 else "%ds" % ceili(seconds)
