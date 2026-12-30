extends MeshInstance3D

# A single persistent GPU surface follows the real projectile path. Only its
# position buffer changes; the UV buffer and material remain allocated once.
const SEGMENTS=15
const ORDER=[0,0,1,0,1,1]
const EDGES=[0,1,1,0,1,0]
const FADE_TIME=.22
var arena: Node3D
var token:=0
var tint:=Color("80d4ff")
var width:=.12
var history: Array=[]
var age:=0.0
var fading:=false
var fade_age:=0.0
var vertex_bytes:=PackedByteArray()
var camera: Camera3D

func _ready() -> void:
	set_as_top_level(true)
	global_transform=Transform3D.IDENTITY
	add_to_group("combat_projectiles_3d")
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var vertices=PackedVector3Array();vertices.resize(SEGMENTS*6)
	var uv=PackedVector2Array();uv.resize(SEGMENTS*6)
	for segment in SEGMENTS:
		for index in 6:uv[segment*6+index]=Vector2(EDGES[index],float(segment+ORDER[index])/SEGMENTS)
	var arrays: Array=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_TEX_UV]=uv
	mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
	vertex_bytes.resize(SEGMENTS*6*12)
	var material=ShaderMaterial.new()
	material.shader=preload("res://Art3D/Spells/ProjectileRibbon.gdshader")
	material.set_shader_parameter("tint",tint)
	material_override=material
	set_process(false)
	hide()

func advance(delta: float, point: Vector3, view: Camera3D) -> void:
	age+=delta
	camera=view
	if history.is_empty() or history[0].point.distance_squared_to(point)>.000001:
		history.push_front({"point":point,"time":age})
	while history.size()>16 or (history.size()>1 and age-float(history.back().time)>FADE_TIME):history.pop_back()
	redraw()

func redraw() -> void:
	if history.size()<2 or not is_instance_valid(camera):hide();return
	var bounds=AABB(history[0].point,Vector3.ZERO)
	for segment in SEGMENTS:
		for index in 6:
			var at=mini(segment+ORDER[index],history.size()-1)
			var point: Vector3=history[at].point
			var direction: Vector3=history[maxi(0,at-1)].point-history[mini(history.size()-1,at+1)].point
			var side=direction.cross(camera.global_position-point).normalized()
			if side.length_squared()<.001:side=camera.global_basis.x
			var taper=pow(1.0-float(at)/maxi(1,history.size()-1),.7)
			point+=side*width*taper*(-1 if EDGES[index]==0 else 1)
			bounds=bounds.expand(point)
			var offset=(segment*6+index)*12
			vertex_bytes.encode_float(offset,point.x)
			vertex_bytes.encode_float(offset+4,point.y)
			vertex_bytes.encode_float(offset+8,point.z)
	mesh.custom_aabb=bounds.grow(width)
	mesh.surface_update_vertex_region(0,0,vertex_bytes)
	show()

func finish() -> void:
	if fading:return
	fading=true
	reparent(arena,true)
	set_process(true)

func _process(delta: float) -> void:
	if not is_instance_valid(arena) or arena.round_id!=token or not arena.is_simulating():queue_free();return
	fade_age+=delta
	material_override.set_shader_parameter("opacity",pow(maxf(0,1-fade_age/FADE_TIME),2))
	if fade_age>=FADE_TIME:queue_free()
