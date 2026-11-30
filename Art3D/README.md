# Personagens 3D

Tiagolas, Aurora, Sir Gura, Charger, Luluzinha (`Lulu`) e Téo (`Teo`) usam a
prancha de arte aprovada em `Source/Unified/approved-lineup.png`. Os modelos
foram gerados no Tripo HD v3.1 a partir das referências individuais estilizadas,
com cerca de 29 mil triângulos e texturas PBR 2K por herói.

Aurora tem proporções infantis, expressão séria e 1,18 m incluindo o chapéu.
Os demais têm entre 1,75 m e 1,85 m. Sir Gura mantém a cabeça careca, barba,
capa vermelha e escudo com leão. Charger tem cabelo ruivo, martelo, capa verde
azulada e escudo solar. Téo substitui o manequim inicial por um humano com
cabelo cacheado, óculos, avental, tanques, arma de rebites e Baliza.

Os seis rigs locais têm 16 ossos e onze ações: `idle`, `run`, `dual_attack`,
`cross`, `dash`, `guard`, `spin`, `hit`, `death`, `cast`, `shoot`. O Blender
produz todos os pesos e keyframes; não foram solicitadas novas operações de
rig ou animação ao Tripo nesta revisão. As duas espadas do Tiagolas têm contatos
separados; arqueira e engenheiro têm gestos próprios de disparo.

Armas, arco, escudos e tanques recebem pesos rígidos. A seleção dos escudos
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

Escala: uma unidade Godot equivale a um metro; frente local -Z, altura +Y,
movimento XZ. Os clipes ficam no lugar; o servidor desloca o `CharacterBody3D`.
O controlador e a `AnimationTree` ficam fora dos GLBs. A colisão vertical,
nome e altura dos efeitos acompanham a escala, preservando os kits de combate.

## Qualidade de renderização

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

## Verificação

```powershell
godot --path . res://tests/roster_3d_preview.tscn --resolution 1600x900 -- --output=C:/Temp/elenco
godot --path . res://tests/roster_3d_preview.tscn --resolution 1920x1080 -- --benchmark --output=C:/Temp/desempenho
godot --path . res://tests/unified_poses_3d.tscn --resolution 1024x720 -- --output=C:/Temp/poses
godot --path . res://tests/selection_3d_preview.tscn --resolution 1280x720 -- --output=C:/Temp/selecao
python tests/run_checks.py --godot <caminho-do-Godot> --network
```

As capturas exigem janela e usam o renderizador real do Godot. O teste de poses
aceita `--hero=<id>` para conferir um único modelo. A suíte automática verifica
os skins ligados aos esqueletos, animação dos ossos, altura infantil, habilidades,
movimento, seleção e multiplayer ENet, além das regressões do jogo 2D.
O benchmark registra a resolução efetivamente obtida e os tempos de GPU
mediano e p95; ele mede a cena de seis heróis, não o tempo total de um frame
durante uma partida completa.
