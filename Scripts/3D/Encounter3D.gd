extends Node

var arena: Node3D
var kind = ""
var remaining = 0.0
var duration = 0.0
var origin = Vector3.ZERO
var point = Vector3.ZERO
var direction = Vector3.FORWARD
var cast_cooldown = 4.0
var melee_cooldown = 1.8
var spell_index = 0
var interrupts: Dictionary = {}
var warning: MeshInstance3D
var shown_kind = ""
const NAMES = {"rupture": "Ruptura Sombria • saia do círculo", "lance": "Lança Arcana • saia da faixa", "channel": "Cataclismo • aproxime-se e interrompa com F"}

func reset() -> void:
	kind = ""
	remaining = 0
	cast_cooldown = 4
	melee_cooldown = 1.8
	spell_index = 0
	interrupts.clear()

func server_tick(delta: float) -> void:
	var boss = arena.actors.get(-1)
	if boss == null or not boss.alive():
		return
	for id in interrupts:
		interrupts[id] = maxf(0, float(interrupts[id]) - delta)
	var players = arena.living_players()
	if players.is_empty():
		return
	players.sort_custom(func(a, b): return boss.position.distance_squared_to(a.position) < boss.position.distance_squared_to(b.position))
	var target = players[0]
	if not kind.is_empty():
		boss.velocity = Vector3.ZERO
		remaining = maxf(0, remaining - delta)
		if remaining == 0:
			resolve(boss)
		return
	cast_cooldown -= delta
	melee_cooldown -= delta
	var aim = boss.position.direction_to(target.position)
	boss.visual.rotation.y = atan2(-aim.x, -aim.z)
	if boss.position.distance_to(target.position) > 1.25:
		boss.velocity = aim * 1.35
		boss.move_and_slide()
		boss.position.y = 0
	else:
		boss.velocity = Vector3.ZERO
		if melee_cooldown <= 0:
			arena.hit(boss, target, 8)
			melee_cooldown = 1.8
	if cast_cooldown <= 0:
		kind = ["rupture", "lance", "channel"][spell_index % 3]
		spell_index += 1
		duration = {"rupture": 2.0, "lance": 1.6, "channel": 4.0}[kind]
		remaining = duration
		origin = boss.position
		point = target.position
		direction = aim

func resolve(boss: Tiagolas3D) -> void:
	for player in arena.living_players():
		var impacted = false
		match kind:
			"rupture":
				impacted = player.position.distance_to(point) <= 1.15
			"lance":
				var delta = player.position - origin
				var forward = delta.dot(direction)
				impacted = forward >= 0 and forward <= 7 and (delta - direction * forward).length() <= 0.32
			"channel":
				impacted = true
		if impacted:
			arena.hit(boss, player, 22 if kind == "lance" else 25)
	kind = ""
	cast_cooldown = 4.0

func interrupt(actor: Tiagolas3D) -> String:
	var boss = arena.actors.get(-1)
	if not actor.alive() or boss == null or not boss.alive():
		return "Interrupção indisponível"
	if float(interrupts.get(actor.actor_id, 0)) > 0:
		return "Interrupção em recarga"
	if actor.position.distance_to(boss.position) > (2.0 if actor.hero_id in ["Tiagolas", "SirGura"] else 6.5):
		return "Aproxime-se para interromper"
	if kind != "channel":
		return "Aguarde o Cataclismo"
	interrupts[actor.actor_id] = 16.0
	kind = ""
	remaining = 0
	cast_cooldown = 4.0
	return "Cataclismo interrompido!"

func pack() -> Dictionary:
	return {"kind": kind, "remaining": remaining, "duration": duration, "origin": origin,
		"point": point, "direction": direction, "interrupts": interrupts.duplicate()}

func unpack(data: Dictionary) -> void:
	kind = data.kind
	remaining = data.remaining
	duration = data.duration
	origin = data.origin
	point = data.point
	direction = data.direction
	interrupts = data.interrupts

func _process(_delta: float) -> void:
	if kind != shown_kind:
		if is_instance_valid(warning):
			warning.queue_free()
		shown_kind = kind
		if not kind.is_empty():
			warning = MeshInstance3D.new()
			var material = StandardMaterial3D.new()
			material.albedo_color = Color(1, 0.25, 0.18, 0.48) if kind != "lance" else Color(0.3, 0.7, 1, 0.55)
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			warning.material_override = material
			if kind == "lance":
				var box = BoxMesh.new()
				box.size = Vector3(0.64, 0.035, 7)
				warning.mesh = box
			else:
				var cylinder = CylinderMesh.new()
				cylinder.top_radius = 1.15 if kind == "rupture" else 4.0
				cylinder.bottom_radius = cylinder.top_radius
				cylinder.height = 0.025
				warning.mesh = cylinder
			arena.add_child(warning)
	if is_instance_valid(warning) and not kind.is_empty():
		warning.position = (point if kind == "rupture" else (origin + direction * 3.5 if kind == "lance" else origin)) + Vector3.UP * 0.045
		warning.rotation.y = atan2(-direction.x, -direction.z)
