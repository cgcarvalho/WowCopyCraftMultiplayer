# Lulu alternate costumes

The five approved concepts are implemented as `corsair`, `ronin`, `solar`,
`nomad` and `astral`. The original Lulu runtime model remains available.
The VISUAL selector saves per-hero preferences and synchronizes lobby changes,
late joins and reconnects through the host.

## Head and neck correction

The first implementation transplanted the original Lulu head onto the five
costumes. Its shirt-shaped neck cut did not match their collars and produced
visible openings and jagged skin. The corrected runtime models retain each
approved costume master’s **integrated face, hair, neck and torso**, with its
original 4096px PBR maps. No source head surfaces are removed or replaced.
The archived `shared-head.glb` and head extraction files document the first
implementation; the corrected runtime builder does not use them.

The neck now transitions smoothly between Spine2 and Head. Collars and capes
follow the torso; headwear follows the head. Face and chest remain in one mesh,
with welded UV-seam weights. Bow, held arrow and quiver remain separate and
rigidly bound to LeftHand, RightHand and Spine2. The source rig has 18 bones;
the [v2 runtime post-process](../RigV2/README.md) upgrades it to 31 controls.
The 21 native clips support Precision and Pack, including both ultimate choices.
Runtime models contain approximately 108,000–111,000 triangles, with LODs,
mipmaps and explicit VRAM texture compression.

## Sources and rebuild

`*-reference.png` are the approved concepts. `*-master.glb` are decoded,
unmodified 4K masters converted from Tripo's embedded Blender FBX exports.
`*-parts.glb` identify local geometry regions; their resampled materials are
never used. `provenance.json` records the source IDs and hashes without signed
URLs or upload grants. `.gdignore` excludes this archive from Godot exports.

With Blender 5.3, rebuild a costume using:

```powershell
blender --background --python-exit-code 1 --python tools/blender/build_lulu_skins.py -- `
  --source Art3D/Source/LuluSkins/corsair-master.glb `
  --parts Art3D/Source/LuluSkins/corsair-parts.glb `
  --config Art3D/Source/LuluSkins/corsair-config.json `
  --reuse-textures --output Art3D/Lulu/Skins/corsair.glb `
  --archive Art3D/Source/LuluSkins --skin corsair
```

`--reuse-textures` references the existing runtime textures, preserving their
bytes and import settings while replacing geometry and skin weights. Omit it
when creating a new output without existing texture files. Configs contain
head regions, neck blend heights, equipment membership and garment/grip fits.

## Validation

`tests/lulu_skins_3d.tscn` checks the catalog, UI, saved preferences, 4K maps,
geometry budgets, rigid equipment and preserved kit state. It now also follows
actual triangles and weights from the jaw to the chest, detecting detached necks.
The network scene tests late join, lobby changes, combat rejection and reconnect.
`tests/lulu_neck_preview.tscn` captures all six appearances in close-up from front,
side and three-quarter views, plus running, cast preparation and attacks.
`tests/lulu_skins_3d_preview.tscn` covers the full model, movement and responsive UI.

See `validation.json` for the latest verification results.

![Corrected runtime costumes in Godot](in-game.png)
