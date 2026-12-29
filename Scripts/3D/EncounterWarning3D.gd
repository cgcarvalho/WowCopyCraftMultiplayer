extends Node3D

var kind = ""
var fill: MeshInstance3D
var runes: Array[MeshInstance3D] = []
var marker: MeshInstance3D
var age = 0.0

func piece(mesh: Mesh, color: Color, alpha: float = 0.8) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material = StandardMaterial3D.new()
	material.albedo_color = Color(color, alpha)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 0.6
	node.material_override = material
	add_child(node)
	return node

func build(value: String) -> void:
	kind = value
	var color = Color("ff7457") if kind == "rupture" else (Color("71d9ff") if kind == "lance" else Color("d392ff"))
	if kind == "lance":
		var box = BoxMesh.new()
		box.size = Vector3(0.64, 0.012, 7)
		fill = piece(box, color, 0.22)
		for side in [-1, 1]:
			var edge = BoxMesh.new()
			edge.size = Vector3(0.025, 0.02, 7)
			piece(edge, color).position.x = side * 0.32
		var arrow = PrismMesh.new()
		arrow.size = Vector3(0.35, 0.01, 0.4)
		marker = piece(arrow, color)
	else:
		var radius = 1.15 if kind == "rupture" else 0.85
		var disc = CylinderMesh.new()
		disc.top_radius = radius
		disc.bottom_radius = radius
		disc.height = 0.012
		fill = piece(disc, color, 0.16)
		var ring = Tiagolas3D.torus(radius, color)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
		for index in 12:
			var angle = TAU * index / 12
			var rune = BoxMesh.new()
			rune.size = Vector3(0.10, 0.018, 0.035)
			var node = piece(rune, color)
			node.position = Vector3(cos(angle) * radius * 0.82, 0.02, sin(angle) * radius * 0.82)
			node.rotation.y = -angle + PI * 0.25
			runes.append(node)
	# Decorative energy stays inside the authoritative, always-visible boundary.
	if kind!="lance":EffekseerVFX3D.attach(self,"boss_cast",true,.55)

func advance(delta: float, remaining: float, duration: float) -> void:
	age += delta
	var progress = clampf(1 - remaining / maxf(0.01, duration), 0, 1)
	var material = fill.material_override as StandardMaterial3D
	material.albedo_color.a = 0.12 + progress * 0.18 + sin(age * (5 + progress * 12)) * 0.025
	for index in runes.size():
		runes[index].scale = Vector3.ONE * (0.75 + 0.25 * sin(age * 4 + index * 0.5) ** 2)
	if marker:
		marker.position.z = 3.0 - fmod(age * 4, 6.0)
