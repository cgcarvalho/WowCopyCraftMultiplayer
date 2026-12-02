# Aurora — modelo original restaurado

O modelo ativo vem de `C:/Users/Fabio/Documents/Codex/2026-11-28/usa/outputs/Aurora.glb`.
`Aurora-original.glb` é uma cópia exata desse arquivo estático, com as texturas
PBR originais. O SHA-256 fica em `provenance.json`. O arquivo da pasta do usuário
é somente leitura durante o processo e não é alterado.

`Aurora-animado.blend` contém a adaptação ao esqueleto atual: 18 ossos, encaixes
do cajado e do escudo e 21 animações de movimento, combate e preparação de magias.
A escala usada no jogo continua em 1,18 m, incluindo o chapéu. As 29.410 faces e
os materiais do original são preservados. Pesos coincidentes nas costuras evitam
que cortes de UV e equipamentos separados se abram durante os movimentos.

Para reproduzir a exportação, na raiz do projeto, usando Blender 5.3:

```powershell
blender --background --factory-startup --python tools/blender/restore_aurora.py -- --source Art3D/Source/RestoredAurora/Aurora-original.glb --output Art3D/Aurora/Aurora.glb --archive Art3D/Source/RestoredAurora
```

O script utiliza as animações de `tools/blender/combat_animations.py` e
`tools/blender/locomotion.py`. A variante anterior e suas fontes continuam no
histórico do Git e em `Art3D/Source/Unified`. `aurora-preview.png` e
`roster-preview.png` são capturas do modelo restaurado no Godot.
