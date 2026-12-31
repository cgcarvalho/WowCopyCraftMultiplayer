extends Node3D
## Visuals read the replicated kit; they never change protection or resources.
var actor
var wall: MeshInstance3D
var harmony: Array[MeshInstance3D]=[]
var axes: Array[Node]=[]
var current_spec=""

func material(color: Color,alpha: float = 1.0) -> StandardMaterial3D:
	var result=StandardMaterial3D.new();result.albedo_color=Color(color,alpha);result.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	result.emission_enabled=true;result.emission=color;result.emission_energy_multiplier=.7
	if alpha<1:result.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;result.cull_mode=BaseMaterial3D.CULL_DISABLED
	return result

func _ready() -> void:
	actor=get_parent()
	if DisplayServer.get_name()=="headless":set_process(false);return
	if actor.hero_id=="Samira":
		axes=actor.visual.find_children("*Axe*","MeshInstance3D",true,false)
		wall=MeshInstance3D.new();var mesh=ImmediateMesh.new();wall.mesh=mesh;wall.material_override=material(Color("f0bc74"),.30)
		wall.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(wall)
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for index in 18:
			var a=deg_to_rad(-60.0+120.0*index/18);var b=deg_to_rad(-60.0+120.0*(index+1)/18)
			var p=Vector3(sin(a)*.85,.20,-cos(a)*.85);var q=Vector3(sin(b)*.85,.20,-cos(b)*.85)
			for vertex in [p,q,p+Vector3.UP*.85,q,q+Vector3.UP*.85,p+Vector3.UP*.85]:mesh.surface_add_vertex(vertex)
		mesh.surface_end()
	else:
		for index in 3:
			var node=MeshInstance3D.new();var gem=PrismMesh.new();gem.size=Vector3(.055,.13,.055);node.mesh=gem
			node.material_override=material(Color("e9c67a"));node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(node);harmony.append(node)

func _process(_delta: float) -> void:
	visible=actor.alive() and actor.arena.is_simulating() and actor.kit!=null
	if not visible:return
	if wall!=null:
		for axe in axes:axe.visible=not actor.kit.buffs.has("axe_away")
		wall.visible=actor.kit.buffs.has("jarl_wall") and actor.kit.wall_budget>0
		wall.rotation.y=actor.facing_yaw
		return
	var anchor=actor.to_local(actor.weapon_position(true))+Vector3.UP*.22
	if current_spec!=actor.build.get("spec",""):
		current_spec=actor.build.get("spec","")
		for node in harmony:
			node.material_override.albedo_color=Color("69d9bb") if current_spec=="maestro" else Color("e9c67a")
			node.material_override.emission=node.material_override.albedo_color
	for index in harmony.size():
		harmony[index].visible=index<actor.kit.count("harmony")
		harmony[index].position=anchor+Vector3((index-1)*.11,sin(Time.get_ticks_msec()*.004+index)*.025,0)
