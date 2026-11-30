extends Node3D

var actor
var field_nodes: Array[Node3D] = []
var beacon_node: Node3D
var aura: MeshInstance3D
var age = 0.0

func _ready() -> void:
	actor = get_parent()
	beacon_node = Node3D.new()
	add_child(beacon_node)
	var mast = MeshInstance3D.new()
	var cylinder = CylinderMesh.new()
	cylinder.top_radius = 0.05
	cylinder.bottom_radius = 0.08
	cylinder.height = 0.65
	mast.mesh = cylinder
	mast.position.y = 0.35
	var brass = StandardMaterial3D.new()
	brass.albedo_color = Color("bd8c46")
	brass.metallic = 0.75
	mast.material_override = brass
	beacon_node.add_child(mast)
	var globe = MeshInstance3D.new()
	var sphere = SphereMesh.new()
	sphere.radius = 0.14
	sphere.height = 0.28
	globe.mesh = sphere
	globe.position.y = 0.7
	var glow = StandardMaterial3D.new()
	glow.albedo_color = Color("ffb65f")
	glow.emission_enabled = true
	glow.emission = Color("ffb65f")
	glow.emission_energy_multiplier = 2
	globe.material_override = glow
	beacon_node.add_child(globe)
	var range_ring = Tiagolas3D.torus(1.65, Color("ffb46d"))
	range_ring.position.y = 0.045
	beacon_node.add_child(range_ring)
	if actor.hero_id == "Charger":
		aura = Tiagolas3D.torus(2.2, Color(1, 0.85, 0.45, 0.2))
		aura.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		aura.position.y = 0.03
		add_child(aura)

func _process(_delta: float) -> void:
	if actor.kit == null:
		return
	var active = actor.alive() and actor.arena.phase == "active"
	age += _delta
	beacon_node.visible = active and actor.kit.beacon_time > 0
	if beacon_node.visible:
		beacon_node.global_position = actor.kit.beacon
		beacon_node.get_child(1).scale = Vector3.ONE * (1 + sin(age * 8) * 0.08)
	if is_instance_valid(aura):
		aura.visible = active
	var fields: Array = actor.kit.fields if active else []
	while field_nodes.size() > fields.size():
		field_nodes.pop_back().queue_free()
	for index in fields.size():
		var field: Dictionary = fields[index]
		if index >= field_nodes.size():
			field_nodes.append(create_field(field))
		var node = field_nodes[index]
		node.global_position = field.point + Vector3.UP * 0.035
		var ring = node.get_child(0)
		ring.rotation.y += _delta * 1.5
		if field.id == "arrow_rain":
			for child_index in range(2, node.get_child_count()):
				var arrow = node.get_child(child_index)
				var seed = float(child_index - 2)
				var fall = fposmod(age * 1.6 + seed * 0.137, 1)
				var angle = seed * 2.399
				var radius = field.radius * (0.3 + 0.5 * fposmod(seed * 0.618, 1))
				arrow.position = Vector3(sin(angle) * radius, lerpf(2.8, 0.06, fall), cos(angle) * radius)
		elif field.id in ["consecration", "overload"]:
			var disk = node.get_child(1) as MeshInstance3D
			disk.material_override.albedo_color.a = 0.09 + (sin(age * (8 if field.id == "overload" else 3)) + 1) * 0.04

func create_field(field: Dictionary) -> Node3D:
	var root = Node3D.new()
	add_child(root)
	var color = Color(HeroCatalog3D.HEROES[actor.hero_id].color)
	var ring = Tiagolas3D.torus(field.radius, color)
	root.add_child(ring)
	var disk = MeshInstance3D.new()
	var cylinder = CylinderMesh.new()
	cylinder.top_radius = field.radius
	cylinder.bottom_radius = field.radius
	cylinder.height = 0.015
	disk.mesh = cylinder
	var material = StandardMaterial3D.new()
	material.albedo_color = Color(color, 0.12)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disk.material_override = material
	root.add_child(disk)
	for index in (12 if field.id == "arrow_rain" else 8):
		var mark = MeshInstance3D.new()
		var box = BoxMesh.new()
		box.size = Vector3(0.025, 0.45, 0.025) if field.id == "arrow_rain" else Vector3(0.04, 0.06, 0.2)
		mark.mesh = box
		mark.material_override = ring.material_override
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if field.id == "arrow_rain":
			var wood = StandardMaterial3D.new()
			wood.albedo_color = Color("dec297")
			wood.roughness = 0.75
			mark.material_override = wood
			var tip = MeshInstance3D.new()
			var point = CylinderMesh.new()
			point.top_radius = 0.055
			point.bottom_radius = 0
			point.height = 0.12
			tip.mesh = point
			var steel = StandardMaterial3D.new()
			steel.albedo_color = Color("d7e3da")
			steel.metallic = 0.4
			steel.roughness = 0.45
			tip.material_override = steel
			tip.position.y = -0.25
			tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mark.add_child(tip)
		var angle = TAU * index / 8
		mark.position = Vector3(sin(angle) * field.radius * 0.75, 0.1, cos(angle) * field.radius * 0.75)
		root.add_child(mark)
	return root
