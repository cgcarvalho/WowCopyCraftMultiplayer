extends Node
## Native renderer benchmark; records measurements rather than asserting FPS.
## Use the same engine, GPU, resolution and profile for before/after comparisons.

var arena
var output=""
var quick=false

func percentile(values: Array, fraction: float) -> float:
	values.sort()
	return values[mini(values.size()-1,floori((values.size()-1)*fraction))]

func _ready() -> void:
	if DisplayServer.get_name()=="headless":
		push_error("Performance capture needs a real renderer; omit --headless")
		get_tree().quit(1);return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):output=arg.trim_prefix("--output=")
		if arg=="--quick":quick=true
	if output.is_empty():output=ProjectSettings.globalize_path("user://performance-3d")
	DirAccess.make_dir_recursive_absolute(output)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps=0
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena);arena.start_solo();arena.set_physics_process(false)
	var ally=arena.spawn_actor(2,false,Vector3(1.7,0,1.0),"Aurora","boss",TalentTree3D.default_build("Aurora"))
	var hero=arena.actors[1]
	hero.position=Vector3(-1.7,0,1.0)
	var report={"engine":Engine.get_version_info().string,"adapter":RenderingServer.get_video_adapter_name(),"renderer":RenderingServer.get_current_rendering_method(),"scenario":"2 players + boss; repeated melee, blizzard, lightning and Shadow Bolt; no networking", "samples":[]}
	var viewport=get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	var dimensions_list=[Vector2i(1280,720)] if quick else [Vector2i(1280,720),Vector2i(1920,1080)]
	var maps=["ruins"] if quick else ["ruins","forge","glacier"]
	for dimensions in dimensions_list:
		get_window().size=dimensions
		for map_id in maps:
			arena.phase="lobby";arena.select_arena(map_id);arena.phase="active"
			for quality in arena.RenderQuality.IDS:
				arena.clear_effects();arena.set_graphics_quality(quality,false)
				var cpu: Array=[];var gpu: Array=[];var draw_calls: Array=[]
				for frame in (60 if quick else 120):
					if frame%24==0:hero.play_action("attack")
					if frame%12==0:
						arena.effect("blizzard",2,-1,Vector3(0,0,-1))
						arena.effect("lightning_impact",2,-1)
					if frame%30==0:arena.projectile(2,-1,Color("682ead"),"shadow_bolt",.6)
					hero.server_tick(1.0/60);ally.server_tick(1.0/60)
					await get_tree().process_frame
					await RenderingServer.frame_post_draw
					if frame<(20 if quick else 40):continue
					cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(viewport)+RenderingServer.get_frame_setup_time_cpu())
					gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
					draw_calls.append(RenderingServer.viewport_get_render_info(viewport,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
				var sample={"arena":map_id,"quality":quality,"width":dimensions.x,"height":dimensions.y,"frames":gpu.size(),"render_cpu_median_ms":percentile(cpu,.5),"render_cpu_p95_ms":percentile(cpu,.95),"gpu_median_ms":percentile(gpu,.5),"gpu_p95_ms":percentile(gpu,.95),"draw_calls_median":percentile(draw_calls,.5)}
				report.samples.append(sample)
				var image=get_viewport().get_texture().get_image()
				if image.is_empty():push_error("Empty capture");get_tree().quit(1);return
				image.save_png(output.path_join("%s-%s-%dx%d.png" % [map_id,quality,dimensions.x,dimensions.y]))
				print("PERFORMANCE_SAMPLE ",JSON.stringify(sample))
	var file=FileAccess.open(output.path_join("performance.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t"));file.close()
	print("PERFORMANCE_3D_OK")
	get_tree().quit()
