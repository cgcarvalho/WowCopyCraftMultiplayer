extends Node3D

var actor: Tiagolas3D
var palm: Node3D
var staff: Node3D
var age = 0.0

func _ready() -> void:
	actor = get_parent()
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	set_as_top_level(true)
	global_transform = Transform3D.IDENTITY
	palm = focus(0.15)
	staff = focus(0.095)
	EffekseerVFX3D.attach(palm,"boss_cast",true,.8)
	EffekseerVFX3D.attach(staff,"boss_cast",true,.35)

func focus(radius: float) -> Node3D:
	var node = Node3D.new()
	add_child(node)
	for index in 2:
		var ring = Tiagolas3D.torus(radius + index * 0.025, Color("b56dff"))
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.rotation.x = PI * 0.5 * index
		node.add_child(ring)
	return node

func _process(delta: float) -> void:
	age += delta
	var active = actor.alive() and actor.arena.phase == "active"
	staff.visible = active
	palm.visible = active and actor.pose_time > 0 and (actor.pose.begins_with("prepare_") or actor.pose in ["attack", "rupture", "lance", "channel"])
	if not active:
		return
	staff.global_position = actor.weapon_position(true)
	staff.rotation = Vector3(age * 0.6, age * 1.4, age * 0.7)
	var progress = clampf(1 - actor.pose_time / maxf(0.01, actor.pose_duration), 0, 1)
	staff.scale = Vector3.ONE * (1 + sin(age * 4) * 0.08 + (progress * 0.25 if actor.pose.begins_with("prepare_") else 0))
	if palm.visible:
		palm.global_position = actor.weapon_position()
		palm.rotation = Vector3(age, age * 3, -age * 2)
		palm.scale = Vector3.ONE * (0.65 + progress * 0.5)
