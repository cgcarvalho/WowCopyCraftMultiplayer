extends Node3D
## Distant silhouettes never enter the playable rectangle or navigation data.
var map_id = "ruins"
var moving: Array = []
var time = 0.0
var materials: Dictionary = {}

func material(color: String, glow: float = 0) -> StandardMaterial3D:
	var key = color+str(glow)
	if materials.has(key): return materials[key]
	var value = StandardMaterial3D.new(); value.albedo_color = Color(color).lerp(Color(ArenaCatalog3D.definition(map_id).sky),.32); value.roughness = .9
	if glow>0: value.emission_enabled = true; value.emission = Color(color); value.emission_energy_multiplier = glow
	materials[key] = value
	return value

func piece(mesh: Mesh, point: Vector3, color: String, glow: float = 0) -> MeshInstance3D:
	var node = MeshInstance3D.new(); node.mesh = mesh; node.position = point; node.material_override = material(color,glow)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(node); return node

func box(point: Vector3, size_: Vector3, color: String) -> MeshInstance3D:
	var mesh = BoxMesh.new(); mesh.size = size_; return piece(mesh,point,color)

func pillar(point: Vector3, radius: float, height: float, color: String, top: float = -1) -> MeshInstance3D:
	var mesh = CylinderMesh.new(); mesh.bottom_radius = radius; mesh.top_radius = radius if top<0 else top; mesh.height = height; mesh.radial_segments = 8; return piece(mesh,point,color)

func _ready() -> void:
	var count = 12 if preload("res://Scripts/3D/RenderQuality3D.gd").current == "low" else 20
	for index in count:
		var angle = TAU*index/count
		var radius = 23.0+float(index%3)*7
		var point = Vector3(cos(angle)*radius,-3.0,sin(angle)*radius)
		match map_id:
			"ruins":
				var island = pillar(point,.8,3.5,"222239",3.1); island.rotation.z = .2*sin(index*2.1)
				pillar(point+Vector3(0,2.4,0),.35,2.6,"34334b")
				if index%3==0:
					var glow = pillar(point+Vector3(0,6,0),.5,2.0,"8a64cc",.08); glow.material_override = material("8a64cc",.8)
					moving.append({"node":island,"rest":point,"phase":float(index),"kind":"float"})
			"garden":
				pillar(point,3.8,3,"233d3d",2.8)
				pillar(point+Vector3(0,4,0),.35,7,"3b3b44")
				for layer in 3: pillar(point+Vector3(0,7+layer,0),3.2-layer*.7,3,"2d5551" if index%2==0 else "3b5265",.1)
			"glacier":
				var mountain = PrismMesh.new(); mountain.size = Vector3(9,7+index%4*2,7)
				piece(mountain,point,"4c728d").rotation.y = angle
				var snow = PrismMesh.new(); snow.size = Vector3(5.5,4+index%4,4.3)
				piece(snow,point+Vector3(0,2.2,0),"a9c8d8").rotation.y = angle
			"forge":
				box(point,Vector3(7,5,5),"302d34")
				pillar(point+Vector3(0,4,0),1.0,6+index%3,"4e3c36")
				box(point+Vector3(0,1,2.6),Vector3(2.3,2,.08),"9b4c2e").material_override = material("c16337",.9)
			"coliseum":
				for layer in 3: box(point+Vector3(0,layer*1.1,layer*1.2),Vector3(8,.8,2.8),"635b59")
				pillar(point+Vector3(0,3,0),.35,7,"9c8a70")
			"dock":
				var hull = box(point+Vector3(0,1,0),Vector3(2.4,1.8,7),"263c4a"); hull.rotation.y = angle*.3
				pillar(point+Vector3(0,5,0),.12,8,"394957")
				box(point+Vector3(.3,5,0),Vector3(.08,3.2,3.8),"5a7180")
				moving.append({"node":hull,"rest":hull.position,"phase":float(index),"kind":"boat"})
	if map_id in ["garden","forge","glacier"]:
		for index in 14:
			var point = Vector3(-10+fmod(index*3.7,20),1+fmod(index*1.3,3),-9-fmod(index*2.4,5))
			var mesh = SphereMesh.new(); mesh.radius = .025 if map_id!="glacier" else .04; mesh.height = mesh.radius*2; mesh.radial_segments = 6; mesh.rings = 3
			var mote = piece(mesh,point,"ffc080" if map_id=="forge" else "bbd8db",.4)
			moving.append({"node":mote,"rest":point,"phase":float(index),"kind":"mote"})

func _process(delta: float) -> void:
	time += delta
	for item in moving:
		var node: Node3D = item.node
		var phase = float(item.phase)
		node.position.y = item.rest.y+sin(time*.4+phase)*(.25 if item.kind=="float" else .08)
		if item.kind=="boat": node.rotation.z = sin(time*.6+phase)*.025
		elif item.kind=="mote": node.position.x = item.rest.x+sin(time*.3+phase)*.5; node.position.y = item.rest.y+fmod(time*.15+phase*.7,2)
