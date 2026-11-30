extends Node3D

var map_id = "ruins"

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
	if DisplayServer.get_name() == "headless":
		return
	var environment = WorldEnvironment.new()
	var settings = preload("res://Scripts/3D/RenderQuality3D.gd").environment()
	settings.background_color = Color(data.sky)
	settings.fog_enabled = true
	settings.fog_light_color = Color(data.sky)
	settings.fog_density = .003
	environment.environment = settings
	add_child(environment)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55,-30,0)
	sun.light_color = Color(data.sun)
	sun.light_energy = data.energy
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40
	sun.shadow_normal_bias = 4
	sun.shadow_bias = .5
	add_child(sun)
	var fill = DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-30,145,0)
	fill.light_color = Color("b4cee5")
	fill.light_energy = .18
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(fill)
	var model = load(ArenaCatalog3D.model_path(map_id)).instantiate()
	model.name = "ArenaModel"
	add_child(model)
	for mesh in model.find_children("*","MeshInstance3D",true,false):
		for surface in mesh.mesh.get_surface_count():
			var source = mesh.get_active_material(surface) as BaseMaterial3D
			if source == null:continue
			var material = source.duplicate() as BaseMaterial3D
			material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			mesh.set_surface_override_material(surface,material)
			if map_id == "coliseum" and source.resource_name.begins_with("floor"):
				var sand = ShaderMaterial.new()
				sand.shader = preload("res://Art3D/Arenas/Sand.gdshader")
				sand.set_shader_parameter("sand_color",material.albedo_color)
				mesh.set_surface_override_material(surface,sand)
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
	add_child(landscape)
	if map_id == "forge":
		light(Vector3(0,2,-7.8), Color("ffad69"), 2, 9)
	elif map_id in ["ruins", "garden"]:
		light(Vector3(0,2.2,-7), Color("b9a4ee"), .6, 8)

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
