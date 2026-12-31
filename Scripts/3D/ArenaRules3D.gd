extends Node

var arena: Node3D
var clock = 0.0
var next_hazard = 6.0
var hazard_serial = 0
var cycle = 0
var hazards: Array = []
var ward_triggered = false
var conduits = [false, false]
var valves = [0.0, 0.0]
var flowers = [0.0, 0.0]
var rods = [0.0, 0.0]
var redirect = -1
var marks: Dictionary = {}
var mark_tick = 1.0
var stage = "boss"
var wave_index = 0
var wave_delay = -1.0
var deaths: Dictionary = {}
var minion_attacks: Dictionary = {}
var interrupts = 0
var view: Node3D

func _ready() -> void:
	if arena.presentation_enabled and DisplayServer.get_name() != "headless":
		view = load("res://Scripts/3D/ArenaMechanicsView3D.gd").new()
		view.rules = self
		view.arena = arena
		add_child(view)

func start_round() -> void:
	stop()
	clock = 0
	next_hazard = 6
	cycle = 0
	ward_triggered = false
	conduits = [false,false]
	valves = [0.0,0.0]
	flowers = [0.0,0.0]
	rods = [0.0,0.0]
	redirect = -1
	mark_tick = 1
	wave_index = 0
	wave_delay = -1
	interrupts = 0
	stage = "waves" if arena.selected_arena == "coliseum" and arena.director.mode!="practice" else "boss"
	if stage == "waves":
		arena.actors[-1].set_dormant(true)
		spawn_wave()

func stop() -> void:
	hazards.clear()
	marks.clear()
	deaths.clear()
	minion_attacks.clear()
	for id in arena.actors.keys():
		if int(id) <= -100:
			arena.remove_actor(id)
	if is_instance_valid(view):
		view.clear_visuals()

func ward_active() -> bool:
	return arena.selected_arena == "ruins" and ward_triggered and not (conduits[0] and conduits[1]) and arena.phase == "active"

func filter_damage(target: Tiagolas3D, amount: int) -> int:
	if arena.director.mode=="practice": return amount
	if target.actor_id == -1 and target.enemy_kind == "colossus" and valves.any(func(until): return float(until)>clock): return roundi(amount*1.35)
	if arena.selected_arena != "ruins" or target.actor_id != -1:
		return amount
	if ward_active():
		return 0
	var floor_hp = floori(target.max_hp * .5)
	if not ward_triggered and target.hp - amount <= floor_hp:
		ward_triggered = true
		arena.message("Égide Rúnica • aproxime-se dos dois condutores e use E")
		return maxi(0, target.hp - floor_hp)
	return amount

func tick(delta: float) -> void:
	if not arena.multiplayer.is_server() or arena.phase != "active":
		return
	clock += delta
	if arena.selected_arena == "coliseum":
		tick_waves(delta)
	elif (not arena.actors.has(-1) or not arena.actors[-1].alive()) and not arena.director.is_event():
		hazards.clear()
		marks.clear()
		return
	if arena.selected_arena != "coliseum" and arena.actors.values().any(func(actor): return actor.actor_id<=-100): tick_waves(delta)
	if clock >= next_hazard:
		spawn_hazard()
		next_hazard = clock + (5.5 if arena.selected_arena == "glacier" else 8.0)
	for index in range(hazards.size()-1,-1,-1):
		var hazard = hazards[index]
		hazard.age += delta
		var end = float(hazard.warn + hazard.active)
		while hazard.next_tick <= minf(hazard.age, end) and hazard.next_tick < end:
			apply_hazard(hazard)
			hazard.next_tick += float(hazard.interval)
		if hazard.age >= end:
			hazards.remove_at(index)
	for id in marks.keys():
		marks[id] -= delta
		if marks[id] <= 0 or not arena.actors.has(id) or not arena.actors[id].alive():
			marks.erase(id)
	mark_tick -= delta
	while mark_tick <= 0:
		for id in marks:
			arena.hit(arena.actors[-1], arena.actors[id], 2,false,false,false)
		mark_tick += 2.0

func add_hazard(kind: String, point: Vector3, radius: float, warn: float, active: float, damage: int, side: int = -1, redirected: bool = false) -> Dictionary:
	hazard_serial += 1
	var hazard = {"id":hazard_serial, "kind":kind, "point":point, "radius":radius, "warn":warn, "active":active, "damage":damage,
		"age":0.0, "next_tick":warn, "interval":1.0, "side":side, "redirected":redirected, "length":18.0, "width":1.2, "direction":Vector3.RIGHT}
	hazards.append(hazard)
	return hazard

func spawn_hazard() -> void:
	match arena.selected_arena:
		"forge":
			var vents = [Vector3(-5.5,0,-2.8),Vector3(5.5,0,-2.8),Vector3(-5.5,0,2.8),Vector3(5.5,0,2.8)]
			var slot = cycle % 4
			var side = slot % 2
			if float(valves[side]) <= clock:
				add_hazard("steam", vents[slot], 2.2, 1.6, 2.2, 8, side)
		"garden":
			var points = [Vector3(-4,0,-3),Vector3(4,0,-3),Vector3(0,0,3)]
			add_hazard("thorns", points[cycle % 3], 2.2, 1.8, 3.0, 6)
		"glacier":
			add_hazard("frost", Vector3(0,0,[-3,0,3][cycle % 3]), .6, 1.6, .45, 16)
		"dock":
			var players = arena.living_players()
			if not players.is_empty():
				var diverted = redirect >= 0
				var point = ArenaCatalog3D.definition("dock").objects[redirect].point if diverted else players[cycle % players.size()].position
				add_hazard("lightning", point, 1.65, 1.8, .35, 20, redirect, diverted)
				redirect = -1
	cycle += 1

static func contains(hazard: Dictionary, point: Vector3) -> bool:
	var offset = point - Vector3(hazard.point)
	offset.y = 0
	if hazard.kind == "frost":
		var along = offset.dot(hazard.direction)
		return absf(along) <= float(hazard.length)*.5 and (offset - Vector3(hazard.direction)*along).length() <= float(hazard.width)*.5
	return offset.length() <= float(hazard.radius)

func apply_hazard(hazard: Dictionary) -> void:
	if not arena.actors.has(-1) or (not arena.actors[-1].alive() and not arena.director.is_event()):
		return
	if hazard.redirected:
		# A successful rod interaction grounds this discharge for the whole group.
		return
	for player in arena.living_players():
		if contains(hazard, player.position):
			arena.hit(arena.actors[-1], player, int(hazard.damage),false,false,false)
			if hazard.kind == "thorns" and player.alive():
				marks[player.actor_id] = 6.0

func available(index: int) -> bool:
	match arena.selected_arena:
		"ruins": return ward_active() and not conduits[index]
		"forge": return float(valves[index]) <= clock
		"garden": return float(flowers[index]) <= clock
		"dock": return float(rods[index]) <= clock and redirect < 0
	return false

func nearest(actor: Tiagolas3D) -> int:
	var objects = ArenaCatalog3D.definition(arena.selected_arena).objects
	var selected = -1
	var distance = 2.0
	for index in objects.size():
		var value = actor.position.distance_to(objects[index].point)
		if available(index) and value <= distance:
			distance = value
			selected = index
	return selected

func interact(sender: int) -> String:
	if not arena.multiplayer.is_server() or arena.phase != "active" or sender <= 0 or not arena.actors.has(sender) or not arena.actors[sender].alive():
		return "Interação indisponível"
	var actor = arena.actors[sender]
	var index = nearest(actor)
	if index < 0:
		return "Aproxime-se de um objeto disponível e use E"
	match arena.selected_arena:
		"ruins":
			conduits[index] = true
		"forge":
			valves[index] = clock + 8.0
			hazards = hazards.filter(func(hazard): return hazard.side != index)
		"garden":
			flowers[index] = clock + 12.0
			marks.erase(sender)
			actor.receive_heal(8)
		"dock":
			rods[index] = clock + 10.0
			redirect = index
			# A warned but not yet fired discharge may still be diverted.
			for hazard in hazards:
				if hazard.kind == "lightning" and hazard.age < hazard.warn and not hazard.redirected:
					hazard.point = ArenaCatalog3D.definition("dock").objects[index].point
					hazard.redirected = true
					redirect = -1
					break
	arena.director.interact(sender,index)
	return ArenaCatalog3D.definition(arena.selected_arena).objects[index].name + " ativado"

func spawn_wave() -> void:
	wave_index += 1
	wave_delay = -1
	var count = wave_index + maxi(0,arena.living_players().size()-1)
	var points = [Vector3(-6,0,-4),Vector3(6,0,-4),Vector3(0,0,-6),Vector3(-6,0,4),Vector3(6,0,4)]
	for index in count:
		var id = -100 - wave_index * 10 - index
		var enemy = arena.spawn_actor(id, true, points[index], "SirGura", "gladiator")
		enemy.max_hp = 48+maxi(0,arena.living_players().size()-1)*16
		enemy.reset_combat()
		minion_attacks[id] = .8 + index * .25
	arena.select_valid_target()
	arena.broadcast_roster()

func tick_waves(delta: float) -> void:
	var players = arena.living_players()
	for id in arena.actors.keys():
		if int(id) > -100:
			continue
		var enemy = arena.actors[id]
		if not enemy.alive():
			deaths[id] = float(deaths.get(id,1.2)) - delta
			if deaths[id] <= 0:
				arena.remove_actor(id)
				deaths.erase(id)
				minion_attacks.erase(id)
				arena.broadcast_roster()
			continue
		if players.is_empty():
			continue
		players.sort_custom(func(a,b): return enemy.position.distance_squared_to(a.position) < enemy.position.distance_squared_to(b.position))
		var target = arena.pick_target(enemy,players)
		enemy.target_id=target.actor_id
		var aim = enemy.position.direction_to(target.position)
		enemy.set_facing(atan2(-aim.x,-aim.z))
		minion_attacks[id] = maxf(0,float(minion_attacks.get(id,0))-delta)
		if enemy.position.distance_to(target.position) > 1.3:
			enemy.velocity = arena.steer(enemy.position,target.position) * 1.7 * enemy.slow_factor
			enemy.move_and_slide()
			enemy.position.y = 0
		else:
			enemy.velocity = Vector3.ZERO
			if minion_attacks[id] <= 0 and arena.has_sight(enemy,target):
				enemy.play_action("attack")
				arena.hit(enemy,target,5)
				minion_attacks[id] = 1.7
	if stage != "waves":
		return
	var living = arena.actors.values().any(func(actor): return actor.actor_id <= -100 and actor.alive())
	if living:
		return
	if wave_delay < 0:
		wave_delay = 2.0
		for player in players:player.receive_heal(15)
	wave_delay = maxf(0,wave_delay-delta)
	if wave_delay == 0:
		if wave_index < 2:
			spawn_wave()
		else:
			stage = "boss"
			arena.actors[-1].set_dormant(false)
			arena.encounter.reset()
			arena.select_valid_target()
			arena.broadcast_roster()

func status_text() -> String:
	var text: String = ArenaCatalog3D.definition(arena.selected_arena).name
	if ward_active():text += " • Égide Rúnica: condutores %d/2" % int(conduits.count(true))
	if arena.selected_arena=="forge" and valves.any(func(until): return float(until)>clock): text += " • NÚCLEO EXPOSTO • +35% de dano"
	if stage=="event": text += " • Flores purificadas %d/2" % arena.director.event_flowers.size()
	if arena.selected_arena == "coliseum":text += " • Onda %d/2" % wave_index if stage == "waves" else " • Duelo • Interrupção %d/1" % mini(1,interrupts)
	if not hazards.is_empty():
		var hazard = hazards[0]
		var names = {"steam":"Vapor", "thorns":"Espinhos", "frost":"Feixe cristalino", "lightning":"Descarga"}
		text += " • " + names[hazard.kind] + (" em %.1f s" % maxf(0,hazard.warn-hazard.age) if hazard.age<hazard.warn else " ativo")
	return text

func pack() -> Dictionary:
	return {"clock":clock,"next":next_hazard,"cycle":cycle,"hazards":hazards.duplicate(true),"ward":ward_triggered,"conduits":conduits.duplicate(),"valves":valves.duplicate(),"flowers":flowers.duplicate(),"rods":rods.duplicate(),"redirect":redirect,"marks":marks.duplicate(),"stage":stage,"wave":wave_index,"delay":wave_delay,"interrupts":interrupts}

func unpack(data: Dictionary) -> void:
	if data.is_empty():return
	clock = data.clock
	next_hazard = data.next
	cycle = data.cycle
	hazards = data.hazards.duplicate(true)
	ward_triggered = data.ward
	conduits = data.conduits.duplicate()
	valves = data.valves.duplicate()
	flowers = data.flowers.duplicate()
	rods = data.rods.duplicate()
	redirect = data.redirect
	marks = data.marks.duplicate()
	stage = data.stage
	wave_index = data.wave
	wave_delay = data.delay
	interrupts = data.interrupts
