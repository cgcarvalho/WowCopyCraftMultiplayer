# World of Copycraft Multiplayer

Protótipo multiplayer validado com Godot 4.7.1 (GDScript / Forward Plus).

O combate 3D usa **Effekseer 1.80.5.1**, com **42 composições originais** em três
níveis gráficos: preparação, projéteis, impactos, DoTs, escudos e áreas de perigo.
Os efeitos têm silhuetas maiores, rastros contínuos, cristais facetados e luzes
breves nos impactos fortes, com limites por nível gráfico.
Veja [os efeitos e como editá-los](docs/effekseer.md).

## Novos modos 3D e grupo de quatro

Escolha **Encontro avulso**, **Expedição cooperativa** ou **Campo de treinamento**
na seleção 3D. A sala aceita até quatro jogadores por IP, com painel do grupo,
marcações no chão e resgate de aliados. O percurso da expedição passa por Ruínas,
Forja, um evento no Jardim e o Almirante no Porto, com bênçãos entre os trechos.

O combate oferece fila curta de conjuração, indicador da especialização e procs
em destaque. Esc reúne as opções da partida. Builds nomeadas podem ser salvas
por personagem, e o relatório mostra a contribuição de cada integrante.
As arenas recebem paisagens ao fundo; personagens têm acabamento e sombras
de contato consistentes. Veja [controles, bosses e regras](docs/gameplay-evolution-3d.md).

## Protótipo 3D — sete heróis e seis arenas

Os sete heróis têm materiais PBR, ataques próprios e **15 especializações**, com
**73 habilidades e variações de ultimate**. Aurora voltou ao modelo original de chapéu lilás, cabelo castanho
e escudo com coração, mantendo a altura menor de 1,18 m e as animações atuais.
Sir Gura é careca; Téo tem um modelo humano completo com seus equipamentos.
As fontes da Aurora ativa ficam em `Art3D/Source/RestoredAurora`; as referências,
malhas e fontes Blender da arte unificada ficam em `Art3D/Source/Unified`.
Gandalfalo usa a opção 5 aprovada, Sábio Errante: chapéu pontudo, óculos, barba
grisalha, roupas azul-petróleo e cajado de cristal. Suas fontes ficam em
`Art3D/Source/Gandalfalo`.

![Elenco 3D atual no Godot](Art3D/Source/Gandalfalo/roster-preview.png)

Na branch `feat/godot-3d`, execute o projeto e escolha **Jogar protótipo 3D • 7 heróis**
no menu inicial. Também é possível abrir `Scenes/3D/Arena3D.tscn` e executar com F6.
Escolha **Jogar solo**, **Criar sala para quatro** ou **Entrar na sala**. Para testar
duas instâncias na mesma máquina, use `127.0.0.1`; em LAN, use o IP do anfitrião.
O protótipo 3D usa **ENet/UDP 8083**, com até **quatro jogadores**, incluindo o anfitrião.
O botão **Começar combate** pertence ao anfitrião. Entrada durante a luta e reconexão
recebem o estado atual, sem reiniciar a vida do boss.

Escolha **Tiagolas, Aurora, Sir Gura, Charger, Luluzinha, Téo ou Gandalfalo** pelas setas do
carrossel. O personagem aparece em 3D ao lado da ficha. O lobby também permite
trocar a classe antes da luta; durante o combate, o servidor bloqueia a troca.
Cada jogador pode escolher uma classe diferente ou repetir a classe do aliado.

O movimento responde em cada passo de física, com giro suave do modelo e uma
inclinação discreta do tronco nas curvas. As passadas continuam durante os ataques.
A roda do mouse aproxima e afasta a câmera suavemente; ela antecipa um pouco a
direção da corrida e abre a visibilidade quando o cenário encobre o personagem.
**Tremor da câmera**, no canto superior direito durante a partida, permite desligar
os pequenos tremores dos impactos fortes. A preferência é salva neste computador.

Os sete personagens e todas as skins usam controles separados de pescoço,
clavículas, torção dos braços/pulsos e palmas. Aurora e Lulu têm movimento sutil
nas mechas do cabelo. O braço esquerdo e a ligação da espada do Tiagolas foram
corrigidos para reduzir deformações nos golpes.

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

Escolha também uma das **seis arenas 3D** no menu. O anfitrião pode trocar a arena
no lobby ou na tela de resultado; durante a luta, a escolha fica bloqueada.
Entrada tardia e reconexão recebem o cenário, as ondas e os perigos atuais.
Use **E** a até 2 m de um objeto disponível para interagir:

- **Ruínas Arcanas:** ao chegar a 50% de vida, Jefferson ativa uma proteção.
  Desative os dois condutores para voltar a causar dano ao boss.
- **Forja de Cobre:** grelhas avisam antes de liberar vapor. Cada válvula remove
  o vapor do seu lado e impede novas emissões desse lado por oito segundos.
- **Jardim da Lua:** setores de espinhos aplicam dano e uma maldição de seis
  segundos. As Flores da Lua removem a maldição do usuário e curam oito PV;
  cada flor tem recarga compartilhada de 12 segundos.
- **Santuário Glacial:** faixas de cristais alternam entre três corredores.
  Saia do aviso antes do feixe; o gelo mantém o movimento preciso, sem deslizar.
- **Coliseu das Lâminas:** derrote duas ondas de Gladiadores de Bronze antes de
  enfrentar Jefferson. São um e dois gladiadores no solo, ou dois e três em dupla.
  Há dois segundos de intervalo e 15 PV de recuperação ao terminar cada onda.
  O contador de interrupção propõe interromper um Cataclismo durante o duelo.
- **Porto da Tempestade:** descargas marcam uma posição antes de atingir o chão.
  Ative um para-raios para aterrar uma descarga já avisada ou a próxima;
  cada para-raios tem dez segundos de recarga.

![Porto da Tempestade no Godot](Art3D/Source/Arenas/Previews/dock.png)

- **Aurora:** Mana, Shadow Bolt, Corruption, Curse of Death e Soul Reap. As duas
  maldições causam dano ao longo do tempo e fortalecem Soul Reap. Dot Master tem
  5% de chance por tick de liberar um Shadow Bolt instantâneo, inclusive em recarga.
- **Sir Gura:** Raiva, Charge, Cleave, Second Wind e Bladestorm. Básicos geram
  12 Raiva e Ímpeto (até cinco acúmulos de +3% de dano, duração 4 s). Second Wind
  cura e protege; Bladestorm acompanha o guerreiro por seis pulsos.
- **Charger:** Poder sagrado (máximo 5), Holy Light, Judgement, Consecration e
  Divine Dawn. Básicos e Judgement geram recurso. Clique em um aliado para curá-lo;
  sem aliado selecionado, Holy Light cura Charger; Alt força autocura. Sua aura de
  2,2 m aumenta a cura recebida em 15% e reduz o dano em 5% para aliados próximos.
- **Luluzinha:** Foco com regeneração de 8/s, Aimed Shot, Poison Arrow, Multi-Shot
  e Arrow Rain. Um segundo parada ativa +15% de dano; mover remove o bônus.
  Poison Arrow renova o veneno do mesmo arqueiro; Multi-Shot atinge até três alvos.
- **Téo:** Pressão (começa com 20), Tiro de Rebite, Baliza de Campo, Estouro de
  Válvula e Sobrecarga. Três básicos em inimigos dentro da sua Baliza ativam Circuito
  Fechado. Estouro causa dano ampliado dentro dela; Sobrecarga requer uma Baliza
  próxima e aplica quatro pulsos. Seu modelo inclui cabelo cacheado, óculos,
  avental com ferramentas, tanques de cobre, arma de rebites e Baliza.
- **Gandalfalo:** mago de gelo com 110 PV, 100 Mana e regeneração de 4/s.
  **Zero Absoluto** dá 20% de crítico base; críticos causam o dobro, recuperam
  3 Mana e geram um Cristal de Gelo (máximo 3, duram 10 s). Lança de Gelo e
  Nevasca aplicam **Resfriamento** por 8 s: +10 pontos de chance de crítico por
  acúmulo, até três. Cada mago mantém seus próprios cristais e marcas.
  - **1 — Lança de Gelo:** 18 de dano, 10 Mana, 0,9 s de conjuração, recarga 2 s;
    alcance 6,5 m. A marca entra depois do impacto e beneficia os próximos golpes.
  - **2 — Estilhaçar:** instantâneo, 15 Mana, recarga 7 s; 22 de dano +8 por cristal
    consumido. Com dois ou três cristais, garante um crítico (76 ou 92 de dano).
    O próprio crítico já gera o próximo cristal.
  - **3 — Armadura Glacial:** 20 Mana, recarga 18 s; escudo pessoal de 24 por 5 s
    e +25 pontos de crítico por 6 s. Com três marcas, chega a 75% de crítico.
    O escudo pessoal tem duração independente da proteção de aliados.
  - **R — Nevasca:** 35 Mana, 1,2 s de conjuração, recarga 40 s; área de raio
    2,2 m durante 6 s, com seis pulsos de 8 de dano. Cada alvo atingido pode gerar
    um crítico e seus recursos. Sair da área evita os pulsos seguintes.
  Prepare o alvo com Lança de Gelo, use Armadura para abrir uma janela de críticos
  e guarde Estilhaçar para dois ou três cristais. Nevasca acelera essa sequência
  contra grupos. Cristais orbitam o personagem e críticos mostram números azuis
  maiores com `!`; o HUD informa a chance contra o alvo selecionado.

Habilidades de chão (**Arrow Rain, Baliza, Estouro, Nevasca**): pressione a tecla ou botão,
mire e confirme com clique esquerdo; Esc ou botão direito cancela sem gasto.
Mover durante uma conjuração cancela o lançamento antes de consumir recurso e
recarga. O HUD apresenta barras de vida e escudo, recurso, passiva, alvo aliado,
conjuração e DoTs próprios. As barras acima dos personagens mantêm tamanho legível
ao mudar o zoom, acompanham a altura de cada modelo e se afastam para não se
sobrepor. Você, aliados e inimigos têm identificação própria; a borda dourada marca
o alvo selecionado e a proteção azul é mostrada separadamente da vida.
Os **DoTs aparecem acima do HP**, com ícone e tempo restante: Corruption, Curse
of Death, Poison Arrow e Maldição da Lua. Nos últimos três segundos, a contagem
mostra décimos e recebe destaque. Efeitos iguais de jogadores diferentes mantêm
timers separados, identificados por **EU** e **AL** quando necessário. Renovação,
expiração e purificação são refletidas no alvo e no HUD.

A **cast bar aparece abaixo do recurso e da passiva**, em um painel escuro com
detalhes dourados. Ela mostra o ícone atual da skill, nome, preenchimento na cor
da classe e segundos restantes. As habilidades com cast time usam seus
tempos reais; habilidades instantâneas e o proc de Shadow Bolt não exibem a barra.
Conclusão, movimento, morte, fim da rodada e desconexão removem o indicador.
No multiplayer, o progresso acompanha o estado confirmado pelo servidor.

**Shadow Bolt** começa como uma esfera de fogo roxo escuro e se transforma em uma
caveira entre 24% e 58% do trajeto. A caveira mantém o rosto voltado para a câmera,
deixa um rastro de chamas e se dissolve em uma onda violeta ao atingir o alvo.
O efeito acompanha alvos em movimento e mantém o dano e o tempo de viagem da skill.
A caveira tem órbitas profundas, presas, mandíbula aberta e uma fissura no crânio;
o rastro e o impacto usam violeta profundo, com brilho contido.

A barra de ações usa **44 artes de skills padronizadas**, compartilhadas entre variantes, mais símbolos
próprios para ataque e interrupção. Os atalhos ficam sobre a imagem; nome e custo
aparecem abaixo. A recarga tem máscara radial e contagem, com décimos nos últimos
três segundos. Falta de recurso e requisitos como a Baliza aparecem no botão.
O proc de Dot Master libera visualmente Shadow Bolt durante sua recarga, mantendo
o custo de Mana. Os seis botões cabem em uma linha, inclusive em 800 × 600.

- **WASD:** movimento no plano XZ; **roda do mouse:** zoom da câmera elevada.
- **Clique esquerdo:** selecionar inimigo ou aliado; **Tab:** selecionar um inimigo vivo.
  **Botão direito** ou **Ataque:** ligar/desligar os básicos, respeitando o alcance
  e o intervalo da classe. As quatro habilidades abaixo são as de **Tiagolas**.
- **1 — Corte Cruzado:** 18 + 4 por Cadência consumida; gera 10 Fúria; recarga 6 s.
- **2 — Passo de Aço:** investida até 3,6 m, respeitando pilares; 10 dano e 10 Fúria
  apenas ao alcançar; recarga 10 s.
- **3 — Guarda de Lâminas:** custa 30 Fúria; 24 escudo por 3 s; primeira absorção
  gera 12 Fúria e um contra-ataque de 8 dano a até 1,8 m; recarga 16 s.
- **R — Dança das Lâminas:** custa 65 Fúria; oito pulsos de 6 dano em 4 s a até 1,5 m,
  acompanhando o personagem; recarga 60 s.
- Cada acerto básico gera 5 Fúria; a segunda espada soma uma Cadência (máximo 3,
  duração 4 s). **F** interrompe o Cataclismo a até 2 m para os guerreiros ou 6,5 m
  para as demais classes, com recarga de 16 s.

O servidor simula movimento, colisões, danos, recursos e recargas. O cliente envia
intenção de movimento e pedidos de habilidade. Snapshots a 20 Hz sincronizam
vida, posição, animação, escudo, Cadência, recursos, boss, arena e rodada; comandos de
rodadas antigas e vetores inválidos são recusados. Morte e fim da luta cancelam
golpes pendentes e habilidades contínuas. O resultado permite reiniciar a rodada.

Este recorte contém sete heróis jogáveis e **Jefferson, o Arcanista**, com modelo
3D próprio: chapéu pontudo, rosto encoberto, olhos vermelhos, manto e cajado
violeta. Ele tem 2,65 m, 20 ossos e 15 clipes esqueléticos, incluindo preparações
e lançamentos próprios de Ruptura, Lança e Cataclismo, interrupção e morte.
O círculo da Ruptura marca 1,15 m e a faixa da Lança tem 7 × 0,64 m. O Cataclismo
atinge todo o grupo; sua runa sob o boss indica a conjuração e **F** a interrompe.
Os bosses têm 600/1.000/1.400/1.800 PV com 1/2/3/4 jogadores no encontro avulso.

![Jefferson 3D no Godot](Art3D/Source/Jefferson/arena-preview.png)

Cada herói tem de 19 a 22 clipes esqueléticos com fontes editáveis no Blender.
Os oito personagens, incluindo Jefferson, têm corrida, passos laterais e recuo com apoio dos pés;
a cadência acompanha a velocidade e as investidas. O tronco mantém o ataque
voltado ao alvo enquanto as pernas seguem a direção real do movimento.
A versão 3D também tem Ferreiro Colossal, Almirante da Tempestade e uma expedição
com três combates e um evento no Jardim. Maestrias e encontros legados da versão
2D permanecem disponíveis nela.
Os arquivos originais da pasta de modelos são preservados. O projeto Blender editável
e o pipeline de reexportação estão em [Art3D](Art3D/README.md).

Validação: `python tests/run_checks.py --godot <caminho-do-Godot> --network` inclui
as 68 habilidades das especializações, os kits anteriores, passivas, combate 3D,
animações, colisões, tamanhos de
janela e testes com dois processos ENet, incluindo classes diferentes, cura entre
jogadores, campos, seleção no lobby, entrada tardia e reconexão, além das regressões 2D.
As suítes `arenas_3d` e `arenas_3d_network` cobrem as seis regras de arena,
interações, ondas, navegação e ordenação dos estados de rede.
`gandalfalo_3d` cobre chances, dano crítico, cristais, marcas, custos, escudos
independentes, seis pulsos da Nevasca e limpeza entre rodadas. A suíte
`gandalfalo_3d_network` executa as quatro magias em dois processos, com entrada
tardia, estado separado por autor, reconexão e rejeição de alterações do cliente.
`specializations_3d`, `specialization_mechanics_3d`, `talent_ui_3d` e
`specializations_3d_network` cobrem os 14 kits, as variações de ultimate, talentos,
ameaça, cura, sangramentos, companheiro, dispositivos, escolhas na interface e
reconexão em dois processos ENet. A apresentação nativa das 14 árvores é verificada
em 1280 × 720, 800 × 600 e 960 × 540.
`aurora_kits_3d` cobre os oito conjuntos de talentos de cada especialização,
Tormento, dano fracionário dos DoTs, Agonia, renovação por autor, Transe recebido
durante uma conjuração, Ruína, explosão em área, Véu e preservação de cargas.
`aurora_kits_3d_network` exercita os dois kits juntos, procs, recargas, maldições
de duas Auroras, troca no lobby, rejeição de skill indevida e reconexão.
As capturas e a validação ficam em `Art3D/Source/AuroraSkills`.

## Executar

1. Abra `project.godot` no Godot 4.7.1 e aguarde a importação dos recursos.
2. Execute o projeto (F6 executa uma cena; use F5 para executar o projeto).
3. Em uma instância, escolha **Host Game**, selecione o personagem, escolha a arena e o modo do encontro no lobby, distribua seus talentos e marque **Estou pronto**.
4. Na outra instância, informe o IP ou hostname do host e escolha **Join Game**.
   Para testar na mesma máquina, use `127.0.0.1`. Selecione a classe e marque **Estou pronto**.
5. O host escolhe **Iniciar encontro** quando todos estiverem prontos; a luta começa após uma contagem de 3 segundos. Trocar a arena cancela o Pronto de todos. É possível jogar solo usando o mesmo fluxo.

A conexão usa ENet/UDP na porta **8080**, com até quatro jogadores incluindo
   o host. Para jogar em LAN, permita essa porta no firewall do host.

A seleção usa um **carrossel sem barra de rolagem**: o personagem em destaque
fica no centro, com os dois vizinhos nas laterais. Navegue pelas setas na tela,
pelos vizinhos, pelos nomes ou com **← / → e A / D**. **Enter** ou **Jogar com…**
confirma a escolha. A ficha inferior mostra somente a passiva, o recurso e as
quatro habilidades do personagem selecionado; passe o mouse para abrir as
descrições completas. O botão de jogar permanece visível. A composição se
adapta à largura e à altura da janela, incluindo 1280 × 720 e 1366 × 768.

Movimento: WASD. Alvo: clique esquerdo, Tab ou Shift+Tab. O autoataque começa e retoma
automaticamente contra um inimigo vivo selecionado no alcance, inclusive durante
a caminhada. Conjuração e mira de áreas pausam o ataque; ao terminar,
ele volta sem precisar pressionar o botão direito. Selecionar um aliado, perder o
alvo ou ficar fora do alcance interrompe os ataques. O servidor mantém a validação
de alcance e do intervalo entre golpes.
Habilidades: **1 / 2 / 3**; ultimate: **R ou 4**. Cura sem aliado selecionado usa o próprio personagem; Alt + cura força autocura.
**Arrow Rain:** pressione R/4 ou clique no ícone, mire com o mouse e confirme com clique esquerdo; Esc ou botão direito cancela sem gastar recurso. Consecration sempre consagra o chão sob o paladino.
**Tab / Shift+Tab:** percorrem os inimigos próximos, priorizando distância e direção de movimento. O HUD informa se o alvo está no alcance do autoataque. **F:** interrompe o Acólito selecionado ou Cataclismo Arcano (16s de recarga, alcance 200 para os dois guerreiros e 650 para as demais classes). Uma tentativa inválida não gasta a recarga.

## Maestrias e encontros com inimigos menores

Na **Árvore de talentos**, os três pontos continuam permitindo uma distribuição
3/0 ou 2/1 entre as trilhas da classe. Agora existe também **uma escolha de
maestria**, independente desses pontos, liberada ao investir dois pontos na mesma
trilha. É possível jogar sem maestria. Redistribuir talentos remove uma escolha
que perdeu o pré-requisito; mudar a classe também limpa a escolha. O servidor
valida a classe, a trilha e o estado do lobby, e alterações cancelam seu Pronto.

As doze opções aparecem com ícone, pré-requisito e descrição. O efeito escolhido
também aparece no HUD, no resumo do grupo, no resultado e na descrição da habilidade:

- **Aurora — Contágio Sombrio:** Soul Reap copia seus DoTs para até dois inimigos
  a até 130 unidades do alvo, conservando no máximo seis segundos restantes.
  **Eco Voraz:** Shadow Bolt cria até dois projéteis secundários, com 35% do dano,
  em inimigos a até 180 unidades do impacto.
- **Sir Gura — Tempestade de Arrasto:** cada inimigo menor dentro de Bladestorm
  pode ser puxado 35 unidades a cada dois segundos, respeitando os obstáculos.
  **Guarda Compartilhada:** Second Wind concede ao aliado mais próximo a até
  220 unidades metade do escudo da habilidade por três segundos.
- **Charger — Luz em Cadeia:** Holy Light também cura outro aliado a até 200
  unidades do alvo por 35% da cura base, priorizando a menor porcentagem de vida.
  **Piso Protetor:** cada tick de Consecration renova quatro de proteção por
  1,2 segundo nos aliados da área.
- **Lulu — Infecção Residual:** quando morre um alvo com seu veneno original,
  até dois inimigos a até 160 unidades recebem no máximo quatro segundos do
  tempo restante. A cópia não repete o dano inicial nem volta a se propagar.
  **Linha Perfurante:** depois do impacto, Aimed Shot percorre mais 180 unidades
  e pode atingir dois outros inimigos na linha por 45% do dano.
- **Téo — Rebite Condutor:** Circuito Fechado dispara um rebite de sete de dano
  em outro inimigo a até 180 unidades do atingido. **Circuito de Amparo:** o
  circuito renova seis de proteção por dois segundos nos aliados dentro da Baliza.
- **Tiagolas — Frenesi Cruzado:** Corte Cruzado com três Cadências atinge também até
  dois outros inimigos a até 140 unidades, por oito de dano cada. **Guarda Vingativa:**
  o contra-ataque da Guarda causa 16 de dano e concede 12 de proteção por três
  segundos ao aliado mais próximo a até 220 unidades.

Proteções renováveis mantêm uma contribuição limitada por fonte e habilidade:
ticks sucessivos não somam escudo indefinidamente. Os projéteis secundários não
ativam novos ecos ou circuitos, e cópias de veneno não criam uma cadeia infinita.
Cada dano secundário calcula seu próprio crítico com a chance do autor e aplica
os bônus de saída uma vez; o crítico do impacto original não é multiplicado
novamente. Cura em cadeia usa os bônus de cura e a aura do destinatário.

O host escolhe um dos três encontros:

- **Ondas e Jefferson**, padrão ao hospedar: uma onda de um Acólito ensina a
  interrupção; após dois segundos chega um grupo misto. Depois dele, há uma pausa
  de seis segundos e restauração de vida, recurso inicial e recargas antes do boss.
- **Jefferson:** começa diretamente com o encontro existente.
- **Jefferson com reforços:** acrescenta grupos ao atingir 75% e 35% de vida,
  uma vez por limite. A entrada espera Cataclismo, Vínculo, Marcas e Condutores
  terminarem e respeita o máximo de três inimigos menores vivos, ou o número
  de participantes quando o grupo é menor.

Os três inimigos usam navegação da arena, seleção por clique/Tab, vida e avisos
replicados. A entrada tem 1,2 segundo de aviso antes de se tornarem alvos:

- **Acólito do Vazio:** 50 HP solo; conjura por dois segundos uma área fixa de
  raio 60 que causa dez de dano. Saia do círculo ou interrompa com F. Após o
  impacto há seis segundos de recuperação; interrompê-lo causa recuperação de 1,5s.
- **Guarda Rúnico:** 80 HP solo; golpe de seis a cada 1,8 segundo no corpo a corpo.
  Protege outro Acólito ou Sabueso próximo com 20 de escudo por quatro segundos,
  a cada oito segundos. Matar o Guarda remove apenas a proteção que ele concedeu.
- **Sabueso Arcano:** 35 HP solo; persegue o jogador mais distante e mantém o
  alvo por quatro segundos. Avisa seu avanço por 0,8 segundo, percorre até
  180 unidades e causa oito de dano na linha; depois recupera por um segundo.
  O avanço tem seis segundos de intervalo e pode ser evitado caminhando.

A vida cresce 15% por participante adicional. A onda mista tem Acólito e Sabueso
solo; acrescenta Guarda em dupla, outro Sabueso em trio e outro Acólito com quatro
jogadores. Quem entra durante a tentativa permanece espectador e não aumenta a
onda atual. As ondas não dão recompensas separadas: a vitória exige derrotar
Jefferson. Vitória, derrota e retorno à seleção removem os inimigos temporários.

As **16 animações dos inimigos e os dez ícones de maestria** foram criados no
Ludo.ai. Fontes, organização e preparação dos atlas estão em
[Art/Enemies/Ludo/README.md](Art/Enemies/Ludo/README.md).

As suítes `masteries_minions` e `masteries_minions_network` verificam os efeitos
reais, pré-requisitos, interrupção remota, escala para um a quatro participantes,
três arenas, proteção, esquivas, ondas, entrada tardia e limpeza. Para executar
toda a bateria, incluindo os testes entre processos:

```sh
python tests/run_checks.py --godot /caminho/para/godot --network
```

## Validação

```sh
godot --headless --editor --path . --import
godot --headless --path . res://tests/regression.tscn
```

O teste usa o peer offline do Godot para verificar escudo, validação de
habilidades, cooldown, renovação de debuffs, alvo ausente e limpeza de jogadores.
Não substitui testes entre processos.

Antes de integrar alterações multiplayer, teste com duas instâncias: conexão,
seleção de personagens, movimento, dano/cura/escudo visíveis nas duas janelas,
entrada tardia de um terceiro jogador, desconexão e reutilização da vaga.
Teste também um endereço indisponível e uma porta já ocupada.

O servidor valida a identidade de quem lança, o conjunto de habilidades,
recurso da classe, cooldown, alcance e tempo de conjuração, e replica os atributos de combate.
O movimento continua sob autoridade do cliente; não há proteção completa
contra adulteração de posição. Novas tentativas restauram os personagens sem encerrar a conexão; não há ressurreição individual durante uma luta.

## Arenas

O lobby oferece três arenas com prévias dos obstáculos e posições iniciais.
Somente o host pode trocar o mapa, no lobby ou entre combates. Após uma vitória,
abra **Melhorias e grupo** para escolher a próxima arena; melhorias e dificuldade
da expedição são preservadas. Na derrota, é possível trocar antes de tentar de novo.
Durante a contagem e a luta, a escolha fica bloqueada.

| Arena | Terreno e movimentação |
| --- | --- |
| Clareira Verdejante | Ilha original reformada, piso com menos contraste, trilha discreta, decoração nas margens e duas árvores bloqueantes deslocadas para a lateral direita. |
| Ruínas Arcanas | Piso de pedra gerado no Ludo.ai, quatro blocos nos flancos e Condutores Rúnicos na fase 2 de Jefferson. |
| Santuário Glacial | Piso gelado gerado no Ludo.ai, quatro posições próprias para o grupo e nenhum obstáculo dentro do campo de luta. Não altera a velocidade nem causa deslizamento. |

Todas usam o mesmo enquadramento e limites de combate. Cada arena define suas
posições iniciais, obstáculos e posição do Jefferson em `ArenaCatalog.gd`.
O grupo inteiro recebe a escolha, inclusive ao entrar numa sessão em andamento.
O reset confiável da rodada também inclui o identificador do mapa, aplicando
cenário, colisão e posições antes de iniciar a luta. Trocar cenário remove o
anterior imediatamente para impedir mapas sobrepostos.

Os contornos dos perigos continuam independentes do piso. As texturas e a origem
dos recursos estão em [Art/Terrain/Arenas/README.md](Art/Terrain/Arenas/README.md).

## Jefferson, o Arcanista

O encontro começa depois que todos confirmam a classe e o estado Pronto, e o host inicia. Jefferson
agora tem **480 HP** e uma presença visual maior, com flutuação, sombra e
interpolação visual da movimentação.

O servidor escolhe alvos combinando proximidade e ameaça causada por dano.
Uma pequena janela de compromisso com o alvo evita trocas constantes. Jefferson
acelera e desacelera, recua de jogadores próximos, circula na distância de
conjuração, contorna os obstáculos da arena escolhida e evita áreas ofensivas dos jogadores.
O movimento fica limitado à arena. Navegação do grupo, Charge, reposicionamento
e IA do boss usam a mesma lista de obstáculos definida por mapa.

### Magias

| Magia | Aviso | Efeito |
| --- | --- | --- |
| Ruptura Sombria | Círculo fixo por 2 s | 25 de dano em raio de 115; prioriza grupos próximos. |
| Orbes do Vazio | Direções em leque por 1 s | Três projéteis esquiváveis, 12 de dano cada; cinco na fase 2. |
| Lança Arcana | Faixa azul por 1,6 s | 22 de dano na linha; a mira não acompanha o jogador após o aviso. |
| Passo Astral | Portais de origem e destino por 1,1 s | Reposicionamento para longe de jogadores próximos, sem dano. |
| Égide Rúnica | Runas por 1,3 s | Escudo de 50 na transição de fase. Nas Ruínas Arcanas, a proteção termina ao destruir os Condutores Rúnicos. |
| Vínculo Astral | Círculo dourado acompanha o marcado por 3 s | 48 de dano dividido entre jogadores dentro de raio 130. Agrupe-se. |
| Marcas do Caos | Círculos vermelhos acompanham jogadores por 3 s | Cada marca causa 18 em raio 95; sobreposição multiplica os impactos. Afaste-se. |
| Cataclismo Arcano | Canalização de 4 s na fase 2 | 42 em todo o grupo, evitado com interrupção F. |

Nas Ruínas Arcanas, a vida de Jefferson para em 50% enquanto a Égide estiver
ligada. A conjuração ativa um condutor se houver até dois jogadores vivos ou
dois se houver três ou quatro. Selecione os condutores com clique ou Tab e
destrua todos para voltar a causar dano a Jefferson. O Cataclismo fica suspenso
enquanto houver condutores ativos.

A primeira fase tem 6 s de recuperação entre conjurações, além de seus avisos.
Abaixo ou exatamente em **50% da vida**, a fase 2 acelera o movimento, reduz a
recuperação para 4,2 s e amplia a salva de orbes. Há cooldowns individuais para
evitar repetir a mesma magia e impedir teleporte contínuo. O ataque corpo a corpo
continua causando 8 de dano com intervalo de 1,6 s.

O círculo, a linha e a direção dos tiros são definidos antes do impacto. A previsão
usada nos orbes é limitada a 90 unidades e fica travada no começo do aviso.
O dano considera o ponto central do personagem, não toda a extensão da imagem.
Projéteis usam teste de segmento entre frames para não atravessar alvos quando
um frame demora mais. O servidor controla todo o dano; clientes animam os sprites.

Clique no boss para selecioná-lo. Cura e escudo são para aliados; habilidades de
dano e ataques básicos podem atingi-lo. Áreas dos jogadores não causam dano aliado.
A luta termina com vitória ao zerar a vida do boss ou derrota quando não há
jogadores vivos. O encerramento cancela avisos, tiros e habilidades pendentes.
Após derrota, **Tentar novamente** restaura o grupo, os recursos e os cooldowns. Após vitória, cada participante escolhe uma melhoria e o host pode continuar. **Voltar à seleção** reinicia a expedição sem reconectar. Não há equipamentos ou ressurreição individual durante o combate.

Os efeitos usam uma sequência de 36 quadros gerada no **Ludo.ai**, adaptada para
carga no cajado, erupções, orbes, lança azul, portais e escudo. A preparação
acompanha o tempo da conjuração e o brilho segue a ponta do cajado em cada quadro.
O impacto toca uma vez, os orbes se dissipam e interromper o Cataclismo contrai
o sigilo. Contornos e textos de perigo continuam visíveis. Os estados da magia,
mira, fase, posições de impacto e tiros ativos são replicados, inclusive para quem
entra no meio da luta. Clientes não escolhem magias nem dano. Fontes do Ludo e
detalhes dos atlas em [Art/Skills/Jefferson/README.md](Art/Skills/Jefferson/README.md).

### Testes

```sh
godot --headless --path . res://tests/boss_fight.tscn
godot --headless --path . res://tests/jefferson_tactics.tscn
godot --headless --path . res://tests/jefferson_animations.tscn
```

Para testar replicação ENet, execute em dois terminais (porta UDP 18081):

```sh
# Terminal 1
godot --headless --path . res://tests/boss_network.tscn -- --server
# Terminal 2, após aparecer NETWORK_SERVER_READY
godot --headless --path . res://tests/boss_network.tscn -- --client
```

Os processos devem exibir `NETWORK_CLIENT_PASS` e `NETWORK_SERVER_PASS`.
O teste cobre entrada tardia, vida/posição, fase, tipo de magia, mira travada,
projéteis ativos, direção/movimento do boss, remetente adulterado, habilidade do
cliente, vitória e desconexão. O teste de táticas cobre aceleração, distância,
ameaça, árvores, limites, colisão dos orbes, esquiva da lança, escape, escudo e fase.

## Menu e leitura dos efeitos

O menu inicial reúne fundo, botões Host Game / Join Game, endereço e mensagens
na cena `Scenes/Components/MainScreen/MainScreen.tscn`. Containers centralizam o
painel e mantêm margens ao redimensionar a janela, sem posicionamento por script.
O fundo preserva sua proporção e o vídeo para durante a partida. É possível
usar Tab para navegar e Enter no endereço para entrar na partida. O projeto usa
uma referência de 1152 × 648 com ajuste de canvas para outras proporções de janela.

DoTs usam ícones acima do personagem e uma lista detalhada no alvo selecionado.
Os números mostram **tempo restante**, com destaque nos últimos 3 segundos.
Aplicações iguais são agrupadas com indicação de quantidade; a duração exibida
é a maior restante entre elas. A barra acompanha a expiração e os indicadores
somem ao remover o último efeito. Os sprites no mundo têm menor opacidade para
preservar a leitura do personagem e dos avisos de magia.

Os números de dano mantêm o tamanho durante a animação, têm contorno escuro e
separam impactos próximos. Dano periódico usa roxo; cura usa verde. Esses eventos
visuais são enviados pelo servidor também aos clientes multiplayer.

Teste adicional de duração, agrupamento, renovação, remoção e feedback dos DoTs:

```sh
godot --headless --path . res://tests/dot_presentation.tscn
```


## Classes e ultimates

Cada classe tem três habilidades e uma ultimate. A seleção mostra classe,
papel e repertório. Os valores são um primeiro ajuste de balanceamento para o protótipo.

### Tiagolas, Lâminas Gêmeas

Novo guerreiro com duas espadas, inspirado na referência fotográfica fornecida.
Ele tem **140 HP**, alcance corpo a corpo de **155** e **100 de Fúria**, começando
cada rodada em zero. A seleção mostra **Warrior · Duas armas**, com repertório
próprio e duas trilhas de talentos. Os seis personagens aparecem no carrossel
de seleção, com navegação por mouse e teclado e uma ficha para o selecionado.

O visual mantém o cabelo, sorriso e porte da referência, com armadura sem
mangas e duas espadas. As nove animações e os seis ícones de habilidades e
maestrias foram produzidos no Ludo.ai. A origem e a preparação dos atlas estão
documentadas em `Art/Chars/DualWarrior/README.md`.

- **Passiva — Ritmo de Combate:** cada básico alterna dois golpes de cinco de
  dano, separados por 0,18 segundo, a cada segundo. Cada acerto gera cinco de
  Fúria. Completar o segundo golpe concede uma Cadência, até três, por quatro
  segundos. O segundo golpe exige novamente alvo vivo, elegível e ao alcance;
  morrer, sair do alcance ou reiniciar impede um golpe pendente.
- **1 — Corte Cruzado:** instantâneo, seis segundos de recarga e custo zero.
  Causa 18 de dano mais quatro por Cadência consumida (até 30 antes dos bônus)
  e gera dez de Fúria ao acertar. Use os básicos para completar três cargas
  antes de descarregar o combo.
- **2 — Passo de Aço:** instantâneo, dez segundos de recarga e custo zero.
  Avança até um inimigo a até 360 unidades, respeitando limites e obstáculos;
  ao alcançá-lo, causa dez de dano e gera dez de Fúria. Uma investida que não
  alcança o alvo não aplica o impacto nem a geração.
- **3 — Guarda de Lâminas:** custa 30 de Fúria, tem 16 segundos de recarga e
  concede 24 de proteção por três segundos. A primeira absorção feita por
  essa proteção gera 12 de Fúria e contra-ataca um inimigo a até 180 unidades
  por oito de dano. Proteção de outra origem e guarda expirada não ativam o
  contra-ataque, que ocorre uma única vez por uso.
- **R / 4 — Dança das Lâminas:** custa 65 de Fúria e tem 60 segundos de recarga.
  Por quatro segundos, oito pulsos de seis atingem inimigos em raio 150, a
  cada meio segundo. A área acompanha o guerreiro enquanto ele se move.

**Frenesi** favorece o combo: Corte Cruzado ganha 25% de dano; Cadência passa a
durar seis segundos; o último talento aumenta cada pulso da Dança de seis para
oito. Sua maestria **Frenesi Cruzado**, liberada com dois pontos, adiciona até
dois alvos secundários ao gastar três Cadências. Esses acertos encerram a cadeia.

**Duelista** favorece sobrevivência e aproximação: a Guarda passa a 32 de proteção;
o Passo recarrega em oito segundos; o último talento faz a Guarda recuperar 12
de vida ao ativar. Sua maestria **Guarda Vingativa** dobra o contra-ataque para
16 e protege o aliado mais próximo por 12 durante três segundos.

Na prática, aproxime-se com **2**, alterne os básicos, descarregue **1** com três
Cadências e reserve Fúria para **3** durante uma ameaça ou **R** com os inimigos
agrupados. As escolhas 3/0 e 2/1 permanecem válidas. Dano, recursos, proteção,
Cadência e recargas são controlados pelo servidor. As suítes `dual_warrior` e
`dual_warrior_network` cobrem os efeitos, validação, entrada tardia e reinício.

| Personagem | Classe | Habilidade 1 | Habilidade 2 | Habilidade 3 | Ultimate (R / 4) |
| --- | --- | --- | --- | --- | --- |
| Aurora | Warlock | Shadow Bolt (4s) | Corruption (2s) | Curse of Death (2s) | Soul Reap (60s): 45 + 12 por DoT próprio no alvo, em área |
| Sir Gura | Warrior | Charge (10s): avanço e 16 de dano | Cleave (5s): 24 em área corpo a corpo | Second Wind (18s): cura 30 e proteção 15 | Bladestorm (60s): 12 de dano/s por 6s, acompanha o guerreiro |
| Charger | Paladin | Holy Light (8s): cura 32, conjuração 1,2s | Judgement (6s): 24 de dano sagrado | Consecration (16s): 8s no chão, 7 de dano/s e 3 de cura/s | Divine Dawn (65s): cura 40, proteção 35 e 35 de dano aos inimigos próximos |
| Lulu | Hunter | Aimed Shot (6s): 32 de dano, conjuração 1s | Poison Arrow (10s): 8 inicial + 4/s por 8s | Multi-Shot (9s): até 3 flechas de 18 | Arrow Rain (60s): área fixa, 12 de dano/s por 7s |
| Téo | Engenheiro de Campo | Tiro de Rebite (5s): 16 de dano e 18 de Pressão ao acertar | Baliza de Campo (12s): área de raio 165 por 10s | Estouro de Válvula (9s): 23 de dano em área, ou 31 dentro da Baliza | Sobrecarga (60s): quatro pulsos de 12 em torno da Baliza |
| Tiagolas | Warrior · Duas armas | Corte Cruzado (6s): 18 + 4 por Cadência, gera 10 de Fúria | Passo de Aço (10s): investida, 10 de dano e 10 de Fúria | Guarda de Lâminas (16s): 24 de proteção e um contra-ataque | Dança das Lâminas (60s): oito pulsos de 6 em raio 150, acompanha o guerreiro |

Téo começa a rodada com 20 de Pressão e ganha 7 a cada ataque básico que acerta.
**Circuito Fechado** acrescenta 14 de dano e 5 de Pressão a cada terceiro acerto
básico na área da sua Baliza. Use **2** para instalar a Baliza com um clique.
O **3** usa a mesma mira e ganha força quando o centro da explosão está dentro da
Baliza. Use **R** com 60 de Pressão e uma Baliza ativa a até 480 unidades. A
Sobrecarga permanece no local em que foi ativada. As trilhas **Oficina** e
**Salvaguarda** ficam no menu de talentos.

Sir Gura tem 150 HP e autoataque corpo a corpo de 10 a cada 0,9s. Charger tem
130 HP e golpe de 8 a cada 1,1s. Lulu tem 100 HP e flechas de 8 a cada 1,15s;
o dano acontece na chegada da flecha. Aurora tem 100 HP e projéteis sombrios de
6 a cada 1,3s.

O autoataque corpo a corpo de **Sir Gura e Charger** tem alcance de **160 unidades**,
medido entre os centros dos personagens. A validação do servidor e o indicador
visual de alvo usam esse mesmo alcance.

| Classe | Recurso | Geração e custos |
| --- | --- | --- |
| Warlock | Mana (100) | Regenera 3/s; Shadow Bolt e maldições mantêm os custos anteriores. |
| Warrior | Raiva (100), começa em 0 | +12 por autoataque acertado, +8 ao receber um golpe, +15 ao acertar Charge. Charge custa 0; Cleave 25, Second Wind 30, Bladestorm 80. |
| Paladin | Poder sagrado (5), começa em 2 | Autoataque e Judgement geram 1. Judgement custa 0; Holy Light 1, Consecration 2, Divine Dawn 5. |
| Hunter | Foco (100) | Regenera 8/s. Aimed Shot custa 25, Poison Arrow 20, Multi-Shot 30, Arrow Rain 60. |

**Passivas automáticas:** cada personagem tem um bloco próprio na seleção, com
resumo visível e tooltip completo. No combate, o bloco **PASSIVA** mostra o estado
real do bônus e sua preparação, acúmulos ou tempo restante.

| Personagem | Passiva | Ativação e efeito |
| --- | --- | --- |
| Aurora | Dot Master | Cada tick de Corruption ou Curse of Death tem 5% de chance de liberar o próximo Shadow Bolt instantâneo, mesmo em recarga. Mantém o custo de mana e não acumula. |
| Sir Gura | Ímpeto | Autoataques acertados dão +3% em todo o dano por acúmulo, até 5 (+15%). Cada acerto renova 4s; sem acertar, todos expiram. |
| Charger | Aura Sagrada | Ele e aliados a até 220 recebem +15% de cura e sofrem 5% menos dano enquanto o paladino estiver vivo. Auras não acumulam. |
| Lulu | Mira firme | Após 1s sem se mover, +15% em todo o dano; mover remove o bônus. Precisão absoluta eleva o bônus para +25%. |

O estado **PRONTO** da Aurora identifica Shadow Bolt e sua tecla. Usar outra
magia, escolher um alvo inválido ou ficar sem mana preserva o bônus; somente um
Shadow Bolt aceito o consome. O tooltip da habilidade mostra a conjuração
instantânea enquanto o bônus estiver disponível. Reset de combate limpa o estado
e as flags de recarga. As descrições usam os mesmos valores de `ClassPassives`
que o cálculo de combate; prontidão e duração de Ímpeto são replicadas pelo servidor.

Ataques e habilidades validam identidade, classe, equipe, alcance, vida, recurso da classe
e cooldown no servidor. O cooldown visual começa após confirmação do servidor.
As novas habilidades possuem ícones próprios, descrição de custo/recarga no tooltip
e efeitos distintos. O veneno da Lulu aparece no mesmo HUD dos DoTs da Aurora;
aplicações do mesmo arqueiro renovam o efeito. Áreas não causam dano aliado.

### Animação do Jefferson

`Art/Chars/Jefferson - The Wizard/JeffersonIdleAtlas.png` contém 36 quadros em grade
6×6: a espera usa 12 fps (3s), e a apresentação em movimento usa a mesma sequência
a 14 fps. A morte interrompe a animação. O atlas é incluído no repositório, sem
necessidade de acessar o Ludo durante o jogo. O vídeo do Ludo veio com quadriculado
embutido; a transparência foi reconstruída com a ferramenta de edição de imagens.
Detalhes e fonte em `Art/Chars/Jefferson - The Wizard/ANIMATION.md`.

### Testar as classes

```sh
godot --headless --path . res://tests/hero_classes.tscn
# Rede: dois terminais, porta UDP 18082
# Terminal 1:
godot --headless --path . res://tests/class_network.tscn -- --server
# Terminal 2, após CLASS_NETWORK_SERVER_READY:
godot --headless --path . res://tests/class_network.tscn -- --client
```

A suíte offline cobre os quatro repertórios, cooldown de Shadow Bolt, ultimates,
alcance, cura, áreas, autoataque por projétil, veneno e sua interface.
A suíte ENet cobre magia de classe indevida, dano único do projétil/veneno,
cura/escudo do paladino em aliado remoto e replicação dos indicadores de veneno.


### Ícones e tooltips das habilidades

Os ícones das classes seguem o estilo ilustrado dos originais, com moldura dourada e fundo de fantasia. Charge, Holy Light e Consecration reutilizam os PNGs originais. Os novos ícones vêm do atlas `Art/Skills/Classes/ClassIcons.png`, por recursos AtlasTexture.

Passar o mouse sobre uma habilidade mostra efeito, tecla, custo no recurso da classe, recarga, tempo de conjuração, alcance e alvo. O tooltip permanece disponível durante o cooldown; o timer continua bloqueando novos lançamentos. Os talentos ativos aparecem em verde no painel, com o tempo de conjuração modificado quando aplicável.

A seleção em carrossel mostra os ícones e os nomes das **quatro habilidades do
personagem em destaque**. Passar o mouse em qualquer parte de cada linha,
incluindo ícone e nome, abre o mesmo painel ilustrado da barra de combate.
A passiva tem um painel separado com resumo e tooltip completo; o recurso
aparece no título do repertório. A navegação troca a ficha sem exigir rolagem.

### Autoataque do Charger

Charger tem um atlas próprio de oito quadros de golpe de martelo, com preparação,
impacto, recuperação e retorno à postura inicial. O ciclo dura 1,1s e o impacto do
terceiro quadro coincide com a liberação do ataque a 35% do ciclo. O dano continua
validado no servidor. A animação de conjuração permanece separada; margens do atlas
alinham os pés e a escala é restaurada ao voltar para idle ou conjuração.
O nome da animação e o espelhamento usam a sincronização existente nos clientes.
Fonte e organização em `Art/Chars/Charger/ANIMATION.md`.

```sh
godot --headless --path . res://tests/skill_tooltips.tscn
```

A suíte verifica os tooltips das 16 habilidades no combate e na seleção, acesso
durante cooldown, talentos, troca de cena e o impacto do autoataque de Charger.
O teste ENet de classes verifica também animação, tamanho e espelhamento remotos.


## Ciclo cooperativo e progressão da expedição

O lobby mostra nomes, classes e estado Pronto de cada participante. O host inicia
somente com o grupo completo pronto. Trocar de classe cancela o estado Pronto.
Quem entra durante uma luta é espectador e participa depois de passar pelo lobby
na próxima rodada. Uma saída durante a contagem regressiva exige nova confirmação.

Vitória oferece **uma** melhoria por participante, validada pelo servidor:

- **Poder crescente:** +12% de dano, acumulável.
- **Vigor renovado:** +20% da vida base máxima por escolha.
- **Maestria:** recarga multiplicada por 0,88 a cada escolha, até mínimo de 45% da
  recarga base, e +15% de cura por escolha.

O host espera as escolhas do grupo antes de continuar. Cada vitória aumenta a
vida do próximo Jefferson em 15% da base de 480. Uma derrota preserva as melhorias
e a rodada; não concede novas escolhas. Voltar à seleção inicia uma expedição nova.
A progressão dura a sessão e não é salva em disco.

O reset invalida conjurações pendentes, limpa efeitos, projéteis e cooldowns,
restaura a vida e o recurso inicial de cada classe e reposiciona os jogadores.
Movimento durante conjuração cancela o efeito; o custo e a recarga já iniciados
são mantidos. A animação de morte e a coloração da fase 2 do boss são feitas na
apresentação; os eventos de dano, crítico, cura e escudo têm efeitos e sons próprios.
Os sons são originais, sintetizados em `Art/Audio`; testes headless não reproduzem áudio.

WASD e Charge respeitam os limites da arena e os dois troncos definidos em
`ArenaNavigation.gd`, com passos de colisão para evitar atravessar árvores.
O indicador de alvo mostra se o autoataque alcança o inimigo. Hover nas habilidades
exibe alcance e raio; a mira de Arrow Rain valida a posição no servidor antes de
consumir recurso. Outros mapas precisarão fornecer seus próprios obstáculos.

### Verificação completa

Com Godot 4.7.1 disponível e os recursos importados:

```sh
python3 tests/run_checks.py --godot godot --network
```

O runner executa quinze suítes offline e oito suítes ENet: sete com dois processos
e uma com quatro jogadores reais. A nova
suíte de sessão cobre prontidão, contagem, mecanismos cooperativos, interrupção,
recompensas individuais, nova rodada, derrota, reset e troca de classe sem desconexão.
As portas locais usadas pelos testes são UDP 18081 a 18088.

`arenas` cobre os três mapas, escolha, prontidão, posições iniciais, colisão,
navegação do boss, bloqueio durante a luta e troca entre rodadas com progressão.
`arena_network` verifica entrada tardia, prévias do cliente, rejeição de troca por
outro jogador e troca seguida imediatamente de início com posições sincronizadas.

A suíte `jefferson_animations` verifica os quadros dos efeitos do Ludo, a sincronia
com a conjuração, a posição dos impactos, a interrupção e a limpeza dos efeitos.
O teste `boss_network` também confere a animação de um impacto ao entrar em uma
partida em andamento.

A suíte `passive_clarity` confere as quatro passivas, seus indicadores e tooltips,
incluindo ativação por um tick real de DoT e consumo de Dot Master. A suíte
`passive_network` verifica o bônus em uma Aurora remota, a nova recarga após seu
consumo e os acúmulos e duração de Ímpeto recebidos por outro cliente.

## Talentos por personagem

Depois de selecionar a classe no lobby, abra **Árvore de talentos**. Cada personagem
dispõe de **três pontos** por expedição, sem precisar desbloquear níveis. Cada caminho
tem três talentos em sequência; você pode investir os três no mesmo caminho ou
combinar os primeiros níveis dos dois. Os pré-requisitos, a classe e o orçamento são
validados pelo host. Alterar ou redistribuir pontos cancela seu estado Pronto.

| Personagem | Caminho | Talento 1 → Talento 2 → Talento 3 |
| --- | --- | --- |
| Aurora | Aflição | +20% dano periódico → +2 mana/s → Soul Reap recebe +18 por DoT próprio, em vez de +12 |
| Aurora | Destruição | +25% dano de Shadow Bolt → conjuração de 0,7s → +25% dano de Soul Reap |
| Sir Gura | Berserker | +25% dano de Cleave → 16 raiva por ataque básico → +25% dano de Bladestorm |
| Sir Gura | Guardião | -10% dano recebido → Second Wind concede 30 de escudo → +20% da vida base |
| Charger | Luz | +20% cura realizada → Holy Light conjura em 0,8s → Divine Dawn cura 60 de base |
| Charger | Bastião | -10% dano recebido → Consecration tem raio 185 → Divine Dawn concede 50 de escudo |
| Lulu | Veneno | Poison Arrow causa 6/s → veneno dura 10s → +20% dano de Arrow Rain |
| Lulu | Pontaria | +25% dano de Aimed Shot → preparação de 0,7s → Mira firme concede +25% dano |

**Redistribuir pontos** é grátis no lobby. As escolhas ficam bloqueadas durante a
contagem e o combate, persistem nas próximas tentativas e são limpas ao trocar de
classe ou reiniciar a expedição pela seleção. Não são salvas em disco. É possível
iniciar sem gastar todos os pontos. Os tooltips das habilidades indicam os talentos
selecionados que afetam aquela habilidade; tempos e áreas usam os valores modificados.
A recarga base de Shadow Bolt continua sendo 4s.

## Resumo do combate

Vitória e derrota abrem a aba **Resumo do combate**. Cada jogador tem dano efetivo
e DPS, cura efetiva e HPS, proteção absorvida, dano recebido, interrupções, mecânicas
e mortes. Destaques separados reconhecem dano, cura, proteção e utilidade; empates
recebem o mesmo destaque. A aba **Melhorias e grupo** mantém as recompensas após a vitória.

O host registra os eventos e publica uma fotografia do resultado para todos os peers.
Clientes não enviam números de combate. O tempo exclui lobby e contagem regressiva;
a próxima tentativa começa com contadores zerados. Os resultados mantêm os jogadores
que desconectaram durante a luta e não incluem espectadores que chegaram depois.

- Dano conta a vida removida, sem excesso ao matar nem dano absorvido por escudos.
- Cura conta a vida realmente recuperada, sem sobrecura.
- Proteção pertence a quem concedeu o escudo e só conta quando absorve dano.
  Aumentos de um escudo mantêm a atribuição das parcelas anteriores.
- Mecânicas contam Ruptura/Lança evitadas, Marcas sem sobreposição e Vínculo dividido
  entre pelo menos dois jogadores. Cataclismo interrompido conta em Interrupções.
  Orbes, ataques básicos e habilidades de reposicionamento não dão pontos de mecânica.
- Mortes contam transições de vida positiva para zero causadas por dano do combate.

Teste específico de talentos, pré-requisitos, dano real, cura, proteção e resultados:

```sh
godot --headless --path . res://tests/talents_report.tscn
```

O teste ENet de sessão também verifica escolhas remotas, redistribuição, bloqueio
durante combate, tooltips modificados, atribuição de métricas e reset entre rodadas.
`party_report_network` verifica um grupo completo com nomes UTF-8 longos e o envio
confiável de resultados maiores que um pacote de sincronização padrão. O resumo
é enviado uma vez por RPC confiável e também para quem entra após o encerramento.

## Visão ampliada da arena

`ArenaCamera` usa uma câmera fixa para todo o grupo, com zoom de **0,75**. Os
personagens comuns aparecem 25% menores, e o enquadramento de referência passa a
mostrar um cenário de **1536 × 864 unidades**. A área navegável aumenta de
1050 × 370 para **1400 × 500**, aproximadamente 80% mais espaço de movimentação.

`ForestArena.gd` estende o terreno com os tiles existentes, preservando as bordas
da ilha. A reforma da clareira move suas duas árvores bloqueantes para a lateral
e reduz o contraste do centro da luta. A água continua além
das bordas para preencher janelas com outras proporções. Os limites de movimento,
as posições seguras do boss e a validação das áreas de magia usam a arena expandida.

O sprite de Jefferson passa de 420 para **630 unidades** de altura do quadro
(50% maior no mundo); depois do afastamento da câmera, ainda aparece maior do que
na visão anterior. A área de seleção, a sombra, a aura de fase 2 e seus efeitos
de proteção/teleporte acompanham o tamanho. O dano e as áreas ofensivas continuam
usando as distâncias reais de combate.

Vida, recursos, habilidades e conjurações ficam em `CombatHUD`, um CanvasLayer
independente da câmera. A barra de combate acompanha o rodapé em janelas mais altas.
Números de dano e indicadores de DoT são projetados do mundo
para a tela, mantendo o tamanho de leitura. As instruções dos avisos de magia
compensam o zoom e permanecem dentro da área visível. Seleção de alvos e mira no
chão usam as coordenadas de mundo transformadas pela câmera.

```sh
godot --headless --path . res://tests/arena_view.tscn
```

A suíte cobre terreno real na área nova, navegação e limites, separação do HUD,
projeção dos números e lançamento de magia no chão. O teste de boss em ENet
verifica também a câmera e o tamanho do Jefferson no cliente remoto.

## Retomada do autoataque

O personagem mantém o ataque durante o movimento e volta a atacar o inimigo
selecionado ao entrar no alcance, terminar uma conjuração ou cancelar a mira. A preparação do
próximo golpe considera o último ataque aceito pelo servidor, evitando um ataque
prematuro ao retomar. A mira de Arrow Rain e seu gesto de cancelamento pausam
novos disparos; aliados, espectadores e alvos mortos não ativam ataques.

As quatro classes são verificadas em `tests/autoattack_resume.tscn`, incluindo
retomada, movimento contínuo, conjuração, mira e limite de frequência. A suíte
ENet de classes exercita a Hunter iniciando o ataque sem botão direito.

## Animações dos ataques do Sir Gura

O autoataque agora exibe antecipação, contato e recuperação dentro do ciclo de
0,9s, com o contato alinhado ao golpe aceito pelo servidor. Cleave tem uma sequência
própria; Bladestorm mantém o giro enquanto o personagem anda e termina com o efeito
real. As poses usam o cavaleiro existente, com ajuste do apoio dos pés.

Os novos rastros de espada e o anel de lâminas foram gerados no **Ludo.ai** e
animados no Godot, com transparência, escala e desaparecimento. Fontes e prompts
estão em `Art/Chars/Sir Gura Targao/ATTACKS.md`. Dano, custos e recargas foram
preservados. A suíte `warrior_animations` cobre o ciclo visual e sua limpeza;
`warrior_animation_network` verifica o Warrior remoto em dois processos ENet.

## Controles e leitura do combate

- **Ataques em movimento:** as quatro classes caminham e avançam o relógio do
  autoataque ao mesmo tempo. A animação de caminhada intercala o contato do golpe.
  Alcance, preparação e intervalo continuam validados pelo servidor. Aimed Shot
  e as demais conjurações continuam sendo interrompidas por deslocamento.
- **Fila de habilidades:** pressione uma habilidade nos últimos 200ms da recarga
  ou conjuração para guardá-la. O selo **FILA** e o HUD identificam o comando.
  Há uma única posição, substituída pela próxima habilidade pressionada. Esc,
  troca de alvo, morte, espectador, troca de classe e reset cancelam a fila.
  Antes da execução, alvo, alcance e recurso são verificados novamente. Uma
  habilidade de chão apenas abre a mira quando fica pronta; ainda exige clique.
- **Alvos:** Tab avança e Shift+Tab volta numa lista estável de inimigos vivos
  a até 900 unidades. Distância e direção da última caminhada definem a prioridade;
  aliados, espectadores e mortos são ignorados. A seleção mantém o contorno e
  mostra **AO ALCANCE** ou **FORA DO ALCANCE DO AUTOATAQUE** no HUD.
- **Impactos:** os contatos pessoais têm brilho curto e som de impacto. Efeitos
  de outros aliados usam 40% da opacidade; seus acertos não sobrescrevem o brilho
  dos seus próprios golpes. Ticks periódicos usam faíscas menores e não repetem o
  som de contato. Números de dano e avisos de perigo do boss mantêm a legibilidade.

Timers de recarga e de conjuração usam prazos monotônicos, como a validação de
recargas do servidor. A fila admite o comando na janela de 200ms e oferece 50ms
adicionais para callbacks de timers, sem enviar solicitações antes da prontidão.

`tests/fluid_combat.tscn` verifica caminhada com dano real nas quatro classes,
interrupção de Aimed Shot, fila e cancelamentos, navegação entre alvos e intensidade
dos efeitos. `tests/fluid_network.tscn` verifica movimentação e disparos remotos,
limite de frequência e uma Poison Arrow enfileirada ao final de um Aimed Shot real.
