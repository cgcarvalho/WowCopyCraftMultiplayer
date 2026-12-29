extends Node3D

var map_id = "ruins"
var presentation_enabled = true

func _ready() -> void:
	name = "Scenery_" + map_id
	collider(Vector3(0,-.3,0), Vector3(23,.55,17))
	for x in [-11.0,11.0]:
		collider(Vector3(x,.4,0), Vector3(.4,.8,16.3))
	for z in [-8.0,8.0]:
		collider(Vector3(0,.4,z), Vector3(22.4,.8,.4))
	var data = ArenaCatalog3D.definition(map_id)
	for rect in ArenaCatalog3D.obstacles(map_id):
		var center = rect.get_center()
		collider(Vector3(center.x, data.obstacle_height * .5, center.y), Vector3(rect.size.x, data.obstacle_height, rect.size.y))
	if not presentation_enabled or DisplayServer.get_name() == "headless":
		return
	var environment = WorldEnvironment.new()
	var settings = preload("res://Scripts/3D/RenderQuality3D.gd").environment()
	settings.background_mode = Environment.BG_SKY
	settings.background_color = Color(data.sky)
	var atmosphere = ShaderMaterial.new()
	atmosphere.shader = preload("res://Art3D/Arenas/Atmosphere.gdshader")
	atmosphere.set_shader_parameter("theme",ArenaCatalog3D.IDS.find(map_id))
	atmosphere.set_shader_parameter("ambient_color",Color(data.sky))
	settings.sky.sky_material = atmosphere
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color("a5b6cf")
	settings.ambient_light_energy = .40 if map_id in ["glacier","coliseum"] else .32
	settings.fog_enabled = true
	settings.fog_light_color = Color(data.sky)
	settings.fog_density = .004
	settings.fog_sky_affect = 0.0
	settings.glow_intensity = .55
	environment.environment = settings
	add_child(environment)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55,-30,0)
	sun.light_color = Color(data.sun)
	sun.light_energy = data.energy * (.78 if map_id in ["forge","dock"] else .93)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40
	sun.shadow_normal_bias = 4
	sun.shadow_bias = .5
	add_child(sun)
	var fill = DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-30,145,0)
	fill.light_color = Color("b4cee5")
	fill.light_energy = .14
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(fill)
	var model = load(ArenaCatalog3D.model_path(map_id)).instantiate()
	var backdrop = preload("res://Scripts/3D/ArenaAtmosphere3D.gd").new()
	backdrop.name = "DistantLandscape"; backdrop.map_id = map_id; add_child(backdrop)
	model.name = "ArenaModel"
	add_child(model)
	for mesh in model.find_children("*","MeshInstance3D",true,false):
		for surface in mesh.mesh.get_surface_count():
			var source = mesh.get_active_material(surface) as BaseMaterial3D
			if source == null:continue
			mesh.set_surface_override_material(surface, surface_material(source))
	var landscape = MeshInstance3D.new()
	var plane = PlaneMesh.new()
	plane.size = Vector2(120,120)
	plane.subdivide_width = 64 if map_id == "dock" else 1
	plane.subdivide_depth = plane.subdivide_width
	landscape.mesh = plane
	landscape.position.y = -1 if map_id == "dock" else -2.2
	var ground = StandardMaterial3D.new()
	ground.albedo_color = Color(data.ground)
	ground.roughness = .95
	landscape.material_override = ground
	if map_id == "dock":
		var water = ShaderMaterial.new()
		water.shader = preload("res://Art3D/Arenas/Sea.gdshader")
		landscape.material_override = water
	landscape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if map_id in ["dock","forge","coliseum"]:
		add_child(landscape)
	else:
		landscape.free()
	if map_id == "forge":
		light(Vector3(0,2,-7.8), Color("ffad69"), 4.5, 12)
		for x in [-7.3,-3.9,3.9,7.3]:light(Vector3(x,2.5,-7.6),Color("ffb265"),1.1,4)
	elif map_id == "ruins":
		light(Vector3(0,2.2,-7), Color("bc89ff"), 1.5, 8)
		for x in [-6.8,6.8]:light(Vector3(x,1,-2),Color("c197ff"),.8,4)
	elif map_id == "garden":
		for x in [-7.2,7.2]:light(Vector3(x,1,3.7),Color("c8b2ff"),1,5)
		light(Vector3(0,3,-7),Color("99c8fa"),.7,10)
	elif map_id == "glacier":
		light(Vector3(0,2,-8),Color("7edbff"),2.3,8)
	elif map_id == "coliseum":
		for x in [-8.5,8.5]:
			for z in [-6.2,6.0]:light(Vector3(x,1.5,z),Color("ffb75d"),1.6,5)
	elif map_id == "dock":
		for x in [-10.7,10.7]:
			for z in [-6.8,0,6.8]:light(Vector3(x,1.25,z),Color("ffb66a"),1.5,5)

func surface_material(source: BaseMaterial3D) -> Material:
	var name_ = source.resource_name
	if name_.begins_with("floor") and source.albedo_texture:
		var ground = ShaderMaterial.new()
		ground.shader = preload("res://Art3D/Arenas/PaintedGround.gdshader")
		ground.set_shader_parameter("ground_albedo",source.albedo_texture)
		ground.set_shader_parameter("relief_strength",2.4 if map_id in ["dock","coliseum"] else 3.2)
		ground.set_shader_parameter("base_roughness",.84 if map_id == "glacier" else .91)
		ground.set_shader_parameter("dampness",.24 if map_id == "dock" else 0.)
		ground.set_shader_parameter("color_saturation",.72 if map_id == "coliseum" else 1.)
		return ground
	if source.emission_enabled:
		var glowing = ShaderMaterial.new()
		glowing.shader = preload("res://Art3D/Arenas/GlowingSurface.gdshader")
		glowing.set_shader_parameter("tint", source.albedo_color)
		glowing.set_shader_parameter("glow", source.emission)
		glowing.set_shader_parameter("energy", source.emission_energy_multiplier)
		glowing.set_shader_parameter("material_metallic", source.metallic)
		glowing.set_shader_parameter("material_roughness", source.roughness)
		glowing.set_shader_parameter("material_specular", source.metallic_specular)
		if source.albedo_texture:
			glowing.set_shader_parameter("surface_albedo", source.albedo_texture)
			glowing.set_shader_parameter("textured", true)
		return glowing
	var material = ShaderMaterial.new()
	material.shader = preload("res://Art3D/Arenas/WeatheredSurface.gdshader")
	material.set_shader_parameter("tint",source.albedo_color)
	material.set_shader_parameter("material_metallic",source.metallic)
	material.set_shader_parameter("material_roughness",source.roughness)
	material.set_shader_parameter("patina",.28 if name_ == "copper" else (.08 if name_ == "metal" else 0.))
	material.set_shader_parameter("organic_kind",1 if name_ in ["wood","root"] else (2 if name_.begins_with("leaf") else 0))
	if source.albedo_texture:
		material.set_shader_parameter("surface_albedo",source.albedo_texture)
		material.set_shader_parameter("textured",true)
	return material

func light(point: Vector3, color: Color, energy: float, radius: float) -> void:
	var lamp = OmniLight3D.new()
	lamp.position = point
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = radius
	add_child(lamp)

func collider(point: Vector3, dimensions: Vector3) -> void:
	var body = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = point
	var shape = BoxShape3D.new()
	shape.size = dimensions
	var collision = CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	add_child(body)
