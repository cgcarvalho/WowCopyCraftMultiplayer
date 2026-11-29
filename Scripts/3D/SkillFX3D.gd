extends Node3D

func build(kind: String) -> void:
	var color = Color("ebc597")
	var count = 2 if kind in ["twin_cross", "blade_dance"] else 1
	for index in count:
		var mesh = MeshInstance3D.new()
		var geometry = ArrayMesh.new()
		var vertices = PackedVector3Array()
		var colors = PackedColorArray()
		var radius = 1.48 if kind == "blade_dance" else 1.05
		for segment in 24:
			var a = float(segment) / 24 * 1.9
			var b = float(segment + 1) / 24 * 1.9
			for item in [Vector2(a, radius), Vector2(b, radius), Vector2(a, radius * 0.7), Vector2(b, radius), Vector2(b, radius * 0.7), Vector2(a, radius * 0.7)]:
				vertices.append(Vector3(sin(item.x), 0, cos(item.x)) * item.y)
				colors.append(Color(color, 0.75 * (1 - item.x / 2.0)))
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_COLOR] = colors
		geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.mesh = geometry
		var material = StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		mesh.material_override = material
		mesh.position.y = 0.9
		mesh.rotation.y = index * PI
		if kind == "twin_cross":
			mesh.rotation.z = 0.65 if index == 0 else -0.65
		elif kind == "steel_step":
			mesh.rotation.z = PI / 2
			mesh.scale = Vector3(0.5, 1, 1.5)
		add_child(mesh)
