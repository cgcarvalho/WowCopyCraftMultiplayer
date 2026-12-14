extends Node
## Run with Forward+: verify real pixels, including the arenas' merged meshes.
var failures = 0
var output = ""

func check(value: bool, title: String) -> void:
	if value:print("PASS: " + title)
	else:
		failures += 1
		push_error("FAIL: " + title)

func frame() -> Image:
	for index in 4:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):output = arg.trim_prefix("--output=")
	if not output.is_empty():DirAccess.make_dir_recursive_absolute(output)
	var arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	arena.start_solo()
	arena.set_physics_process(false)
	arena.set_process(false)
	arena.hud.hide()
	arena.actor_bars.hide()
	for node in arena.find_children("*", "Node", true, false):
		node.set_process(false)
		node.set_physics_process(false)
	Engine.time_scale = 0
	for actor in arena.actors.values():actor.animation_tree.active = false
	var hero = arena.actors[1]
	hero.position = Vector3(-3.8, 0, -1.5)
	hero.set_facing(PI, true)
	arena.camera.position = Vector3(-3.8, 7, 5.0)
	arena.camera.look_at(hero.position + Vector3.UP * 0.6)
	for id in ArenaCatalog3D.IDS:
		hero.position = Vector3(-9.5, 0, 4.7) if id == "glacier" else Vector3(-3.8, 0, -1.5)
		arena.camera.position = hero.position + Vector3(0, 7, 6.5)
		arena.camera.look_at(hero.position + Vector3.UP * 0.6)
		arena.selected_arena = id
		arena.replace_scenery()
		var baseline = await frame()
		arena.camera_rig.update_occlusion(arena.scenery, arena.camera.global_position, hero, 1.0)
		var visible = await frame()
		var changed = 0
		var outside = 0
		var bottom = arena.camera.unproject_position(hero.position)
		var top = arena.camera.unproject_position(hero.position + Vector3.UP * 1.9)
		var zone = Rect2(Vector2(minf(bottom.x, top.x) - 65, minf(bottom.y, top.y) - 40), Vector2(absf(top.x-bottom.x)+130, absf(top.y-bottom.y)+80))
		for y in baseline.get_height():
			for x in baseline.get_width():
				var a = baseline.get_pixel(x, y)
				var b = visible.get_pixel(x, y)
				if absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b) > 0.03:
					changed += 1
					if not zone.has_point(Vector2(x, y)):outside += 1
		check(changed > 20, id + " actual geometry opens the view of the character")
		check(outside < 12, id + " cutaway leaves distant walls, floor and shadows unchanged")
		var original_opacity = true
		for item in arena.camera_rig.meshes:
			if item.cutaway and item.mesh.transparency != item.original:original_opacity = false
		check(original_opacity, id + " combined arena retains its original opacity")
		if not output.is_empty():
			baseline.save_png(output.path_join(id + "-before.png"))
			visible.save_png(output.path_join(id + "-after.png"))
		arena.camera_rig.restore_occlusion()
		var restored = await frame()
		var mismatch = 0
		for y in baseline.get_height():
			for x in baseline.get_width():
				if baseline.get_pixel(x,y) != restored.get_pixel(x,y):mismatch += 1
		check(mismatch < 12, id + " restoring occlusion reproduces the original image")
		print("PIXELS: ", id, " changed=", changed, " outside=", outside, " restored=", mismatch)
	Engine.time_scale = 1
	print("Camera render 3D failures: ", failures)
	get_tree().quit(1 if failures else 0)
