# Personagens, skins e talentos 3D

### Roupas alternativas da Aurora

Na seleção da Aurora, a linha **VISUAL** permite usar as setas ou abrir a lista:
**Original, Capuz Escarlate, Herdeira do Eclipse, Exploradora Arcana,
Bruxinha das Neves e Feiticeira do Crepúsculo**. A prévia 3D acompanha a escolha.
São cinco modelos completos com roupas, cajados e escudos próprios, mantendo
as animações de movimento e as magias de Aflição e Destruição.
As cinco roupas reutilizam a malha facial da Aurora original: olhos,
sobrancelhas, nariz, boca e textura mantêm a identidade da personagem.
O rosto recebe apenas escala uniforme para encaixe, preservando suas proporções;
cabelos, capuzes, diadema, óculos e laço acompanham cada roupa.

A preferência é salva por personagem no computador, em `user://hero_skins_3d.cfg`.
O seletor também aparece no lobby e entre rodadas. A aparência é sincronizada
com o aliado, inclusive ao entrar durante a luta ou reconectar; o servidor bloqueia
trocas durante o combate. Skins não alteram atributos, talentos, custo ou dano.
O menu mantém a prévia ao lado da ficha também em 800 × 600, sem rolagem.

As referências aprovadas, os modelos originais do Tripo, a proveniência e as
capturas de validação ficam em `Art3D/Source/AuroraSkins`; os modelos animados
do jogo ficam em `Art3D/Aurora/Skins`.

### Roupas alternativas da Lulu

Escolha **Luluzinha** no carrossel e use a linha **VISUAL** para alternar entre
**Original, Corsária das Marés, Ronin Escarlate, Valquíria Solar, Nômade das Dunas
e Sentinela Astral**. As cinco roupas mantêm cabeça, pescoço e corpo integrados dos modelos das artes
aprovadas, com arcos e aljavas próprios e texturas em 4K. O pescoço faz uma
transição suave entre os ossos do tronco e da cabeça, sem o recorte da montagem inicial.
As animações e os kits de **Precisão** e **Matilha**, incluindo as alternativas de R,
acompanham todas as skins. A escolha é salva por personagem e sincronizada com
o aliado, inclusive na entrada tardia e reconexão. Também é possível trocar no
lobby ou entre rodadas. As fontes ficam em `Art3D/Source/LuluSkins` e os modelos
jogáveis em `Art3D/Lulu/Skins`.

### Especializações e árvores de talentos 3D

Abra **Talentos** na seleção ou no lobby. Charger tem três especializações;
os demais personagens têm duas.
Cada especialização muda o kit das teclas **1 / 2 / 3 / R**, a passiva e, quando necessário,
vida, dano básico, alcance e geração de recurso. Depois, escolha um talento de
cada um dos três níveis: são **90 talentos**, com três escolhas simultâneas por
build. O último nível oferece um ultimate aprimorado ou uma habilidade substituta.
Na Aurora, as duas opções do último nível aprimoram o kit e mantêm o mesmo ultimate.
A árvore usa seis ícones conectados; borda dourada e marca de confirmação destacam
as escolhas. Pequenos símbolos distinguem cura, defesa, velocidade e ataques em área.
Nome, efeito e habilidade afetada aparecem em **tooltip**, ao passar o mouse ou
focar o ícone pelo teclado. Os botões de especialização também explicam sua mecânica
em tooltip. Use Tab/setas para navegar, Enter para escolher e Esc para fechar.
A prévia lateral das teclas **1 / 2 / 3 / R** acompanha as escolhas e permite consultar
descrição, custo, recarga e tempo de conjuração de cada habilidade.

**Aplicar** confirma a build. Trocas são gratuitas na seleção, no lobby e entre
rodadas; durante o combate ficam bloqueadas pelo servidor. As escolhas são mantidas
por personagem enquanto a sala está aberta, inclusive entre rodadas e reconexão
do mesmo cliente. O menu aplica a primeira especialização se você iniciar sem
editar os talentos. Não é preciso distribuir pontos extras para começar.

- **Aurora — Aflição ou Destruição.** Aflição usa **1 Assombrar, 2 Corrupção,
  3 Agonia e R Epidemia**. Os dois DoTs geram Tormento até 6, com limite de uma
  carga por segundo. Assombrar consome até 3 cargas e acelera os DoTs no alvo
  por 6 s. Corrupção não acumula camadas; Agonia cresce a cada 3 s e mantém seu
  estágio ao renovar. Epidemia renova apenas os DoTs da própria Aurora e concede
  +30% de dano periódico por 8 s. Talentos oferecem +15% de dano dos DoTs ou
  +25% no impacto de Assombrar; Transe com 10% de chance por tick ou recarga fixa
  de 4 s; e Epidemia com +50% de dano ou redução adicional de recarga.
  Transe guarda um Assombrar instantâneo por até 8 s, mantém o custo de 12 Mana
  e tem intervalo mínimo de 3 s entre ativações. Um proc recebido durante uma
  conjuração fica reservado para a próxima, sem apagar a barra atual.
  Destruição usa **1 Shadow Bolt, 2 Esfera do Caos, 3 Véu do Vazio e R Cataclismo
  Sombrio**. Apenas Shadow Bolt gera Ruína, até 3; Esfera consome as cargas e
  explode no alvo e ao redor. Véu concede escudo e permite conjurar Bolt/Esfera
  caminhando. Cataclismo causa dano em área e concede 3 Ruínas. Talentos aumentam
  dano, encurtam a conjuração, prolongam Véu ou fazem a primeira Esfera após o
  ultimate preservar Ruína, mantendo custo e recarga.
  As sugestões iniciais são **Maldições profundas / Transe / Sussurros** em
  Aflição e **Caos concentrado / Conjuração ágil / Impacto catastrófico** em
  Destruição; todas as seis opções de cada árvore estão disponíveis.
- **Sir Gura — Berserker ou Guardião.** Berserker usa Executar, Cutilada Giratória,
  Enfurecer e Tempestade; troca segurança por ataques mais rápidos e fortes. Pode
  trocar a Tempestade por Salto Devastador. Guardião tem 195 PV, mitigação,
  ameaça triplicada, Provocar e Bloquear. Absorções geram Bloqueios para a Pancada
  de Escudo; talentos permitem interceptar dano de aliados ou criar uma Muralha.
- **Charger — Bastião Solar, Vingança ou Arauto da Luz.** Os três começam com
  2 de Poder Sagrado, até 5, sem regeneração passiva. Bastião usa Escudo do
  Vingador, Consagração, Égide e Santuário Solar. Consagração pode acompanhar o
  tank ou proteger aliados na zona fixa; reduções desse kit usam o maior valor,
  sem acumular. Veredito substitui o R coletivo por dano convertido em escudo.
  Vingança acumula **Revanche**, a partir de vida perdida e absorção do próprio
  escudo, para Acerto de Contas causar dano e autocura. Seu R enche a reserva ou
  vira Dívida Sagrada, uma detonação de 6 s. Ambos os tanks ganham 1 PS a cada
  3 básicos válidos. Arauto usa Luz Restauradora, Farol de Esperança, Palavra de
  Glória e Aurora Milagrosa. Apenas Luz efetiva gera PS; Faróis duram 15 s,
  podem marcar até dois aliados e nunca criam ciclos de cópias. Talentos oferecem
  Graça instantânea ou conjuração em movimento, cura periódica ou Farol duplo,
  e um R aprimorado ou Comunhão canalizada. Aurora Milagrosa dissipa um DoT
  hostil elegível; marcas de mecânicas da arena permanecem. As seis skins
  oferecem as animações dos três kits. Capturas e validação ficam em
  `Art3D/Source/ChargerKits`.
- **Tiagolas — Duelista ou Hemorragia.** Duelista alterna as duas armas, acumula
  Cadência e a gasta em dano direto. Rajada acelera os básicos; Execução aplica
  quatro golpes que respeitam alcance e sobrevivência do alvo. Hemorragia usa
  Dilacerar, Passo Cortante e Sangria para manter sangramentos próprios, com
  camadas visíveis acima do HP. Pode consumir o dano restante ou manter uma Dança
  Carmesim que aplica sangramentos em área.
- **Luluzinha — Precisão ou Matilha.** Precisão ganha até 3 Mira com básicos
  acertados parada, por 8 s; andar remove as cargas. Tiro Preciso causa 24 +8
  por Mira e escolhe entre ficar instantâneo ou garantir crítico com 3 cargas.
  Os tiros diretos têm 20% de crítico; Chuva de Aço não crita. Recuar é gratuito,
  preservando Mira ou recuperando 25 Foco conforme o talento. O R é Disparo
  Fatal, que pode consumir Mira, ou Chuva de Aço. Matilha tem um lobo permanente
  cujas mordidas geram até 5 Vínculos, no máximo um por segundo. A Mordida
  Coordenada espera o lobo alcançar a presa antes de gastar as cargas em dano;
  Reunir as converte em escudo e, com talento, cura. Caçada acelera a dupla em
  30% ou é substituída pelo Bote em até três alvos. O lobo contorna obstáculos;
  marcas, comandos, timers e animações acompanham o estado do servidor. Os doze
  talentos, capturas e validação estão em `Art3D/Source/LuluKits`.
- **Gandalfalo — Gelo ou Trovão.** Gelo preserva o ciclo de Resfriamento, críticos
  e Cristais; talentos criam fragmentação, armazenamento de cristais e Ruptura
  Glacial como alternativa à Nevasca. Trovão troca o recurso secundário por Carga:
  Relâmpago gera, Corrente Elétrica consome e ricocheteia, Salto Voltaico reposiciona
  e Tempestade aplica pulsos elétricos. Pode trocar a tempestade por Julgamento,
  uma descarga única fortalecida por Carga.
- **Téo — Artilharia ou Mecânico.** Artilharia gera Calor com tiros, consome-o em
  granadas ou foguetes e usa Resfriar para gerar Pressão ou proteção. Mecânico
  instala uma torreta independente, posiciona Baliza, prolonga dispositivos com
  Reparar e usa Sobrecarga ou um Drone móvel. Trocar a torreta remove a anterior.

Os tanks controlam **ameaça e provocação**: causar dano atrai inimigos, curar gera
ameaça e provocar força o foco temporariamente. Isso vale para Jefferson e os
Gladiadores. Uma provocação não muda uma área ou faixa já avisada pelo boss.
Escudos pessoais e proteção de aliados mantêm seus comportamentos próprios.

DoTs, sangramentos, cargas, pets, dispositivos, perfis de vida e escolhas de
talento são confirmados pelo servidor e reconstruídos nos snapshots. Morte,
troca de build e fim da rodada limpam os efeitos pendentes. O lobo tem modelo
PBR e rig quadrúpede; torreta e drone têm apresentação 3D própria. Os clipes
dos novos kits reaproveitam os movimentos do personagem por meio de aliases
locais, sem alterar os arquivos dos modelos aprovados.

![Árvore da Matilha no Godot](Art3D/Source/Specializations/Previews/pack.png)

![Tooltip de talento na árvore](Art3D/Source/Specializations/Previews/pack-tooltip.png)

Fontes e prompts dos ícones ficam em `Art3D/Source/Specializations`; o original
Tripo, a malha decodificada e o Blender do lobo ficam em `Art3D/Source/PackWolf`.
