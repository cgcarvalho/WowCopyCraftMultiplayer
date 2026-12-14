extends RefCounted

const DOT_CHANCE = 0.05
const MOMENTUM_MAX = 5
const MOMENTUM_DAMAGE = 0.03
const MOMENTUM_SECONDS = 4.0
const AURA_RADIUS = 220.0
const AURA_HEAL = 0.15
const AURA_REDUCTION = 0.05
const STEADY_SECONDS = 1.0
const STEADY_DAMAGE = 0.15
const STEADY_TALENT_DAMAGE = 0.25

static func class_label(hero_class: String) -> String:
	return "Warrior · Duas armas" if hero_class == "DualWarrior" else hero_class

static func definition(hero_class: String, talents: Dictionary = {}) -> Dictionary:
	match hero_class:
		"DualWarrior":
			return {"name": "Ritmo de Combate", "summary": "Dois golpes por básico: +10 Fúria. Complete o par para gerar Cadência (máx. 3).",
				"description": "Cada básico aplica dois golpes, separados por 0,18 s. Cada acerto gera 5 de Fúria; o segundo concede 1 Cadência (máx. 3). Corte Cruzado consome as cargas e causa mais 4 de dano por carga. Cadência dura %d s sem completar um par de golpes. O segundo golpe exige alvo vivo e no alcance." % (6 if has_talent(talents, "frenzy", 2) else 4)}
		"Warlock":
			return {"name": "Dot Master", "summary": "Ticks de DoT: %d%% de chance de liberar Shadow Bolt instantâneo." % roundi(DOT_CHANCE * 100),
				"description": "Cada tick de Corruption ou Curse of Death tem %d%% de chance de liberar seu próximo Shadow Bolt instantaneamente, mesmo durante a recarga. O bônus não acumula e só é consumido ao lançar Shadow Bolt com sucesso. O custo de mana permanece." % roundi(DOT_CHANCE * 100)}
		"Warrior":
			return {"name": "Ímpeto", "summary": "Autoataques: +%d%% de dano por acúmulo. Máx. %d; dura %.0fs." % [roundi(MOMENTUM_DAMAGE * 100), MOMENTUM_MAX, MOMENTUM_SECONDS],
				"description": "Cada acerto de autoataque concede 1 acúmulo: +%d%% em todo o dano causado. Máximo de %d acúmulos (+%d%%). Cada acerto renova a duração de %.0fs; sem acertar nesse período, todos os acúmulos são perdidos." % [roundi(MOMENTUM_DAMAGE * 100), MOMENTUM_MAX, roundi(MOMENTUM_MAX * MOMENTUM_DAMAGE * 100), MOMENTUM_SECONDS]}
		"Paladin":
			return {"name": "Aura Sagrada", "summary": "Você e aliados a até %.0f: +%d%% de cura recebida e -%d%% de dano." % [AURA_RADIUS, roundi(AURA_HEAL * 100), roundi(AURA_REDUCTION * 100)],
				"description": "Enquanto Charger estiver vivo e participando da luta, ele e aliados a até %.0f de distância recebem +%d%% de cura e sofrem %d%% menos dano. Sair do alcance remove o benefício. Auras de vários paladinos não acumulam." % [AURA_RADIUS, roundi(AURA_HEAL * 100), roundi(AURA_REDUCTION * 100)]}
		"Hunter":
			var bonus = STEADY_TALENT_DAMAGE if has_talent(talents, "marksman", 3) else STEADY_DAMAGE
			return {"name": "Mira firme", "summary": "Fique parada por %.0fs para ganhar +%d%% de dano. Mover remove o bônus." % [STEADY_SECONDS, roundi(bonus * 100)],
				"description": "Após %.0fs sem se mover, Lulu causa +%d%% em todo o dano, incluindo habilidades e veneno. Mover remove o bônus e reinicia a preparação. O talento Precisão absoluta aumenta o bônus para +%d%%." % [STEADY_SECONDS, roundi(bonus * 100), roundi(STEADY_TALENT_DAMAGE * 100)]}
		"Engineer":
			return {"name": "Circuito Fechado", "summary": "3 básicos dentro da Baliza: mais 14 de dano e 5 de Pressão.",
				"description": "Cada ataque básico que acerta um inimigo dentro da sua Baliza ganha um acúmulo. O terceiro acerto causa mais 14 de dano e gera mais 5 de Pressão. O contador zera ao disparar Circuito Fechado, trocar a Baliza ou quando ela expira."}
	return {"name": "Sem passiva", "summary": "Este personagem não possui passiva.", "description": "Este personagem não possui passiva."}

static func has_talent(choices: Dictionary,branch: String,tier: int) -> bool:
	return int(choices.get(branch,0))>=tier
