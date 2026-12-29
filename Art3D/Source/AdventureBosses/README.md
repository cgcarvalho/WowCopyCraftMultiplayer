# Original adventure boss assets

The Forge Colossus and Storm Admiral are authored locally in Blender using the
project's existing mesh primitives, humanoid skeleton and combat authoring tools.
They do not reuse a player's face, portrait or Tripo identity.

- `ForgeColossus.blend`: plated furnace construct, glowing core, chimney pack,
  heavy hammer and purpose-authored hammer/furnace/overheat animations.
- `StormAdmiral.blend`: spectral naval commander, tricorn, split coat, beard,
  saber and purpose-authored broadside/tide/storm-mark animations.
- Runtime exports: `Art3D/ForgeColossus` and `Art3D/StormAdmiral`.

Rebuild with the installed Blender version:

```powershell
blender --factory-startup -b --python-exit-code 1 --python tools/blender/build_bosses.py -- --source Art3D/Source/AdventureBosses --output Art3D
```

Each exported GLB contains its own skeleton, materials and animation clips. Source
files and validation captures are excluded from game exports by the existing
source-folder exclusion. Import the generated GLBs in Godot before playing.

`Validation/high`, `Validation/balanced` and `Validation/low` contain native game
captures at 1280×720 and the 800×600 selection check. Test fixtures may place four
actors offline for repeatable visual inspection; four-process ENet verification
is recorded separately in the regression report.
