# Charger alternate costumes

The five approved second-round concepts are implemented as `gladiator`, `winter`,
`dunes`, `brewmaster`, and `noble`. The original Charger model is preserved.
The shared skin selector handles preview, per-hero persistence, lobby changes,
authoritative multiplayer synchronization and reconnect.

## Sources and assembly

`*-reference.png` are the approved concepts. `*-raw.glb` preserve the native HD
masters and segmentation outputs; `provenance.json` records their task IDs and
hashes. Segmentation is used only to identify geometry regions. Runtime meshes
retain the original masters' 4096px color, normal and PBR maps.

All five costumes reuse the complete head, beard and ponytail from the
brewmaster master, with unchanged geometry, UVs, normals and textures. Individual
object offsets fit each collar. Hat regions remain separate from that identity.
The gladiator's bronze laurel is authored geometry with a solid metal material.

Use glTF Transform `dequantize` on both raw files before importing them in
Blender. Then run `tools/blender/build_charger_skins.py` with `--source`, `--parts`,
`--config`, `--head`, `--output`, `--archive` and `--skin`. Each costume's config
contains local region labels, prop membership, garment weights and grip fits.
These labels describe the downloaded GLB, not a remote Studio parts catalogue.

`shared-head.glb` can be reproduced with the brewmaster decoded source/parts,
`head-config.json`, and `--skin head`. Runtime budgets are approximately 120,000
triangles, 27 runtime bones after the [v2 post-process](../RigV2/README.md),
and 21 source animations. Protection and Holy aliases are
provided by the existing character animation system. Hammer and shield are
bound to their respective hands.

The `.gdignore` excludes this archive from Godot imports and runtime exports.
Playable files live in `Art3D/Charger/Skins/`.

![The five finished costumes rendered in Godot](in-game.png)

## Validation

`tests/charger_skins_3d.tscn` covers the catalog, UI, persistence, shared head,
4K maps, animation aliases and preserved combat state. The network scene covers
late join, lobby changes, invalid IDs, hero switching and reconnect.
`tests/charger_skins_3d_preview.tscn` captures actual Godot models in movement,
attacks, casts and death, plus the selector at three window sizes.

The regression run also exposed mixed legacy import settings on Aurora's shared
head textures. Those imports now explicitly use the same VRAM compression and
normal-map settings, avoiding appearance-dependent cache differences while
preserving every source image and model.
