**Optimization and refactoring pass**

Historical report: the 2D session UI and floating-number optimizations below
refer to the earlier shared project. That gameplay code is now retired; the active
project boots directly into 3D. See [the current entry and UI](home-screen-3d.md).

The pass preserves the approved character meshes, textures, combat rules and
animation contacts. It reduces repeated work and separates the parts that change
at different rates. The source baseline is commit `13233fc`.

| Audit item | Implementation |
|---|---|
| 1. Static HUD | Selector, phase and layout refresh only when their signature changes. Skill slots skip unchanged binds. 2D session UI compares structured values instead of serializing the roster/report every frame. |
| 2. Health/DoT bars | One target-indexed status collection per presentation frame; explicit refresh remains available to tools/tests. Hidden bars still clear cleansed effects. Layout and redraws follow actual changes. |
| 3. Skill queries | `ResolvedBuild3D` caches immutable stats and build-derived skills. Instant procs select separate variants; changing a build invalidates the cache, including in-place changes. |
| 4. Animation graphs | Aliases come from the pristine model library. State machines create direct crossfade edges when used, without preallocating every possible pair. Existing synchronized gait branches and pose seeking remain. |
| 5. Snapshots | `ArenaReplication3D` sends versioned dynamic arrays independently of reliable hero/skin/build definitions. Oversized frames use bounded disposable chunks, with reassembly and stale/revision checks. |
| 6. FX allocations | Immutable geometry and a shader material are shared. Color/alpha remain per instance. A bounded pool resets spell parts and lifetime. 2D floating numbers reuse labels and styles. Quality profiles bound simultaneous cosmetic effects. |
| 7. Weapon trails | `RibbonMesh3D` maintains one fixed surface and vertex/color buffers. Empty trails are hidden. Active samples update GPU buffer regions and their bounds. |
| 8. Responsibilities | `CombatActor3D` owns shared actor simulation; `Tiagolas3D` is a compatibility subclass. `ActorAnimation3D`, `ArenaCombat3D` and `ArenaReplication3D` isolate animation, damage/healing/threat, and wire encoding. |
| 9. Specialization actions | Skill-specific actions live in family strategies under `Scripts/3D/Kits`. Shared ticking/effect primitives remain in the kit base. The schema checks executor coverage. |
| 10. Shared definitions | Ability and passive metadata live under `Scripts/Data`, without requiring 2D gameplay classes. Explicit distance phrases avoid replacing unrelated damage numbers in tooltips. |
| 11. Asset tooling | A versioned character manifest supplies dimensions and generated Godot constants. Blender and rig tools share GLB I/O. Verification/review CLIs have import-safe main entry points. |
| 12. Regression workflow | Suite/glob selection, network-only execution, persistent logs, JSON and JUnit output; deterministic graphics choice for tests; pinned Godot/Python CI and a rig dependency lock. |
| 13. Graphics profiles | High preserves the previous viewport settings. Balanced/Low adjust MSAA, anisotropy, LOD, post effects, Shadow Bolt raymarch steps and cosmetic budget. The HUD persists the local selection. |
| 14. Renderless presentation | `--no-presentation-3d` suppresses UI, render meshes and cosmetic events while retaining animated skeletons/sockets and collisions. Existing headless visual-contract tests retain presentation by default. |
| 15. Asset/export footprint | GLBs drop unreachable animation storage after semantic verification. Runtime originals are backed up before promotion. Export excludes test/tool/source/preview folders. |

**Measured results**

The before/after CPU probe uses the same controlled headless scenario and engine
on the local computer. It is a routine benchmark, not a whole-game FPS result.
Cold first-use script/module loading is not represented as a speed improvement.

| Measurement | Before | After |
|---|---:|---:|
| HUD `_process`, six actors, menu hidden, median | 1,099 µs | 581 µs |
| Two players + boss, compressed snapshot | 883 bytes | 580 bytes |
| Same scenario, two Aurora DoTs | 1,017 bytes | 696 bytes |
| Two players + dormant boss + three gladiators | 1,132 bytes | 748 bytes |
| Charger clips after visiting all specs and returning to Protection | 35 | 25 |
| Full GLB file total, 24 runtime models | 354,596,616 bytes | 328,459,760 bytes |

Snapshots above contain 32–34% less payload, excluding transport headers and
other events. The HUD call took approximately 47% less CPU in this probe. Edges
are now allocated as needed, so there is no initial quadratic transition graph.
The asset reduction is 26,136,856 bytes of files; it is not a measured executable
or PCK saving, since imported resources can have a different representation.

Native graphics samples use Forward+ on an NVIDIA GeForce RTX 3070, three arenas,
three profiles, and 720p/1080p. The report records renderer CPU/GPU times and draw
calls, with 40 warmup frames and 80 measured frames per case. Rendering CPU time
excludes gameplay scripts. These results compare quality profiles on this machine;
they do not establish a before/after whole-game FPS improvement. See the
[Godot rendering measurement API](https://docs.godotengine.org/en/stable/classes/class_renderingserver.html).

Raw measurements, runtime hashes and verification summaries are archived under
`Art3D/Source/Optimization`. The earlier rig-v2 report remains a historical record.

**Validation**

The final local run passed all 70 suites and 4,646 checks, including 26 ENet
suites. Five Python asset tests, 25,783 rig/source comparisons and 24 native pixel
checks also passed. All 24 runtime models passed semantic equivalence checks;
a second compaction pass found zero further unreachable binary bytes. No texture,
Blender source or `.import` setting changed. See
[`validation.json`](../Art3D/Source/Optimization/validation.json) and
[`regression.json`](../Art3D/Source/Optimization/regression.json).

**Running checks**

```powershell
python tests/run_checks.py --list --network
python tests/run_checks.py --suite optimization_3d --suite '*kits_3d'
python tests/run_checks.py --network-only --suite '*3d_network'
python tests/run_checks.py --network --logs-dir reports/logs --report reports/regression.json --junit reports/regression.xml
python tests/test_asset_pipeline.py
python tools/asset_pipeline/profiles.py --check
```

Set `GODOT_BIN` or pass `--godot` when Godot is not on PATH. Network suites remain
sequential because the game uses fixed UDP ports. The runner forces High locally
without changing the saved user preference. The CI workflow uses Godot 4.7.1 and
Python 3.14.5; asset generation additionally uses Blender 5.3 and
`tools/rigging/requirements-lock.txt`.

CI caches `.godot/imported` by engine, platform and asset content, excluding
archival sources. Script registration and the import scan still run on every
checkout. The cache is saved after a successful import, independently of later
gameplay failures. The first cold Linux import took about fifteen minutes, so
the job allows forty minutes and offline suites allow up to 120 seconds there;
local defaults remain unchanged.

```powershell
godot --path . res://tests/performance_3d.tscn -- --output=reports/visual
godot --path . res://tests/performance_3d.tscn -- --quick --output=reports/visual-quick
godot --headless --path . res://Scenes/3D/Arena3D.tscn -- --no-presentation-3d --3d-solo
```

The graphics capture needs a real renderer; do not pass `--headless`. Renderless
mode keeps the host's normal gameplay/session semantics; it does not turn the
host player into a separate spectator-only dedicated-server role.

**Rebuilding and compacting models**

Edit `Art3D/Source/character-profiles.json`, then generate constants with
`python tools/asset_pipeline/profiles.py`. Run the existing Blender builder and
rig upgrader. Compact into a separate staging directory, comparing all reachable
geometry, images, weights, animation channels/samplers and metadata before any
promotion:

```powershell
python tools/asset_pipeline/audit_assets.py --derive-dir ../optimized-assets --report ../asset-audit.json
python tools/asset_pipeline/audit_assets.py --derive-dir ../optimized-assets --apply --backup ../runtime-backup-new --report ../asset-audit-applied.json
godot --headless --path . --editor --quit
python tests/run_checks.py --suite rig_deformation_3d --suite '*skins_3d' --suite '*animations_3d'
```

Use a fresh backup directory for a different source build. Unknown GLB extensions
are rejected instead of guessing their accessor/view references. Never prune the
archival source directly. Reimport must finish before running render or gameplay
checks against the new assets. No Windows executable is generated by this pass.

**Networking compatibility**

Both peers must update to this version. Reliable roster revisions supply static
identity; a dynamic frame for an unknown revision is ignored until its baseline
arrives. Incomplete chunks do not partially apply state and expire after 500 ms;
the next complete snapshot restores the latest state. Round and serial checks
continue to reject stale data. Cosmetic budgets never hide encounter telegraphs
or change authoritative damage, cooldowns, resource costs or projectile travel.
