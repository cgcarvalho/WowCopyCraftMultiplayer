extends RefCounted
## Local presentation; never moves colliders or changes aiming/attack authority.
const PROFILE_PATH = "user://camera_3d.cfg"
var profile_path = PROFILE_PATH
var shake_enabled = true
var rendered_zoom = 14.0
var look_ahead = Vector3.ZERO
var shake_strength = 0.0
var shake_clock = 0.0
var shake_offset = Vector3.ZERO
var meshes: Array[Dictionary] = []
var scenery_id = 0
var tracked_actor = 0
var tracked_round = -1

func load_preferences() -> void:
	var config = ConfigFile.new()
	if config.load(profile_path) == OK:
		shake_enabled = bool(config.get_value("camera", "shake", true))

func set_shake_enabled(enabled: bool) -> void:
	shake_enabled = enabled
	if not enabled:
		shake_strength = 0
		shake_offset = Vector3.ZERO
	var config = ConfigFile.new()
	config.set_value("camera", "shake", enabled)
	config.save(profile_path)

func impact(strength: float) -> void:
	if shake_enabled:
		shake_strength = maxf(shake_strength, clampf(strength, 0, 0.075))

func reset(zoom: float) -> void:
	rendered_zoom = zoom
	look_ahead = Vector3.ZERO
	shake_strength = 0
	shake_offset = Vector3.ZERO
	tracked_actor = 0
	restore_occlusion()

func update(arena: Node3D, delta: float) -> void:
	var camera: Camera3D = arena.camera
	if arena.phase == "menu":
		reset(arena.zoom)
		camera.position = Vector3(0, 3.2, 7)
		camera.look_at(Vector3(0, 1.2, 0))
		return
	if arena.camp.active():
		var player=arena.actors.get(arena.multiplayer.get_unique_id())
		var viewport_size=arena.get_viewport().get_visible_rect().size
		var compact=viewport_size.x/maxf(1,viewport_size.y)<1.55
		var center=Vector3(-2.5 if compact else .8,0,0)
		var destination=center if player==null else center+player.position*.16
		arena.camera_focus=arena.camera_focus.lerp(destination,1-exp(-5*delta))
		var distance=clampf(arena.zoom,10,17)
		if compact: distance*=1.15
		camera.position=arena.camera_focus+Vector3(0,distance*.86,distance*.9)
		camera.look_at(arena.camera_focus+Vector3(0,.35,-.7)); return
	var actor = arena.actors.get(arena.multiplayer.get_unique_id())
	var instance = actor.get_instance_id() if actor != null else 0
	var destination: Vector3 = Vector3.ZERO if actor == null else actor.position * 0.55
	if instance != tracked_actor or arena.round_id != tracked_round or arena.camera_focus.distance_to(destination) > 9:
		reset(arena.zoom)
		arena.camera_focus = destination
		tracked_actor = instance
		tracked_round = arena.round_id
	var desired_ahead = Vector3.ZERO
	if actor != null and actor.alive() and arena.phase == "active" and arena.aiming_skill.is_empty():
		desired_ahead = actor.velocity.limit_length(actor.reference_move_speed()) * 0.20
	look_ahead = look_ahead.lerp(desired_ahead, 1 - exp(-7.0 * delta))
	rendered_zoom = lerpf(rendered_zoom, arena.zoom, 1 - exp(-10.0 * delta))
	arena.camera_focus = arena.camera_focus.lerp(destination + look_ahead, 1 - exp(-6.5 * delta))
	shake_clock += delta
	shake_strength = maxf(0, shake_strength - delta * 0.42)
	if not arena.aiming_skill.is_empty() or arena.phase != "active" or actor == null or not actor.alive() or not shake_enabled:
		shake_strength = 0
	shake_offset = Vector3(sin(shake_clock * 79), cos(shake_clock * 97) * 0.35, 0) * shake_strength
	var focus: Vector3 = arena.camera_focus + shake_offset
	camera.position = focus + Vector3(0, rendered_zoom, rendered_zoom * 0.8)
	camera.look_at(focus)
	update_occlusion(arena.scenery, camera.global_position, actor, delta)

func restore_occlusion() -> void:
	for item in meshes:
		if is_instance_valid(item.mesh):
			item.mesh.transparency = item.original
			if item.cutaway:item.mesh.set_instance_shader_parameter("occlusion_strength", 0.0)
	meshes.clear()
	scenery_id = 0

func cache_scenery(scenery: Node3D) -> void:
	restore_occlusion()
	if not is_instance_valid(scenery):
		return
	scenery_id = scenery.get_instance_id()
	for mesh in scenery.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		var box: AABB = mesh.global_transform * mesh.get_aabb()
		# Floors, shallow trim, water and ground effects must remain opaque.
		if box.size.y < 0.7 or box.end.y < 0.8:
			continue
		var cutaway = false
		for surface in mesh.mesh.get_surface_count():
			var material = mesh.get_active_material(surface)
			if material is ShaderMaterial and material.shader in [preload("res://Art3D/Arenas/WeatheredSurface.gdshader"), preload("res://Art3D/Arenas/GlowingSurface.gdshader")]:
				cutaway = true
		# A merged arena must never become globally transparent. Its shader cuts
		# away only the fragments along the player's silhouette instead.
		if not cutaway and maxf(box.size.x, box.size.z) > 8:
			continue
		meshes.append({"mesh": mesh, "box": box.grow(0.08), "original": mesh.transparency, "cutaway": cutaway, "amount": 0.0})

func update_occlusion(scenery: Node3D, eye: Vector3, actor: CharacterBody3D, delta: float) -> void:
	if not is_instance_valid(scenery):
		restore_occlusion()
		return
	if scenery.get_instance_id() != scenery_id:
		cache_scenery(scenery)
	for item in meshes:
		if not is_instance_valid(item.mesh):
			continue
		var blocked = false
		if actor != null and actor.alive() and item.mesh.is_visible_in_tree():
			var chest: Vector3 = actor.global_position + Vector3.UP * actor.effect_height()
			# Three narrow sight lines cover the silhouette without fading nearby scenery.
			for offset in [Vector3.ZERO, Vector3.LEFT * 0.20, Vector3.RIGHT * 0.20]:
				if item.box.intersects_segment(eye, chest + offset) != null:
					blocked = true
					break
		var weight = 1 - exp(-(14.0 if blocked else 7.0) * delta)
		if item.cutaway:
			item.amount = lerpf(item.amount, 1.0 if blocked else 0.0, weight)
			item.mesh.set_instance_shader_parameter("occlusion_strength", item.amount)
			item.mesh.set_instance_shader_parameter("occlusion_eye", eye)
			if actor != null:
				item.mesh.set_instance_shader_parameter("occlusion_target", actor.global_position + Vector3.UP * actor.effect_height())
				item.mesh.set_instance_shader_parameter("occlusion_height", actor.effect_height() * 0.70)
		else:
			var target: float = maxf(item.original, 0.78) if blocked else item.original
			item.mesh.transparency = lerpf(item.mesh.transparency, target, weight)
			if absf(item.mesh.transparency - target) < 0.001:item.mesh.transparency = target
