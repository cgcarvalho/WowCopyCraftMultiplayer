extends Node3D

var arena: Node3D
var rules: Node
var current_map = ""
var fields: Dictionary = {}
var markers: Array = []
var ward: MeshInstance3D

func clear_visuals() -> void:
	for node in fields.values():node.queue_free()
	fields.clear()
	for marker in markers:marker.node.queue_free()
	markers.clear()
	if is_instance_valid(ward):ward.queue_free()
	ward = null
	current_map = ""

func build_markers() -> void:
	clear_visuals()
	current_map = arena.selected_arena
	for object in ArenaCatalog3D.definition(current_map).objects:
		var node = Node3D.new()
		node.position = object.point
		add_child(node)
		var ring = Tiagolas3D.torus(.62,Color("b5ddcb"))
		ring.position.y = .04
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(ring)
		var label = Label3D.new()
		label.text = object.name
		label.font_size = 28
		label.pixel_size = .008
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.position.y = 1.65
		node.add_child(label)
		markers.append({"node":node,"ring":ring,"label":label})
	ward = MeshInstance3D.new()
	var sphere = SphereMesh.new()
	sphere.radius = 1.3
	sphere.height = 2.8
	ward.mesh = sphere
	ward.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material = StandardMaterial3D.new()
	material.albedo_color = Color(.65,.4,1,.08)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ward.material_override = material
	add_child(ward)

func _process(_delta: float) -> void:
	if current_map != arena.selected_arena:build_markers()
	var active = arena.phase == "active"
	var player = arena.actors.get(multiplayer.get_unique_id())
	for index in markers.size():
		var item = markers[index]
		var ready = active and rules.available(index)
		item.ring.visible = ready
		item.label.visible = active and player != null and player.alive() and player.position.distance_to(item.node.position) <= 2.5
		item.label.text = ("E • " if ready else "Indisponível • ") + ArenaCatalog3D.definition(current_map).objects[index].name
	ward.visible = active and rules.ward_active() and arena.actors.has(-1)
	if ward.visible:ward.position = arena.actors[-1].position+Vector3.UP*1.3
	var ids: Array = []
	if active:
		for hazard in rules.hazards:
			ids.append(hazard.id)
			if not fields.has(hazard.id):
				var node = load("res://Scripts/3D/ArenaHazard3D.gd").new()
				node.build(hazard)
				add_child(node)
				fields[hazard.id] = node
			fields[hazard.id].update(hazard)
	for id in fields.keys():
		if not ids.has(id):
			fields[id].queue_free()
			fields.erase(id)
