extends RefCounted

const VERTICES = 15*6
const ENTRIES = [0,0,1,0,1,1]
const POINTS = ["base","tip","tip","base","tip","base"]
var mesh = ArrayMesh.new()
var vertex_bytes = PackedByteArray()
var color_bytes = PackedByteArray()

func _init() -> void:
	var vertices=PackedVector3Array();vertices.resize(VERTICES)
	var colors=PackedColorArray();colors.resize(VERTICES)
	var arrays: Array=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_COLOR]=colors
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
	vertex_bytes.resize(VERTICES*12)
	color_bytes.resize(VERTICES*4)

func update(samples: Array, age: float, color: Color) -> bool:
	if samples.size()<2:return false
	vertex_bytes.fill(0);color_bytes.fill(0)
	var bounds=AABB(samples[0].base,Vector3.ZERO)
	var vertex=0
	for entry in range(1,mini(16,samples.size())):
		for index in 6:
			var sample: Dictionary=samples[entry-1+ENTRIES[index]]
			var point: Vector3=sample[POINTS[index]]
			bounds=bounds.expand(point)
			vertex_bytes.encode_float(vertex*12,point.x)
			vertex_bytes.encode_float(vertex*12+4,point.y)
			vertex_bytes.encode_float(vertex*12+8,point.z)
			color_bytes[vertex*4]=roundi(color.r*255)
			color_bytes[vertex*4+1]=roundi(color.g*255)
			color_bytes[vertex*4+2]=roundi(color.b*255)
			color_bytes[vertex*4+3]=roundi(clampf(1-(age-float(sample.age))/.14,0,1)*.42*255)
			vertex+=1
	mesh.custom_aabb=bounds.grow(.05)
	mesh.surface_update_vertex_region(0,0,vertex_bytes)
	mesh.surface_update_attribute_region(0,0,color_bytes)
	return true
