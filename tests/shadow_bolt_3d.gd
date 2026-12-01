extends Node

const Projectile = preload("res://Scripts/3D/ProjectileFX3D.gd")
var arena: Node3D
var failures = 0

func check(value: bool, title: String) -> void:
	if value:print("PASS: "+title)
	else:
		failures += 1
		push_error("FAIL: "+title)

func projectile(kind: String = "shadow_bolt", windup: float = 0):
	var node = Projectile.new()
	node.arena = arena
	node.source_id = 1
	node.target_id = -1
	node.kind = kind
	node.windup = windup
	node.duration = 1
	node.token = arena.round_id
	node.position = arena.actors[1].weapon_position()
	arena.add_child(node)
	node.set_process(false)
	return node

func _ready() -> void:
	arena = preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	arena.select_hero("Aurora")
	arena.start_solo()
	arena.set_physics_process(false)
	arena.set_process(false)
	var bolt = projectile()
	var visual = bolt.shadow_visual
	var health = arena.actors[-1].hp
	check(visual!=null and bolt.trail.is_empty(),"actual Shadow Bolt replaces the old orb and dotted trail")
	bolt._process(.15)
	check(is_zero_approx(visual.morph),"opening flight keeps the purple fire sphere")
	bolt._process(.28)
	check(visual.morph>.3 and visual.morph<.8,"the sphere visibly morphs during the middle of the flight")
	bolt._process(.29)
	check(is_equal_approx(visual.morph,1),"the skull is fully formed before contact")
	check(visual.ribbon_mesh.get_surface_count()==1 and visual.history.size()>1,"continuous fire trail follows the actual traveled path")
	check(not visual.shockwave.visible,"impact shockwave does not appear before contact")
	arena.camera.rotation.y+=.2
	bolt._process(0)
	check(visual.face.global_basis.is_equal_approx(arena.camera.global_basis),"skull face stays readable when the game camera turns")
	var other = projectile()
	other._process(.1)
	check(is_zero_approx(other.shadow_visual.morph) and is_equal_approx(visual.morph,1),"simultaneous projectiles keep independent morph and shader state")
	check(other.shadow_visual.face_material!=visual.face_material,"one player's animation cannot overwrite another projectile's shader")
	arena.actors[-1].position += Vector3(1,0,0)
	bolt._process(.1)
	var destination = arena.actors[-1].global_position+Vector3.UP*arena.actors[-1].effect_height()
	check(bolt.global_position.is_equal_approx(bolt.origin.lerp(destination,.82)),"moving target updates the spell's true destination")
	bolt._process(.181)
	check(bolt.is_queued_for_deletion(),"flight still ends at the original contact deadline")
	check(visual.get_parent()==arena and visual.shockwave.visible and visual.is_processing(),"contact leaves an independent short-lived dissipating skull and shockwave")
	check(arena.actors[-1].hp==health,"fire, morph and impact never apply gameplay damage")
	visual.set_process(false)
	visual._process(.15)
	check(float(visual.face_material.get_shader_parameter("burst"))>0 and float(visual.trail_material.get_shader_parameter("opacity"))<1,"impact dissolves the skull and fades the fire trail")
	visual._process(.3)
	check(visual.is_queued_for_deletion(),"impact expires without leaving permanent lights or meshes")
	for kind in ["arrow","aimed_shot","rivet_shot","judgement"]:
		var regular = projectile(kind)
		check(regular.shadow_visual==null,"other projectile keeps its own artwork: "+kind)
		regular._process(1)
		check(regular.is_queued_for_deletion(),"other projectile keeps its contact timing: "+kind)
	var basic = projectile("shadow_bolt",.065)
	check(basic.shadow_visual==null and basic.trail.size()==5,"Aurora basic attack retains its restrained anticipation orb")
	basic._process(.03)
	check(not basic.body.visible,"basic attack still waits for weapon anticipation")
	basic._process(.97)
	check(basic.is_queued_for_deletion(),"basic anticipation does not alter its arrival time")
	var stale = projectile()
	stale.token-=1
	stale._process(0)
	check(stale.is_queued_for_deletion(),"old-round spell visuals cannot survive a new round")
	var lost = projectile()
	arena.actors[-1].hp=0
	lost._process(.1)
	check(lost.is_queued_for_deletion(),"projectile disappears when its target is no longer alive")
	arena.actors[-1].hp=health
	var stopped = projectile()
	arena.phase="victory"
	stopped._process(.1)
	check(stopped.is_queued_for_deletion(),"round result immediately cancels an airborne spell")
	arena.phase="active"
	var cleanup = projectile()
	cleanup._process(1)
	var burst = cleanup.shadow_visual
	arena.clear_effects()
	check(burst.is_queued_for_deletion() and other.is_queued_for_deletion(),"arena cleanup covers both traveling spells and reparented impact effects")
	await get_tree().process_frame
	check(not is_instance_valid(burst) and not is_instance_valid(other),"cleanup frees all transient spell geometry")
	print("Shadow Bolt 3D failures: ",failures)
	get_tree().quit(1 if failures else 0)
