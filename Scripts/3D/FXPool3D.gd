extends RefCounted

const Effect=preload("res://Scripts/3D/SkillFX3D.gd")
const MAX_RETAINED=32
var arena
var idle: Dictionary={}
var retained=0

func _init(owner) -> void:
	arena=owner

func acquire(kind: String,color: Color,profile: String = ""):
	var key=kind+":"+color.to_html()+":"+profile
	var effect
	if idle.has(key) and not idle[key].is_empty():
		effect=idle[key].pop_back()
		retained-=1
		arena.remove_child(effect)
		effect.reset()
	else:
		effect=Effect.new()
		effect.pool_key=key
		effect.build(kind,color,profile)
		for item in effect.parts:item.rest=item.node.transform
	return effect

func release(effect) -> void:
	if not is_instance_valid(effect) or effect.is_queued_for_deletion():return
	effect.stop_presentation()
	effect.get_parent().remove_child(effect)
	if retained>=MAX_RETAINED:
		effect.queue_free()
		return
	effect.hide()
	effect.transform=Transform3D.IDENTITY
	arena.add_child(effect)
	if not idle.has(effect.pool_key):idle[effect.pool_key]=[]
	idle[effect.pool_key].append(effect)
	retained+=1
