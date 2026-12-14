extends RefCounted

# Pure data shared by both coordinate/gameplay adapters.
const DEFINITIONS = {
	"soul_reap": {"name": "Soul Reap", "cd": 60, "mana": 35, "cast": 1.2, "mode": "ENEMY", "range": 700, "power": 45, "radius": 130, "duration": 0, "color": "b979ff", "description": "Explode sombras: 45 de dano + 12 por DoT seu no alvo. Atinge inimigos próximos."},
	"charge": {"name": "Charge", "cd": 10, "mana": 0, "cast": 0, "mode": "ENEMY", "range": 500, "power": 16, "radius": 0, "duration": 0, "color": "ffad68", "description": "Avança até um inimigo e causa 16 de dano. Alcance: 500."},
	"cleave": {"name": "Cleave", "cd": 5, "mana": 25, "cast": 0, "mode": "ENEMY", "range": 115, "power": 24, "radius": 120, "duration": 0, "color": "ffad68", "description": "Golpe amplo: 24 de dano em inimigos próximos do alvo. Requer alcance corpo a corpo."},
	"second_wind": {"name": "Second Wind", "cd": 18, "mana": 30, "cast": 0, "mode": "SELF", "range": 0, "power": 30, "radius": 0, "duration": 0, "color": "fa9470", "description": "Recupera 30 de vida e recebe 15 de proteção."},
	"bladestorm": {"name": "Bladestorm", "cd": 60, "mana": 80, "cast": 0, "mode": "SELF", "range": 0, "power": 12, "radius": 140, "duration": 6, "color": "ffad68", "description": "Por 6s, gira causando 12 de dano por segundo. A área acompanha você."},
	"judgement": {"name": "Judgement", "cd": 6, "mana": 0, "cast": 0, "mode": "ENEMY", "range": 550, "power": 24, "radius": 0, "duration": 0, "color": "ffe299", "description": "Martelo sagrado: 24 de dano em um inimigo a até 550."},
	"holy_light": {"name": "Holy Light", "cd": 8, "mana": 1, "cast": 1.2, "mode": "ALLY", "range": 650, "power": 32, "radius": 0, "duration": 0, "color": "ffe299", "description": "Cura um aliado em 32. Sem aliado selecionado, cura você. Alt: autocura."},
	"consecration": {"name": "Consecration", "cd": 16, "mana": 2, "cast": 0, "mode": "SELF", "range": 0, "power": 7, "radius": 155, "duration": 8, "color": "ffe299", "description": "Consagra o chão por 8s: 7 de dano/s aos inimigos e 3 de cura/s aos aliados."},
	"divine_dawn": {"name": "Divine Dawn", "cd": 65, "mana": 5, "cast": 0.8, "mode": "SELF", "range": 0, "power": 40, "radius": 240, "duration": 0, "color": "ffe299", "description": "Explosão sagrada: cura 40 e concede 35 de proteção aos aliados próximos; causa 35 aos inimigos."},
	"aimed_shot": {"name": "Aimed Shot", "cd": 6, "mana": 25, "cast": 1.0, "mode": "ENEMY", "range": 750, "power": 32, "radius": 0, "duration": 0, "color": "92deae", "description": "Disparo preciso: 32 de dano. Preparação de 1s."},
	"poison_arrow": {"name": "Poison Arrow", "cd": 10, "mana": 20, "cast": 0, "mode": "ENEMY", "range": 700, "power": 8, "radius": 0, "duration": 8, "color": "a7ef70", "description": "Flecha: 8 de dano inicial + 4/s por 8s. Reaplicar renova o veneno do mesmo arqueiro."},
	"multishot": {"name": "Multi-Shot", "cd": 9, "mana": 30, "cast": 0, "mode": "ENEMY", "range": 700, "power": 18, "radius": 210, "duration": 0, "color": "92deae", "description": "Dispara em até 3 inimigos próximos do alvo; 18 de dano por flecha."},
	"arrow_rain": {"name": "Arrow Rain", "cd": 60, "mana": 60, "cast": 0.6, "mode": "GROUND", "range": 700, "power": 12, "radius": 185, "duration": 7, "color": "92deae", "description": "Escolha uma área no chão: 12 de dano/s por 7s. Clique confirma; Esc cancela."},
	"rivet_shot": {"name": "Tiro de Rebite", "cd": 5, "mana": 0, "cast": 0.35, "mode": "ENEMY", "range": 590, "power": 16, "radius": 0, "duration": 0, "color": "ffb46d", "description": "Dispara um rebite que causa 16 de dano e gera 18 de Pressão ao acertar."},
	"field_beacon": {"name": "Baliza de Campo", "cd": 12, "mana": 20, "cast": 0, "mode": "GROUND", "range": 480, "power": 0, "radius": 165, "duration": 10, "color": "ffa965", "description": "Instala uma Baliza por 10 s. Seus ataques básicos que acertam dentro do raio 165 carregam Circuito Fechado. Uma Baliza ativa por Téo."},
	"valve_burst": {"name": "Estouro de Válvula", "cd": 9, "mana": 28, "cast": 0.45, "mode": "GROUND", "range": 480, "power": 23, "radius": 125, "duration": 0, "color": "ffd090", "description": "Causa 23 de dano em raio 125. Se o centro estiver na sua Baliza no impacto, causa 31."},
	"overload": {"name": "Sobrecarga", "cd": 60, "mana": 60, "cast": 0.55, "mode": "SELF", "range": 480, "power": 12, "radius": 175, "duration": 5, "color": "ffa965", "description": "Requer sua Baliza ativa a até 480. Ativa uma área de raio 175 por 5 s com quatro pulsos de 12 de dano."},
}

const MOVES = {
	"twin_cross": {"name": "Corte Cruzado", "cd": 6, "mana": 0, "cast": 0, "mode": "ENEMY", "range": 155, "power": 18, "radius": 0, "duration": 0, "color": "e5bb85", "description": "Cruza as duas espadas: 18 de dano + 4 por Cadência consumida (máx. 3). Gera 10 de Fúria ao acertar."},
	"steel_step": {"name": "Passo de Aço", "cd": 10, "mana": 0, "cast": 0, "mode": "ENEMY", "range": 360, "power": 10, "radius": 0, "duration": 0, "color": "a6c5de", "description": "Investe até um inimigo a até 360 unidades, respeitando obstáculos. Causa 10 de dano e gera 10 de Fúria ao alcançar o alvo."},
	"blade_guard": {"name": "Guarda de Lâminas", "cd": 16, "mana": 30, "cast": 0, "mode": "SELF", "range": 0, "power": 24, "radius": 180, "duration": 0, "color": "c0dbf1", "description": "Recebe 24 de proteção por 3 s. A primeira absorção dessa guarda gera 12 de Fúria e contra-ataca um inimigo a até 180 por 8 de dano."},
	"blade_dance": {"name": "Dança das Lâminas", "cd": 60, "mana": 65, "cast": 0, "mode": "SELF", "range": 0, "power": 6, "radius": 150, "duration": 4, "color": "e3b374", "description": "Por 4 s, golpeia inimigos a até 150 a cada 0,5 s: oito pulsos de 6 de dano. A área acompanha seu movimento."}
}
