extends Node3D

func _ready() -> void:
	var environment = WorldEnvironment.new()
	var settings = Environment.new()
	settings.background_mode = Environment.BG_COLOR
	settings.background_color = Color("111a25")
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color("a5bbd7")
	settings.ambient_light_energy = 0.45
	settings.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	settings.glow_enabled = true
	environment.environment = settings
	add_child(environment)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_color = Color("ffe3bb")
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	# Meter-scale faces need a tighter shadow range and enough normal offset to
	# avoid self-shadow speckling on the painted skin and hair.
	sun.directional_shadow_max_distance = 30.0
	sun.shadow_normal_bias = 4.0
	sun.shadow_bias = 0.5
	add_child(sun)
	box(Vector3(0, -0.3, 0), Vector3(23, 0.55, 17), Color("27313b"), true)
	var palette = [Color("3e494d"), Color("444e50"), Color("38464c"), Color("465155")]
	for x in range(-11, 11):
		for z in range(-8, 8):
			box(Vector3(x + 0.5, -0.035, z + 0.5), Vector3(0.994, 0.06, 0.994), palette[posmod(x * 13 + z * 7, palette.size())])
	for x in [-11.0, 11.0]:
		box(Vector3(x, 0.4, 0), Vector3(0.4, 0.8, 16.3), Color("566166"), true)
	for z in [-8.0, 8.0]:
		box(Vector3(0, 0.4, z), Vector3(22.4, 0.8, 0.4), Color("566166"), true)
	for x in [-3.8, 3.8]:
		for z in [-0.3]:
			box(Vector3(x, 0.18, z), Vector3(1.35, 0.36, 1.35), Color("5c6569"), true)
			box(Vector3(x, 0.85, z), Vector3(0.95, 1.1, 0.95), Color("6b7475"), true)
			box(Vector3(x, 1.48, z), Vector3(1.2, 0.18, 1.2), Color("8a887a"))
	for x in [-9.0, 9.0]:
		for z in [-6.0, 6.0]:
			box(Vector3(x, 0.6, z), Vector3(0.5, 1.2, 0.5), Color("636564"))
			var glow = MeshInstance3D.new()
			var sphere = SphereMesh.new()
			sphere.radius = 0.16
			sphere.height = 0.35
			glow.mesh = sphere
			glow.position = Vector3(x, 1.35, z)
			var fire = StandardMaterial3D.new()
			fire.albedo_color = Color("ffc27b")
			fire.emission_enabled = true
			fire.emission = Color("ff992b")
			fire.emission_energy_multiplier = 3
			glow.material_override = fire
			add_child(glow)
			var light = OmniLight3D.new()
			light.position = glow.position
			light.light_color = Color("ffb563")
			light.light_energy = 2
			light.omni_range = 4
			add_child(light)
	var center = Tiagolas3D.torus(2.8, Color("607b83"))
	center.position.y = 0.015
	add_child(center)

func box(point: Vector3, dimensions: Vector3, color: Color, solid: bool = false) -> void:
	var mesh = MeshInstance3D.new()
	var geometry = BoxMesh.new()
	geometry.size = dimensions
	mesh.mesh = geometry
	mesh.position = point
	var material = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	mesh.material_override = material
	if dimensions.y < 0.1:
		var stone = ShaderMaterial.new()
		stone.shader = preload("res://Art3D/Stone.gdshader")
		stone.set_shader_parameter("stone_color", color)
		mesh.material_override = stone
	add_child(mesh)
	if solid:
		var body = StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = point
		var collider = CollisionShape3D.new()
		var shape = BoxShape3D.new()
		shape.size = dimensions
		collider.shape = shape
		body.add_child(collider)
		add_child(body)
