extends "res://Scripts/3D/EncounterWarning3D.gd"
## The boundary matches server hit geometry; quality never removes it.
func build_pattern(value: String, marks: Array, origin: Vector3) -> void:
	kind = value
	var color = Color("ff9c54") if kind in ["hammer","furnace","overheat"] else Color("77e1ff")
	if kind in ["furnace","broadside"]:
		var box = BoxMesh.new(); box.size = Vector3(1.2,.015,10)
		fill = piece(box,color,.25); fill.position.z = -5
		for side in [-1,1]:
			var edge = BoxMesh.new(); edge.size = Vector3(.035,.025,10)
			piece(edge,color).position = Vector3(side*.6,0,-5)
	elif kind == "tide":
		var band = TorusMesh.new(); band.inner_radius = 2; band.outer_radius = 7; band.rings = 64
		fill = piece(band,color,.17); fill.scale.y = .003
		for radius in [2.0,7.0]: add_child(Tiagolas3D.torus(radius,color))
	elif kind in ["storm_mark","arcane_storm"]:
		for point in marks:
			var disc = CylinderMesh.new(); disc.top_radius = 1.3; disc.bottom_radius = 1.3; disc.height = .015
			var node = piece(disc,color,.23); node.position = point-origin
			var ring = Tiagolas3D.torus(1.3,color); ring.position = point-origin; add_child(ring)
			if fill == null: fill = node
	else:
		var radius = 2.0 if kind=="hammer" else (4.0 if kind=="overheat" else 1.8)
		var disc = CylinderMesh.new(); disc.top_radius = radius; disc.bottom_radius = radius; disc.height = .015
		fill = piece(disc,color,.2); add_child(Tiagolas3D.torus(radius,color))
	if fill == null:
		var disc = CylinderMesh.new(); disc.height = .01; fill = piece(disc,color,.1)
