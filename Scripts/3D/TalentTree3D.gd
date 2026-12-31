class_name TalentTree3D
extends RefCounted

# A specialization changes the whole loadout. Three independent pairs then
# change its mechanics; no numerical client stats are accepted over the network.
const FRONTIER = preload("res://Scripts/Data/FrontierHeroes.gd")
const TREES = {
	"raider":FRONTIER.TREES.raider,
	"jarl":FRONTIER.TREES.jarl,
	"virtuoso":FRONTIER.TREES.virtuoso,
	"maestro":FRONTIER.TREES.maestro,

	"affliction": {"hero":"Aurora", "name":"Aflição", "role":"DoTs e Assombrar", "mechanic":"Mantenha Corrupção e Agonia para gerar Tormento. Assombrar acelera seus DoTs no alvo; Epidemia renova seus efeitos e aumenta o dano deles.", "skills":["aff_haunt","aff_corruption","aff_agony","aff_epidemic"], "alternate":"", "defaults":[0,0,1], "stats":{"hp":105,"damage":5,"regen":4}, "nodes":[
		[["aff_deep","Maldições profundas","Corrupção e Agonia causam 15% mais dano."],["aff_cruel","Assombração cruel","O dano direto de Assombrar aumenta em 25%."]],
		[["aff_trance","Transe sombrio","Cada tick tem 10% de chance de zerar a recarga e liberar 1 Assombrar instantâneo por 8 s. Mantém o custo de Mana; intervalo mínimo de 3 s entre ativações."],["aff_relentless","Assédio implacável","A recarga de Assombrar cai de 6 s para 4 s. Sua conjuração permanece em 0,8 s."]],
		[["aff_epidemic_damage","Epidemia devastadora","O bônus de dano dos DoTs durante os 8 s de Epidemia sobe de 30% para 50%."],["aff_whispers","Sussurros da epidemia","Durante Epidemia, cada tick reduz a recarga de Assombrar em 0,25 s, até 0,5 s por segundo. O bônus de dano permanece em 30%."]]]},
	"destruction": {"hero":"Aurora", "name":"Destruição", "role":"Chamas do Vazio", "mechanic":"Shadow Bolt gera Ruína até 3. Esfera do Caos consome as cargas; Véu permite conjurar em movimento e Cataclismo prepara outra explosão.", "skills":["dest_bolt","dest_chaos","dest_veil","dest_cataclysm"], "alternate":"", "defaults":[0,0,0], "stats":{"hp":95,"damage":7,"regen":4}, "nodes":[
		[["dest_chaos_damage","Caos concentrado","Esfera do Caos lançada com 3 Ruínas causa 20% mais dano."],["dest_bolt_damage","Chamas vorazes","Shadow Bolt causa 15% mais dano."]],
		[["dest_quick","Conjuração ágil","A conjuração de Shadow Bolt cai de 0,8 s para 0,6 s. Sua recarga continua em 1,5 s."],["dest_long_veil","Véu prolongado","Véu permite conjurar em movimento por 5 s, em vez de 3 s. O escudo também dura 5 s, em vez de 4 s."]],
		[["dest_impact","Impacto catastrófico","Cataclismo Sombrio causa 25% mais dano e continua concedendo 3 Ruínas."],["dest_overflow","Ruína transbordante","Após Cataclismo, a próxima Esfera lançada em até 8 s preserva Ruína. Mantém o custo de Mana e a recarga de 6 s."]]]},
	"berserker": {"hero":"SirGura", "name":"Berserker", "role":"Dano corpo a corpo", "mechanic":"Gere Raiva com básicos. Enfurecer acelera seus ataques, mas aumenta o dano recebido. Execute alvos feridos.", "skills":["fury_execute","fury_cleave","fury_rage","fury_storm"], "alternate":"fury_slam", "stats":{"hp":140,"damage":11,"interval":0.9}, "nodes":[
		[["fury_execute","Carrasco","Executar devolve 15 Raiva ao acertar um alvo abaixo de 35% de vida."],["fury_sweep","Golpe abrangente","Executar também atinge 1 inimigo próximo por metade do dano."]],
		[["fury_chain","Frenesi crescente","Cada básico durante Enfurecer prolonga o efeito em 0,3 s, até 9 s."],["fury_recovery","Fôlego sangrento","Básicos durante Enfurecer recuperam 2 de vida."]],
		[["fury_storm","Tempestade móvel","Tempestade acompanha você e devolve 5 Raiva por pulso que acerta."],["fury_slam","Salto devastador","Troca Tempestade por Salto: avanço até a área escolhida e impacto em área."]]]},
	"guardian": {"hero":"SirGura", "name":"Guardião", "role":"Tank físico", "mechanic":"Recebe 20% menos dano e gera ameaça triplicada. Absorções geram Bloqueios para fortalecer a Pancada de Escudo.", "skills":["guard_bash","guard_taunt","guard_block","guard_last"], "alternate":"guard_wall", "stats":{"hp":195,"damage":6,"interval":1.0,"start":25}, "nodes":[
		[["guard_sweep","Escudada ampla","Pancada de Escudo atinge os inimigos a até 1,4 m do alvo."],["guard_recover","Retomada defensiva","Cada Bloqueio consumido pela Pancada recupera 4 de vida."]],
		[["guard_challenge","Desafio coletivo","Provocar afeta também inimigos a até 2 m do alvo."],["guard_intercept","Interposição","Durante Bloquear, absorve 25% do dano de aliados a até 2,5 m."]],
		[["guard_last","Última linha","Último Bastião também concede 20 de escudo aos aliados próximos."],["guard_wall","Muralha de aço","Troca Último Bastião por Muralha: cria uma zona de proteção para o grupo."]]]},
	"protection": {"hero":"Charger", "name":"Bastião Solar", "role":"Tank de área", "mechanic":"Consagração reduz seu dano recebido em 15%. Cada 3 básicos e Escudo do Vingador geram Poder Sagrado. Antecipe os golpes com Égide e proteja o grupo com Santuário; reduções deste kit não se somam.", "skills":["prot_throw","prot_ground","prot_aegis","prot_sanctuary"], "alternate":"prot_verdict", "stats":{"hp":180,"damage":8,"reach":1.6,"interval":1.1,"start":2}, "nodes":[
		[["prot_chain","Escudo ressonante","O escudo ricocheteia em até 3 inimigos: 12 no primeiro, 6 nos seguintes. Gera só 1 PS por lançamento."],["prot_focus","Julgamento concentrado","Se não houver outro inimigo a até 2 m do alvo, o escudo causa 18 de dano e gera 2 PS."]],
		[["prot_moving","Consagração em marcha","Consagração acompanha Charger por 6 s, mantendo Solo Sagrado enquanto você se move."],["prot_shelter","Abrigo da luz","Aliados na Consagração fixa recebem 10% menos dano. Não se soma à redução de Santuário."]],
		[["prot_sanctuary","Santuário do grupo","Ao abrir Santuário, concede também 15 de escudo por 6 s aos aliados presentes. Sair da zona preserva esse escudo."],["prot_verdict","Veredito do Guardião","Troca R por um golpe de 48 de dano que provoca por 3 s e converte 50% do dano efetivo em escudo pessoal, até 32 por 5 s. Custa 4 PS; recarga 35 s."]]]},
	"vengeance": {"hero":"Charger", "name":"Vingança", "role":"Tank de retaliação", "mechanic":"Armazene 30% do dano inimigo sofrido ou absorvido pelo próprio escudo como Revanche, até 30. Acerto de Contas consome a reserva para causar dano e recuperar vida. Cada 3 básicos geram 1 PS.", "skills":["venge_strike","venge_reckoning","venge_penance","venge_judgement"], "alternate":"venge_debt", "stats":{"hp":180,"damage":8,"reach":1.6,"interval":1.1,"start":2}, "nodes":[
		[["venge_capacity","Armadura do Mártir","O limite de Revanche aumenta de 30 para 45."],["venge_speed","Cobrança imediata","Armazena 50% do dano elegível, em vez de 30%. O limite continua em 30."]],
		[["venge_recover","Fôlego de ferro","Acerto de Contas recupera 75% da Revanche consumida como vida, em vez de 50%, se causar dano efetivo."],["venge_splash","Vingança incandescente","Acerto também causa 30% do seu dano aos outros inimigos a até 2 m. A autocura só ocorre uma vez."]],
		[["venge_full","Última palavra","Julgamento Final enche a Revanche até o limite atual, em vez de conceder 20. Mantém o bônus de 50% no próximo Acerto."],["venge_debt","Dívida Sagrada","Troca R por uma marca de 6 s e 15 de escudo pessoal. Armazena 50% do dano inimigo elegível, até 45, e explode no alvo ao terminar, provocando por 3 s. Custa 3 PS; recarga 40 s."]]]},
	"holy": {"hero":"Charger", "name":"Arauto da Luz", "role":"Healer à distância", "mechanic":"Luz Restauradora cura 16 e gera 1 PS apenas ao restaurar vida perdida. Farol repete 30% das curas diretas em outros alvos; curar o próprio marcado ganha 20%. Cópias e curas periódicas não geram PS nem novas cópias.", "skills":["holy_mend","holy_beacon","holy_pulse","holy_dawn"], "alternate":"holy_communion", "stats":{"hp":110,"damage":4,"reach":6.0,"interval":1.3,"start":2}, "nodes":[
		[["holy_grace","Graça acumulada","A cada 3 Luzes Restauradoras efetivas, guarda uma próxima Luz instantânea por 8 s. Mantém a recarga de 0,8 s; não acumula."],["holy_mobile","Prece em marcha","Permite conjurar Luz Restauradora caminhando. Mantém a conjuração de 0,8 s; não afeta as outras skills."]],
		[["holy_dual","Farol duplo","Mantém até 2 Faróis. Cópias caem para 20% e o bônus de cura direta no marcado para 15%. Uma terceira marca substitui a mais antiga; cópias não se encadeiam."],["holy_blessing","Bênção persistente","Palavra de Glória também cura 4 por segundo por 4 s. Esse efeito não gera PS nem cópias de Farol; reaplicar renova, sem acumular."]],
		[["holy_dawn","Amanhecer duradouro","Aurora Milagrosa renova seus Faróis ativos para 15 s e aplica cura de 3 por segundo por 4 s nos atingidos. Pulsos não geram PS nem cópias."],["holy_communion","Comunhão","Troca R por uma canalização de 4 s: 12 de cura por segundo em aliados a até 4 m. Movimento cancela os pulsos restantes; não dissipa DoTs. Custa 4 PS; recarga 45 s."]]]},
	"duelist": {"hero":"Tiagolas", "name":"Duelista", "role":"Dano direto", "mechanic":"Básicos alternam as duas armas e geram Cadência. Consuma as cargas em Corte Cruzado e abra uma janela de ataques com Rajada.", "skills":["duel_cross","duel_step","duel_flurry","duel_execution"], "alternate":"duel_blades", "stats":{"hp":135,"damage":6,"start":20}, "nodes":[
		[["duel_refund","Ritmo perfeito","Corte Cruzado com 3 Cadências preserva 1 carga."],["duel_cleave","Lâminas cruzadas","Corte Cruzado também causa metade do dano a inimigos próximos."]],
		[["duel_rush","Passo ofensivo","Passo de Aço libera um ataque básico imediato ao atingir o alvo."],["duel_parry","Passo defensivo","Passo de Aço concede 12 de escudo por 3 s ao atingir o alvo."]],
		[["duel_execution","Execução precisa","O último golpe da Execução causa o dobro contra alvos abaixo de 35% de vida."],["duel_blades","Dança de aço","Troca Execução por Dança de Aço: oito golpes em área acompanhando você."]]]},
	"blood": {"hero":"Tiagolas", "name":"Hemorragia", "role":"Sangramentos", "mechanic":"Dilacerar acumula sangramento até 3 vezes. A segunda arma prolonga seus sangramentos; escolha entre mantê-los ou consumi-los.", "skills":["blood_rend","blood_step","blood_leech","blood_hemorrhage"], "alternate":"blood_dance", "stats":{"hp":145,"damage":4,"start":20}, "nodes":[
		[["blood_stack","Feridas profundas","Dilacerar acumula até 4 sangramentos."],["blood_spread","Rastro de sangue","Inimigos derrotados espalham seu sangramento para até 2 inimigos próximos."]],
		[["blood_heal","Sangue vital","Sangria também cura o aliado mais ferido a até 3 m."],["blood_hunt","Caçada persistente","Passo Cortante renova seus sangramentos no alvo atingido."]],
		[["blood_burst","Hemorragia interna","Hemorragia consome os sangramentos e recupera 15 Fúria se o alvo sobreviver."],["blood_dance","Dança carmesim","Troca Hemorragia por Dança Carmesim: aplica e renova sangramentos em área por 4 s."]]]},
	"precision": {"hero":"Lulu", "name":"Precisão", "role":"Tiros fortes e críticos", "mechanic":"Básicos acertados parada geram até 3 Mira por 8 s. Tiro Preciso gasta as cargas. Andar remove Mira; básicos e tiros diretos têm 20% de crítico, com dano dobrado.", "skills":["marks_aim","marks_pierce","marks_disengage","marks_deadeye"], "alternate":"marks_rain", "stats":{"hp":100,"damage":8,"regen":8}, "nodes":[
		[["marks_mobile","Disparo preparado","Com 3 Mira, Tiro Preciso fica instantâneo. Mantém 20% de crítico; com menos cargas, conjura por 1 s."],["marks_critical","Mira letal","Com 3 Mira, Tiro Preciso tem crítico garantido: 96 de dano antes de reduções. Mantém a conjuração de 1 s."]],
		[["marks_evade","Recuo calculado","Recuar preserva Mira e concede 1 carga, até 3, renovando seus 8 s. Andar normalmente continua removendo as cargas."],["marks_reload","Recarga tática","Recuar recupera 25 Foco e sua recarga cai de 12 para 10 s. Continua removendo Mira."]],
		[["marks_deadeye","Olho de águia","Disparo Fatal passa a consumir Mira: +10 de dano por carga, até 90 antes de críticos. Não herda o crítico garantido de Tiro Preciso."],["marks_rain","Chuva de Aço","Substitui R por seis salvas de 10 de dano, uma por segundo, em 2,2 m. Não crita nem gasta Mira. Conjuração 1 s, recarga 35 s e 40 Foco."]]]},
	"pack": {"hero":"Lulu", "name":"Matilha", "role":"Lulu e lobo", "mechanic":"O lobo permanente gera até 5 Vínculos com suas mordidas básicas, no máximo 1 por segundo. Expiram após 8 s sem geração. Mordida gasta cargas em dano; Reunir, em proteção.", "skills":["pack_mark","pack_bite","pack_recall","pack_hunt"], "alternate":"pack_pounce", "stats":{"hp":110,"damage":5,"regen":8}, "nodes":[
		[["pack_frenzy","Predador marcado","Contra a presa marcada, o lobo morde a cada 0,85 s em vez de 1,1 s, antes da aceleração do R. Vínculo continua limitado a 1 por segundo."],["pack_guard","Companheiro guardião","Com o lobo a até 2 m, Lulu recebe 10% menos dano. Combina com Reunir."]],
		[["pack_sync","Ataque sincronizado","Mordida Coordenada com 5 Vínculos causa 25% mais dano. Com menos cargas, mantém o dano normal."],["pack_mend","Vínculo restaurador","Reunir também cura 5 por Vínculo consumido, até 25, mantendo seu escudo."]],
		[["pack_hunt","Liderança de alfa","Ativar Caçada Conjunta concede 3 Vínculos, até 5, renova seus 8 s e conclui a recarga de Mordida Coordenada uma vez. A mordida continua custando 20 Foco."],["pack_pounce","Bote da Matilha","Substitui R por botes em até 3 inimigos próximos: 22 de dano cada e Marca por 8 s em todos. Não concede os bônus da Caçada. Recarga 35 s e 35 Foco."]]]},
	"frost": {"hero":"Gandalfalo", "name":"Gelo", "role":"Críticos e preparação", "mechanic":"Resfrie o alvo para aumentar críticos, gere Cristais e consuma-os no Estilhaçar. A Armadura abre sua janela ofensiva.", "skills":["frost_lance","ice_shatter","glacial_armor","blizzard"], "alternate":"frost_glacier", "stats":{}, "nodes":[
		[["frost_echo","Fragmentação","Lança de Gelo crítica atinge mais 1 inimigo próximo por metade do dano."],["frost_store","Cristais persistentes","Estilhaçar com 3 cristais preserva 1 antes de conceder a recompensa do crítico."]],
		[["frost_shield","Armadura reativa","A primeira absorção da Armadura concede 1 Cristal."],["frost_focus","Precisão prolongada","Cada crítico durante Precisão Glacial prolonga o bônus em 0,5 s, até 9 s."]],
		[["frost_storm","Inverno concentrado","Nevasca aplica 2 Resfriamentos no primeiro pulso por alvo."],["frost_glacier","Ruptura glacial","Troca Nevasca por Ruptura: detona seus Resfriamentos nos inimigos próximos em um grande impacto."]]]},
	"storm": {"hero":"Gandalfalo", "name":"Trovão", "role":"Descargas e mobilidade", "mechanic":"Relâmpagos geram Carga até 4. Corrente Elétrica gasta Carga para ricochetear; Salto Voltaico muda sua posição.", "skills":["storm_bolt","storm_chain","storm_step","storm_tempest"], "alternate":"storm_judgment", "stats":{"damage":7,"interval":1.0,"regen":5}, "nodes":[
		[["storm_chain","Condutividade","Corrente Elétrica pode atingir até 5 inimigos."],["storm_return","Arco de retorno","Contra um único inimigo, Corrente Elétrica aplica um segundo impacto."]],
		[["storm_shield","Capacitor protetor","Salto Voltaico consome Carga para conceder 6 de escudo por carga."],["storm_trail","Rastro elétrico","Salto Voltaico deixa uma área elétrica na posição de origem."]],
		[["storm_tempest","Tempestade carregada","A Carga consumida por Tempestade fortalece todos os seus pulsos."],["storm_judgment","Julgamento do trovão","Troca Tempestade por Julgamento: uma descarga direta fortalecida pela Carga."]]]},
	"artillery": {"hero":"Teo", "name":"Artilharia", "role":"Explosivos e aquecimento", "mechanic":"Rebites geram Pressão e Calor. Granada consome Calor para ampliar a explosão; Resfriar prepara outra sequência.", "skills":["art_repeater","art_grenade","art_vent","art_barrage"], "alternate":"art_rocket", "stats":{"hp":105,"damage":8,"start":30}, "nodes":[
		[["art_burst","Rajada tripla","Repetidor dispara 3 rebites menores em vez de um disparo."],["art_shrapnel","Fragmentação","Granada deixa uma área de estilhaços durante 3 s."]],
		[["art_cooling","Reciclagem térmica","Resfriar converte Calor em Pressão."],["art_armor","Vapor protetor","Resfriar concede escudo proporcional ao Calor removido."]],
		[["art_barrage","Bombardeio contínuo","Baterias geram 5 de Calor por impacto em inimigos."],["art_rocket","Foguete de cerco","Troca Baterias por Foguete: explosão única que consome todo o Calor."]]]},
	"mechanist": {"hero":"Teo", "name":"Mecânico", "role":"Torretas e dispositivos", "mechanic":"Monte uma torreta e lute perto da Baliza. Rebites geram Pressão; Reparar e Sobrecarga mantêm sua posição de combate.", "skills":["mech_turret","mech_beacon","mech_repair","mech_overdrive"], "alternate":"mech_drone", "stats":{"hp":120,"damage":5,"start":40,"regen":2}, "nodes":[
		[["mech_pierce","Munição perfurante","A torreta atinge mais 1 inimigo próximo ao alvo."],["mech_fast","Servo de rastreio","Dentro da Baliza, a torreta dispara mais rápido."]],
		[["mech_repair","Reparo de campo","Reparar também cura aliados próximos à torreta."],["mech_link","Circuito de proteção","Dentro da Baliza, aliados recebem 10% menos dano."]],
		[["mech_overdrive","Motor de cerco","Sobrecarga renova a duração da torreta e da Baliza."],["mech_drone","Drone auxiliar","Troca Sobrecarga por Drone: um dispositivo móvel acompanha você e dispara por 6 s."]]]}
}

# Compact records: name, cooldown, resource, cast, target, range(cm), power,
# radius(cm), duration, icon source, animation source, description.
const SKILLS = {
	"raider_cut":FRONTIER.SKILLS.raider_cut,
	"raider_axe":FRONTIER.SKILLS.raider_axe,
	"raider_cry":FRONTIER.SKILLS.raider_cry,
	"raider_incursion":FRONTIER.SKILLS.raider_incursion,
	"raider_banner":FRONTIER.SKILLS.raider_banner,
	"jarl_strike":FRONTIER.SKILLS.jarl_strike,
	"jarl_wall":FRONTIER.SKILLS.jarl_wall,
	"jarl_challenge":FRONTIER.SKILLS.jarl_challenge,
	"jarl_oath":FRONTIER.SKILLS.jarl_oath,
	"jarl_palisade":FRONTIER.SKILLS.jarl_palisade,
	"virt_note":FRONTIER.SKILLS.virt_note,
	"virt_chord":FRONTIER.SKILLS.virt_chord,
	"virt_crescendo":FRONTIER.SKILLS.virt_crescendo,
	"virt_encore":FRONTIER.SKILLS.virt_encore,
	"virt_solo":FRONTIER.SKILLS.virt_solo,
	"maestro_mend":FRONTIER.SKILLS.maestro_mend,
	"maestro_guard":FRONTIER.SKILLS.maestro_guard,
	"maestro_refrain":FRONTIER.SKILLS.maestro_refrain,
	"maestro_hope":FRONTIER.SKILLS.maestro_hope,
	"maestro_stage":FRONTIER.SKILLS.maestro_stage,

	"aff_haunt":["Assombrar",6,12,0.8,"ENEMY",650,18,0,0,"Aurora:0","shadow_bolt","18 de dano direto. Consome até 3 Tormentos; cada carga acelera seus DoTs no alvo em 20% por 6 s."],
	"aff_corruption":["Corrupção",3,8,0,"ENEMY",650,3,0,12,"Aurora:1","corruption","3 de dano por segundo durante 12 s. Reaplicar renova a duração, sem acumular camadas."],
	"aff_agony":["Agonia",4,12,0,"ENEMY",650,2,0,12,"Aurora:2","curse_of_death","DoT de 12 s: começa em 2 de dano e cresce a cada 3 s, até 5. Renovações preservam o estágio alcançado."],
	"aff_epidemic":["Epidemia",40,30,1,"SELF",0,0,0,8,"Aurora:3","soul_reap","Renova seus DoTs ativos à duração original e aumenta seu dano em 30% por 8 s. Preserva o estágio de Agonia."],
	"dest_bolt":["Shadow Bolt",1.5,8,0.8,"ENEMY",650,20,0,0,"Aurora:0","shadow_bolt","20 de dano direto e 1 Ruína ao acertar. Máximo de 3 Ruínas."],
	"dest_chaos":["Esfera do Caos",6,15,0.6,"ENEMY",650,20,160,0,"Aurora:3","shadow_bolt","Explode no alvo e em inimigos a até 1,6 m: 20 de dano +12 por Ruína consumida."],
	"dest_veil":["Véu do Vazio",16,12,0,"SELF",0,24,0,4,"Aurora:2","curse_of_death","24 de escudo por 4 s. Permite conjurar Shadow Bolt e Esfera do Caos caminhando por 3 s."],
	"dest_cataclysm":["Cataclismo Sombrio",45,35,1.5,"GROUND",650,60,250,0,"Aurora:3","soul_reap","60 de dano na área de 2,5 m. Ao concluir a conjuração, concede 3 Ruínas."],
	"fury_execute":["Executar",5,25,0,"ENEMY",165,24,0,0,"SirGura:1","cleave","24 de dano direto; causa mais 18 contra alvos abaixo de 35% de vida."],
	"fury_cleave":["Cutilada Giratória",7,20,0,"SELF",0,18,160,0,"SirGura:1","cleave","18 de dano em todos os inimigos a até 1,6 m."],
	"fury_rage":["Enfurecer",18,15,0,"SELF",0,0,0,6,"SirGura:2","second_wind","Por 6 s, básicos mais rápidos e fortes; você recebe 15% mais dano."],
	"fury_storm":["Tempestade de Aço",45,60,0,"SELF",0,12,160,6,"SirGura:3","bladestorm","Seis pulsos de dano seguindo seu movimento."],
	"fury_slam":["Salto Devastador",35,50,0,"GROUND",450,42,180,0,"SirGura:0","charge","Avança até a área sem atravessar obstáculos e causa 42 de dano ao aterrissar."],
	"guard_bash":["Pancada de Escudo",5,15,0,"ENEMY",165,12,140,0,"Guardian:0","cleave","12 de dano +8 por Bloqueio consumido. Máximo de 3 Bloqueios."],
	"guard_taunt":["Provocar",10,0,0,"ENEMY",500,0,200,5,"Guardian:1","charge","Força o inimigo a atacar você por 5 s. Não cancela magias já avisadas."],
	"guard_block":["Bloquear",12,20,0,"SELF",0,32,0,5,"Guardian:2","second_wind","32 de escudo pessoal por 5 s. Absorções geram Bloqueios."],
	"guard_last":["Último Bastião",40,40,0,"SELF",0,45,300,6,"Guardian:3","second_wind","45 de escudo e redução de dano adicional por 6 s."],
	"guard_wall":["Muralha de Aço",40,40,0,"GROUND",500,0,230,6,"Guardian:3","second_wind","Zona de 2,3 m: aliados recebem 25% menos dano durante 6 s."],
	"prot_throw":["Escudo do Vingador",5,0,0,"ENEMY",600,12,200,0,"Guardian:0","judgement","12 de dano sagrado, muita ameaça e 1 PS ao acertar."],
	"prot_ground":["Consagração",10,0,0,"GROUND",600,4,200,6,"Charger:2","consecration","Zona de 2 m por 6 s: 4 de dano por segundo e Solo Sagrado, com 15% de redução pessoal. Só uma zona sua pode existir."],
	"prot_aegis":["Égide Sagrada",10,2,0,"SELF",0,32,0,5,"Charger:3","divine_dawn","32 de escudo pessoal por 5 s e 25% de redução de dano nos primeiros 2 s. Substitui o escudo anterior."],
	"prot_sanctuary":["Santuário Solar",40,4,0,"SELF",0,0,300,6,"Charger:3","divine_dawn","Zona fixa de 3 m por 6 s: 25% de redução para aliados dentro. Provoca inimigos próximos por 3 s ao abrir; não cancela magias já avisadas."],
	"prot_verdict":["Veredito do Guardião",35,4,0,"ENEMY",600,48,0,5,"Charger:1","judgement","48 de dano; 50% do dano efetivo vira escudo pessoal, até 32 por 5 s. Provoca por 3 s."],
	"venge_strike":["Martelo Censurador",4,0,0,"ENEMY",180,14,0,0,"Charger:1","judgement","14 de dano sagrado. Gera 1 PS ao causar dano efetivo."],
	"venge_reckoning":["Acerto de Contas",8,2,0,"ENEMY",180,14,200,0,"Charger:1","judgement","Consome Revanche: 14 de dano +1 por ponto. Se causar dano efetivo, cura 50% da reserva consumida; sem Revanche, não cura."],
	"venge_penance":["Penitência de Aço",10,1,0,"SELF",0,25,0,5,"Guardian:2","divine_dawn","25 de escudo pessoal por 5 s. Absorver dano inimigo com esse escudo alimenta Revanche."],
	"venge_judgement":["Julgamento Final",40,3,0,"SELF",0,30,250,6,"Charger:3","divine_dawn","30 de dano em 2,5 m e provocação por 3 s. Concede 20 de Revanche; o próximo Acerto em até 6 s causa 50% mais dano, sem ampliar a autocura."],
	"venge_debt":["Dívida Sagrada",40,3,0,"ENEMY",600,45,0,6,"Charger:3","holy_light","Marca por 6 s e concede 15 de escudo pessoal. Armazena 50% do dano inimigo sofrido ou absorvido pelo próprio escudo, até 45; explode e provoca por 3 s ao terminar."],
	"holy_mend":["Luz Restauradora",0.8,0,0.8,"ALLY",600,16,0,0,"Charger:0","holy_light","Cura 16 e gera 1 PS somente ao restaurar vida perdida. Recarga de 0,8 s após a conjuração."],
	"holy_beacon":["Farol de Esperança",6,0,0,"ALLY",600,8,0,15,"Charger:2","holy_light","Cura 8 e marca por 15 s. Farol repete 30% das curas diretas em outros alvos; curar o marcado ganha 20%. A cura inicial não gera PS nem ativa Farol."],
	"holy_pulse":["Palavra de Glória",5,3,0,"ALLY",600,30,0,0,"Charger:3","holy_light","Cura direta instantânea de 30 em um aliado ou no próprio Charger."],
	"holy_dawn":["Aurora Milagrosa",45,4,1,"SELF",0,32,400,0,"Charger:3","divine_dawn","Cura 32 em aliados a até 4 m e remove 1 DoT hostil dissipável por alvo. Marcas de mecânicas da arena permanecem."],
	"holy_communion":["Comunhão",45,4,0,"SELF",0,12,400,4,"Charger:0","holy_light","Canaliza quatro pulsos de 12 de cura em 4 m. Movimento cancela; pulsos não geram PS nem Farol. Não dissipa DoTs."],
	"duel_cross":["Corte Cruzado",6,0,0,"ENEMY",165,18,140,0,"Tiagolas:0","twin_cross","18 de dano +6 por Cadência consumida. Gera 10 Fúria."],
	"duel_step":["Passo de Aço",9,0,0,"ENEMY",360,10,0,0,"Tiagolas:1","steel_step","Avança até o alvo, causa 10 de dano e gera 10 Fúria."],
	"duel_flurry":["Rajada de Lâminas",14,25,0,"SELF",0,0,0,5,"Tiagolas:2","blade_guard","Por 5 s, básicos mais rápidos e cada par completo gera mais uma Cadência."],
	"duel_execution":["Execução Gêmea",35,60,0,"ENEMY",180,16,0,0,"Tiagolas:3","twin_cross","Quatro golpes de 16. Cada golpe exige que o alvo continue vivo e no alcance."],
	"duel_blades":["Dança de Aço",40,60,0,"SELF",0,8,160,4,"Tiagolas:3","blade_dance","Oito pulsos de dano em área, acompanhando seu movimento."],
	"blood_rend":["Dilacerar",3,10,0,"ENEMY",165,4,0,8,"Blood:0","twin_cross","4 de dano e sangramento de 2 por segundo por camada. Até 3 camadas próprias."],
	"blood_step":["Passo Cortante",10,0,0,"ENEMY",360,6,0,0,"Blood:1","steel_step","Avança até o alvo e aplica uma camada de sangramento ao acertar."],
	"blood_leech":["Sangria",9,20,0,"SELF",0,0,200,0,"Blood:2","blade_guard","Provoca um tick imediato dos seus sangramentos em inimigos próximos e cura 4 por alvo."],
	"blood_hemorrhage":["Hemorragia",30,45,0,"ENEMY",180,0,0,0,"Blood:3","twin_cross","Consome seu sangramento no alvo, causando todo o dano restante imediatamente."],
	"blood_dance":["Dança Carmesim",40,55,0,"SELF",0,2,170,4,"Blood:3","blade_dance","Quatro pulsos que aplicam e renovam sangramentos nos inimigos próximos."],
	"marks_aim":["Tiro Preciso",4,20,1,"ENEMY",750,24,0,0,"Lulu:0","aimed_shot","24 de dano +8 por Mira consumida, até 48 antes de críticos. Conjuração interrompida ao andar; custo e recarga entram ao concluir."],
	"marks_pierce":["Flecha Perfurante",8,20,0,"ENEMY",750,18,0,0,"Lulu:2","multishot","18 de dano em até 3 inimigos alinhados. Não gera nem gasta Mira; cada alvo pode receber um crítico."],
	"marks_disengage":["Recuar",12,0,0,"SELF",0,0,0,0,"Lulu:1","poison_arrow","Recua até 2 m sem atravessar obstáculos. Remove Mira; não custa Foco."],
	"marks_deadeye":["Disparo Fatal",35,40,1.2,"ENEMY",800,60,0,0,"Lulu:0","aimed_shot","60 de dano em um alvo, com 20% de crítico. Andar interrompe a conjuração. No kit base, não gasta Mira."],
	"marks_rain":["Chuva de Aço",35,40,1,"GROUND",750,10,220,6,"Lulu:3","arrow_rain","Área fixa de 2,2 m: seis salvas de 10 de dano, uma por segundo. Não crita nem gera ou gasta Mira."],
	"pack_mark":["Marca da Caça",5,10,0,"ENEMY",700,8,0,8,"Pack:0","poison_arrow","8 de dano e Marca por 8 s. Seu lobo ataca essa presa e causa 20% mais dano nela. Uma Marca normal por Lulu."],
	"pack_bite":["Mordida Coordenada",6,20,0,"ENEMY",700,16,0,0,"Pack:1","multishot","O lobo alcança a presa e morde: 16 de dano +5 por Vínculo consumido, até 41 antes de bônus. Gasta todas as cargas ao executar a mordida."],
	"pack_recall":["Reunir",12,0,0,"SELF",0,8,0,3,"Pack:2","poison_arrow","Chama o lobo de volta por 3 s. Consome todos os Vínculos para conceder 8 de escudo +4 por carga, até 28, por 4 s. Substitui o restante desse escudo."],
	"pack_hunt":["Caçada Conjunta",35,35,0,"SELF",0,0,0,8,"Pack:3","arrow_rain","Por 8 s, Lulu e lobo atacam 30% mais rápido e o lobo causa 25% mais dano. Mantém os comandos disponíveis."],
	"pack_pounce":["Bote da Matilha",35,35,0,"ENEMY",700,22,250,8,"Pack:1","multishot","O lobo alcança até 3 inimigos distintos a até 2,5 m da presa principal: 22 de dano cada e Marca por 8 s em todos. Não gasta Vínculo nem concede bônus da Caçada."],
	"frost_glacier":["Ruptura Glacial",35,35,0,"SELF",0,18,300,0,"Gandalfalo:1","ice_shatter","Consome seus Resfriamentos em inimigos a até 3 m: 18 de dano +12 por marca."],
	"storm_bolt":["Relâmpago",2,9,0.65,"ENEMY",650,16,0,0,"Storm:0","frost_lance","16 de dano elétrico e 1 Carga ao acertar. Máximo de 4 Cargas."],
	"storm_chain":["Corrente Elétrica",7,18,0,"ENEMY",650,14,230,0,"Storm:1","ice_shatter","Consome Carga. Atinge até 3 inimigos, com +4 de dano por carga consumida."],
	"storm_step":["Salto Voltaico",12,10,0,"SELF",0,0,0,0,"Storm:2","glacial_armor","Avança até 2 m na direção em que você olha, sem atravessar obstáculos."],
	"storm_tempest":["Tempestade Elétrica",40,35,1,"GROUND",650,7,230,6,"Storm:3","blizzard","Seis pulsos de dano elétrico na área escolhida. Consome Carga ao lançar."],
	"storm_judgment":["Julgamento do Trovão",35,35,1,"ENEMY",700,40,0,0,"Storm:1","ice_shatter","40 de dano elétrico +12 por Carga consumida em um único impacto."],
	"art_repeater":["Repetidor",3,0,0.45,"ENEMY",600,16,0,0,"Teo:0","rivet_shot","16 de dano. Gera 15 Pressão e 15 Calor ao acertar."],
	"art_grenade":["Granada Térmica",8,25,0,"GROUND",550,20,170,0,"Teo:2","valve_burst","20 de dano +1 por 5 Calor consumidos. Explosão na área escolhida."],
	"art_vent":["Resfriar",12,0,0,"SELF",0,0,0,0,"Teo:1","field_beacon","Remove todo o Calor e prepara uma nova sequência. Básicos e Repetidor geram Calor."],
	"art_barrage":["Baterias de Artilharia",40,50,0.8,"GROUND",600,13,200,5,"Teo:3","overload","Cinco explosões na área escolhida."],
	"art_rocket":["Foguete de Cerco",35,50,0.8,"GROUND",650,35,220,0,"Teo:3","overload","35 de dano +1 por 2 Calor consumidos em uma grande explosão."],
	"mech_turret":["Montar Torreta",12,20,0,"GROUND",450,7,0,16,"Teo:0","field_beacon","Instala uma torreta que dispara em inimigos próximos. Reaplicar substitui a anterior."],
	"mech_beacon":["Baliza de Operações",10,10,0,"GROUND",450,0,180,12,"Teo:1","field_beacon","Cria uma área para seus dispositivos. Básicos dentro dela geram mais Pressão."],
	"mech_repair":["Reparar",10,15,0.5,"SELF",0,0,200,0,"Teo:2","valve_burst","Prolonga sua torreta em 6 s, até 16 s restantes, e recupera 12 de vida."],
	"mech_overdrive":["Sobrecarga Mecânica",40,40,0.8,"SELF",0,0,0,6,"Teo:3","overload","Por 6 s, a torreta dispara mais rápido e causa mais dano. Requer torreta ativa."],
	"mech_drone":["Drone Auxiliar",35,40,0.8,"SELF",0,8,0,6,"Teo:3","overload","Drone móvel acompanha você e dispara em inimigos próximos por 6 s."]
}

static func branches(hero: String) -> Array:
	return TREES.keys().filter(func(id): return TREES[id].hero == hero)

static func valid(hero: String, build: Dictionary) -> bool:
	if build.is_empty():return true
	if build.size()!=2 or not build.has("spec") or not build.has("choices") or not build.spec is String or not build.choices is Array:return false
	if not TREES.has(build.spec) or TREES[build.spec].hero!=hero or build.choices.size()!=3:return false
	return build.choices.all(func(value): return value is int and value in [0,1])

static func has(build: Dictionary, talent: String) -> bool:
	if build.is_empty() or not TREES.has(build.get("spec","")):return false
	for tier in 3:
		if TREES[build.spec].nodes[tier][build.choices[tier]][0]==talent:return true
	return false

static func skills(build: Dictionary) -> Array:
	if build.is_empty():return []
	var result = TREES[build.spec].skills.duplicate()
	if build.choices[2]==1 and not TREES[build.spec].alternate.is_empty():result[3]=TREES[build.spec].alternate
	return result

static func default_choices(spec: String) -> Array:
	return TREES[spec].get("defaults",[0,0,0]).duplicate()

static func default_build(hero: String) -> Dictionary:
	var spec=branches(hero)[0]
	return {"spec":spec,"choices":default_choices(spec)}

static func build_ability(build: Dictionary,id: String) -> Dictionary:
	var skill=HeroCatalog3D.ability(id).duplicate(true)
	if skill.is_empty() or build.is_empty():return skill
	if TREES[build.spec].hero in ["Samira","Rafaelton"]:return preload("res://Scripts/3D/FrontierAbilityText3D.gd").resolve(build,id,skill)
	if TREES[build.spec].hero=="Lulu":
		match id:
			"marks_aim":
				if has(build,"marks_mobile"):skill.description+=" Com 3 Mira, fica instantâneo e mantém 20% de crítico."
				if has(build,"marks_critical"):skill.description+=" Com 3 Mira, o crítico é garantido: 96 antes de reduções; mantém a conjuração."
			"marks_disengage":
				if has(build,"marks_evade"):skill.description="Recua até 2 m, preserva Mira e dá mais 1 carga, até 3, renovando seus 8 s. Andar normalmente ainda remove as cargas. Respeita obstáculos."
				if has(build,"marks_reload"):skill.cd=10;skill.description="Recua até 2 m e recupera 25 Foco, até 100. Remove Mira e respeita obstáculos."
			"marks_deadeye":
				if has(build,"marks_deadeye"):skill.description="60 de dano +10 por Mira consumida, até 90 antes de críticos. 20% de crítico; não herda o crítico garantido de Tiro Preciso. Andar interrompe a conjuração."
			"pack_mark":
				if has(build,"pack_frenzy"):skill.description+=" O intervalo básico do lobo passa de 1,1 para 0,85 s contra a presa marcada, antes da aceleração do R."
			"pack_bite":
				if has(build,"pack_sync"):skill.description+=" Com 5 Vínculos, essa mordida causa 25% mais dano."
			"pack_recall":
				if has(build,"pack_mend"):skill.description+=" Também cura 5 por Vínculo consumido, até 25."
			"pack_hunt":
				if has(build,"pack_hunt"):skill.description+=" Ao ativar, ganha 3 Vínculos, até 5, renova seus 8 s e conclui a recarga de Mordida Coordenada uma vez."
		return skill
	if TREES[build.spec].hero=="Charger":
		match id:
			"prot_throw":
				if has(build,"prot_chain"):skill.description="Ricocheteia em até 3 inimigos: 12 de dano no primeiro, 6 nos seguintes. Gera apenas 1 PS por lançamento."
				if has(build,"prot_focus"):skill.description="12 de dano e 1 PS. Se não houver outro inimigo a até 2 m do alvo, causa 18 e gera 2 PS."
			"prot_ground":
				if has(build,"prot_moving"):skill.mode="SELF";skill.description="Zona de 2 m que acompanha Charger por 6 s: 4 de dano por segundo e 15% de redução pessoal."
				if has(build,"prot_shelter"):skill.description+=" Aliados na zona recebem 10% menos dano; não acumula com Santuário."
			"prot_sanctuary":
				if has(build,"prot_sanctuary"):skill.description+=" Ao abrir, também concede 15 de escudo por 6 s aos aliados presentes."
			"venge_reckoning":
				if has(build,"venge_recover"):skill.description="Consome Revanche: 14 de dano +1 por ponto e cura de 75% da reserva consumida, se causar dano efetivo."
				if has(build,"venge_splash"):skill.description+=" Causa 30% do dano também aos outros inimigos a até 2 m; a autocura ocorre uma vez."
			"venge_judgement":
				if has(build,"venge_full"):skill.description="30 de dano em 2,5 m, provocação por 3 s e Revanche preenchida até o limite. Próximo Acerto em até 6 s: +50% de dano, sem ampliar a autocura."
			"holy_mend":
				if has(build,"holy_grace"):skill.description+=" A cada 3 curas efetivas desta skill, a próxima é instantânea por até 8 s; mantém a recarga."
				if has(build,"holy_mobile"):skill.description+=" Pode conjurar caminhando."
			"holy_beacon":
				if has(build,"holy_dual"):skill.description="Cura 8 e mantém até 2 Faróis por 15 s: cópias de 20%, bônus direto de 15%. Terceira marca substitui a mais antiga. Cópias nunca se encadeiam; cura inicial não gera PS nem cópias."
			"holy_pulse":
				if has(build,"holy_blessing"):skill.description+=" Também cura 4 por segundo por 4 s, sem PS nem cópias; reaplicar renova."
			"holy_dawn":
				if has(build,"holy_dawn"):skill.description+=" Renova seus Faróis para 15 s e cura mais 3 por segundo por 4 s, sem PS nem cópias."
		return skill
	if TREES[build.spec].hero!="Aurora":return skill
	match id:
		"aff_haunt":
			if has(build,"aff_relentless"):skill.cd=4
			if has(build,"aff_cruel"):skill.power=roundi(skill.power*1.25);skill.description+="\nTalento: +25% de dano direto."
		"aff_corruption","aff_agony":
			if has(build,"aff_deep"):skill.description+="\nTalento: +15% de dano periódico."
		"aff_epidemic":
			skill.dot_bonus=0.5 if has(build,"aff_epidemic_damage") else 0.3
			skill.description="Renova todos os seus DoTs ativos, preservando o estágio de Agonia. +%d%% de dano periódico por 8 s." % roundi(skill.dot_bonus*100)
			if has(build,"aff_whispers"):skill.description+="\nTicks reduzem a recarga de Assombrar em até 0,5 s por segundo."
		"dest_bolt":
			if has(build,"dest_quick"):skill.cast=0.6
			if has(build,"dest_bolt_damage"):skill.power=roundi(skill.power*1.15);skill.description+="\nTalento: +15% de dano."
		"dest_chaos":
			skill.full_ruin_multiplier=1.2 if has(build,"dest_chaos_damage") else 1.0
			if has(build,"dest_chaos_damage"):skill.description+="\nTalento: com 3 Ruínas, +20% de dano."
		"dest_veil":
			skill.duration=5 if has(build,"dest_long_veil") else 4
			skill.move_duration=5 if has(build,"dest_long_veil") else 3
			skill.description="24 de escudo por %d s. Permite conjurar Shadow Bolt e Esfera do Caos caminhando por %d s." % [skill.duration,skill.move_duration]
		"dest_cataclysm":
			if has(build,"dest_impact"):skill.power=roundi(skill.power*1.25);skill.description+="\nTalento: +25% de dano."
			if has(build,"dest_overflow"):skill.description+="\nA próxima Esfera em até 8 s preserva Ruína; mantém custo e recarga."
	return skill

static func ability(id: String) -> Dictionary:
	if not SKILLS.has(id):return {}
	var row: Array = SKILLS[id]
	var result = {}
	var keys = ["name","cd","mana","cast","mode","range","power","radius","duration","icon","animation","description"]
	for index in keys.size():result[keys[index]]=row[index]
	result.color = "b9e1ed"
	return result

static func title(build: Dictionary) -> String:
	return TREES[build.spec].name if not build.is_empty() else "Kit original"
