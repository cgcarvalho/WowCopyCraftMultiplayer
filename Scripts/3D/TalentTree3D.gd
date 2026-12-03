class_name TalentTree3D
extends RefCounted

# A specialization changes the whole loadout. Three independent pairs then
# change its mechanics; no numerical client stats are accepted over the network.
const TREES = {
	"affliction": {"hero":"Aurora", "name":"Aflição", "role":"Dano periódico", "mechanic":"Mantenha Corrupção e Agonia. Ticks geram Tormento; o ultimate espalha ou consome suas maldições.", "skills":["aff_corruption","aff_agony","aff_drain","aff_epidemic"], "alternate":"aff_reap", "stats":{"hp":105,"damage":5,"regen":4}, "nodes":[
		[["aff_stack","Maldição profunda","Reaplicar Corrupção acumula até 3 camadas, renovando a duração."],["aff_spread","Contágio fatal","Inimigos derrotados espalham seus DoTs para até 2 inimigos próximos."]],
		[["aff_siphon","Sede compartilhada","Drenar também cura o aliado mais ferido a até 3 m."],["aff_quicken","Vozes das sombras","A cada 4 ticks, seu próximo Drenar se torna instantâneo."]],
		[["aff_epidemic","Epidemia","Tormento aumenta a duração dos DoTs espalhados por Epidemia."],["aff_reap","Colheita de almas","Troca Epidemia por Colheita: consome seus DoTs e causa o dano restante imediatamente."]]]},
	"destruction": {"hero":"Aurora", "name":"Destruição", "role":"Dano direto", "mechanic":"Acertos diretos acumulam Ruína. Com 3 cargas, o próximo Shadow Bolt é instantâneo e consome Ruína para explodir.", "skills":["dest_bolt","dest_wave","dest_pact","dest_cataclysm"], "alternate":"dest_rift", "stats":{"hp":95,"damage":7,"regen":4}, "nodes":[
		[["dest_cleave","Eco sombrio","Shadow Bolt fortalecido atinge mais 1 inimigo próximo."],["dest_mobile","Conjuração em movimento","Você pode conjurar Shadow Bolt enquanto se move."]],
		[["dest_pact","Pacto protetor","Pacto também concede um escudo pessoal de 18 por 5 s."],["dest_ruin","Ruína persistente","O Shadow Bolt fortalecido preserva 1 carga de Ruína."]],
		[["dest_meteor","Impacto catastrófico","Cataclismo detona Ruína para acrescentar 10 de dano por carga."],["dest_rift","Fenda do vazio","Troca Cataclismo por Fenda: três explosões sucessivas na área escolhida."]]]},
	"berserker": {"hero":"SirGura", "name":"Berserker", "role":"Dano corpo a corpo", "mechanic":"Gere Raiva com básicos. Enfurecer acelera seus ataques, mas aumenta o dano recebido. Execute alvos feridos.", "skills":["fury_execute","fury_cleave","fury_rage","fury_storm"], "alternate":"fury_slam", "stats":{"hp":140,"damage":11,"interval":0.9}, "nodes":[
		[["fury_execute","Carrasco","Executar devolve 15 Raiva ao acertar um alvo abaixo de 35% de vida."],["fury_sweep","Golpe abrangente","Executar também atinge 1 inimigo próximo por metade do dano."]],
		[["fury_chain","Frenesi crescente","Cada básico durante Enfurecer prolonga o efeito em 0,3 s, até 9 s."],["fury_recovery","Fôlego sangrento","Básicos durante Enfurecer recuperam 2 de vida."]],
		[["fury_storm","Tempestade móvel","Tempestade acompanha você e devolve 5 Raiva por pulso que acerta."],["fury_slam","Salto devastador","Troca Tempestade por Salto: avanço até a área escolhida e impacto em área."]]]},
	"guardian": {"hero":"SirGura", "name":"Guardião", "role":"Tank físico", "mechanic":"Recebe 20% menos dano e gera ameaça triplicada. Absorções geram Bloqueios para fortalecer a Pancada de Escudo.", "skills":["guard_bash","guard_taunt","guard_block","guard_last"], "alternate":"guard_wall", "stats":{"hp":195,"damage":6,"interval":1.0,"start":25}, "nodes":[
		[["guard_sweep","Escudada ampla","Pancada de Escudo atinge os inimigos a até 1,4 m do alvo."],["guard_recover","Retomada defensiva","Cada Bloqueio consumido pela Pancada recupera 4 de vida."]],
		[["guard_challenge","Desafio coletivo","Provocar afeta também inimigos a até 2 m do alvo."],["guard_intercept","Interposição","Durante Bloquear, absorve 25% do dano de aliados a até 2,5 m."]],
		[["guard_last","Última linha","Último Bastião também concede 20 de escudo aos aliados próximos."],["guard_wall","Muralha de aço","Troca Último Bastião por Muralha: cria uma zona de proteção para o grupo."]]]},
	"protection": {"hero":"Charger", "name":"Proteção", "role":"Tank sagrado", "mechanic":"Escudo do Vingador gera Poder Sagrado e ameaça. Consagração controla grupos; escudos e provocação protegem os aliados.", "skills":["prot_throw","prot_ground","prot_aegis","prot_sanctuary"], "alternate":"prot_verdict", "stats":{"hp":180,"damage":7,"start":3}, "nodes":[
		[["prot_chain","Escudo ricocheteante","Escudo do Vingador ricocheteia em até 3 inimigos."],["prot_focus","Vingança concentrada","Contra um único alvo, Escudo do Vingador gera 2 de Poder Sagrado."]],
		[["prot_resolve","Resolução","A primeira absorção da Égide gera 1 de Poder Sagrado."],["prot_share","Égide compartilhada","Égide também protege aliados a até 2,5 m por 12."]],
		[["prot_sanctuary","Santuário do grupo","Santuário protege aliados próximos e provoca todos os inimigos ao redor."],["prot_verdict","Veredito do guardião","Troca Santuário por Veredito: golpe sagrado que converte dano causado em escudo pessoal."]]]},
	"holy": {"hero":"Charger", "name":"Luz", "role":"Healer", "mechanic":"Luz Restauradora gera Poder Sagrado sem custo. Gaste com curas em área; o Farol replica parte das curas em seu aliado marcado.", "skills":["holy_mend","holy_beacon","holy_pulse","holy_dawn"], "alternate":"holy_communion", "stats":{"hp":110,"damage":4,"reach":6.5,"interval":1.3,"start":2}, "nodes":[
		[["holy_mobile","Prece em marcha","Você pode conjurar Luz Restauradora em movimento."],["holy_grace","Graça acumulada","A cada 3 curas efetivas, a próxima Luz Restauradora é instantânea."]],
		[["holy_shield","Luz preventiva","Pulsar concede 8 de escudo aos aliados curados."],["holy_beacon","Farol duradouro","Renovar Farol no mesmo alvo também cura 10 de vida."]],
		[["holy_dawn","Amanhecer duradouro","Aurora Sagrada também cura 3 por segundo durante 4 s."],["holy_communion","Comunhão","Troca Aurora Sagrada por Comunhão: canaliza curas em todo o grupo por 4 s; movimento cancela."]]]},
	"duelist": {"hero":"Tiagolas", "name":"Duelista", "role":"Dano direto", "mechanic":"Básicos alternam as duas armas e geram Cadência. Consuma as cargas em Corte Cruzado e abra uma janela de ataques com Rajada.", "skills":["duel_cross","duel_step","duel_flurry","duel_execution"], "alternate":"duel_blades", "stats":{"hp":135,"damage":6,"start":20}, "nodes":[
		[["duel_refund","Ritmo perfeito","Corte Cruzado com 3 Cadências preserva 1 carga."],["duel_cleave","Lâminas cruzadas","Corte Cruzado também causa metade do dano a inimigos próximos."]],
		[["duel_rush","Passo ofensivo","Passo de Aço libera um ataque básico imediato ao atingir o alvo."],["duel_parry","Passo defensivo","Passo de Aço concede 12 de escudo por 3 s ao atingir o alvo."]],
		[["duel_execution","Execução precisa","O último golpe da Execução causa o dobro contra alvos abaixo de 35% de vida."],["duel_blades","Dança de aço","Troca Execução por Dança de Aço: oito golpes em área acompanhando você."]]]},
	"blood": {"hero":"Tiagolas", "name":"Hemorragia", "role":"Sangramentos", "mechanic":"Dilacerar acumula sangramento até 3 vezes. A segunda arma prolonga seus sangramentos; escolha entre mantê-los ou consumi-los.", "skills":["blood_rend","blood_step","blood_leech","blood_hemorrhage"], "alternate":"blood_dance", "stats":{"hp":145,"damage":4,"start":20}, "nodes":[
		[["blood_stack","Feridas profundas","Dilacerar acumula até 4 sangramentos."],["blood_spread","Rastro de sangue","Inimigos derrotados espalham seu sangramento para até 2 inimigos próximos."]],
		[["blood_heal","Sangue vital","Sangria também cura o aliado mais ferido a até 3 m."],["blood_hunt","Caçada persistente","Passo Cortante renova seus sangramentos no alvo atingido."]],
		[["blood_burst","Hemorragia interna","Hemorragia consome os sangramentos e recupera 15 Fúria se o alvo sobreviver."],["blood_dance","Dança carmesim","Troca Hemorragia por Dança Carmesim: aplica e renova sangramentos em área por 4 s."]]]},
	"precision": {"hero":"Lulu", "name":"Precisão", "role":"Tiros e posicionamento", "mechanic":"Parada, seus básicos geram Mira até 3. Tiro Preciso consome Mira para causar dano adicional; use Recuar para criar distância.", "skills":["marks_aim","marks_pierce","marks_disengage","marks_deadeye"], "alternate":"marks_rain", "stats":{"hp":100,"damage":8,"regen":8}, "nodes":[
		[["marks_mobile","Disparo preparado","Com 3 de Mira, Tiro Preciso é instantâneo."],["marks_pierce","Perfuração","Tiro Preciso fortalecido atinge mais 1 inimigo atrás do alvo."]],
		[["marks_evade","Recuo calculado","Recuar preserva sua Mira e concede 1 carga."],["marks_reload","Recarga tática","Recuar recupera 20 de Foco."]],
		[["marks_deadeye","Olho de águia","Tiro Mortal devolve metade da recarga se derrotar o alvo."],["marks_rain","Chuva de aço","Troca Tiro Mortal por Chuva de Aço: ataques sucessivos na área escolhida."]]]},
	"pack": {"hero":"Lulu", "name":"Matilha", "role":"Companheiro e comandos", "mechanic":"Seu lobo acompanha e ataca seu alvo. Ataques coordenados geram Vínculo; comandos gastam essas cargas para fortalecer a dupla.", "skills":["pack_mark","pack_bite","pack_recall","pack_hunt"], "alternate":"pack_pounce", "stats":{"hp":110,"damage":5,"regen":8}, "nodes":[
		[["pack_frenzy","Predador marcado","O lobo ataca mais rápido o alvo da Marca da Caça."],["pack_guard","Companheiro guardião","Próximo de você, o lobo concede 10% de redução de dano."]],
		[["pack_mend","Vínculo restaurador","Reunir cura você em 5 por carga de Vínculo consumida."],["pack_flank","Ataque pelos flancos","Mordida causa dano adicional se o lobo estiver a mais de 2 m de você."]],
		[["pack_hunt","Caçada conjunta","Durante Caçada, seus básicos também geram Vínculo."],["pack_pounce","Bote da matilha","Troca Caçada por Bote: o lobo salta entre até 3 inimigos marcando todos."]]]},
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
	"aff_corruption":["Corrupção",2,8,0,"ENEMY",650,2,0,12,"Aurora:1","corruption","Aplica dano por segundo. Reaplicar renova suas próprias marcas."],
	"aff_agony":["Agonia",4,12,0,"ENEMY",650,2,0,12,"Aurora:2","curse_of_death","Maldição que cresce em dano a cada 3 ticks, até 5 por tick."],
	"aff_drain":["Drenar Sombras",5,8,0.8,"ENEMY",650,14,0,0,"Aurora:0","shadow_bolt","Causa 14 de dano e recupera 8 de vida ao acertar."],
	"aff_epidemic":["Epidemia",35,30,1,"ENEMY",650,0,230,0,"Aurora:3","soul_reap","Acelera seus DoTs por 4 s e os espalha para inimigos próximos. Consome Tormento."],
	"aff_reap":["Colheita de Almas",35,30,1,"ENEMY",650,0,0,0,"Aurora:3","soul_reap","Consome os DoTs próprios no alvo e aplica todo o dano restante de uma vez."],
	"dest_bolt":["Shadow Bolt",2,10,0.7,"ENEMY",650,20,0,0,"Aurora:0","shadow_bolt","20 de dano direto. Com 3 Ruínas, é instantâneo e causa mais 15."],
	"dest_wave":["Onda do Caos",7,15,0,"ENEMY",650,16,150,0,"Aurora:3","soul_reap","Explosão de dano direto em torno do alvo. Gera Ruína por lançamento que acerta."],
	"dest_pact":["Pacto Sombrio",16,0,0,"SELF",0,25,0,0,"Aurora:2","curse_of_death","Sacrifica até 10 de vida, sem matar você, e recupera 25 Mana."],
	"dest_cataclysm":["Cataclismo Sombrio",35,35,1.4,"GROUND",650,60,200,0,"Aurora:3","soul_reap","Uma grande explosão de 60 de dano na área escolhida."],
	"dest_rift":["Fenda do Vazio",35,35,1.1,"GROUND",650,23,200,3,"Aurora:3","soul_reap","Três explosões de 23 de dano na área escolhida."],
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
	"prot_throw":["Escudo do Vingador",5,0,0,"ENEMY",650,14,180,0,"Guardian:0","judgement","14 de dano sagrado. Gera 1 Poder Sagrado e muita ameaça."],
	"prot_ground":["Consagração",12,1,0,"GROUND",450,4,200,6,"Charger:2","consecration","Seis pulsos de dano e ameaça na área escolhida."],
	"prot_aegis":["Égide Sagrada",12,2,0,"SELF",0,32,0,5,"Charger:3","divine_dawn","Concede 32 de escudo pessoal por 5 s."],
	"prot_sanctuary":["Santuário",40,4,0,"SELF",0,30,300,6,"Charger:3","divine_dawn","Escudo pessoal e redução de dano por 6 s; provoca inimigos próximos."],
	"prot_verdict":["Veredito do Guardião",35,4,0,"ENEMY",650,36,0,5,"Charger:1","judgement","36 de dano; converte o dano efetivo em escudo pessoal por 5 s e provoca."],
	"holy_mend":["Luz Restauradora",0.8,0,0.8,"ALLY",650,16,0,0,"Charger:0","holy_light","Cura 16 de vida e gera 1 Poder Sagrado ao curar vida perdida."],
	"holy_beacon":["Farol de Luz",5,0,0,"ALLY",650,0,0,10,"Charger:2","holy_light","Marca um aliado por 10 s. Replica nele 35% das curas realizadas em outros alvos."],
	"holy_pulse":["Pulsar Sagrado",7,2,0,"SELF",0,16,300,0,"Charger:3","divine_dawn","Cura você e aliados a até 3 m por 16."],
	"holy_dawn":["Aurora Sagrada",40,5,1.2,"SELF",0,45,400,0,"Charger:3","divine_dawn","Cura você e aliados a até 4 m por 45."],
	"holy_communion":["Comunhão",35,4,0,"SELF",0,12,400,4,"Charger:0","holy_light","Canaliza quatro pulsos de cura no grupo. Movimento cancela os pulsos restantes."],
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
	"marks_aim":["Tiro Preciso",4,20,1,"ENEMY",750,26,0,0,"Lulu:0","aimed_shot","26 de dano +7 por Mira consumida. Parada, básicos geram Mira até 3."],
	"marks_pierce":["Flecha Perfurante",8,20,0,"ENEMY",750,20,200,0,"Lulu:2","multishot","20 de dano em até 2 inimigos alinhados com o alvo."],
	"marks_disengage":["Recuar",12,10,0,"SELF",0,0,0,0,"Lulu:1","poison_arrow","Recua até 2 m sem atravessar obstáculos. Movimento remove Mira salvo talento."],
	"marks_deadeye":["Tiro Mortal",35,40,1.3,"ENEMY",800,62,0,0,"Lulu:0","aimed_shot","62 de dano direto em um alvo distante."],
	"marks_rain":["Chuva de Aço",35,40,1,"GROUND",750,12,200,6,"Lulu:3","arrow_rain","Seis salvas de 12 de dano na área escolhida."],
	"pack_mark":["Marca da Caça",5,10,0,"ENEMY",700,8,0,8,"Pack:0","poison_arrow","8 de dano e marca o alvo por 8 s, direcionando seu lobo até ele."],
	"pack_bite":["Mordida Coordenada",6,15,0,"ENEMY",700,14,0,0,"Pack:1","multishot","Comanda uma mordida quando o lobo está perto do alvo; consome Vínculo para causar mais dano."],
	"pack_recall":["Reunir",10,0,0,"SELF",0,0,0,3,"Pack:2","poison_arrow","Chama o lobo de volta por 3 s e consome Vínculo para proteger você."],
	"pack_hunt":["Caçada Conjunta",35,35,0,"SELF",0,0,0,8,"Pack:3","arrow_rain","Por 8 s, você e o lobo atacam mais rápido; o lobo também causa mais dano."],
	"pack_pounce":["Bote da Matilha",30,35,0,"ENEMY",700,22,200,0,"Pack:1","multishot","O lobo avança e morde até 3 inimigos próximos. Marca todos os atingidos."],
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
	if build.choices[2]==1:result[3]=TREES[build.spec].alternate
	return result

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
