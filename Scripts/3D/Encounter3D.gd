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
var boss_phase = 1
var mark_points: Array = []
const NAMES = {"rupture":"Ruptura Sombria • saia do círculo","lance":"Lança Arcana • saia da faixa","channel":"Cataclismo • atinge todo o grupo • interrompa com F",
	"rift":"Fenda do Vazio • saia do círculo maior","arcane_storm":"Constelação Arcana • saia das runas",
	"hammer":"Martelo Sísmico • saia do impacto","furnace":"Jato da Fornalha • saia da faixa","overheat":"Superaquecimento • afaste-se ou interrompa com F",
	"broadside":"Bateria Espectral • saia da faixa","tide":"Maré Crescente • entre no círculo central","storm_mark":"Marcas da Tempestade • afaste-se das marcas"}

func boss_name() -> String:
	var boss = arena.actors.get(-1)
	return BossCatalog3D.definition(boss.enemy_kind if boss != null else "boss").name

func reset() -> void:
	kind = ""
	remaining = 0
	cast_cooldown = 4
	melee_cooldown = 1.8
	spell_index = 0
	boss_phase = 1
	mark_points.clear()
	interrupts.clear()
	clear_warning()
	var boss = arena.actors.get(-1)
	if boss != null and boss.alive() and boss.pose.begins_with("prepare_"):
		boss.play_pose("idle", 0)

func server_tick(delta: float) -> void:
	var boss = arena.actors.get(-1)
	if boss == null or not boss.alive():
		return
	var desired_phase = 3 if boss.hp <= boss.max_hp*.33 else (2 if boss.hp <= boss.max_hp*.66 else 1)
	if desired_phase > boss_phase:
		boss_phase = desired_phase
		arena.message("%s • FASE %d" % [boss_name(),boss_phase])
		# Adds make the offensive area builds and contagious blessings useful.
		if boss.enemy_kind in ["colossus","admiral"]:
			var add = arena.spawn_actor(-300-boss_phase,true,Vector3(-5 if boss_phase==2 else 5,0,-4),"SirGura","gladiator")
			add.max_hp = 50+arena.living_players().size()*14
			add.reset_combat()
			arena.broadcast_roster()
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
		var spell = choose_spell(boss,players)
		if spell == "channel" and arena.rules.ward_active():spell = "lance"
		spell_index += 1
		begin_cast(spell, boss, target)

func choose_spell(boss, players: Array) -> String:
	var spells: Array = BossCatalog3D.definition(boss.enemy_kind).spells
	if spells.is_empty(): return "rupture"
	if boss.enemy_kind == "boss" and boss_phase > 1:
		spells = ["rift","lance"] if boss_phase == 2 else ["arcane_storm","lance","rift"]
	# Keep a predictable interrupt window, vary the intervening positional attack.
	if spell_index % 3 == 2: return str(BossCatalog3D.definition(boss.enemy_kind).spells[2])
	if boss_phase > 1 and players.size()>1 and spell_index%2==1:
		var spread = players[0].position.distance_to(players[-1].position)
		if spread<3: return "rift" if boss.enemy_kind=="boss" else ("hammer" if boss.enemy_kind=="colossus" else "storm_mark")
	return str(spells[spell_index % spells.size()])

func begin_cast(spell: String, boss: Tiagolas3D, target: Tiagolas3D) -> void:
	if spell not in NAMES or not boss.alive() or not target.alive() or arena.phase != "active":
		return
	kind = spell
	duration = {"rupture":2.0,"lance":1.6,"channel":4.0,"rift":2.1,"arcane_storm":2.4,"hammer":2.0,"furnace":2.0,"overheat":3.2,"broadside":1.9,"tide":2.6,"storm_mark":2.4}[kind]
	remaining = duration
	origin = boss.position
	point = target.position
	direction = origin.direction_to(point)
	mark_points.clear()
	if kind in ["storm_mark","arcane_storm"]:
		for player in arena.living_players(): mark_points.append(player.position)
	if direction.length_squared() < 0.001:
		direction = Vector3.FORWARD
	boss.velocity = Vector3.ZERO
	boss.face_action(target.actor_id)
	boss.play_action("prepare_" + kind if boss.animation_player != null and boss.animation_player.has_animation("prepare_"+kind) else "prepare_rupture", duration)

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
	if kind in ["storm_mark","arcane_storm"]:
		for mark in mark_points: arena.effect("jefferson_rupture",boss.actor_id,0,mark)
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
			"rift","hammer": impacted = player.position.distance_to(point) <= (2.0 if kind=="hammer" else 1.8)
			"furnace","broadside":
				var offset: Vector3 = player.position-origin
				var along = offset.dot(direction)
				impacted = along>=0 and along<=10 and (offset-direction*along).length()<=.6
			"overheat": impacted = player.position.distance_to(origin)<=4.0
			"tide":
				var distance: float = player.position.distance_to(origin)
				impacted = distance>=2.0 and distance<=7.0
			"storm_mark","arcane_storm":
				impacted = mark_points.any(func(mark): return player.position.distance_to(mark)<=1.3)
		if impacted:
			var power = 22 if kind == "lance" else 25
			if kind == "overheat" and arena.rules.valves.any(func(until): return float(until)>arena.rules.clock): power = 10
			arena.hit(boss, player, power)
		else: arena.director.metrics.mechanic(player)
	kind = ""
	remaining = 0
	clear_warning()
	cast_cooldown = 4.0 if boss_phase==1 else (3.5 if boss_phase==2 else 3.0)

func interrupt(actor: Tiagolas3D) -> String:
	var boss = arena.actors.get(-1)
	if not actor.alive() or boss == null or not boss.alive():
		return "Interrupção indisponível"
	if float(interrupts.get(actor.actor_id, 0)) > 0:
		return "Interrupção em recarga"
	if actor.position.distance_to(boss.position) > (2.0 if actor.hero_id in ["Tiagolas", "SirGura"] else 6.5):
		return "Aproxime-se para interromper"
	if kind not in ["channel","overheat"]:
		return "Aguarde o Cataclismo"
	interrupts[actor.actor_id] = 16.0
	arena.rules.interrupts += 1
	arena.director.metrics.mechanic(actor,true)
	kind = ""
	remaining = 0
	cast_cooldown = 4.0
	boss.play_action("interrupted")
	arena.effect("jefferson_interrupted", boss.actor_id)
	clear_warning()
	return "Cataclismo interrompido!"

func pack() -> Dictionary:
	return {"kind": kind, "remaining": remaining, "duration": duration, "origin": origin,
		"point": point, "direction": direction, "interrupts": interrupts.duplicate(),"boss_phase":boss_phase,"marks":mark_points.duplicate(),"run":arena.director.pack(),"camp":arena.camp.pack()}

func unpack(data: Dictionary) -> void:
	arena.camp.unpack(data.get("camp",{}))
	kind = data.kind
	remaining = data.remaining
	duration = data.duration
	origin = data.origin
	point = data.point
	direction = data.direction
	interrupts = data.interrupts
	boss_phase = int(data.get("boss_phase",1))
	mark_points = data.get("marks",[]).duplicate()
	arena.director.unpack(data.get("run",{}))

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
			warning = load("res://Scripts/3D/EncounterWarning3D.gd" if kind in ["rupture","lance","channel"] else "res://Scripts/3D/BossTelegraph3D.gd").new()
			if kind in ["rupture","lance","channel"]: warning.build(kind)
			else: warning.build_pattern(kind,mark_points,origin)
			arena.add_child(warning)
			shown_kind = kind
	if is_instance_valid(warning) and not kind.is_empty():
		warning.position = (point if kind in ["rupture","rift","hammer"] else (origin + direction * 3.5 if kind == "lance" else origin)) + Vector3.UP * 0.045
		warning.rotation.y = atan2(-direction.x, -direction.z) if kind in ["lance","furnace","broadside"] else 0
		warning.advance(delta, remaining, duration)
