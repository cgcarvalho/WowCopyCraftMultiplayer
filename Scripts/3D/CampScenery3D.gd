extends Node3D
## Original Blender scenery; collisions and stations remain identical on every peer.
var map_id="camp"
var presentation_enabled=true
var fire_light: OmniLight3D
var flames: Array[MeshInstance3D] = []
var clock=0.0
var embers: Array[MeshInstance3D]=[]

func _ready() -> void:
	name="CampScenery"
	collider(Vector3(0,-.3,0),Vector3(23,.6,17))
	for x in [-10.9,10.9]: collider(Vector3(x,.5,0),Vector3(.35,1,16))
	for z in [-7.9,7.9]: collider(Vector3(0,.5,z),Vector3(22,1,.35))
	collider(Vector3(-6,1,-2.3),Vector3(3.1,2,2.8))
	collider(Vector3(6.5,1,-5.2),Vector3(2.9,2,2.6))
	collider(Vector3(-7,.8,4.5),Vector3(2.4,1.6,2.2))
	collider(Vector3(0,.45,-3.3),Vector3(2.3,.9,1.2))
	collider(Vector3(0,.15,.5),Vector3(1.4,.3,1.4))
	for x in [-2,2]: collider(Vector3(x,.23,.6),Vector3(.5,.46,1.6))
	if not presentation_enabled or DisplayServer.get_name()=="headless": return
	var environment=WorldEnvironment.new()
	var settings=preload("res://Scripts/3D/RenderQuality3D.gd").environment()
	settings.background_mode=Environment.BG_SKY
	var sky=settings.sky.sky_material as ProceduralSkyMaterial
	sky.sky_top_color=Color("142d40"); sky.sky_horizon_color=Color("738b86")
	sky.ground_bottom_color=Color("263c3c"); sky.ground_horizon_color=Color("5e7873")
	sky.sky_energy_multiplier=.65; settings.ambient_light_energy=.6
	settings.ambient_light_color=Color("acc4c9"); settings.fog_enabled=true
	settings.fog_light_color=Color("405d64"); settings.fog_density=.008
	settings.glow_intensity=.5; environment.environment=settings; add_child(environment)
	var sun=DirectionalLight3D.new(); sun.rotation_degrees=Vector3(-48,-32,0)
	sun.light_color=Color("d0d6bd"); sun.light_energy=1.05; sun.shadow_enabled=true
	sun.directional_shadow_max_distance=45; sun.shadow_normal_bias=2; add_child(sun)
	var fill=DirectionalLight3D.new(); fill.rotation_degrees=Vector3(-35,145,0)
	fill.light_color=Color("84b8d5"); fill.light_energy=.2; fill.sky_mode=DirectionalLight3D.SKY_MODE_LIGHT_ONLY; add_child(fill)
	var model=preload("res://Art3D/Camp/Camp.glb").instantiate(); model.name="CampModel"; add_child(model)
	var surfaces=preload("res://Scripts/3D/ArenaScenery3D.gd").new(); surfaces.map_id="garden"
	var materials: Dictionary = {}
	for mesh in model.find_children("*","MeshInstance3D",true,false):
		for index in mesh.mesh.get_surface_count():
			var source=mesh.get_active_material(index) as BaseMaterial3D
			if source==null: continue
			var key=source.get_instance_id()
			if not materials.has(key): materials[key]=surfaces.surface_material(source)
			mesh.set_surface_override_material(index,materials[key])
	surfaces.free()
	for id in arena_stations():
		var point: Vector3=preload("res://Scripts/3D/CampSession3D.gd").STATIONS[id]
		var label=Label3D.new(); label.text={"wardrobe":"VISUAIS","map":"EXPEDIÇÃO","fire":"FOGUEIRA","training":"TREINAMENTO"}[id]
		label.position=point+Vector3(0,1.7 if id!="fire" else 1.5,0)
		if id=="wardrobe": label.position+=Vector3(1,.2,1.5)
		label.font_size=48; label.pixel_size=.008; label.outline_size=8
		label.modulate=Color("f0deac"); label.billboard=BaseMaterial3D.BILLBOARD_ENABLED; label.no_depth_test=false; add_child(label)
	fire_light=lamp(Vector3(0,1.1,.5),Color("ffb16c"),2.4,6.5)
	for point in [Vector3(-3.6,2,-.3),Vector3(3.2,2,-3.8),Vector3(8,2,1.7),Vector3(-5.1,2,3.7)]: lamp(point,Color("ffce84"),.65,4)
	build_fire()

func arena_stations() -> Array: return ["wardrobe","map","fire","training"]

func collider(point: Vector3, dimensions: Vector3) -> void:
	var body=StaticBody3D.new(); body.collision_layer=1; body.collision_mask=0; body.position=point
	var shape=CollisionShape3D.new(); var box=BoxShape3D.new(); box.size=dimensions; shape.shape=box; body.add_child(shape); add_child(body)

func lamp(point: Vector3, color: Color, energy: float, radius: float) -> OmniLight3D:
	var light=OmniLight3D.new(); light.position=point; light.light_color=color; light.light_energy=energy; light.omni_range=radius; add_child(light); return light

func build_fire() -> void:
	for index in 5:
		var flame=MeshInstance3D.new(); var mesh=SphereMesh.new(); mesh.radius=.16+index*.014; mesh.height=.85; mesh.radial_segments=10; mesh.rings=5; flame.mesh=mesh
		var material=StandardMaterial3D.new(); material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color=Color("ffbf63") if index%2 else Color("ed703d"); material.emission_enabled=true; material.emission=material.albedo_color; material.emission_energy_multiplier=1.3
		flame.material_override=material; flame.position=Vector3(sin(index*2.4)*.22,.48,.5+cos(index*2.4)*.22); add_child(flame); flames.append(flame)
	var spark_mesh=SphereMesh.new(); spark_mesh.radius=.025; spark_mesh.height=.05; spark_mesh.radial_segments=6; spark_mesh.rings=3
	var spark_material=StandardMaterial3D.new(); spark_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED; spark_material.albedo_color=Color("ffc17b")
	spark_material.emission_enabled=true; spark_material.emission=Color("ff9457")
	for index in (8 if preload("res://Scripts/3D/RenderQuality3D.gd").current=="low" else 18):
		var spark=MeshInstance3D.new(); spark.mesh=spark_mesh; spark.material_override=spark_material; spark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(spark); embers.append(spark)

func _process(delta: float) -> void:
	clock+=delta
	if fire_light==null: return
	fire_light.light_energy=2.4+sin(clock*3.3)*.12+sin(clock*5.9)*.05
	for index in flames.size():
		var flame=flames[index]; flame.scale=Vector3(1+sin(clock*3+index)*.12,.7+sin(clock*4.2+index*1.7)*.25,1)
		flame.rotation.z=sin(clock*2.7+index)*.13
	for index in embers.size():
		embers[index].visible=index<8 or preload("res://Scripts/3D/RenderQuality3D.gd").current!="low"
		var progress=fmod(clock*.35+float(index)/embers.size(),1.0)
		embers[index].position=Vector3(sin(index*2.4+progress)*.3,.3+progress*2.1,.5+cos(index*2.4+progress)*.3)
		embers[index].scale=Vector3.ONE*(sin(progress*PI)*.8+.1)
