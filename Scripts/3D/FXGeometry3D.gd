extends RefCounted

# Never mutate these meshes after retrieving them. Node transforms and shader
# instance parameters hold the animation state independently for every effect.
static var meshes: Dictionary = {}
static var shared_material: ShaderMaterial

static func material() -> ShaderMaterial:
	if shared_material==null:
		shared_material=ShaderMaterial.new()
		shared_material.shader=preload("res://Art3D/Spells/SharedPart.gdshader")
	return shared_material

static func sphere(radius: float, height: float) -> SphereMesh:
	var key=["sphere",radius,height]
	if not meshes.has(key):
		var mesh=SphereMesh.new()
		mesh.radius=radius;mesh.height=height
		meshes[key]=mesh
	return meshes[key]

static func prism(size: Vector3) -> PrismMesh:
	var key=["prism",size]
	if not meshes.has(key):
		var mesh=PrismMesh.new();mesh.size=size
		meshes[key]=mesh
	return meshes[key]

static func box(size: Vector3) -> BoxMesh:
	var key=["box",size]
	if not meshes.has(key):
		var mesh=BoxMesh.new();mesh.size=size
		meshes[key]=mesh
	return meshes[key]

static func torus(radius: float) -> TorusMesh:
	var key=["torus",radius]
	if not meshes.has(key):
		var mesh=TorusMesh.new()
		mesh.inner_radius=maxf(0.01,radius-0.025);mesh.outer_radius=radius+0.025
		mesh.rings=40;mesh.ring_segments=6
		meshes[key]=mesh
	return meshes[key]
