extends Node3D

var actor
var ribbons: Array[MeshInstance3D] = []
var samples: Array = [[], []]
var focus: Node3D
var age = 0.0
var last_serial = -1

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
		ribbon.mesh = ArrayMesh.new()
		var material = StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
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
	var active = actor.alive() and actor.arena.phase == "active"
	if actor.pose_serial != last_serial:
		for history in samples:
			history.clear()
		last_serial = actor.pose_serial
	var time = maxf(0, actor.pose_duration - actor.pose_time)
	var spinning = actor.pose in ["blade_dance", "bladestorm"] and actor.pose_time > 0
	for index in 2:
		var slash = false
		if active and actor.pose_time > 0 and actor.hero_id in ["Tiagolas", "SirGura", "Charger"]:
			if spinning:
				slash = index == 0 or actor.hero_id == "Tiagolas"
			elif actor.pose == "attack":
				slash = time >= (0.21 if index == 1 else 0.04) and time <= (0.43 if index == 1 else 0.26) and (index == 0 or actor.hero_id == "Tiagolas")
			elif actor.pose in ["twin_cross", "cleave", "judgement"]:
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
		focus.global_position = actor.weapon_position(actor.hero_id == "Charger")
		focus.rotation = Vector3(age * 2, age * 4, age)
		focus.scale = Vector3.ONE * (0.85 + sin(age * 9) * 0.10 + 0.25 * time / maxf(0.01, actor.pose_duration))

func update_ribbon(index: int) -> void:
	var geometry = ribbons[index].mesh as ArrayMesh
	geometry.clear_surfaces()
	if samples[index].size() < 2:
		return
	var vertices = PackedVector3Array()
	var colors = PackedColorArray()
	var color = Color("fff0c4") if actor.hero_id != "Charger" else Color("ffde86")
	for entry in range(1, samples[index].size()):
		var a = samples[index][entry - 1]
		var b = samples[index][entry]
		for item in [[a, "base"], [a, "tip"], [b, "tip"], [a, "base"], [b, "tip"], [b, "base"]]:
			vertices.append(item[0][item[1]])
			colors.append(Color(color, maxf(0, 1 - (age - item[0].age) / 0.14) * 0.42))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
