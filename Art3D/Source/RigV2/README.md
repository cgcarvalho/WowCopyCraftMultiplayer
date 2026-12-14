# Copycraft humanoid rig v2

All seven playable heroes and their fifteen alternate costumes use the same
control hierarchy. Adult/heavy profiles have 27 bones; Aurora and Lulu have 31,
including four hair controls. Their proportions, approved meshes, UVs, normals
and texture bytes are preserved. Sir Gura remains bald. Enemy rigs are unchanged.

The added controls are Neck, left/right Clavicle, UpperArmTwist, ForeArmTwist and
Palm. HairRoot anchors the three lower-strand hair controls where applicable.
The neck shares 35% of the original head motion; clavicles share 18% of arm motion.
The original controls are re-expressed relative to those parents, preserving
head, foot and weapon motion, clip names, durations and combat contact times.
Axial twist is distributed along the arm, while the palm controls allow later
grip adjustments. This is not individual finger articulation.

The optimization pass also removes unreachable GLB accessors and buffer views
after rig generation. The historical hashes in this directory describe the
original rig-v2 build; current distribution hashes and semantic comparisons are
recorded in `../Optimization`. Referenced geometry, image bytes, skin weights,
animation samples and sockets remain identical. `verify_rigs.py` compares
referenced storage and sampled poses, so moving a buffer view does not require
keeping an unused binary prefix. See `docs/optimization.md` for the build steps.

Tiagolas also needs an anatomical correction: the source left elbow/wrist were
on the wrong side of the body's depth, the left hand had no weighted vertices,
and the sword/waist plates inherited unrelated weights. His left arm and socket
are fitted to the existing mesh. `Tiagolas-heat-weights.npz` is a Blender bone-heat
reference, matched to unchanged source points within 0.05 mm. It replaces only
the affected region; the blade receives rigid WeaponL weights. No geometry is
regenerated, no face is transplanted, and the source art is not uploaded.

## Rebuild

The Blender model builders still author the source rig and its native clips.
Run this local post-process after exporting those models, before Godot import:

```powershell
python -m pip install -r tools/rigging/requirements.txt
python tools/rigging/upgrade_character_rigs.py --all --project . --backup C:/Temp/copycraft-rigs-original --report Art3D/Source/RigV2/build-report.json
godot --headless --path . --editor --quit
```

The original runtime files are saved before in-place changes. A v2 asset is
recognized and left intact. Geometry/image buffers and their accessors are kept;
only hierarchy, inverse binds, weights and the necessary animation channels are
appended. Regenerate the anatomical reference from the fitted Tiagolas rig with
`tools/blender/fit_humanoid_weights.py --source ... --rigid-bone WeaponL --output ...`
through Blender's background Python runner. This fits weights without exporting
or recompressing the character's art. A different master requires a new reference.

## Review

`rig_deformation_3d` checks all 22 runtime assets, skin binds, weight normalization,
neck influence and representative poses. The existing skin, locomotion, combat,
selection and multiplayer suites remain in `tests/run_checks.py --network`.

`tools/rigging/verify_rigs.py --originals <backup> --report <file>` compares source
geometry, UVs, normals, images, clip durations and sampled control transforms.
`tools/rigging/review_roster.py --godot <exe> --output <folder> --baseline <backup>`
captures front/profile/three-quarter, run, both contacts, casting and neck turns
from the real Godot renderer for every original/costume and its saved baseline.
The old source archives describe the base rig; `build-report.json` records v2.
