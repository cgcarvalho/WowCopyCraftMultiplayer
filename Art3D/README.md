# Tiagolas 3D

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

Escala: 1 unidade Godot = 1 metro; altura do modelo 1,8 m. Frente local: -Z;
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
```

As capturas usam o renderizador real do Godot e exigem janela/renderização, sem
`--headless`. Os testes automáticos de gameplay e rede podem rodar headless.
