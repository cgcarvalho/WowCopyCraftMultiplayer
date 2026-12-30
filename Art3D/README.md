# Arte 3D

## Arenas

As seis arenas usam malhas 3D próprias, materiais e iluminação por cenário:
Ruínas Arcanas, Forja de Cobre, Jardim da Lua, Santuário Glacial, Coliseu das
Lâminas e Porto da Tempestade. Os pisos medem 23 × 17 m; a área de movimento
fica dentro dessa borda. Os obstáculos possuem colisão e os inimigos contornam
os dois pedestais centrais. Os avisos de perigo usam a mesma geometria das
regras de dano, calculadas exclusivamente no servidor.

![Arenas aprovadas como referência de direção artística](Source/Arenas/approved-concepts.png)

Os GLBs de runtime ficam em `Arenas`. `Source/Arenas` preserva os projetos
Blender editáveis, texturas, prompts, referência aprovada, capturas reais do
Godot e `provenance.json`. O construtor local produz arquitetura, esculturas,
adereços e UVs. `Source/Arenas/Textures/v2` contém seis pisos pintados exclusivos
e uma textura de pedra trabalhada, criados com a ferramenta integrada de imagens.
Os prompts completos e a origem de cada arquivo ficam em `v2/prompts.json`;
as duas texturas da primeira versão também são preservadas em `Textures`.
Os cenários variam de 21 mil a 55 mil triângulos, com as superfícies estáticas
agrupadas por material. Os albedos usam mipmaps e compressão VRAM de alta qualidade.
O piso usa uma composição contínua de 23 × 17 m, sem repetir a mesma pequena
textura em cada quadrado. `PaintedGround` calcula um relevo visual a partir do
albedo; `WeatheredSurface` acrescenta rugosidade, patina e detalhe de materiais.
As folhas do Jardim possuem geometria individual curva e nervuras; pedra,
madeira, neve, lanternas e ornamentos têm acabamento por cenário. O mar recebe
ondas, normais e espuma procedurais; seu movimento é apenas visual.

`Atmosphere` fornece os fundos de céu, com estrelas, nuvens ou aurora conforme
o cenário. A neblina não cobre o céu, e a luz ambiente é controlada separadamente
para preservar a leitura dos personagens e dos avisos de combate.

O Gladiador de Bronze do Coliseu tem modelo próprio, elmo fechado, espada,
escudo, rig de 18 ossos e clipes de combate e locomoção. Sua fonte fica em
`Source/Arenas/BronzeGladiator.blend`; o GLB fica em `BronzeGladiator`.
Reconstrução local, sem serviços externos:

```powershell
blender --background --python-exit-code 1 --python tools/blender/build_arenas.py -- --source Art3D/Source/Arenas --output Art3D/Arenas
blender --background --python tools/blender/build_gladiator.py -- --source Art3D/Source/Arenas --output Art3D/BronzeGladiator
godot --headless --editor --path . --import
godot --path . res://tests/arenas_3d_preview.tscn --resolution 1280x720 --write-movie C:/Temp/arenas.avi --fixed-fps 30 -- --demo --output=C:/Temp/arenas-frames
```

O exportador aplica os fatores de cor ao JSON dos materiais glTF depois da
exportação, preservando geometria e imagens. Esse passo mantém no Godot as
cores compostas dos materiais Blender. `--materials-only` reaplica apenas esse
ajuste aos GLBs existentes. As fontes têm `.gdignore` e não entram no runtime.
Os detalhes de cenário ficam em `tools/blender/arena_surface_detail.py`.
Uma exportação parcial com `--arenas garden`, por exemplo, preserva os dados
das outras arenas no relatório de construção.

`ArenaCatalog3D` define cenários e objetos; `ArenaRules3D` executa perigos,
interações e ondas; `ArenaMechanicsView3D` desenha esse estado. O anfitrião
controla a escolha e valida distância, rodada, vida e recarga de cada interação.
Frames a 20 Hz comprimidos com DEFLATE carregam também os atores dinâmicos;
rosters confiáveis e frames compartilham a ordenação para impedir regressões
de estado. Mensagens maiores que o orçamento de 1.200 bytes usam entrega confiável.

## Personagens

### Skins da Aurora

`Aurora/Skins` contém cinco modelos completos derivados da segunda prévia
aprovada: `scarlet`, `eclipse`, `explorer`, `snow` e `twilight`. Cada modelo usa
texturas PBR 2K, cerca de 39 mil triângulos, esqueleto de 18 ossos e os 21 clipes
de movimento e magia da Aurora. Cajado e escudo possuem vínculos rígidos às mãos;
costuras coincidentes compartilham pesos para evitar aberturas durante as poses.
A altura visual sem o chapéu alto é 1,02 m; colisão, HP e regras continuam usando
o perfil original da Aurora. A roupa original permanece em `Aurora/Aurora.glb`.

A prancha `Source/AuroraSkins/approved-lineup.png` foi criada com a ferramenta
integrada de imagens. O envio dessa referência ao Tripo foi autorizado nesta
conversa. O Tripo separou as cinco figuras; os recortes foram conferidos visualmente
e usados no HD v3.1, com limite solicitado de 40 mil faces e PBR 2K. Fontes,
referências e relatórios por skin ficam nessa pasta, excluída do runtime.
Os materiais recebem a mesma redução de metalicidade usada pelo elenco.

As feições geradas pelo Tripo são substituídas pela superfície facial do
`Source/RestoredAurora/Aurora-original.glb`. O nó `Aurora_BaseFace` conserva os
vértices, os UVs e o material facial da base, com escala uniforme de 0,90 e
translação para encaixe. Cabelos e acessórios das roupas permanecem nos seus
modelos. O relatório de cada skin registra a origem e o hash da malha facial;
os testes comparam a forma entre as cinco roupas e conferem que o albedo tem
os mesmos bytes da textura original. `base-face-comparison.png` mostra a base
e as cinco skins no renderizador do Godot.
O recorte protege regiões conectadas de cabelo antes de remover as feições
geradas, preservando mechas e franja completas. A cópia facial exclui os
fragmentos do cabelo e do chapéu antigos para evitar duas camadas sobrepostas
na testa, nas têmporas e junto aos acessórios.

Para reconstruir, decodifique o GLB original com glTF Transform e execute:

```powershell
gltf-transform dequantize Art3D/Source/AuroraSkins/scarlet-raw.glb scarlet-decoded.glb
blender --background --python-exit-code 1 --python tools/blender/build_aurora_skins.py -- --skin scarlet --source scarlet-decoded.glb --output Art3D/Aurora/Skins/scarlet.glb --archive Art3D/Source/AuroraSkins
godot --headless --editor --path . --import
godot --path . res://tests/aurora_skins_3d_preview.tscn -- --output=C:/Temp/aurora-skins
```

`SkinCatalog3D` define IDs permitidos, caminhos e preferências locais;
`SkinPicker3D` oferece a lista e as setas na seleção e no lobby. Os snapshots
carregam apenas o ID da aparência. O anfitrião valida personagem e fase da partida;
trocar a roupa não reinicia o estado de combate nem a build.

O companheiro da especialização **Matilha** fica em `PackWolf/PackWolf.glb`.
É um lobo cinza estilizado, com coleira verde e medalha, gerado no Tripo HD v3.1:
19.498 triângulos, texturas PBR 2K, altura total de 0,90 m, rig de 18 ossos e
clipes `idle`, `run`, `attack` e `howl`. As fontes preservadas, Blender editável,
prompt e proveniência ficam em `Source/PackWolf`.

```powershell
blender --background --python tools/blender/build_pack_wolf.py -- --source Art3D/Source/PackWolf/PackWolf-decoded.glb --output Art3D/PackWolf/PackWolf.glb
godot --path . res://tests/specializations_3d_preview.tscn --resolution 1280x720 -- --output=C:/Temp/talentos
```

`SpecializationPresentation3D` anima o companheiro e apresenta torreta e drone
do Mecânico. A posição e os comandos do lobo e os dispositivos vêm do estado
autoritativo; a apresentação não aplica dano. Corrente Elétrica usa segmentos
emissivos entre os pontos da descarga, e a Tempestade tem avisos de área próprios.
`TalentTree3D` guarda os kits e 84 escolhas; os aliases de animação são criados em
bibliotecas locais de cada ator, preservando os clipes e modelos aprovados.

**Gandalfalo** usa a opção 5 aprovada, **Sábio Errante**, com óculos, barba grisalha,
chapéu dobrado, manto azul-petróleo, bolsa de couro e cajado com cristal azul.
O modelo Tripo HD v3.1 tem 28.980 triângulos e texturas PBR 2K. O rig local tem
18 ossos e 21 clipes, incluindo preparações de Lança de Gelo e Nevasca e gestos
próprios para Estilhaçar e Armadura Glacial. A altura, incluindo o chapéu, é 1,80 m.
O cajado tem vínculo rígido à mão e costuras coincidentes compartilham pesos.
As fontes originais, Blender editável, prompt dos ícones, proveniência e capturas
reais do Godot ficam em `Source/Gandalfalo`. Reconstrução:

```powershell
blender --background --python tools/blender/build_gandalfalo.py -- --source Art3D/Source/Gandalfalo/Gandalfalo-decoded.glb --output Art3D/Gandalfalo/Gandalfalo.glb
godot --headless --editor --path . --import
godot --path . res://tests/gandalfalo_3d_preview.tscn --resolution 1280x720 -- --output=C:/Temp/gandalfalo
```

Tiagolas, Aurora, Sir Gura, Charger, Luluzinha (`Lulu`) e Téo (`Teo`) usam a
prancha de arte aprovada em `Source/Unified/approved-lineup.png`. Os modelos
foram gerados no Tripo HD v3.1 a partir das referências individuais estilizadas,
com cerca de 29 mil triângulos e texturas PBR 2K por herói.

Aurora tem proporções infantis, expressão séria e 1,18 m incluindo o chapéu.
Os demais têm entre 1,75 m e 1,85 m. Sir Gura mantém a cabeça careca, barba,
capa vermelha e escudo com leão. Charger tem cabelo ruivo, martelo, capa verde
azulada e escudo solar. Téo substitui o manequim inicial por um humano com
cabelo cacheado, óculos, avental, tanques, arma de rebites e Baliza.

Jefferson substitui a sentinela provisória. A referência preserva o desenho do
mago 2D e usa o acabamento do elenco: chapéu torto, olhos vermelhos, rosto
encoberto, armadura escura, manto violeta e cajado. O modelo Tripo HD v3.1 tem
33.638 triângulos, PBR 2K, tecidos foscos, olhos e cristal emissivos e 2,65 m.
O cajado é separado da roupa antes da aplicação de pesos. O rig possui 20 ossos:
16 corporais, dois sockets de magia e dois controles do manto.

Seus 15 clipes são `idle`, `run`, `attack`, `prepare_rupture`, `rupture`,
`prepare_lance`, `lance`, `prepare_channel`, `channel`, `interrupted`, `hit` e
`death`, `backpedal`, `strafe_left` e `strafe_right`. Preparações acompanham os tempos de 2,0 / 1,6 / 4,0 s do servidor;
cancelar Cataclismo troca imediatamente para a reação de interrupção.
Os avisos respeitam a área real de Ruptura e Lança. A runa pequena do
Cataclismo indica a conjuração; a habilidade causa dano global, como informa o HUD.
Animação e efeitos não aplicam dano. O estado dos ossos usa a mesma duração e
sequência replicadas dos heróis, inclusive para jogadores que entram durante o cast.

As referências, fontes originais preservadas, Blender editável e proveniência
ficam em `Source/Jefferson`; o GLB e texturas usados no jogo ficam em `Jefferson`.
Reconstrução e demonstração:

```powershell
& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --python tools/blender/build_jefferson.py -- --source Art3D/Source/Jefferson --output Art3D/Jefferson
godot --headless --path . res://tests/jefferson_3d.tscn
godot --path . res://tests/jefferson_3d_showcase.tscn --resolution 1280x720 --write-movie C:/Temp/jefferson.avi --fixed-fps 30 -- --output=C:/Temp/jefferson-frames
```

Os rigs têm 16 ossos corporais e dois sockets de equipamento (`WeaponR` e
`WeaponL`). Cada herói tem de 19 a 22 clipes: locomoção, reação, morte, um ataque
básico próprio, suas quatro habilidades e preparações para as conjurações.
Os aliases antigos (`cast`, `shoot`, `cross` etc.) continuam disponíveis para
as ferramentas de poses. O Blender produz os pesos e keyframes localmente.

- Tiagolas alterna as espadas nos contatos de 120 e 300 ms; Corte, Guarda,
  Passo e Dança têm movimentos próprios e rastros que seguem as lâminas.
- Aurora prepara o cajado, libera o projétil sombrio e usa gestos distintos
  para as duas maldições e Soul Reap, com runas e partículas no alvo.
- Sir Gura combina espada e escudo em ataque, Cleave, avanço e proteção,
  com giro contínuo durante Bladestorm.
- Charger usa o martelo nos golpes e Judgement; Holy Light, Consecration e
  Divine Dawn têm preparações, gestos e efeitos sagrados separados.
- Luluzinha prepara a mira, dispara flechas com recuo e ergue o arco para
  Arrow Rain. A área recebe flechas que caem dentro do raio de dano real.
- Téo aponta e recua a arma, instala a Baliza e opera pressão e Sobrecarga,
  com preparações próprias de 350, 450 e 550 ms conforme o kit existente.

A locomoção é gerada por IK de duas articulações no Blender. A fase de apoio
compensa o deslocamento real do corpo; a fase de balanço levanta o pé e prepara
a próxima passada. Os ciclos usam a altura de cada rig, com cadência própria da
Aurora e caminhada de 1,35 m/s do Jefferson. Corrida, recuo e deslocamentos
laterais usam as mesmas fases para permitir mistura entre direções.

A AnimationTree combina pernas e pelve direcionais com o ataque do tronco.
Um BlendSpace2D usa a velocidade real no espaço local do personagem, replicada
nos snapshots. TimeScale acompanha a velocidade, incluindo as investidas;
na diagonal, a cadência compensa o encurtamento da passada na mistura dos clipes.
TimeSeek reinicia a primeira passada ao sair do repouso. Transições de 60 ms
para ações e 100 ms para locomoção suavizam a mudança de postura. A preparação
visual dos básicos de Aurora, Luluzinha e Téo dura 65 ms; o projétil nasce na
arma já levantada e mantém o prazo de chegada do dano calculado no servidor.
O estado
replicado inclui duração, tempo restante e um contador que reinicia ataques
consecutivos e permite retomar uma conjuração em andamento ao entrar na sala.
Efeitos recebem alvo, ponto de chão e identificador da rodada; projéteis visuais
chegam no tempo calculado pelo servidor e não causam dano por conta própria.

O cajado e o escudo da Aurora, o arco e a arma de rebites são separados da
malha da roupa antes de receberem pesos rígidos. O corpo do engenheiro usa
transições suaves entre braço, avental e mochila. A seleção dos escudos
usa o plano da face azul para incluir a borda dourada inteira. Cabeças e botas
mantêm seus volumes. O fator metálico comum de 0,5 preserva a leitura da pintura
na iluminação da arena, mantendo os mapas PBR e suas diferenças por material.

## Fontes e reconstrução

Cada pasta de runtime contém `<Hero>.glb` e suas texturas importadas. Em
`Source/Unified`, cada herói possui a entrega `-raw.glb`, a entrada decodificada
`-decoded.glb` e o projeto editável `-animado.blend`. `provenance.json` registra
os modelos e tarefas de origem; `reference-sha256.json` identifica as referências.
As fotos originais não são incluídas. Os modelos originais do usuário e as fontes
da primeira versão do protótipo são preservados.

Com Blender 5.3 no PATH, a partir da raiz do repositório:

```powershell
blender --background --factory-startup --disable-autoexec --python-exit-code 1 --python tools/blender/build_unified_roster.py -- --source Art3D/Source/Unified --output Art3D
```

O comando lê as malhas decodificadas versionadas e reconstrói os seis projetos
Blender e GLBs. Para um único personagem, acrescente `--heroes Aurora`, por
exemplo. A reconstrução é local e não usa créditos do Tripo. `build-report.json`
registra as alturas, ossos e clipes exportados. As fontes usam `.gdignore`.
As curvas de combate ficam em `tools/blender/combat_animations.py`; os apoios,
o balanço dos pés e a solução de IK ficam em `tools/blender/locomotion.py`.

Escala: uma unidade Godot equivale a um metro; frente local -Z, altura +Y,
movimento XZ. Os clipes ficam no lugar; o servidor desloca o `CharacterBody3D`.
O controlador e a `AnimationTree` ficam fora dos GLBs. A colisão vertical,
nome e altura dos efeitos acompanham a escala, preservando os kits de combate.

## Qualidade de renderização

As barras de vida dos atores são projetadas em pixels pelo `ActorBars3D`,
abaixo da camada do HUD. O ponto de origem usa a altura de cada modelo;
zoom e distância não alteram a largura da barra. Quando dois cartões se
encontram, o layout os afasta e desenha uma linha até o personagem correspondente.
Objetos ocultos, fora da tela, atrás da câmera ou dormentes não exibem barras.

`HealthBar3D` compartilha o desenho entre HUD e personagens: vida atual/máxima,
absorção azul separada, rastro breve de dano e estado de derrota. Os valores vêm
do ator simulado ou do snapshot recebido, com limpeza visual entre rodadas.
Todos os controles ignoram o mouse para preservar a seleção e a mira do combate.
As capturas ficam em `Source/UI/HealthBars`; `health_bars_3d` verifica projeção,
zoom, sobreposição, dano, cura, escudo, snapshots e remoção de atores.

`DotStatus3D` reúne os DoTs ativos de todos os autores para o alvo correspondente,
além da Maldição da Lua da arena. `DotBadge3D` reaproveita os ícones das habilidades
e mostra a duração acima do preenchimento de HP. Efeitos de autores diferentes
usam chaves separadas; a marca EU/AL distingue duplicatas. A contagem vem da
simulação ou dos snapshots, com décimos nos últimos três segundos, remoção ao
expirar, morrer ou purificar e renovação sem duplicar ícones. Linhas extras
acomodam mais efeitos, e a projeção também evita as áreas ocupadas pelo HUD.
`dot_timers_3d` verifica essas regras de apresentação; `dot_timers_3d_network`
testa entrada tardia, reaplicação e reconexão em dois processos ENet.

`UI/Skills` contém doze atlas quadrados com quatro células cada: um para as
skills de cada herói, quatro para especializações e outro para ações comuns. A arte foi criada com a ferramenta
integrada de imagens; prompts completos, origem e hashes ficam em
`Source/UI/SkillIcons`; o atlas de gelo tem seu prompt em `Source/Gandalfalo`.
Os atlas `Blood`, `Guardian`, `Pack` e `Storm` têm prompts e hashes em
`Source/Specializations/provenance.json` e mantêm a mesma grade e molduras.
`TalentIcon3D` reaproveita essas artes para os 84 talentos, combinando a skill
afetada com símbolos vetoriais de cura, defesa, velocidade, área e ultimate.
`TalentPanel3D` desenha as conexões e destaca as escolhas com borda dourada e
confirmação. As descrições ficam em um tooltip compartilhado, acessível por
mouse ou foco do teclado, limitado à janela e sem capturar o mouse. A prévia
das quatro skills mostra custo, recarga e conjuração/canalização em seus tooltips.
Capturas nas três resoluções ficam em `Source/Specializations/Previews`; a
validação desta apresentação fica em `Source/Specializations/icon-ui-validation.json`.
As duas árvores aprovadas da Aurora ficam documentadas em `Source/AuroraSkills`.
Os talentos aprimoram o kit sem trocar o ultimate; a prévia das skills aplica
as mesmas alterações de custo, recarga, conjuração e descrição usadas pelo combate.
Assombrar e Shadow Bolt mantêm a esfera roxa escura que forma a caveira no trajeto;
Esfera do Caos usa uma versão 1,6× maior e um impacto em área. Cargas de Tormento
e Ruína orbitam Aurora; um anel sinaliza Transe, Epidemia e a janela de Véu.
Os clipes aprovados da Aurora são reaproveitados por aliases locais, preservando
o modelo original e suas fontes.
`SkillIcons3D` calcula as regiões pela resolução real do
atlas e segue a ordem das quatro habilidades em `HeroCatalog3D`. A barra e os DoTs
usam os mesmos recursos, com mipmaps, compressão VRAM de alta qualidade e recorte
de célula para preservar bordas e proporções.

`SkillSlot3D` mantém o botão nativo e seus comandos; os elementos visuais ignoram
o mouse. A máscara de recarga é desenhada sobre o ícone, preservando a tecla e
os textos. Nome, custo, recarga, disponibilidade e mira são atualizados a partir
do ator. Capturas do jogo e dos estados ficam em `Source/UI/SkillIcons/Previews`;
`skill_icons_3d` verifica as 28 associações, cliques reais, Dot Master, Baliza,
interrupção, consistência com DoTs e quatro tamanhos de janela.

`Scripts/3D/RenderQuality3D.gd` aplica MSAA 4×, filtragem anisotrópica 16×,
LOD menos agressivo, reflexos de céu procedural, SSAO discreto e tonemapping
ACES. A luz principal é quase neutra e há preenchimento frio para melhorar a
separação das peças. Os parâmetros do viewport são restaurados ao sair do 3D.
Os materiais da seleção e dos atores usam a mesma filtragem; o servidor sem
janela não cria esses overrides de renderização.

As texturas continuam em 2K, com mipmaps e compressão VRAM de alta qualidade;
os mapas normais têm a importação apropriada para esse tipo de textura. As
malhas e suas identidades visuais permanecem as da prancha aprovada.

Referências: [antialiasing no Godot](https://docs.godotengine.org/en/stable/tutorials/3d/3d_antialiasing.html)
e [iluminação de ambiente](https://docs.godotengine.org/en/stable/tutorials/3d/environment_and_post_processing.html).

## Movimento, transições e câmera

O comando local é lido em cada passo de física. No cliente, alterações de direção,
alvo e ataque são enviadas imediatamente, com reenvio periódico a 20 Hz. O servidor
continua controlando posição, colisão, dano, recursos e conjuração. Não há previsão
de movimento no cliente. `facing_yaw` é a direção autoritativa; o giro exibido usa
interpolação exponencial, mais rápida durante ações, e os snapshots continuam com
o mesmo formato. A interpolação de posição no cliente também independe do FPS.

`MotionLean3D` aplica uma inclinação de até 3,2° ao tronco e uma compensação menor
à cabeça. Pelve e pés mantêm a pose de apoio. Dois ramos de locomoção sincronizados
combinam o corpo inteiro durante a corrida e apenas as pernas durante ataques,
sem reiniciar a passada em cada golpe. A cadência acompanha velocidade e direção;
as transições usam uma curva suave, com recuperação para idle em 180 ms. Os
contatos, projéteis, interrupções e durações autoritativas das skills permanecem
os mesmos. Os modelos, pesos e texturas das skins não foram regenerados.

`CameraRig3D` suaviza o zoom, limita a antecipação do movimento a 0,6 m e aplica
tremores curtos aos impactos fortes. A opção **Tremor da câmera** no HUD é salva
em `user://camera_3d.cfg`. A mira de habilidades de chão suprime os tremores. Troca
de rodada, saída da sala e substituição do cenário limpam os efeitos da câmera.

As arenas são exportadas como malhas combinadas. Por isso, o recorte de visibilidade
é feito por fragmento em `Occlusion3D.gdshaderinc`, compartilhado pelas superfícies
normais e luminosas. Só a região entre câmera e silhueta desaparece gradualmente;
o piso permanece opaco e o passe de sombras mantém a geometria original. Props
individuais com material padrão usam transparência por instância, sem alterar
materiais compartilhados. O recorte é local e não altera colisões.

`motion_camera_3d` verifica os sete heróis, giro independente do FPS, pés apoiados,
continuidade da passada, comandos imediatos, snapshots, resets, zoom, antecipação,
mira, preferências e oclusão. `camera_render_3d` usa Forward+ e compara imagens das
seis arenas com a cena congelada: exige alterações perto do personagem e mantém
piso, paredes distantes e sombras; restaurar o recorte recupera a imagem original.

## Verificação

Os sete heróis e as quinze roupas alternativas agora usam o esqueleto v2:
27 ossos nos perfis adulto/pesado e 31 na Aurora/Lulu, incluindo o cabelo.
Pescoço, clavículas, torção de braços/pulsos e palmas têm controles separados.
O Tiagolas recebeu também pesos anatômicos corrigidos no braço esquerdo e ligação
rígida da espada. A identidade, os materiais e as fontes aprovadas são mantidos.
Fontes de pesos, reconstrução e verificações ficam em [Source/RigV2](Source/RigV2/README.md).

```powershell
godot --path . res://tests/roster_3d_preview.tscn --resolution 1600x900 -- --output=C:/Temp/elenco
godot --path . res://tests/roster_3d_preview.tscn --resolution 1920x1080 -- --benchmark --output=C:/Temp/desempenho
godot --path . res://tests/unified_poses_3d.tscn --resolution 1024x720 -- --output=C:/Temp/poses
godot --path . res://tests/selection_3d_preview.tscn --resolution 1280x720 -- --output=C:/Temp/selecao
godot --path . res://tests/combat_3d_showcase.tscn --resolution 1280x720 --write-movie C:/Temp/combate.avi --fixed-fps 30 -- --output=C:/Temp/combate-frames
godot --path . res://tests/movement_3d_showcase.tscn --resolution 1280x720 --write-movie C:/Temp/movimentos.avi --fixed-fps 30 -- --output=C:/Temp/movimentos-frames
python tests/run_checks.py --godot <caminho-do-Godot> --network
godot --path . res://tests/camera_render_3d.tscn --resolution 960x540 -- --output=C:/Temp/camera-arenas
# Crie C:/Temp previamente para o gravador de vídeo.
godot --path . res://tests/motion_camera_3d_preview.tscn --resolution 1280x720 --write-movie C:/Temp/Tiagolas.avi --fixed-fps 30 -- --output=C:/Temp/motion-frames
```

As capturas exigem janela e usam o renderizador real do Godot. O teste de poses
aceita `--hero=<id>` para conferir um único modelo. A suíte automática verifica
os skins ligados aos esqueletos, animação dos ossos, altura infantil, habilidades,
movimento, seleção e multiplayer ENet, além das regressões do jogo 2D.
O benchmark registra a resolução efetivamente obtida e os tempos de GPU
mediano e p95; ele mede a cena de seis heróis, não o tempo total de um frame
durante uma partida completa.
`combat_animations_3d` verifica clipes, sockets, reinício de ataques, retomada
de conjuração, caminhada durante ataques, tempos de contato, destinatário da
cura, posição dos efeitos e rejeição de eventos de rodadas antigas.
`locomotion_3d` verifica os sete rigs: apoio no mundo nas quatro direções,
altura dos pés durante ataques, recuo e passos laterais, cadência da investida,
limpeza de velocidade na rodada e preparação visual dos projéteis. O teste
ENet verifica a velocidade recebida pelo cliente e as transições do boss.

## Acampamento

O Refúgio da Última Chama tem cenário e manequim originais, com fontes
`Art3D/Source/Camp/Camp.blend` e `CampDummy.blend`. Refaça os GLBs com
`blender --background --python tools/blender/build_camp.py -- --project .`.
O kit compartilha os helpers de `build_arenas.py`; fontes e evidências ficam
fora da importação. Veja [o fluxo de preparação](../docs/camp-3d.md).
