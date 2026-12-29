extends Node3D

var data: Dictionary
var parts: Array = []
var volumes: Array = []
var native_effect: Node3D

func piece(mesh: Mesh, point: Vector3, color: Color, alpha: float) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	node.mesh = mesh
	node.position = point
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material = StandardMaterial3D.new()
	material.albedo_color = Color(color,alpha)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = .7
	node.material_override = material
	add_child(node)
	parts.append(node)
	return node

func build(value: Dictionary) -> void:
	data = value
	var orange = Color("ff9962")
	if data.kind == "frost":
		var floor = BoxMesh.new()
		floor.size = Vector3(data.width,.015,data.length)
		piece(floor,Vector3.ZERO,orange,.24)
		for side in [-1,1]:
			var edge = BoxMesh.new()
			edge.size = Vector3(.035,.025,data.length)
			piece(edge,Vector3(side*data.width*.5,.02,0),orange,.9)
		var beam = BoxMesh.new()
		beam.size = Vector3(.09,.15,data.length)
		volumes.append(piece(beam,Vector3(0,.6,0),Color("c4f6ff"),.8))
	else:
		var disc = CylinderMesh.new()
		disc.top_radius = data.radius
		disc.bottom_radius = data.radius
		disc.height = .015
		piece(disc,Vector3.ZERO,orange,.22)
		var ring = TorusMesh.new()
		ring.inner_radius = data.radius-.03
		ring.outer_radius = data.radius+.03
		ring.rings = 48
		ring.ring_segments = 6
		piece(ring,Vector3(0,.025,0),orange,.9)
		for index in 10:
			var angle = TAU*index/10
			var position_ = Vector3(cos(angle)*data.radius*.65,.3,sin(angle)*data.radius*.65)
			if data.kind == "steam":
				var steam = SphereMesh.new()
				steam.radius = .25
				steam.height = .5
				volumes.append(piece(steam,position_,Color("d0dfdf"),.12))
			elif data.kind == "thorns":
				var spike = PrismMesh.new()
				spike.size = Vector3(.17,.65,.17)
				volumes.append(piece(spike,position_,Color("dba5f0"),.8))
		if data.kind == "lightning":
			for index in 8:
				var bolt = CylinderMesh.new()
				bolt.top_radius = .045
				bolt.bottom_radius = .045
				bolt.height = .75
				var node = piece(bolt,Vector3(sin(index*2)*.12,.4+index*.66,0),Color("d5faff"),.95)
				node.rotation.z = sin(index*2)*.25
				volumes.append(node)
	var style={"frost":"frost_field","lightning":"storm_field","steam":"steam","thorns":"thorns"}.get(data.kind,"boss_cast")
	native_effect=EffekseerVFX3D.attach(self,style,true,.65 if data.kind=="frost" else maxf(.5,float(data.radius)*.65))
	if native_effect!=null:native_effect.hide()

func update(value: Dictionary) -> void:
	data = value
	position = data.point + Vector3.UP*.045
	if data.kind == "frost":rotation.y = atan2(-data.direction.x,-data.direction.z)
	var active = float(data.age) >= float(data.warn)
	if native_effect!=null:native_effect.visible=active
	var color = Color("8cdbf1") if active else Color("ff9962")
	if active and data.kind == "thorns":color = Color("d49bec")
	if data.redirected:color = Color("9aebbc")
	for index in mini(2,parts.size()):
		var mat = parts[index].material_override as StandardMaterial3D
		mat.albedo_color = Color(color,(.30 if index==0 else .9)+sin(float(data.age)*8)*.025)
		mat.emission = color
	for index in volumes.size():
		var node: MeshInstance3D = volumes[index]
		node.visible = active
		if data.kind == "steam":
			node.position.y = .2+fmod(float(data.age)*.5+index*.13,.9)
			node.scale = Vector3.ONE*(.8+node.position.y*.6)
