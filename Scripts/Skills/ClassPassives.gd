class_name ClassPassives
extends RefCounted

const DOT_CHANCE = preload("res://Scripts/Data/PassiveDefinitions.gd").DOT_CHANCE
const MOMENTUM_MAX = preload("res://Scripts/Data/PassiveDefinitions.gd").MOMENTUM_MAX
const MOMENTUM_DAMAGE = preload("res://Scripts/Data/PassiveDefinitions.gd").MOMENTUM_DAMAGE
const MOMENTUM_SECONDS = preload("res://Scripts/Data/PassiveDefinitions.gd").MOMENTUM_SECONDS
const AURA_RADIUS = preload("res://Scripts/Data/PassiveDefinitions.gd").AURA_RADIUS
const AURA_HEAL = preload("res://Scripts/Data/PassiveDefinitions.gd").AURA_HEAL
const AURA_REDUCTION = preload("res://Scripts/Data/PassiveDefinitions.gd").AURA_REDUCTION
const STEADY_SECONDS = preload("res://Scripts/Data/PassiveDefinitions.gd").STEADY_SECONDS
const STEADY_DAMAGE = preload("res://Scripts/Data/PassiveDefinitions.gd").STEADY_DAMAGE
const STEADY_TALENT_DAMAGE = preload("res://Scripts/Data/PassiveDefinitions.gd").STEADY_TALENT_DAMAGE

static func class_label(hero_class: String) -> String:
	return preload("res://Scripts/Data/PassiveDefinitions.gd").class_label(hero_class)

static func definition(hero_class: String,talents: Dictionary = {}) -> Dictionary:
	return preload("res://Scripts/Data/PassiveDefinitions.gd").definition(hero_class,talents)

static func state(hero) -> Dictionary:
	if hero.spectator or hero.charCurrentLife <= 0:
		return {"text": "Inativa · espectador" if hero.spectator else "Inativa · personagem derrotado", "value": 0.0, "active": false}
	match hero.charClass:
		"DualWarrior":
			return {"text": "%d/3 Cadências · Corte Cruzado +%d · %.1fs" % [hero.cadence, hero.cadence * 4, hero.cadence_remaining] if hero.cadence > 0 else "Alterne as duas armas para gerar Cadência · tecla 1 consome", "value": hero.cadence / 3.0, "active": hero.cadence > 0}
		"Warlock":
			return {"text": "PRONTO · Shadow Bolt instantâneo · tecla 1" if hero.shadow_bolt_ready else "Aguardando ativação · %d%% por tick de DoT" % roundi(DOT_CHANCE * 100), "value": 1.0 if hero.shadow_bolt_ready else 0.0, "active": hero.shadow_bolt_ready}
		"Warrior":
			return {"text": "%d/%d acúmulos · +%d%% de dano · %.1fs restantes" % [hero.momentum, MOMENTUM_MAX, roundi(hero.momentum * MOMENTUM_DAMAGE * 100), hero.momentum_time] if hero.momentum > 0 else "0/%d acúmulos · acerte um autoataque para ativar" % MOMENTUM_MAX, "value": float(hero.momentum) / MOMENTUM_MAX, "active": hero.momentum > 0}
		"Paladin":
			var active = hero.has_paladin_aura()
			return {"text": "ATIVA · +%d%% cura recebida · -%d%% dano · raio %.0f" % [roundi(AURA_HEAL * 100), roundi(AURA_REDUCTION * 100), AURA_RADIUS] if active else "Inativa · fora do alcance da aura", "value": 1.0 if active else 0.0, "active": active}
		"Hunter":
			var ready = hero.steady_time >= STEADY_SECONDS
			var bonus = STEADY_TALENT_DAMAGE if TalentTree.has(hero.talents, "marksman", 3) else STEADY_DAMAGE
			return {"text": "ATIVA · +%d%% de dano · mover remove o bônus" % roundi(bonus * 100) if ready else "Preparando · %.1f/%.0fs sem mover" % [hero.steady_time, STEADY_SECONDS], "value": clampf(hero.steady_time / STEADY_SECONDS, 0, 1), "active": ready}
		"Engineer":
			if hero.beacon_remaining <= 0:
				return {"text": "Instale uma Baliza · tecla 2", "value": 0.0, "active": false}
			return {"text": "%d/3 acertos · Baliza %.1fs" % [hero.circuit_hits, hero.beacon_remaining], "value": hero.circuit_hits / 3.0, "active": true}
	return {"text": "Sem passiva", "value": 0.0, "active": false}
