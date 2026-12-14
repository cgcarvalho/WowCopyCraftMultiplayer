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
var warning: Node3D
var shown_kind = ""
const NAMES = {"rupture": "Ruptura Sombria • saia do círculo", "lance": "Lança Arcana • saia da faixa", "channel": "Cataclismo • atinge todo o grupo • interrompa com F"}

func reset() -> void:
	kind = ""
	remaining = 0
	cast_cooldown = 4
	melee_cooldown = 1.8
	spell_index = 0
	interrupts.clear()
	clear_warning()
	var boss = arena.actors.get(-1)
	if boss != null and boss.alive() and boss.pose.begins_with("prepare_"):
		boss.play_pose("idle", 0)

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
	var target = arena.pick_target(boss,players)
	boss.target_id=target.actor_id
	if not kind.is_empty():
		boss.velocity = Vector3.ZERO
		remaining = maxf(0, remaining - delta)
		if remaining == 0:
			resolve(boss)
		return
	cast_cooldown -= delta
	melee_cooldown -= delta
	var aim = boss.position.direction_to(target.position)
	boss.set_facing(atan2(-aim.x, -aim.z))
	if boss.position.distance_to(target.position) > 1.25:
		boss.velocity = arena.steer(boss.position, target.position) * 1.35
		boss.move_and_slide()
		boss.position.y = 0
	else:
		boss.velocity = Vector3.ZERO
		if melee_cooldown <= 0:
			boss.play_action("attack")
			arena.hit(boss, target, 8)
			melee_cooldown = 1.8
	if cast_cooldown <= 0:
		var spell = ["rupture", "lance", "channel"][spell_index % 3]
		if spell == "channel" and arena.rules.ward_active():spell = "lance"
		spell_index += 1
		begin_cast(spell, boss, target)

func begin_cast(spell: String, boss: Tiagolas3D, target: Tiagolas3D) -> void:
	if spell not in NAMES or not boss.alive() or not target.alive() or arena.phase != "active":
		return
	kind = spell
	duration = {"rupture": 2.0, "lance": 1.6, "channel": 4.0}[kind]
	remaining = duration
	origin = boss.position
	point = target.position
	direction = origin.direction_to(point)
	if direction.length_squared() < 0.001:
		direction = Vector3.FORWARD
	boss.velocity = Vector3.ZERO
	boss.face_action(target.actor_id)
	boss.play_action("prepare_" + kind, duration)

func resolve(boss: Tiagolas3D) -> void:
	if kind.is_empty():
		return
	if not boss.alive() or arena.phase != "active":
		kind = ""
		remaining = 0
		clear_warning()
		return
	boss.play_action(kind)
	arena.effect("jefferson_" + kind, boss.actor_id, 0, point)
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
	remaining = 0
	clear_warning()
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
	arena.rules.interrupts += 1
	kind = ""
	remaining = 0
	cast_cooldown = 4.0
	boss.play_action("interrupted")
	arena.effect("jefferson_interrupted", boss.actor_id)
	clear_warning()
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

func clear_warning() -> void:
	if is_instance_valid(warning):
		warning.queue_free()
	warning = null
	shown_kind = ""

func _process(delta: float) -> void:
	if not arena.presentation_enabled:
		clear_warning()
		return
	var boss = arena.actors.get(-1)
	if arena.phase != "active" or boss == null or not boss.alive():
		clear_warning()
		return
	if kind != shown_kind:
		clear_warning()
		if not kind.is_empty():
			warning = load("res://Scripts/3D/EncounterWarning3D.gd").new()
			warning.build(kind)
			arena.add_child(warning)
			shown_kind = kind
	if is_instance_valid(warning) and not kind.is_empty():
		warning.position = (point if kind == "rupture" else (origin + direction * 3.5 if kind == "lance" else origin)) + Vector3.UP * 0.045
		warning.rotation.y = atan2(-direction.x, -direction.z)
		warning.advance(delta, remaining, duration)
