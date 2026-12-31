extends Node3D

var actor
var field_nodes: Array[Node3D] = []
var beacon_node: Node3D
var aura: MeshInstance3D
var frost_crystals: Array[MeshInstance3D] = []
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
	if actor.hero_id == "Gandalfalo":
		for index in 3:
			var crystal = MeshInstance3D.new()
			var shard = PrismMesh.new()
			shard.size = Vector3(0.075, 0.17, 0.075)
			crystal.mesh = shard
			crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var frost = StandardMaterial3D.new()
			frost.albedo_color = Color("b8edff")
			frost.emission_enabled = true
			frost.emission = Color("65ceff")
			frost.emission_energy_multiplier = 1.2
			crystal.material_override = frost
			add_child(crystal)
			frost_crystals.append(crystal)

func _process(_delta: float) -> void:
	if actor.kit == null:
		return
	var active = actor.alive() and actor.arena.is_simulating()
	age += _delta
	for index in frost_crystals.size():
		var crystal = frost_crystals[index]
		crystal.visible = active and index < actor.kit.crystals
		var angle = age * 1.3 + index * TAU / 3
		crystal.position = Vector3(cos(angle) * 0.5, 1.35 + sin(age * 2 + index) * 0.06, sin(angle) * 0.5)
		crystal.rotation.y = -angle
	beacon_node.visible = active and actor.kit.beacon_time > 0 and actor.hero_id=="Teo"
	if beacon_node.visible:
		beacon_node.global_position = actor.kit.beacon
		beacon_node.get_child(1).scale = Vector3.ONE * (1 + sin(age * 8) * 0.08)
	if is_instance_valid(aura):
		aura.visible = active and actor.build.is_empty()
	var fields: Array = actor.kit.fields if active else []
	while field_nodes.size() > fields.size():
		field_nodes.pop_back().queue_free()
	for index in fields.size():
		var field: Dictionary = fields[index]
		if index >= field_nodes.size():
			field_nodes.append(create_field(field))
		var node = field_nodes[index]
		if node.get_meta("field_id","")!=field.id or not is_equal_approx(float(node.get_meta("radius",0)),float(field.radius)):
			remove_child(node);node.queue_free();node=create_field(field);field_nodes[index]=node
		node.global_position = field.point + Vector3.UP * 0.035
		var ring = node.get_child(0)
		ring.rotation.y += _delta * 1.5
		if field.id in ["storm_tempest","storm_trail"]:
			for child_index in range(2,node.get_child_count()):
				var bolt=node.get_child(child_index)
				if bolt is EffekseerVFX3D:continue
				var seed=float(child_index-2)
				var angle=seed*2.399+floorf(age*4)*0.37
				bolt.visible=fposmod(age*9+seed,4)<0.8
				bolt.position=Vector3(sin(angle)*field.radius*0.7,0.08,cos(angle)*field.radius*0.7)
		elif field.id == "blizzard":
			for child_index in range(2, node.get_child_count()):
				var shard = node.get_child(child_index)
				if shard is EffekseerVFX3D:continue
				var seed = float(child_index - 2)
				var fall = fposmod(age * 1.25 + seed * 0.137, 1)
				var angle = seed * 2.399 + age * 1.8
				var radius = field.radius * (0.2 + 0.65 * fposmod(seed * 0.618, 1))
				shard.position = Vector3(sin(angle) * radius, lerpf(2.2, 0.08, fall), cos(angle) * radius)
				shard.rotation = Vector3(0.25, angle, 0.4)
		elif field.id in ["arrow_rain","marks_rain"]:
			for child_index in range(2, node.get_child_count()):
				var arrow = node.get_child(child_index)
				if arrow is EffekseerVFX3D:continue
				var seed = float(child_index - 2)
				var fall = fposmod(age * 1.6 + seed * 0.137, 1)
				var angle = seed * 2.399
				var radius = field.radius * (0.3 + 0.5 * fposmod(seed * 0.618, 1))
				arrow.position = Vector3(sin(angle) * radius, lerpf(2.8, 0.06, fall), cos(angle) * radius)
		elif field.id in ["consecration", "overload","prot_ground","prot_sanctuary","guard_wall","holy_communion","holy_afterglow","jarl_oath","jarl_palisade","maestro_refrain","maestro_stage"]:
			var disk = node.get_child(1) as MeshInstance3D
			disk.material_override.albedo_color.a = 0.09 + (sin(age * (8 if field.id == "overload" else 3)) + 1) * 0.04

func create_field(field: Dictionary) -> Node3D:
	var root = Node3D.new()
	root.set_meta("field_id",field.id);root.set_meta("radius",field.radius)
	add_child(root)
	var color = Color(HeroCatalog3D.HEROES[actor.hero_id].color)
	if field.id=="guard_wall":color=Color("8bc4ed")
	if field.id.begins_with("blood_"):color=Color("cb4162")
	if field.id.begins_with("holy_"):color=Color("ffe9ac")
	if field.id.begins_with("maestro_"):color=Color("69d9bb")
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
	for index in (22 if field.id == "blizzard" else (12 if field.id in ["arrow_rain","marks_rain"] else 8)):
		var mark = MeshInstance3D.new()
		var box = BoxMesh.new()
		box.size = Vector3(0.025, 0.45, 0.025) if field.id in ["arrow_rain","marks_rain"] else Vector3(0.04, 0.06, 0.2)
		mark.mesh = box
		if field.id == "blizzard":
			var crystal = PrismMesh.new()
			crystal.size = Vector3(0.065, 0.30, 0.065)
			mark.mesh = crystal
		mark.material_override = ring.material_override
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if field.id in ["storm_tempest","storm_trail"]:
			mark.mesh=null
			for segment_index in 3:
				var segment=MeshInstance3D.new();var beam=BoxMesh.new();beam.size=Vector3(0.026,0.44,0.026)
				segment.mesh=beam;segment.material_override=ring.material_override
				segment.position=Vector3(0.055 if segment_index%2 else 0,0.2+segment_index*0.36,0)
				segment.rotation.z=0.25 if segment_index%2 else -0.25
				mark.add_child(segment)
		if field.id in ["arrow_rain","marks_rain"]:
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
	if field.id in ["jarl_oath","jarl_palisade","maestro_refrain","maestro_stage"]:
		for fraction in [.4,.7]:
			var inner=Tiagolas3D.torus(float(field.radius)*fraction,Color(color,.5));inner.position.y=.025;root.add_child(inner)
	if field.id=="raider_banner":
		var pole=MeshInstance3D.new();var mast=CylinderMesh.new();mast.top_radius=.025;mast.bottom_radius=.03;mast.height=1.2
		pole.mesh=mast;pole.position.y=.6;var brass=StandardMaterial3D.new();brass.albedo_color=Color("b78b50");brass.metallic=.6;pole.material_override=brass;root.add_child(pole)
		var flag=MeshInstance3D.new();var cloth=BoxMesh.new();cloth.size=Vector3(.55,.36,.018);flag.mesh=cloth;flag.position=Vector3(.27,.95,0)
		var red=StandardMaterial3D.new();red.albedo_color=Color("982c43");red.roughness=.9;flag.material_override=red;root.add_child(flag)
	EffekseerVFX3D.attach(root,EffekseerVFX3D.field_asset(field.id),true,maxf(.5,float(field.radius)/1.0))
	return root
