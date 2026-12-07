extends Node3D

var lifetime = 0.65
var age = 0.0
var parts: Array[Dictionary] = []

func material(color: Color, alpha: float = 0.7) -> StandardMaterial3D:
	var result = StandardMaterial3D.new()
	result.albedo_color = Color(color, alpha)
	result.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	result.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	result.emission_enabled = true
	result.emission = color
	result.emission_energy_multiplier = 1.4
	result.cull_mode = BaseMaterial3D.CULL_DISABLED
	return result

func part(mesh: Mesh, position_: Vector3, color: Color, mode: String, alpha: float = 0.7, velocity_: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.material_override = material(color, alpha)
	node.position = position_
	add_child(node)
	parts.append({"node": node, "origin": position_, "mode": mode, "alpha": alpha, "velocity": velocity_})
	return node

func ring(radius: float, y: float, color: Color, mode: String = "pulse") -> MeshInstance3D:
	var mesh = TorusMesh.new()
	mesh.inner_radius = maxf(0.01, radius - 0.025)
	mesh.outer_radius = radius + 0.025
	mesh.rings = 40
	mesh.ring_segments = 6
	return part(mesh, Vector3(0, y, 0), color, mode, 0.6)

func sparks(color: Color, count: int = 10, y: float = 0.6) -> void:
	for index in count:
		var angle = TAU * index / count
		var mesh = SphereMesh.new()
		mesh.radius = 0.025
		mesh.height = 0.05
		part(mesh, Vector3(0, y, 0), color, "spark", 0.8, Vector3(cos(angle) * 1.6, 0.5 + float(index % 3) * 0.3, sin(angle) * 1.6))

func build(kind: String, color: Color = Color("ffe5b3")) -> void:
	if kind in ["chaos_impact","shadow_trance"]:
		lifetime=0.65 if kind=="chaos_impact" else 0.45
		ring(1.6 if kind=="chaos_impact" else 0.45,0.04,Color("7938bb"))
		ring(0.7 if kind=="chaos_impact" else 0.3,0.08,Color("b48be4"))
		sparks(Color("8b4bc4"),16 if kind=="chaos_impact" else 7)
	elif kind in ["storm_tempest","lightning_impact"]:
		lifetime=0.65 if kind=="storm_tempest" else 0.35
		ring(2.3 if kind=="storm_tempest" else 0.3,0.04,color)
		for index in 10:
			var angle=TAU*index/10
			var beam=BoxMesh.new();beam.size=Vector3(0.025,0.45 if kind=="storm_tempest" else 0.15,0.025)
			var radius=1.5 if kind=="storm_tempest" else 0.20
			var segment=part(beam,Vector3(cos(angle)*radius,0.4,sin(angle)*radius),Color("c6f6ff"),"beam",0.85)
			segment.rotation.z=sin(angle)*0.6
	elif kind in ["ice_shatter", "ice_critical", "frost_lance"]:
		lifetime = 0.55 if kind == "ice_shatter" else 0.3
		var flash = ring(0.30 if kind == "ice_shatter" else 0.16, 0, Color("c5f5ff"))
		flash.rotation.x = PI * 0.5
		var count = 14 if kind == "ice_shatter" else 7
		for index in count:
			var angle = TAU * index / count
			var crystal = PrismMesh.new()
			crystal.size = Vector3(0.045, 0.18, 0.055)
			var velocity = Vector3(cos(angle), 0.1 + (index % 3) * 0.35, sin(angle)) * 1.5
			var shard = part(crystal, Vector3.ZERO, color, "spark", 0.9, velocity)
			shard.rotation = Vector3(angle * 0.6, angle, angle * 1.3)
	elif kind == "glacial_armor":
		lifetime = 5.0
		ring(0.5, 0.06, color, "spin")
		for index in 6:
			var angle = TAU * index / 6
			var plate = PrismMesh.new()
			plate.size = Vector3(0.22, 0.40, 0.07)
			var shard = part(plate, Vector3(cos(angle) * 0.43, 0.9, sin(angle) * 0.43), color, "armor", 0.45)
			shard.rotation.y = -angle
	elif kind == "blizzard":
		lifetime = 0.75
		ring(2.2, 0.045, color)
		ring(1.5, 0.07, Color("c5f5ff"))
		for index in 18:
			var angle = TAU * index / 18
			var shard = PrismMesh.new()
			shard.size = Vector3(0.06, 0.27, 0.06)
			part(shard, Vector3(cos(angle) * 1.7, 0.1, sin(angle) * 1.7), color, "rise", 0.65)
	elif kind == "jefferson_rupture":
		lifetime = 0.7
		ring(1.15, 0.06, color)
		sparks(color, 16, 0.12)
		for index in 8:
			var angle = TAU * index / 8
			var shard = PrismMesh.new()
			shard.size = Vector3(0.12, 0.65, 0.12)
			part(shard, Vector3(cos(angle) * 0.6, 0.2, sin(angle) * 0.6), color, "rise", 0.65)
	elif kind == "jefferson_lance":
		lifetime = 0.38
		var beam = BoxMesh.new()
		beam.size = Vector3(0.12, 0.12, 7)
		part(beam, Vector3(0, 0.7, -3.5), color, "beam", 0.7)
		for index in 12:
			var segment = BoxMesh.new()
			segment.size = Vector3(0.035, 0.035, 0.7)
			var node = part(segment, Vector3(sin(index * 2.4) * 0.16, 0.7, -0.3 - index * 0.56), color, "beam", 0.85)
			node.rotation.y = sin(index * 2.4) * 0.45
	elif kind == "jefferson_channel":
		lifetime = 0.95
		ring(2.7, 0.08, color)
		ring(1.7, 0.12, color)
		sparks(color, 24, 0.45)
	elif kind == "jefferson_interrupted":
		lifetime = 0.55
		ring(0.65, 1.3, color, "collapse")
		sparks(color, 10, 1.5)
	elif kind == "impact":
		lifetime = 0.24
		sparks(color, 7, 0)
		var flash = ring(0.12, 0, color)
		flash.rotation.x = PI * 0.5
	elif kind in ["holy_light", "second_wind", "divine_dawn"]:
		lifetime = 0.85
		ring(2.4 if kind == "divine_dawn" else 0.55, 0.05, color)
		ring(0.40, 0.4, color, "rise")
		for index in 8:
			var angle = TAU * index / 8
			var light = SphereMesh.new()
			light.radius = 0.025
			light.height = 0.05
			part(light, Vector3(cos(angle) * 0.45, 0.2 + index * 0.07, sin(angle) * 0.45), color, "rise", 0.65)
	elif kind in ["corruption", "curse_of_death", "soul_reap"]:
		lifetime = 0.8
		ring(1.3 if kind == "soul_reap" else 0.45, 0.045, color)
		for index in 8:
			var angle = TAU * index / 8
			var mesh = SphereMesh.new()
			mesh.radius = 0.045 if kind == "soul_reap" else 0.025
			mesh.height = mesh.radius * 2
			part(mesh, Vector3(cos(angle) * 0.4, 0.2 + index * 0.07, sin(angle) * 0.4), color, "orbit", 0.65)
	elif kind in ["field_beacon", "valve_burst", "overload", "consecration", "arrow_rain"]:
		lifetime = 0.7
		ring(1.25 if kind == "valve_burst" else 0.6, 0.045, color)
		sparks(color, 12, 0.1)
		if kind in ["valve_burst", "overload"]:
			for index in 6:
				var mesh = SphereMesh.new()
				mesh.radius = 0.12
				mesh.height = 0.24
				var angle = TAU * index / 6
				part(mesh, Vector3(cos(angle) * 0.2, 0.1, sin(angle) * 0.2), color, "smoke", 0.13, Vector3(cos(angle), 0.7, sin(angle)))
	elif kind in ["blade_guard", "steel_step", "charge"]:
		ring(0.65, 0.08, color)
		ring(0.38, 0.55, color, "rise")
	elif kind in ["blade_dance", "bladestorm"]:
		lifetime = 4.0 if kind == "blade_dance" else 6.0
		ring(1.35, 0.06, color, "spin")
	else:
		lifetime = 0.25
		var flash = ring(0.12, 0.0, color)
		flash.rotation.x = PI * 0.5
		sparks(color, 5, 0)

func advance(delta: float) -> void:
	age += delta
	var progress = clampf(age / lifetime, 0, 1)
	var fade = 1 - progress
	for item in parts:
		var node: MeshInstance3D = item.node
		match item.mode:
			"collapse":
				node.scale = Vector3.ONE * maxf(0.01, 1 - progress)
			"pulse":
				node.scale = Vector3.ONE * (0.6 + progress * 0.8)
			"rise":
				node.position = item.origin + Vector3.UP * progress * 0.6
			"spark":
				node.position += item.velocity * delta
				node.scale = Vector3.ONE * maxf(0.05, fade)
			"beam":
				node.scale = Vector3(0.7 + progress * 0.6, 1, 0.7 + progress * 0.6)
			"orbit":
				var a = age * 8 + item.origin.y * 8
				node.position = Vector3(cos(a) * (0.4 + progress * 0.3), item.origin.y + progress * 0.5, sin(a) * (0.4 + progress * 0.3))
			"armor":
				var a = atan2(item.origin.z, item.origin.x) + age * 0.6
				node.position = Vector3(cos(a) * 0.43, item.origin.y + sin(age * 3 + a) * 0.035, sin(a) * 0.43)
				node.rotation.y = -a
				fade = minf(1, (lifetime - age) * 2)
			"smoke":
				node.position += item.velocity * delta
				node.scale = Vector3.ONE * (1 + progress * 2)
			"spin":
				node.scale = Vector3.ONE * (0.96 + sin(age * 12) * 0.04)
				fade = minf(1, (lifetime - age) * 3)
		var mat = node.material_override as StandardMaterial3D
		mat.albedo_color.a = item.alpha * fade
