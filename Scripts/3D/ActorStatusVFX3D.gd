extends Node3D

var actor
var marks: Dictionary = {}
var empowered: Dictionary = {}
var refresh_time := 0.0
var shield_effect: Node3D
var machine_effect: Node3D

func _ready() -> void:
	actor=get_parent()
	if not EffekseerVFX3D.available():set_process(false)

func clear_marks() -> void:
	for node in marks.values():node.queue_free()
	marks.clear()
	empowered.clear()
	if shield_effect!=null:shield_effect.queue_free();shield_effect=null
	if machine_effect!=null:machine_effect.queue_free();machine_effect=null

func _process(delta: float) -> void:
	if not actor.alive() or not actor.arena.is_simulating() or actor.dormant:
		clear_marks()
		return
	var pulse=1.12+.08*sin(Time.get_ticks_msec()*.008)
	for id in marks:marks[id].scale=Vector3.ONE*.9*(pulse if empowered.has(id) else 1.0)
	refresh_time-=delta
	if refresh_time>0:return
	refresh_time=.15
	actor.arena.dot_status.refresh(actor.arena)
	var wanted: Dictionary={}
	empowered.clear()
	for status in actor.arena.dot_status.for_target(actor.actor_id):
		var id=EffekseerVFX3D.event_asset(status.id)
		if status.id=="blood_rend":id="blood_dot"
		if not id.is_empty():wanted[id]=true
		var source=actor.arena.actors.get(status.source)
		if source!=null and source.build.get("spec","")=="affliction" and source.kit.buffs.has("epidemic"):empowered[id]=true
	for id in marks.keys():
		if not wanted.has(id):marks[id].queue_free();marks.erase(id)
	for id in wanted:
		if not marks.has(id):
			var effect=EffekseerVFX3D.attach(self,id,true,.9)
			if effect!=null:
				effect.position.y=actor.effect_height()*.55
				marks[id]=effect
	var protected_=actor.shield+actor.aux_shield>0
	if protected_ and shield_effect==null:
		shield_effect=EffekseerVFX3D.attach(self,"frost_armor" if actor.hero_id=="Gandalfalo" else "holy_guard",true,.8)
	if not protected_ and shield_effect!=null:shield_effect.queue_free();shield_effect=null
	var hot=actor.hero_id=="Teo" and actor.kit!=null and actor.kit.has_method("count") and (actor.kit.count("heat")>=60 or actor.kit.buffs.has("overdrive"))
	if hot and machine_effect==null:
		machine_effect=EffekseerVFX3D.attach(self,"overheat",true,.6)
	if machine_effect!=null:
		machine_effect.position=to_local(actor.weapon_position())
		if not hot:machine_effect.queue_free();machine_effect=null
