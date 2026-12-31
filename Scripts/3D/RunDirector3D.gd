extends RefCounted
const MODES = ["encounter","expedition","practice"]
const TITLES = ["Encontro avulso","Expedição cooperativa","Campo de treinamento"]
const ROUTE = ["ruins","forge","garden","dock"]
const ROUTES = {"arcane":{"name":"Trilha Arcana","arenas":ROUTE},"frost":{"name":"Travessia Invernal","arenas":["glacier","coliseum","garden","dock"]}}
var route_id="arcane"
const BLESSINGS = {
	"echo":{"name":"Eco arcano","text":"A cada 5 acertos, causa um eco de 12 de dano no inimigo mais próximo do alvo (ou no próprio alvo)."},
	"volatile":{"name":"Bastião explosivo","text":"Absorver dano com escudo causa 10 de dano aos inimigos a 2,5 m. Recarga de 3 s."},
	"plague":{"name":"Maldição contagiosa","text":"Ao derrotar um inimigo, seus DoTs restantes passam para outro inimigo a até 5 m, preservando a duração restante."}
}
var arena
var mode = "encounter"
var step = 0
var started = false
var completed = false
var blessings: Dictionary = {}
var choices: Dictionary = {}
var echoes: Dictionary = {}
var volatile_time: Dictionary = {}
var event_flowers: Array = []
var metrics = preload("res://Scripts/3D/BattleMetrics3D.gd").new()
var support
var in_bonus = false
var practice_damage = false
var practice_clock = 0.0

func _init(owner) -> void:
	arena = owner
	support = preload("res://Scripts/3D/CoopSupport3D.gd").new(owner)

func select_mode(value: String) -> bool:
	if not arena.multiplayer.is_server() or arena.phase not in ["menu","lobby","victory","defeat"] or value not in MODES: return false
	mode = value; step = 0; started = false; completed = false
	blessings.clear(); choices.clear(); metrics.report.clear()
	arena.camp.plan_changed()
	if arena.phase != "menu": arena.broadcast_roster()
	return true

func route() -> Array: return ROUTES[route_id].arenas

func select_route(id: String) -> bool:
	if not arena.multiplayer.is_server() or arena.phase not in ["menu","lobby"] or not ROUTES.has(id): return false
	if route_id==id: return true
	route_id=id; arena.camp.plan_changed(); arena.broadcast_roster(); return true

func can_continue() -> bool:
	if mode != "expedition" or not started or arena.phase != "victory" or completed: return true
	for actor in arena.actors.values():
		if not actor.enemy and not choices.has(actor.actor_id): return false
	return true

func prepare_round() -> bool:
	if not can_continue():
		arena.message("Cada jogador deve escolher uma bênção antes de continuar.")
		return false
	if mode == "expedition":
		if arena.phase == "victory" and started and not completed: step += 1
		elif completed: step = 0; blessings.clear(); completed = false
		arena.select_arena(route()[step])
	choices.clear(); echoes.clear(); volatile_time.clear(); event_flowers.clear()
	started = true
	var kind = "dummy" if mode == "practice" else BossCatalog3D.for_arena(arena.selected_arena)
	var boss = arena.actors.get(-1)
	if boss != null and boss.enemy_kind != kind: arena.remove_actor(-1); boss = null
	if boss == null: arena.spawn_actor(-1,true,Vector3(0,0,-2),HeroCatalog3D.DEFAULT_HERO,kind)
	return true

func boss_health() -> int:
	if mode == "practice": return 1000000
	var count = arena.actors.values().filter(func(actor): return not actor.enemy).size()
	return roundi(BossCatalog3D.health(count)*(1.35+step*.15 if mode=="expedition" else 1.0))

func begin_round() -> void:
	support.reset()
	metrics.begin(arena)
	practice_clock = 0
	if mode == "practice":
		arena.message("Treino • alvo imóvel • sem ataques do boss • Esc abre opções e relatório")
	elif is_event():
		arena.actors[-1].set_dormant(true)
		arena.rules.stage = "event"
		arena.message("Evento: purifique as duas Flores da Lua com E. Evite os espinhos.")
	else:
		arena.message("Derrote %s • M marca o chão • E resgata um aliado caído" % arena.encounter.boss_name())

func is_event() -> bool: return mode == "expedition" and step == 2

func choose_blessing(sender: int, id: String, token: int) -> bool:
	if not arena.multiplayer.is_server() or token != arena.round_id or arena.phase != "victory" or mode != "expedition" or completed or not BLESSINGS.has(id) or not arena.actors.has(sender) or sender<=0 or choices.has(sender): return false
	if has_blessing(sender,id): return false
	choices[sender] = id
	var list: Array = blessings.get(sender,[])
	if not list.has(id): list.append(id)
	blessings[sender] = list
	arena.broadcast_roster()
	return true

func interact(sender: int, index: int) -> void:
	if not arena.actors.has(sender): return
	metrics.mechanic(arena.actors[sender])
	if is_event() and index >= 0 and not event_flowers.has(index):
		event_flowers.append(index)
		if event_flowers.size() >= 2: arena.finish_round("victory")

func tick(delta: float) -> void:
	if not arena.multiplayer.is_server() or arena.phase != "active": return
	metrics.tick(arena,delta)
	support.tick(delta)
	for id in volatile_time: volatile_time[id] = maxf(0,float(volatile_time[id])-delta)
	if mode == "practice" and practice_damage:
		practice_clock -= delta
		if practice_clock <= 0:
			practice_clock = 3
			for actor in arena.living_players():
				if actor.hp > 20: arena.hit(arena.actors[-1],actor,8)

func finish(result: String) -> void:
	metrics.finish(result)
	if mode == "expedition" and result == "victory" and step == route().size()-1: completed = true

func has_blessing(id: int, blessing: String) -> bool: return blessing in blessings.get(id,[])

func after_hit(source, target, actual: int, absorbed: int) -> void:
	if in_bonus: return
	in_bonus = true
	if not source.enemy and actual>0 and has_blessing(source.actor_id,"echo"):
		echoes[source.actor_id] = int(echoes.get(source.actor_id,0))+1
		if int(echoes[source.actor_id]) % 5 == 0:
			var enemies = nearby_enemies(target.position,5)
			var next = target if target.alive() else null
			for other in enemies:
				if other != target: next = other; break
			if next != null:
				metrics.skill_context[source.actor_id] = "exp_echo"
				arena.hit(source,next,12)
				arena.effect("lightning_impact",source.actor_id,next.actor_id)
				metrics.skill_context.erase(source.actor_id)
	if not target.enemy and absorbed>0 and has_blessing(target.actor_id,"volatile") and float(volatile_time.get(target.actor_id,0))<=0:
		volatile_time[target.actor_id] = 3
		for other in arena.enemies_near(target,2.5): arena.hit(target,other,10)
		arena.effect("valve_burst",target.actor_id,target.actor_id,target.position)
	if not source.enemy and not target.alive() and source.kit != null and has_blessing(source.actor_id,"plague"):
		var enemies = nearby_enemies(target.position,5)
		if not enemies.is_empty():
			var copies: Array = []
			for dot in source.kit.dots:
				if int(dot.get("target",0))==target.actor_id and float(dot.get("time",0))>0:
					var copy: Dictionary = dot.duplicate(true)
					copy.target = enemies[0].actor_id
					if not source.kit.dots.any(func(existing): return existing.target==copy.target and existing.id==copy.id): copies.append(copy)
			source.kit.dots.append_array(copies)
	in_bonus = false

func nearby_enemies(point: Vector3, radius: float) -> Array:
	var result: Array = arena.actors.values().filter(func(actor): return actor.enemy and actor.alive() and actor.position.distance_to(point)<=radius)
	result.sort_custom(func(a,b): return a.position.distance_squared_to(point)<b.position.distance_squared_to(point))
	return result

func refill_practice(sender: int) -> bool:
	if mode != "practice" or arena.phase != "active" or not arena.multiplayer.is_server() or not arena.actors.has(sender): return false
	var actor = arena.actors[sender]
	actor.hp = actor.max_hp; actor.fury = int(HeroCatalog3D.HEROES[actor.hero_id].cap); actor.cooldowns.clear()
	return true

func pack() -> Dictionary:
	return {"mode":mode,"route":route_id,"step":step,"started":started,"completed":completed,"blessings":blessings.duplicate(true),"choices":choices.duplicate(),"flowers":event_flowers.duplicate(),"report":metrics.report.duplicate(true),"support":support.pack(),"duration":metrics.elapsed}

func unpack(data: Dictionary) -> void:
	route_id=str(data.get("route","arcane")); route_id=route_id if ROUTES.has(route_id) else "arcane"
	mode = data.get("mode","encounter"); step = int(data.get("step",0)); started = bool(data.get("started",false)); completed = bool(data.get("completed",false))
	blessings = data.get("blessings",{}).duplicate(true); choices = data.get("choices",{}).duplicate(); event_flowers = data.get("flowers",[]).duplicate()
	metrics.report = data.get("report",{}).duplicate(true); metrics.elapsed = float(data.get("duration",0))
	support.unpack(data.get("support",{}))
