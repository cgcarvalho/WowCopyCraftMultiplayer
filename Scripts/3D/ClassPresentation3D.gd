extends Node3D

var actor
var field_nodes: Array[Node3D] = []
var beacon_node: Node3D
var aura: MeshInstance3D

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
	beacon_node.visible = active and actor.kit.beacon_time > 0
	if beacon_node.visible:
		beacon_node.global_position = actor.kit.beacon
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
	for index in 8:
		var mark = MeshInstance3D.new()
		var box = BoxMesh.new()
		box.size = Vector3(0.04, 0.4 if field.id == "arrow_rain" else 0.06, 0.2)
		mark.mesh = box
		mark.material_override = ring.material_override
		var angle = TAU * index / 8
		mark.position = Vector3(sin(angle) * field.radius * 0.75, 0.1, cos(angle) * field.radius * 0.75)
		ring.add_child(mark)
	return root
