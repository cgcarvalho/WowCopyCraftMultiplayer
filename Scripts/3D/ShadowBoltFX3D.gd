extends Node3D
var visual_scale = 1.0

const IMPACT_TIME = .36
const TRAIL_LENGTH = 2.2
var arena: Node3D
var token = 0
var age = 0.0
var morph = 0.0
var impact_age = -1.0
var face: MeshInstance3D
var face_material: ShaderMaterial
var ribbon: MeshInstance3D
var ribbon_mesh: ImmediateMesh
var trail_material: ShaderMaterial
var light: OmniLight3D
var shockwave: MeshInstance3D
var shock_material: StandardMaterial3D
var history: Array[Vector3] = []
var native_flame: Node3D

func _ready() -> void:
	set_process(false)
	face_material = ShaderMaterial.new()
	face_material.shader = preload("res://Art3D/Spells/ShadowBolt.gdshader")
	face_material.render_priority = 8
	face_material.set_shader_parameter("march_steps",preload("res://Scripts/3D/RenderQuality3D.gd").settings().shadow_steps)
	face = MeshInstance3D.new()
	var quad = QuadMesh.new()
	quad.size = Vector2(1.62,1.86)
	face.mesh = quad
	face.material_override = face_material
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(face)
	trail_material = ShaderMaterial.new()
	trail_material.shader = preload("res://Art3D/Spells/ShadowTrail.gdshader")
	ribbon_mesh = ImmediateMesh.new()
	ribbon = MeshInstance3D.new()
	ribbon.mesh = ribbon_mesh
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ribbon)
	ribbon.set_as_top_level(true)
	ribbon.global_transform = Transform3D.IDENTITY
	light = OmniLight3D.new()
	light.light_color = Color("6322ad")
	light.light_energy = .9
	light.light_specular = 0
	light.omni_range = 2.6
	light.shadow_enabled = false
	add_child(light)
	shockwave = Tiagolas3D.torus(.3,Color("6c2baa"))
	shock_material = shockwave.material_override.duplicate()
	shock_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shock_material.emission_energy_multiplier = .45
	shockwave.material_override = shock_material
	shockwave.hide()
	add_child(shockwave)
	native_flame=EffekseerVFX3D.attach(self,"shadow_flight",true,.85)

func advance(delta: float, progress: float, camera: Camera3D) -> void:
	age += delta
	morph = smoothstep(.24,.58,progress)
	face_material.set_shader_parameter("morph",morph)
	face_material.set_shader_parameter("effect_time",age)
	trail_material.set_shader_parameter("effect_time",age)
	face.global_basis = camera.global_basis.scaled(Vector3.ONE*visual_scale)
	var point = global_position
	if history.is_empty() or history[0].distance_squared_to(point)>.0001:
		history.push_front(point)
	if history.size()>80:history.pop_back()
	var length_ = 0.0
	for index in range(1,history.size()):
		length_ += history[index-1].distance_to(history[index])
		if length_>TRAIL_LENGTH:
			history.resize(index+1)
			break
	update_ribbon(camera)
	light.light_energy = .8+sin(age*37)*.12

func update_ribbon(camera: Camera3D) -> void:
	ribbon_mesh.clear_surfaces()
	if history.size()<2:return
	ribbon_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,trail_material)
	var distance_ = 0.0
	for index in history.size():
		if index>0:distance_+=history[index-1].distance_to(history[index])
		var t = clampf(distance_/TRAIL_LENGTH,0,1)
		var tangent = history[maxi(0,index-1)]-history[mini(history.size()-1,index+1)]
		var side = tangent.cross(camera.global_position-history[index]).normalized()
		if side.length_squared()<.001:side=camera.global_basis.x
		var width = (.29+sin(t*PI)*.16)*(1-t*.75)
		for edge in 2:
			ribbon_mesh.surface_set_uv(Vector2(edge,t))
			ribbon_mesh.surface_add_vertex(history[index]+side*width*(-1 if edge==0 else 1))
	ribbon_mesh.surface_end()

func finish(owner_arena: Node3D) -> void:
	if native_flame!=null:native_flame.stop()
	var impact=EffekseerVFX3D.attach(self,"shadow_hit",false,1.1,true)
	if impact!=null:impact.playback_rate=2.0
	arena = owner_arena
	token = arena.round_id
	reparent(arena,true)
	# Put the dissipating burst on the visible surface of large targets.
	global_position += arena.camera.global_basis.z*.65
	add_to_group("combat_projectiles_3d")
	impact_age = 0
	shockwave.show()
	set_process(true)

func _process(delta: float) -> void:
	if not is_instance_valid(arena) or not arena.is_simulating() or arena.round_id!=token:
		queue_free()
		return
	impact_age += delta
	if impact_age>=IMPACT_TIME:
		queue_free()
		return
	age += delta
	var progress = impact_age/IMPACT_TIME
	face.global_basis = arena.camera.global_basis
	face_material.set_shader_parameter("effect_time",age)
	face_material.set_shader_parameter("burst",progress)
	trail_material.set_shader_parameter("opacity",1-progress)
	trail_material.set_shader_parameter("effect_time",age)
	light.light_energy = .8*pow(1-progress,2)
	shockwave.global_basis = arena.camera.global_basis*Basis(Vector3.RIGHT,PI*.5).scaled(Vector3.ONE*(.45+progress*2.8))
	shock_material.albedo_color.a = pow(1-progress,2)*.75
