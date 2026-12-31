extends Node3D

var arena: Node3D
var target_id = 0
var source_id = 0
var color = Color.WHITE
var kind = "shadow_bolt"
var duration = 0.3
var windup = 0.0
var released = false
var token = 0
var age = 0.0
var origin = Vector3.ZERO
var body: Node3D
var trail: Array[MeshInstance3D] = []
var history: Array[Vector3] = []
var shadow_visual: Node3D
var lightning: Array[MeshInstance3D] = []
var native_trail: Node3D
var lightning_branches: Array[MeshInstance3D] = []
var ribbon_trail: MeshInstance3D

func _ready() -> void:
	add_to_group("combat_projectiles_3d")
	origin = global_position
	body = Node3D.new()
	add_child(body)
	body.visible = windup <= 0
	var native_style={"arrow":"nature_cast","aimed_shot":"nature_cast","poison_arrow":"nature_cast","multishot":"nature_cast","frost_lance":"frost_flight","ice_bolt":"frost_flight","rivet_shot":"rocket_flight","shield":"holy_cast","shield_return":"holy_cast","judgement":"holy_cast","haunt":"haunt","lightning":"storm_hit"}.get(kind,"")
	native_trail=EffekseerVFX3D.attach(body,native_style,true,.3 if kind in ["arrow","rivet_shot"] else .7)
	if kind=="lightning":
		for index in 18:
			var segment=CylinderMesh.new();segment.radial_segments=5
			segment.top_radius=0.014 if index%2 else 0.04;segment.bottom_radius=segment.top_radius;segment.height=1
			var electric=StandardMaterial3D.new();electric.albedo_color=Color("e9fcff") if index%2 else Color("69cfff")
			electric.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;electric.emission_enabled=true;electric.emission=electric.albedo_color;electric.emission_energy_multiplier=2.0
			var node=mesh_part(segment,electric,self);node.set_as_top_level(true);lightning.append(node)
		if EffekseerVFX3D.available():
			for index in (2 if preload("res://Scripts/3D/RenderQuality3D.gd").current=="low" else 5):
				var branch_mesh=CylinderMesh.new();branch_mesh.top_radius=.012;branch_mesh.bottom_radius=.004;branch_mesh.height=1;branch_mesh.radial_segments=4
				var branch_mat=StandardMaterial3D.new();branch_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;branch_mat.albedo_color=Color("91c9ff")
				var branch=mesh_part(branch_mesh,branch_mat,self);branch.set_as_top_level(true);lightning_branches.append(branch)
		return
	# Basic attacks keep their small anticipation orb; the actual spell gets the skull.
	if kind in ["shadow_bolt","chaos_bolt"] and windup<=0:
		shadow_visual = preload("res://Scripts/3D/ShadowBoltFX3D.gd").new()
		body.add_child(shadow_visual)
		if kind=="chaos_bolt":shadow_visual.scale=Vector3.ONE*1.6;shadow_visual.visual_scale=1.6
		return
	var mat = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.8
	if kind in ["axe","axe_return"]:
		var haft=CylinderMesh.new();haft.top_radius=.018;haft.bottom_radius=.022;haft.height=.48
		mesh_part(haft,mat,body)
		var blade=PrismMesh.new();blade.size=Vector3(.26,.20,.045)
		mesh_part(blade,mat,body).position=Vector3(.10,.15,0)
	elif kind=="sonic_note":
		for index in 3:
			var wave=Tiagolas3D.torus(.075+index*.035,color);body.add_child(wave);wave.rotation.x=PI*.5;wave.position.z=index*.06
	elif kind in ["arrow", "aimed_shot", "poison_arrow", "multishot"]:
		var shaft = CylinderMesh.new()
		shaft.top_radius = 0.008
		shaft.bottom_radius = 0.008
		shaft.height = 0.55 if kind == "aimed_shot" else 0.40
		var node = mesh_part(shaft, mat, body)
		node.rotation.x = PI * 0.5
		var head = PrismMesh.new()
		head.size = Vector3(0.06, 0.06, 0.10)
		mesh_part(head, mat, body).position.z = -0.23
		var fin = BoxMesh.new()
		fin.size = Vector3(0.08, 0.015, 0.10)
		mesh_part(fin, mat, body).position.z = 0.15
	elif kind in ["ice_bolt", "frost_lance"]:
		var crystal = CylinderMesh.new()
		crystal.top_radius = 0
		crystal.bottom_radius = 0.10 if kind == "frost_lance" else 0.055
		crystal.height = 0.90 if kind == "frost_lance" else 0.42
		crystal.radial_segments = 5
		var tip = mesh_part(crystal, mat, body)
		tip.rotation.x = -PI * 0.5
		var core = mat.duplicate() as StandardMaterial3D
		core.albedo_color = Color("e1faff")
		core.emission = Color("c9f5ff")
		var spine = BoxMesh.new()
		spine.size = Vector3(0.022, 0.022, crystal.height * 0.70)
		mesh_part(spine, core, body)
		for index in 3:
			var shard = PrismMesh.new()
			shard.size = Vector3(0.06, 0.09, 0.19)
			var fin = mesh_part(shard, mat, body)
			var angle = index * TAU / 3
			fin.position = Vector3(cos(angle) * 0.065, sin(angle) * 0.065, 0.11)
			fin.rotation.z = angle
	elif kind == "rivet_shot":
		var rivet = CapsuleMesh.new()
		rivet.radius = 0.035
		rivet.height = 0.16
		mesh_part(rivet, mat, body).rotation.x = PI * 0.5
	elif kind in ["shield","shield_return"]:
		var disk=CylinderMesh.new();disk.top_radius=0.15;disk.bottom_radius=0.15;disk.height=0.045;disk.radial_segments=8
		mesh_part(disk,mat,body).rotation.x=PI*.5
		for index in 2:
			var brace=BoxMesh.new();brace.size=Vector3(0.24,0.035,0.055)
			mesh_part(brace,mat,body).rotation.z=index*PI*.5
	elif kind == "judgement":
		var head = BoxMesh.new()
		head.size = Vector3(0.20, 0.12, 0.12)
		mesh_part(head, mat, body)
		var handle = CylinderMesh.new()
		handle.top_radius = 0.025
		handle.bottom_radius = 0.025
		handle.height = 0.25
		mesh_part(handle, mat, body).position.y = -0.15
	else:
		var orb = SphereMesh.new()
		orb.radius = 0.09
		orb.height = 0.18
		var core = StandardMaterial3D.new()
		core.albedo_color = Color("50237d")
		core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		core.emission_enabled = true
		core.emission = Color("642d9c")
		core.emission_energy_multiplier = 0.8
		mesh_part(orb, core, body)
		for index in 2:
			var ring = Tiagolas3D.torus(0.14, color)
			ring.rotation.x = index * PI * 0.5
			body.add_child(ring)
	for index in 5:
		var sphere = SphereMesh.new()
		sphere.radius = 0.025 * (1 - index * 0.14)
		sphere.height = sphere.radius * 2
		var node = mesh_part(sphere, mat, self)
		node.set_as_top_level(true)
		node.visible = false
		trail.append(node)
	if EffekseerVFX3D.available():
		ribbon_trail=preload("res://Scripts/3D/ProjectileTrail3D.gd").new()
		ribbon_trail.arena=arena;ribbon_trail.token=token
		ribbon_trail.tint=Color("79d7ff") if kind in ["frost_lance","ice_bolt"] else Color("af60e5") if kind in ["haunt","shadow_bolt"] else Color("91dd9c") if kind in ["arrow","aimed_shot","poison_arrow","multishot"] else Color("ffd88a")
		ribbon_trail.width=.16 if kind in ["frost_lance","ice_bolt","haunt"] else .06 if kind in ["arrow","rivet_shot"] else .11
		add_child(ribbon_trail)

func mesh_part(mesh: Mesh, mat: Material, parent: Node3D) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.material_override = mat
	parent.add_child(node)
	return node

func _process(delta: float) -> void:
	var target = arena.actors.get(target_id)
	if target == null or arena.round_id != token or not arena.is_simulating() or not arena.actors.has(source_id) or not arena.actors[source_id].alive() or not target.alive():
		queue_free()
		return
	age += delta
	if age < windup:
		return
	if not released:
		if windup > 0:
			origin = arena.actors[source_id].weapon_position()
			global_position = origin
		body.visible = true
		released = true
	var progress = minf(1, (age - windup) / maxf(0.01, duration - windup))
	var destination = target.global_position + Vector3.UP * target.effect_height()
	if kind=="shield_return":destination=target.weapon_position(true)
	if kind=="lightning":
		var direction=destination-origin
		var side=direction.cross(Vector3.UP).normalized()
		if side.length_squared()<0.01:side=Vector3.RIGHT
		var previous_point=origin
		for index in 9:
			var f=float(index+1)/9
			var next=origin.lerp(destination,f)
			if index<8:next+=side*sin(age*110+index*5.31)*0.12+Vector3.UP*cos(age*97+index*3.1)*0.08
			var axis=next-previous_point
			for layer in 2:
				var node=lightning[index*2+layer]
				node.global_transform=Transform3D(Basis(Quaternion(Vector3.UP,axis.normalized())),(next+previous_point)*0.5)
				node.scale=Vector3(1,axis.length(),1)
			previous_point=next
		for index in lightning_branches.size():
			var start=origin.lerp(destination,float(index+1)/(lightning_branches.size()+1))
			var branch_axis=(side*(.28 if index%2 else -.28)+Vector3.UP*.30)*(1+sin(age*95+index)*.2)
			lightning_branches[index].global_transform=Transform3D(Basis(Quaternion(Vector3.UP,branch_axis.normalized())),start+branch_axis*.5)
			lightning_branches[index].scale=Vector3(1,branch_axis.length(),1)
		if native_trail!=null:native_trail.global_position=destination
		if progress>=1:queue_free()
		return
	var previous = global_position
	global_position = origin.lerp(destination, progress)
	if kind in ["arrow", "aimed_shot", "multishot", "poison_arrow"]:
		global_position.y += sin(progress * PI) * 0.18
	if previous.distance_squared_to(global_position) > 0.000001:
		var direction = global_position - previous
		var up = Vector3.FORWARD if absf(direction.normalized().dot(Vector3.UP)) > 0.98 else Vector3.UP
		body.look_at(body.global_position + direction, up)
	if kind in ["judgement","shield","shield_return","axe","axe_return"]:
		body.rotate_z(age * 10)
	elif kind == "shadow_bolt" and shadow_visual==null:
		body.rotate_z(age * 5)
	if shadow_visual!=null:
		shadow_visual.advance(delta,progress,arena.camera)
		if progress>=1:
			shadow_visual.finish(arena)
			queue_free()
		return
	history.push_front(global_position)
	if ribbon_trail!=null:ribbon_trail.advance(delta,global_position,arena.camera)
	if history.size() > 12:
		history.pop_back()
	for index in trail.size():
		var at = mini(history.size() - 1, index * 2)
		trail[index].visible = at > 0 and ribbon_trail==null
		trail[index].global_position = history[at]
	if progress >= 1:
		if ribbon_trail!=null:ribbon_trail.finish()
		queue_free()
