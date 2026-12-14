extends Node

var failures = 0
var profile = "user://charger-skins-test-%d.cfg" % OS.get_process_id()
var arena

func check(value: bool, title: String) -> void:
	if value: print("PASS: " + title)
	else: failures += 1; push_error("FAIL: " + title)

func frames() -> void:
	for index in 3: await get_tree().process_frame

func _ready() -> void:
	check(SkinCatalog3D.choices("Charger") == ["original", "gladiator", "winter", "dunes", "brewmaster", "noble"], "Charger offers exactly the original and five approved costumes")
	for id in SkinCatalog3D.CHARGER:
		check(SkinCatalog3D.valid("Charger", id) and SkinCatalog3D.available("Charger", id), id + " has a valid imported Charger model")
		if id != "original":
			for hero in HeroCatalog3D.ORDER:
				if hero != "Charger": check(not SkinCatalog3D.valid(hero, id), hero + " cannot equip Charger's " + id)
	for invalid in ["snow", "scarlet", "../Aurora", "res://Art3D/Charger/Charger.glb", "WINTER", ""]:
		check(not SkinCatalog3D.valid("Charger", invalid) and SkinCatalog3D.normalize("Charger", invalid) == "original", "foreign or malformed skin identifier is rejected: " + invalid)
	check(SkinCatalog3D.definition("Charger", "original").description.contains("Charger"), "the original Charger has its own cosmetic description")
	check(SkinCatalog3D.save_choices({"Charger": "noble", "Aurora": "snow", "Teo": "winter"}, profile) == OK, "both heroes' cosmetic preferences save together")
	var saved = SkinCatalog3D.load_choices(profile)
	check(saved.Charger == "noble" and saved.Aurora == "snow" and saved.Teo == "original", "Charger and Aurora restore independent validated choices")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile))
	arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	arena.skin_profile_path = profile
	add_child(arena)
	arena.select_hero("Charger")
	arena.select_build(TalentTree3D.default_build("Charger"))
	await frames()
	check(arena.hud.skin_picker.visible and arena.hud.skin_picker.picker.item_count == 6, "character selection exposes all six Charger appearances")
	arena.hud.skin_picker.next.pressed.emit()
	await frames()
	check(arena.skin_for("Charger") == "gladiator" and arena.selection_preview.scene_file_path == SkinCatalog3D.model_path("Charger", "gladiator"), "the next control replaces the real Charger preview")
	check(SkinCatalog3D.load_choices(profile).Charger == "gladiator", "the selected Charger costume is persisted by the UI")
	arena.select_hero("Aurora")
	await frames()
	check(arena.hud.skin_picker.visible and arena.hud.skin_picker.picker.item_count == 6 and arena.skin_for("Aurora") == "original", "Aurora keeps her separate skin list and original selection")
	arena.select_hero("Charger")
	await frames()
	check(arena.hud.skin_picker.picker.selected == 1, "returning to Charger restores his personal costume")
	check(not arena.select_skin("snow"), "the character selector rejects an Aurora costume for Charger")
	arena.start_solo()
	arena.set_physics_process(false)
	await get_tree().physics_frame
	var hero = arena.actors[1]
	hero.hp = 83
	hero.fury = 4
	hero.cooldowns.prot_throw = 6.5
	var before_build: Dictionary = hero.build.duplicate(true)
	var before_position: Vector3 = hero.position
	var before_kit = hero.kit
	var geometry = preload("res://tests/aurora_skins_3d.gd").new()
	var reference_head: Array = []
	var reference_topology = 0
	var reference_textures = 0
	for id in SkinCatalog3D.CHARGER:
		check(hero.set_skin(id) and hero.snapshot().skin == id, id + " equips and serializes the selected costume")
		check(hero.hp == 83 and hero.fury == 4 and hero.cooldowns.prot_throw == 6.5 and hero.build == before_build and hero.position == before_position and hero.kit == before_kit, id + " preserves health, Holy Power, cooldowns, talents, position and live class state")
		check(hero.visual.get_child_count() == 1 and HeroCatalog3D.has_deformation_rig(hero.skeleton), id + " replaces its previous model with one complete deformation rig")
		check(hero.animation_tree.active and hero.animation_player.has_animation("run") and hero.animation_player.has_animation("strafe_left") and hero.animation_player.has_animation("death"), id + " retains the complete locomotion and death graph")
		check(hero.animation_player.has_animation("prot_throw") and hero.animation_player.has_animation("prot_ground") and hero.animation_player.has_animation("prot_aegis") and hero.animation_player.has_animation("prot_sanctuary"), id + " supports the full Protection animation kit")
		check(is_equal_approx(hero.get_child(0).shape.height, 1.85) and is_equal_approx(hero.nameplate.position.y, 2.20), id + " retains Charger's gameplay collision and health-bar height")
		check(hero.skeleton.find_bone("WeaponR") >= 0 and hero.skeleton.find_bone("WeaponL") >= 0 and hero.weapon_position().is_finite(), id + " provides animated hammer and shield effect sockets")
		if id == "original": continue
		var triangles = 0
		var textured = true
		for mesh in hero.visual.find_children("*", "MeshInstance3D", true, false):
			for surface in mesh.mesh.get_surface_count():
				triangles += mesh.mesh.surface_get_array_index_len(surface) / 3
				var material = mesh.get_active_material(surface) as BaseMaterial3D
				var surface_ready = material != null and material.albedo_texture != null and material.albedo_texture.get_width() == 4096
				if mesh.name == "Charger_Laurel": surface_ready = material != null and material.metallic > 0.5
				textured = textured and surface_ready
		check(textured and triangles > 80000 and triangles <= 125000, id + " retains 4K surfaces within its detailed runtime geometry budget")
		var heads = hero.visual.find_children("Charger_Head", "MeshInstance3D", true, false)
		check(heads.size() == 1, id + " uses the complete shared face, beard and ponytail")
		if heads.size() == 1:
			var arrays: Array = heads[0].mesh.surface_get_arrays(0)
			var signature: int = geometry.face_signature(arrays)
			if reference_head.is_empty():
				reference_head = arrays
				reference_topology = signature
			check(signature == reference_topology and geometry.same_head_shape(reference_head, arrays), id + " keeps identical head geometry, normals and UV topology across the five skins")
			var material = heads[0].get_active_material(0) as BaseMaterial3D
			var textures = [material.albedo_texture, material.normal_texture, material.roughness_texture]
			var detailed = textures.all(func(texture): return texture != null and texture.get_width() == 4096 and texture.get_height() == 4096)
			check(detailed, id + " preserves 4K color, normal and PBR maps on the shared head")
			if detailed:
				var signature_textures = hash(textures.map(func(texture): return hash(texture.get_image().get_data())))
				if reference_textures == 0: reference_textures = signature_textures
				check(signature_textures == reference_textures, id + " reuses identical head texture bytes")
		check(hero.visual.find_children("Charger_Hammer", "MeshInstance3D", true, false).size() == 1 and hero.visual.find_children("Charger_Shield", "MeshInstance3D", true, false).size() == 1, id + " has separate animated hammer and shield meshes")
	geometry.free()
	check(not arena.select_skin("winter") and not arena.apply_skin(1, "winter"), "skins cannot change during combat")
	arena.finish_round("victory")
	check(arena.select_skin("dunes") and hero.skin_id == "dunes", "the selected costume may change between rounds")
	var state: Dictionary = hero.snapshot()
	hero.set_skin("original")
	hero.apply_snapshot(state, true)
	check(hero.skin_id == "dunes" and hero.snapshot().build == state.build, "a remote snapshot restores the Charger skin and build")
	state.skin = "snow"
	hero.apply_snapshot(state, true)
	check(hero.skin_id == "original", "a foreign remote costume falls back to the original Charger")
	hero.set_build({"spec": "holy", "choices": [0, 0, 0]})
	for id in SkinCatalog3D.CHARGER:
		hero.set_skin(id)
		check(hero.skill_ids() == ["holy_mend", "holy_beacon", "holy_pulse", "holy_dawn"] and hero.animation_player.has_animation("holy_mend") and hero.animation_player.has_animation("prepare_holy_mend") and hero.animation_player.has_animation("holy_dawn"), id + " also supports the complete healer kit and cast preparation")
	arena.disconnect_game()
	await frames()
	check(arena.skin_for("Charger") == "dunes", "leaving the encounter retains Charger's preference")
	arena.queue_free()
	await frames()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile))
	print("Charger skins 3D failures: ", failures)
	get_tree().quit(1 if failures else 0)
