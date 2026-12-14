extends Node

var arena
var failures = 0
var profile = "user://aurora-skin-test-%d.cfg" % OS.get_process_id()

func check(value: bool, title: String) -> void:
	if value: print("PASS: " + title)
	else: failures += 1; push_error("FAIL: " + title)

func frames() -> void:
	for index in 3: await get_tree().process_frame

func face_signature(arrays: Array) -> int:
	# Compare oriented UV topology independently of GPU vertex ordering.
	var keys: Array[String] = []
	for vertex in arrays[Mesh.ARRAY_VERTEX].size():
		var uv: Vector2 = arrays[Mesh.ARRAY_TEX_UV][vertex]
		keys.append(str([roundi(uv.x * 1000000), roundi(uv.y * 1000000)]))
	var triangles: Array[String] = []
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for index in range(0, indices.size(), 3):
		var a = keys[indices[index]]
		var b = keys[indices[index + 1]]
		var c = keys[indices[index + 2]]
		var rotations = [a + b + c, b + c + a, c + a + b]
		rotations.sort()
		triangles.append(rotations[0])
	triangles.sort()
	return hash(triangles)

func same_head_shape(reference: Array, arrays: Array) -> bool:
	# A neck translation may introduce float rounding during GLB export.
	# Match by UV and compare actual centered geometry/normals with tolerance.
	var centers = [Vector3.ZERO, Vector3.ZERO]
	for index in 2:
		var source: Array = reference if index == 0 else arrays
		var minimum = Vector3(INF, INF, INF)
		var maximum = Vector3(-INF, -INF, -INF)
		for vertex in source[Mesh.ARRAY_VERTEX]:
			minimum = minimum.min(vertex)
			maximum = maximum.max(vertex)
		centers[index] = (minimum + maximum) * 0.5
	var samples: Dictionary = {}
	for index in reference[Mesh.ARRAY_VERTEX].size():
		var uv: Vector2 = reference[Mesh.ARRAY_TEX_UV][index]
		var key = Vector2i(roundi(uv.x * 1000000), roundi(uv.y * 1000000))
		if not samples.has(key): samples[key] = []
		samples[key].append([reference[Mesh.ARRAY_VERTEX][index] - centers[0], reference[Mesh.ARRAY_NORMAL][index]])
	for index in arrays[Mesh.ARRAY_VERTEX].size():
		var uv: Vector2 = arrays[Mesh.ARRAY_TEX_UV][index]
		var key = Vector2i(roundi(uv.x * 1000000), roundi(uv.y * 1000000))
		if not samples.has(key): return false
		var matched = false
		for sample in samples[key]:
			if sample[0].distance_to(arrays[Mesh.ARRAY_VERTEX][index] - centers[1]) < 0.00001 and sample[1].distance_to(arrays[Mesh.ARRAY_NORMAL][index]) < 0.00001:
				matched = true
				break
		if not matched: return false
	return true

func _ready() -> void:
	check(SkinCatalog3D.choices("Aurora").size() == 6, "Aurora offers original and five approved costumes")
	for hero in HeroCatalog3D.ORDER:
		check(SkinCatalog3D.valid(hero, "original"), hero + " retains its original appearance")
		if hero != "Aurora":
			var expected: Array = SkinCatalog3D.CHARGER if hero == "Charger" else ["original"]
			if hero == "Lulu": expected = SkinCatalog3D.LULU
			check(SkinCatalog3D.choices(hero) == expected and not SkinCatalog3D.valid(hero, "snow"), hero + " keeps its own cosmetics and cannot equip Aurora's costume")
	for invalid in ["", "../Aurora", "res://Art3D/Jefferson/Jefferson.glb", "SCARLET", "unknown"]:
		check(not SkinCatalog3D.valid("Aurora", invalid) and SkinCatalog3D.normalize("Aurora", invalid) == "original", "unrecognized cosmetic identifier is rejected: " + invalid)
	var choices = {"Aurora": "twilight", "Teo": "snow", "Lulu": 12}
	check(SkinCatalog3D.save_choices(choices, profile) == OK, "cosmetic preferences save without touching gameplay settings")
	var loaded = SkinCatalog3D.load_choices(profile)
	check(loaded.Aurora == "twilight" and loaded.Teo == "original" and loaded.Lulu == "original", "preferences restore a valid costume and sanitize foreign or malformed values")
	var config = ConfigFile.new()
	config.set_value("skins", "Aurora", ["scarlet"])
	config.save(profile)
	check(SkinCatalog3D.load_choices(profile).Aurora == "original", "invalid stored types fall back to original")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile))
	arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	arena.skin_profile_path = profile
	add_child(arena)
	arena.select_hero("Aurora")
	arena.select_build(TalentTree3D.default_build("Aurora"))
	await frames()
	check(arena.hud.skin_picker.visible and arena.hud.skin_picker.picker.item_count == 6, "character selection exposes all six Aurora appearances")
	arena.hud.skin_picker.next.pressed.emit()
	await frames()
	check(arena.skin_for("Aurora") == "scarlet" and arena.selection_preview.scene_file_path == SkinCatalog3D.model_path("Aurora", "scarlet"), "next costume updates the real model immediately")
	check(SkinCatalog3D.load_choices(profile).Aurora == "scarlet", "the selection is saved when chosen from the UI")
	arena.select_hero("Tiagolas")
	await frames()
	check(not arena.hud.skin_picker.visible, "heroes without alternate skins do not show an empty selector")
	arena.select_hero("Aurora")
	await frames()
	check(arena.hud.skin_picker.picker.selected == 1, "returning to Aurora restores her selected costume")
	check(not arena.select_skin("../Jefferson"), "character selection rejects a path masquerading as a cosmetic")
	arena.start_solo()
	arena.set_physics_process(false)
	await get_tree().physics_frame
	var hero = arena.actors[1]
	check(hero.skin_id == "scarlet" and hero.snapshot().skin == "scarlet", "solo gameplay instantiates and serializes the selected costume")
	hero.hp = 73
	hero.fury = 61
	hero.cooldowns.aff_haunt = 4.5
	hero.kit.buffs.haunt_proc = 8.0
	hero.kit.counters.torment = 4
	var before_build: Dictionary = hero.build.duplicate(true)
	var before_position: Vector3 = hero.position
	var reference_face = 0
	var reference_head: Array = []
	var reference_textures = 0
	for id in SkinCatalog3D.AURORA:
		check(SkinCatalog3D.available("Aurora", id), id + " has an imported runtime model")
		check(hero.set_skin(id), id + " equips the runtime costume")
		check(hero.hp == 73 and hero.fury == 61 and hero.cooldowns.aff_haunt == 4.5 and hero.kit.buffs.haunt_proc == 8 and hero.kit.counters.torment == 4 and hero.build == before_build and hero.position == before_position, id + " preserves health, Mana, cooldowns, procs, build and position")
		check(hero.visual.get_child_count() == 1 and HeroCatalog3D.has_deformation_rig(hero.skeleton), id + " replaces the previous model with one complete deformation rig")
		var good_materials = true
		var triangles = 0
		for mesh in hero.visual.find_children("*", "MeshInstance3D", true, false):
			for surface in mesh.mesh.get_surface_count():
				good_materials = good_materials and mesh.get_active_material(surface) != null
				triangles += mesh.mesh.surface_get_array_index_len(surface) / 3
		check(good_materials and triangles > 100000 and triangles <= 125000, id + " keeps detailed textured geometry within its runtime budget")
		check(hero.animation_tree.active and hero.animation_player.has_animation("run") and hero.animation_player.has_animation("strafe_left") and hero.animation_player.has_animation("death"), id + " retains the locomotion and death animation graph")
		check(hero.animation_player.has_animation("aff_haunt") and hero.animation_player.has_animation("prepare_aff_haunt") and hero.animation_player.has_animation("aff_epidemic"), id + " retains the specialization's spell animation aliases")
		check(hero.skeleton.find_bone("WeaponR") >= 0 and hero.skeleton.find_bone("WeaponL") >= 0 and hero.weapon_position().is_finite(), id + " supplies staff and shield effect sockets")
		check(is_equal_approx(hero.get_child(0).shape.height, 1.18) and is_equal_approx(hero.nameplate.position.y, 1.53), id + " preserves Aurora's gameplay collision and health-bar height")
		var heads = hero.visual.find_children("Aurora_Head", "MeshInstance3D", true, false)
		check(heads.size() == 1, id + " reuses the complete canonical head and voluminous hair")
		if heads.size() == 1:
			var head = heads[0]
			var arrays: Array = head.mesh.surface_get_arrays(0)
			var signature = face_signature(arrays)
			if reference_head.is_empty():
				reference_head = arrays
				reference_face = signature
			check(same_head_shape(reference_head, arrays) and signature == reference_face, id + " preserves identical head/hair geometry, normals and UV topology")
			var bounds: Vector3 = head.mesh.get_aabb().size
			check(bounds.x > 0.50 and bounds.y > 0.40 and bounds.z > 0.30, id + " includes the full head volume rather than a facial patch")
			var material = head.get_active_material(0) as BaseMaterial3D
			var textures = [material.albedo_texture, material.normal_texture, material.roughness_texture]
			var detailed = textures.all(func(texture): return texture != null and texture.get_width() == 4096 and texture.get_height() == 4096)
			check(detailed, id + " retains 4K albedo, normal and PBR maps on the canonical head")
			if detailed:
				var hashes = textures.map(func(texture): return hash(texture.get_image().get_data()))
				if reference_textures == 0: reference_textures = hash(hashes)
				check(hash(hashes) == reference_textures, id + " preserves the same actual head texture bytes across all six appearances")
	check(not arena.select_skin("snow") and not arena.apply_skin(1, "snow"), "skin commands cannot change equipment during combat")
	arena.finish_round("victory")
	check(arena.select_skin("eclipse") and hero.skin_id == "eclipse", "the player may change appearance between rounds")
	check(not arena.apply_skin(999, "snow") and not arena.apply_skin(-1, "snow"), "the server rejects unknown players and enemy appearance changes")
	var state: Dictionary = hero.snapshot()
	hero.set_skin("original")
	hero.apply_snapshot(state, true)
	check(hero.skin_id == "eclipse" and hero.snapshot().build == state.build, "a remote snapshot reconstructs the costume and talents")
	state.skin = "invalid"
	hero.apply_snapshot(state, true)
	check(hero.skin_id == "original", "unknown remote cosmetic IDs fall back safely")
	state.erase("skin")
	hero.apply_snapshot(state, true)
	check(hero.skin_id == "original", "snapshots without a cosmetic preserve original-model compatibility")
	hero.set_build({"spec": "destruction", "choices": [0, 0, 0]})
	for id in SkinCatalog3D.AURORA:
		hero.set_skin(id)
		check(hero.animation_player.has_animation("dest_bolt") and hero.animation_player.has_animation("dest_cataclysm") and hero.skill_ids() == ["dest_bolt", "dest_chaos", "dest_veil", "dest_cataclysm"], id + " also supports the full Destruction kit")
	arena.disconnect_game()
	await frames()
	check(arena.skin_for("Aurora") == "eclipse", "returning to character selection retains the local preference")
	var restored = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	restored.skin_profile_path = profile
	add_child(restored)
	check(restored.skin_for("Aurora") == "eclipse", "a new game scene restores the saved skin from disk")
	restored.queue_free()
	arena.queue_free()
	await frames()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile))
	print("Aurora skins 3D failures: ", failures)
	get_tree().quit(1 if failures else 0)
