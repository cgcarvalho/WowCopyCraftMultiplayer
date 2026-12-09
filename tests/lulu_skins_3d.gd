extends Node

var failures = 0
var profile = "user://lulu-skins-test-%d.cfg" % OS.get_process_id()
var arena

func check(value: bool, title: String) -> void:
	if value: print("PASS: " + title)
	else: failures += 1; push_error("FAIL: " + title)

func frames() -> void:
	for index in 3: await get_tree().process_frame

func follows_bone(mesh: MeshInstance3D, bone: StringName) -> bool:
	if mesh.skin == null: return false
	var matched = 0
	var total = 0
	for surface in mesh.mesh.get_surface_count():
		var arrays: Array = mesh.mesh.surface_get_arrays(surface)
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var stride: int = bones.size() / arrays[Mesh.ARRAY_VERTEX].size()
		for vertex in arrays[Mesh.ARRAY_VERTEX].size():
			var influence = 0.0
			for offset in stride:
				var index = vertex * stride + offset
				if mesh.skin.get_bind_name(bones[index]) == bone: influence += weights[index]
			if influence > 0.95: matched += 1
			total += 1
	return total > 0 and float(matched) / total > 0.98

func _ready() -> void:
	check(SkinCatalog3D.choices("Lulu") == ["original", "corsair", "ronin", "solar", "nomad", "astral"], "Lulu offers the original and all five approved costumes")
	for id in SkinCatalog3D.LULU:
		check(SkinCatalog3D.available("Lulu", id), id + " has an imported runtime model")
		if id != "original":
			for other in HeroCatalog3D.ORDER:
				if other != "Lulu": check(not SkinCatalog3D.valid(other, id), other + " cannot equip Lulu's " + id)
	for invalid in ["snow", "winter", "../Lulu", "res://Art3D/Lulu/Lulu.glb", "RONIN", ""]:
		check(not SkinCatalog3D.valid("Lulu", invalid) and SkinCatalog3D.normalize("Lulu", invalid) == "original", "foreign or malformed costume is rejected: " + invalid)
	check(SkinCatalog3D.definition("Lulu", "original").description.contains("Lulu"), "the original Lulu has her own cosmetic description")
	check(SkinCatalog3D.save_choices({"Lulu": "astral", "Aurora": "snow", "Charger": "noble", "Teo": "ronin"}, profile) == OK, "all heroes' cosmetic preferences save independently")
	var saved = SkinCatalog3D.load_choices(profile)
	check(saved.Lulu == "astral" and saved.Aurora == "snow" and saved.Charger == "noble" and saved.Teo == "original", "saved choices restore and reject a costume from another hero")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile))
	arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	arena.skin_profile_path = profile
	add_child(arena)
	arena.select_hero("Lulu")
	arena.select_build({"spec": "precision", "choices": [0, 0, 0]})
	await frames()
	check(arena.hud.skin_picker.visible and arena.hud.skin_picker.picker.item_count == 6, "character selection exposes all six Lulu appearances")
	arena.hud.skin_picker.next.pressed.emit()
	await frames()
	check(arena.skin_for("Lulu") == "corsair" and arena.selection_preview.scene_file_path == SkinCatalog3D.model_path("Lulu", "corsair"), "the selector replaces the preview with the actual Corsair model")
	check(SkinCatalog3D.load_choices(profile).Lulu == "corsair", "the UI persists Lulu's selected costume")
	arena.select_hero("Charger")
	await frames()
	check(arena.hud.skin_picker.picker.item_count == 6 and arena.skin_for("Charger") == "original", "Charger keeps his own skin list and selection")
	arena.select_hero("Lulu")
	await frames()
	check(arena.hud.skin_picker.picker.selected == 1 and not arena.select_skin("winter"), "returning to Lulu restores her choice and rejects Charger's costume")
	arena.start_solo()
	arena.set_physics_process(false)
	await get_tree().physics_frame
	var hero = arena.actors[1]
	hero.hp = 73; hero.fury = 61; hero.cooldowns.marks_aim = 4.5
	hero.kit.counters.aim = 3; hero.kit.aim_time = 8
	var before_build: Dictionary = hero.build.duplicate(true)
	var before_position: Vector3 = hero.position
	var before_kit = hero.kit
	var geometry = preload("res://tests/aurora_skins_3d.gd").new()
	var reference_head: Array = []
	var reference_topology = 0
	var reference_textures = 0
	for id in SkinCatalog3D.LULU:
		check(hero.set_skin(id) and hero.snapshot().skin == id, id + " equips and serializes the selected costume")
		check(hero.hp == 73 and hero.fury == 61 and hero.cooldowns.marks_aim == 4.5 and hero.kit.counters.aim == 3 and hero.kit.aim_time == 8 and hero.build == before_build and hero.position == before_position and hero.kit == before_kit, id + " preserves HP, Focus, Aim, cooldowns, talents, position and live class state")
		check(hero.visual.get_child_count() == 1 and hero.skeleton.get_bone_count() == 18, id + " replaces its model without duplicating skeletons")
		check(hero.animation_tree.active and hero.animation_player.has_animation("run") and hero.animation_player.has_animation("strafe_left") and hero.animation_player.has_animation("death"), id + " retains the movement and death graph")
		check(hero.animation_player.has_animation("marks_aim") and hero.animation_player.has_animation("prepare_marks_aim") and hero.animation_player.has_animation("marks_deadeye"), id + " supports Precision and its cast preparation")
		check(is_equal_approx(hero.get_child(0).shape.height, 1.75) and is_equal_approx(hero.nameplate.position.y, 2.10), id + " preserves Lulu's collision and health-bar height")
		check(hero.skeleton.find_bone("WeaponR") >= 0 and hero.skeleton.find_bone("WeaponL") >= 0 and hero.weapon_position().is_finite(), id + " supplies the animated bow effect sockets")
		if id == "original": continue
		var triangles = 0
		var textured = true
		for mesh in hero.visual.find_children("*", "MeshInstance3D", true, false):
			for surface in mesh.mesh.get_surface_count():
				triangles += mesh.mesh.surface_get_array_index_len(surface) / 3
				var material = mesh.get_active_material(surface) as BaseMaterial3D
				var resolution = 2048 if mesh.name == "Lulu_Head" else 4096
				textured = textured and material != null and material.albedo_texture != null and material.albedo_texture.get_width() == resolution
		check(textured and triangles > 70000 and triangles <= 125000, id + " retains original 4K costume maps and 2K head within its runtime budget")
		var heads = hero.visual.find_children("Lulu_Head", "MeshInstance3D", true, false)
		check(heads.size() == 1, id + " reuses the complete original face and hair")
		if heads.size() == 1:
			var arrays: Array = heads[0].mesh.surface_get_arrays(0)
			var signature: int = geometry.face_signature(arrays)
			if reference_head.is_empty(): reference_head = arrays; reference_topology = signature
			check(signature == reference_topology and geometry.same_head_shape(reference_head, arrays), id + " keeps identical head geometry, normals and UV topology")
			var material = heads[0].get_active_material(0) as BaseMaterial3D
			var textures = [material.albedo_texture, material.normal_texture, material.roughness_texture]
			var detailed = textures.all(func(texture): return texture != null and texture.get_width() == 2048 and texture.get_height() == 2048)
			check(detailed, id + " preserves the original head's color, normal and PBR maps")
			if detailed:
				var texture_hash = hash(textures.map(func(texture): return hash(texture.get_image().get_data())))
				if reference_textures == 0: reference_textures = texture_hash
				check(texture_hash == reference_textures, id + " reuses identical head texture bytes")
		for gear in [["Lulu_Bow", "LeftHand"], ["Lulu_Arrow", "RightHand"], ["Lulu_Quiver", "Spine2"], ["Lulu_Head", "Head"]]:
			var meshes = hero.visual.find_children(gear[0], "MeshInstance3D", true, false)
			check(meshes.size() == 1 and follows_bone(meshes[0], gear[1]), id + " binds " + gear[0] + " to " + gear[1] + " through actual skin weights")
	geometry.free()
	check(not arena.select_skin("solar") and not arena.apply_skin(1, "solar"), "skins cannot change during combat")
	arena.finish_round("victory")
	check(arena.select_skin("nomad") and hero.skin_id == "nomad", "Lulu may change costume between rounds")
	var state: Dictionary = hero.snapshot()
	hero.set_skin("original"); hero.apply_snapshot(state, true)
	check(hero.skin_id == "nomad" and hero.snapshot().build == state.build, "a remote snapshot restores Lulu's appearance and talents")
	state.skin = "winter"; hero.apply_snapshot(state, true)
	check(hero.skin_id == "original", "a foreign remote costume falls back to original")
	for spec in ["precision", "pack"]:
		for ultimate in 2:
			hero.set_build({"spec": spec, "choices": [0, 0, ultimate]})
			for id in SkinCatalog3D.LULU:
				var current_kit = hero.kit
				if spec == "pack": hero.kit.counters.bond = 5; hero.kit.bond_time = 8
				hero.set_skin(id)
				check(hero.kit == current_kit and (spec != "pack" or (hero.kit.count("bond") == 5 and hero.kit.bond_time == 8)), id + " preserves " + spec + " state with ultimate " + str(ultimate))
				for skill in hero.skill_ids(): check(hero.animation_player.has_animation(skill), id + " supports " + skill)
	arena.disconnect_game()
	await frames()
	check(arena.skin_for("Lulu") == "nomad", "leaving combat retains Lulu's preference")
	arena.queue_free()
	await frames()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile))
	print("Lulu skins 3D failures: ", failures)
	get_tree().quit(1 if failures else 0)
