# Personagens 3D

O elenco inclui Tiagolas, Aurora, Sir Gura, Charger, Luluzinha (`Lulu`) e Téo (`Teo`).
Os GLBs de runtime ficam em uma pasta por personagem. Há uma fonte `.blend`
editável para cada um em `Source`, com malha, materiais, pesos e ações.

Aurora usa a nova arte estilizada aprovada, com proporções infantis, expressão
séria e 1,18 m de altura incluindo o chapéu. Sua nova malha foi gerada no Tripo
HD v3.1, com PBR 2K, e recebeu um rig local de 16 ossos no Blender. Cajado e
escudo acompanham as mãos; o chapéu acompanha a cabeça. Colisão vertical,
nome e altura dos projéteis respeitam sua escala. Dano, alcance e recursos
continuam definidos pelo kit de combate.

As referências individuais dos seis heróis e a prancha aprovada ficam em
`Source/Unified`. Nesta etapa, somente o novo modelo da Aurora está integrado;
as referências dos outros cinco ainda não foram enviadas ao Tripo. A autorização
para esse envio permanece pendente. Não há fotos pessoais na pasta de fontes.

Para reconstruir a Aurora atual a partir da malha decodificada versionada:

```powershell
blender --background --factory-startup --disable-autoexec --python-exit-code 1 --python tools/blender/build_unified_roster.py -- --source Art3D/Source/Unified --output Art3D --heroes Aurora
```

`Source/Unified/Aurora-animado.blend` contém a malha, materiais, pesos e onze
ações editáveis. O script de reconstrução não faz chamadas ao Tripo. As fontes
anteriores permanecem em `Source`; os comandos antigos abaixo reproduzem a
primeira versão do protótipo, substituindo os GLBs de destino.

Na primeira versão, Aurora reaproveitava seu rig Tripo (65 ossos); Sir Gura, Charger e Lulu
usam os modelos originais do usuário com rigs locais de 16 ossos. Téo usa um
modelo inicial feito localmente, com camisa ocre, avental, óculos, tanques,
arma de rebites e Baliza, inspirado na arte 2D existente. Os rigs locais e todas
as novas animações são gerados no Blender, sem novas operações de rig no Tripo.

Os cinco novos personagens têm onze clipes: `idle`, `run`, `dual_attack`, `cross`,
`dash`, `guard`, `spin`, `hit`, `death`, `cast`, `shoot`. O controlador escolhe os
clipes conforme movimento, conjuração, disparo, habilidade, dano e morte. Os rigs
e pesos iniciais podem ser refinados nas fontes Blender sem alterar o combate.

Para reconstruir esses cinco personagens, indique a pasta dos GLBs originais:

```powershell
blender --background --factory-startup --disable-autoexec --python-exit-code 1 --python tools/blender/build_heroes.py -- --models C:/caminho/dos/modelos/outputs --aurora-rig Art3D/Source/Aurora-rig.glb --output Art3D
```

O script lê `SirGura.glb`, `Charger.glb` e `Luluzinha.glb`, aproveita o rig original
da Aurora versionado em `Source` e constrói o modelo do Téo. Ele salva cópias de
trabalho e exports em `Art3D`; os arquivos de entrada são preservados.

## Tiagolas

`Source/Tiagolas-rig.glb` é a cópia decodificada do rig Mixamo criado no Tripo a
partir do modelo original do usuário. `Source/Tiagolas-animado.blend` contém as
ações editáveis. `.gdignore` impede importar fontes e auxiliares como recursos
de runtime. Os arquivos da pasta de modelos original não são modificados.

`Tiagolas/Tiagolas.glb` é o recurso de runtime, com texturas PBR 2K, um esqueleto de
65 ossos, pele com pesos e nove ações: `idle`, `run`, `dual_attack`, `cross`,
`dash`, `guard`, `spin`, `hit`, `death`. Os clipes são criados no Blender pelo
script abaixo, com correções de pesos para botas e lâminas rígidas. O Tripo
forneceu o rig; as animações são keyframes do pipeline Blender versionado.

## Reexportar

Na raiz do repositório, com Blender 5.3 no PATH:

```powershell
blender --background --factory-startup --disable-autoexec --python-exit-code 1 --python tools/blender/animate_tiagolas.py -- --source Art3D/Source/Tiagolas-rig.glb --output Art3D/Tiagolas/Tiagolas.glb
```

O comando atualiza o `.blend` editável e o GLB. Para animações ajustadas manualmente,
edite uma cópia do `.blend` e exporte os mesmos nomes de ações, com NLA Tracks,
skinning e somente os objetos selecionados do personagem. Não inclua o estúdio
nem os objetos usados para desenhar os controles do rig.

Escala: 1 unidade Godot = 1 metro; Tiagolas tem 1,8 m e a Aurora atual, 1,18 m.
Frente local: -Z;
altura: +Y; movimento: XZ. Animações ficam no lugar; o servidor desloca o
CharacterBody3D, inclusive durante a investida. Os raios antigos são convertidos
por 0,01 (155 unidades → 1,55 m). Não há root motion de deslocamento.

O controlador e a AnimationTree são montados fora do GLB, em
`Scripts/3D/Tiagolas3D.gd`. Reimportar a arte não sobrescreve combate ou rede.
O importador extrai as texturas embutidas para a pasta do GLB; os arquivos
`.import` são versionados para manter a configuração de importação.

## Conferir visualmente

```powershell
godot --path . res://tests/preview_3d.tscn --resolution 1280x720 -- --output=C:/Temp/tiagolas-3d.png
godot --path . res://tests/poses_3d.tscn --resolution 512x512 -- --output=C:/Temp/tiagolas-poses
godot --path . res://tests/roster_3d_preview.tscn --resolution 1600x900 -- --output=C:/Temp/elenco
godot --path . res://tests/selection_3d_preview.tscn --resolution 1280x720 -- --output=C:/Temp/selecao-3d
godot --path . res://tests/unified_poses_3d.tscn --resolution 1024x720 -- --hero=Aurora --output=C:/Temp/aurora-poses
```

As capturas usam o renderizador real do Godot e exigem janela/renderização, sem
`--headless`. Os testes automáticos de gameplay e rede podem rodar headless.
