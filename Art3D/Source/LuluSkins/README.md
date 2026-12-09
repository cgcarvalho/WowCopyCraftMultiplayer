# Lulu alternate costumes

The five approved concepts are implemented as `corsair`, `ronin`, `solar`,
`nomad` and `astral`. The original Lulu runtime model remains available.
The shared VISUAL selector previews the real 3D model, saves each hero's choice
and synchronizes lobby changes, late joins and reconnects through the host.

## Identity and materials

All five costumes reuse the **unchanged original Lulu head and hair** from
`Art3D/Source/Unified/Lulu-decoded.glb`. Segmentation identifies which original
faces belong to the complete head, including the nose and neck. The shared
geometry, normals, UVs and original 2048px PBR maps are preserved. Small object
translations fit collars without reshaping the face or hair.

The costumes use HD v3.5 geometry and original 4096px PBR textures. Region guides
only identify clothing, weapons and generated heads; their resampled materials
are discarded. The Corsair hat and fitted Nomad hood remain on the head. Solar's
golden diadem is selected from the master using its metallic map, preserving its
source geometry while removing the generated hair underneath.

Bow, held arrow and quiver are separate meshes bound to LeftHand, RightHand and
Spine2. Sleeve, palm, grip and long-garment weights are fitted per costume.
The 18-bone rig and 21 native animation clips support Precision and Pack through
the existing ability aliases, including both ultimate choices. Runtime meshes
contain about 112,000–115,000 triangles, with generated LODs and mipmaps. Explicit
VRAM texture compression keeps the five detailed costumes practical in-game.

## Rebuild

`*-reference.png` are the approved concepts. `*-master.glb` are the decoded,
unmodified textured masters converted from Tripo's embedded Blender FBX exports.
`*-parts.glb` are segmentation guides. `provenance.json` records model/task/export
IDs, generation settings and hashes; it contains no signed URLs or upload grants.
Downloaded FBXs remain in the external task workspace. If downloading them again,
`tools/blender/prepare_tripo_fbx.py` converts FBX to the archived GLB format.

With Blender 5.3, rebuild a costume using:

```powershell
blender --background --python-exit-code 1 --python tools/blender/build_lulu_skins.py -- `
  --source Art3D/Source/LuluSkins/corsair-master.glb `
  --parts Art3D/Source/LuluSkins/corsair-parts.glb `
  --config Art3D/Source/LuluSkins/corsair-config.json `
  --head Art3D/Source/LuluSkins/shared-head.glb `
  --output Art3D/Lulu/Skins/corsair.glb `
  --archive Art3D/Source/LuluSkins --skin corsair
```

Replace `corsair` for the other costumes. Rebuild the shared head with the original
unified source, `original-parts.glb`, `head-config.json` and `--skin head`.
The local `tripo_part_*` labels refer to the downloaded meshes; they are not an
authoritative remote Studio part catalogue. `.gdignore` excludes the source
archive from Godot imports and game exports.

## Validation

`tests/lulu_skins_3d.tscn` checks catalog isolation, preview, saved preferences,
shared head shape/UVs/textures, geometry budget and preserved live kit state.
Both talent trees and both ultimate choices are exercised for every appearance.
The network scene covers late join, lobby changes, combat rejection, hero changes
and reconnect. `tests/lulu_skins_3d_preview.tscn` captures actual Godot movement,
attacks, cast preparation and death, plus selection/lobby layouts at three sizes.

Final validation passed **4,308 checks in 66 suites**, including all 263 skin
checks and 20 real two-process skin synchronization checks. The native preview
passed at 1280×720, 960×540 and 800×600. `validation.json` and `validation.log`
record the complete regression result. The lobby layout now reserves space from
the actual costume row, preventing overlap at short window heights. Clothing UV
seams are welded separately from equipment, so a nocked arrow cannot inherit
the opposite hand's weights and bend during release.

![The five finished costumes rendered in Godot](in-game.png)
