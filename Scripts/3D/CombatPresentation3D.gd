extends Node3D

var actor
var ribbons: Array[MeshInstance3D] = []
var samples: Array = [[], []]
var focus: Node3D
var age = 0.0
var last_serial = -1
var ribbon_buffers: Array = []
var cast_vfx: Node3D
var cast_style = ""
var rocket: Node3D

func _ready() -> void:
	actor = get_parent()
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	set_as_top_level(true)
	global_transform = Transform3D.IDENTITY
	for index in 2:
		var ribbon = MeshInstance3D.new()
		ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var buffer=preload("res://Scripts/3D/RibbonMesh3D.gd").new()
		ribbon.mesh = buffer.mesh
		ribbon_buffers.append(buffer)
		var material = ShaderMaterial.new()
		material.shader=preload("res://Art3D/Spells/ProjectileRibbon.gdshader")
		material.set_shader_parameter("use_vertex_color",true)
		material.set_shader_parameter("emission_strength",1.8)
		ribbon.material_override = material
		add_child(ribbon)
		ribbons.append(ribbon)
	focus = Node3D.new()
	add_child(focus)
	for index in 2:
		var ring = Tiagolas3D.torus(0.10 + index * 0.055, Color(HeroCatalog3D.HEROES[actor.hero_id].color))
		ring.rotation.x = PI * 0.5 * index
		focus.add_child(ring)

func _process(delta: float) -> void:
	age += delta
	var active = actor.alive() and actor.arena.is_simulating()
	if actor.pose_serial != last_serial:
		for history in samples:
			history.clear()
		last_serial = actor.pose_serial
	var time = maxf(0, actor.pose_duration - actor.pose_time)
	var spinning = actor.pose in ["blade_dance", "bladestorm","fury_storm","duel_blades","blood_dance"] and actor.pose_time > 0
	for index in 2:
		var slash = false
		if active and actor.pose_time > 0 and actor.hero_id in ["Tiagolas", "SirGura", "Charger", "Samira"]:
			if spinning:
				slash = index == 0 or actor.hero_id == "Tiagolas"
			elif actor.pose == "attack":
				slash = time >= (0.21 if index == 1 else 0.04) and time <= (0.43 if index == 1 else 0.26) and (index == 0 or actor.hero_id == "Tiagolas")
			elif actor.pose in ["twin_cross", "cleave", "judgement","duel_cross","blood_rend","blood_hemorrhage","fury_cleave","fury_execute","venge_strike","venge_reckoning","guard_bash","raider_cut","raider_incursion","jarl_strike"]:
				slash = time <= 0.30 and (index == 0 or actor.hero_id == "Tiagolas")
		if slash:
			var tip = actor.weapon_position(index == 1)
			var center = actor.global_position + Vector3.UP * actor.effect_height()
			samples[index].append({"tip": tip, "base": tip.lerp(center, 0.38), "age": age})
		while not samples[index].is_empty() and (not active or age - samples[index][0].age > 0.14 or samples[index].size() > 16):
			samples[index].pop_front()
		update_ribbon(index)
	focus.visible = active and actor.pose.begins_with("prepare_") and actor.pose_time > 0
	if focus.visible:
		var style = EffekseerVFX3D.cast_asset(actor.hero_id,actor.build.get("spec",""))
		if style!=cast_style:
			if cast_vfx != null:cast_vfx.queue_free()
			cast_style=style
			cast_vfx=EffekseerVFX3D.attach(focus,style,true,.7)
			if cast_vfx!=null:
				for child in focus.get_children():
					if child is MeshInstance3D:child.hide()
		focus.global_position = actor.weapon_position(actor.hero_id in ["Charger","Rafaelton"])
		focus.rotation = Vector3(age * 2, age * 4, age)
		focus.scale = Vector3.ONE * (0.85 + sin(age * 9) * 0.10 + 0.25 * time / maxf(0.01, actor.pose_duration))
	update_rocket(active)

func update_rocket(active: bool) -> void:
	var launching=active and actor.pose=="prepare_art_rocket" and actor.pose_time>0 and actor.pose_time<=.18 and actor.action_point.is_finite()
	if not launching:
		if rocket!=null:rocket.queue_free();rocket=null
		return
	if rocket==null:
		rocket=Node3D.new()
		add_child(rocket)
		var shell=MeshInstance3D.new()
		var mesh=CapsuleMesh.new();mesh.radius=.045;mesh.height=.25
		shell.mesh=mesh;shell.rotation.x=PI*.5
		var mat=StandardMaterial3D.new();mat.albedo_color=Color("675b4c");mat.metallic=.6
		shell.material_override=mat;rocket.add_child(shell)
		EffekseerVFX3D.attach(rocket,"rocket_flight",true,.75)
	rocket.global_position=actor.weapon_position().lerp(actor.action_point+Vector3.UP*.15,1-actor.pose_time/.18)
	var direction=actor.action_point+Vector3.UP*.15-rocket.global_position
	if direction.length_squared()>.00001:rocket.look_at(rocket.global_position+direction,Vector3.FORWARD if absf(direction.normalized().dot(Vector3.UP))>.98 else Vector3.UP)

func update_ribbon(index: int) -> void:
	var color = Color("fff0c4") if actor.hero_id != "Charger" else Color("ffde86")
	if actor.build.get("spec","")=="blood":color=Color("cf6279")
	ribbons[index].visible = ribbon_buffers[index].update(samples[index],age,color)
