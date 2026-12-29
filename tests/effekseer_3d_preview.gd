extends Node3D

const PAGES = [
	["shadow_cast","shadow_flight","haunt","corruption","epidemic","frost_cast","frost_flight","frost_hit","frost_critical","frost_field","storm_cast","storm_hit","storm_field","frost_armor","chaos_hit"],
	["holy_cast","holy_heal","holy_guard","holy_ground","holy_burst","steel_hit","steel_charge","blood_hit","blood_dot","pack_hit","nature_cast","nature_hit","prey_mark","agony","shadow_hit"],
	["muzzle","rocket_flight","explosion","overheat","device","boss_cast","boss_rupture","boss_channel","boss_lance","interrupt","steam","thorns"]
]
var page := 0
var output := ""
var quality := "high"
var metrics: Dictionary = {}

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--page="):page=clampi(int(arg.trim_prefix("--page=")),0,2)
		if arg.begins_with("--output="):output=arg.trim_prefix("--output=")
		if arg.begins_with("--graphics="):quality=arg.trim_prefix("--graphics=")
	get_window().size=Vector2i(1440,900)
	preload("res://Scripts/3D/RenderQuality3D.gd").select(get_viewport(),quality,false)
	var world=WorldEnvironment.new()
	world.environment=preload("res://Scripts/3D/RenderQuality3D.gd").environment()
	world.environment.background_color=Color("151c2a")
	add_child(world)
	var light=DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-65,-30,0)
	add_child(light)
	var camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=12.3
	camera.position=Vector3(0,12,11)
	add_child(camera)
	camera.look_at(Vector3(0,0,.1))
	var floor_mesh=MeshInstance3D.new()
	var plane=PlaneMesh.new()
	plane.size=Vector2(30,20)
	floor_mesh.mesh=plane
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color("1c2533")
	mat.roughness=.9
	floor_mesh.material_override=mat
	add_child(floor_mesh)
	for index in PAGES[page].size():
		var cell=Node3D.new()
		cell.position=Vector3((index%5-2)*3.0,.15,(index/5-1)*3.2)
		add_child(cell)
		var label=Label3D.new()
		label.text=PAGES[page][index]
		label.position=Vector3(0,.03,1.1)
		label.font_size=24
		label.pixel_size=.009
		label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		cell.add_child(label)
		EffekseerVFX3D.attach(cell,PAGES[page][index],true,1,true)
	# Warm all shaders before starting a synchronized comparison capture.
	for index in 70:await get_tree().process_frame
	for node in get_tree().get_nodes_in_group("effekseer_vfx_3d"):node.restart()
	for index in 12:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var system=Engine.get_singleton("EffekseerSystem")
	metrics={"page":page,"quality":quality,"instances":system.get_total_instance_count(),"draw_calls":system.get_total_draw_call_count(),"vertices":system.get_total_draw_vertex_count(),"emitters":EffekseerVFX3D.active_emitters}
	print(JSON.stringify(metrics))
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
		get_viewport().get_texture().get_image().save_png(output.path_join("gallery-%d-%s.png" % [page,quality]))
		var file=FileAccess.open(output.path_join("gallery-%d-%s.json" % [page,quality]),FileAccess.WRITE)
		file.store_string(JSON.stringify(metrics,"  "))
		get_tree().quit(0 if metrics.instances>0 and metrics.draw_calls>0 else 1)
