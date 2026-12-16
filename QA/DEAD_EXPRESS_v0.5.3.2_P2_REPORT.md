# DEAD EXPRESS V0.5.3.2 (PHASE 2 OF 4) — BACKGROUND CLEANUP, 3D RAILWAY & WORLD STREAMING REPORT

**Date:** 2026-12-15  
**Version:** `0.5.3.2-P2` (`versionCode 14`) · **Baseline:** `0.5.3.2-P1` (`versionCode 13`)  
**Engine:** Godot 4.7.2 (`GL Compatibility` / Android `ARM64-v8a`)  
**Target Device:** Samsung Galaxy Z Fold 6 (60 FPS normal play target, acceptable FPS in Full Train Overview)  
**Recoverable Backup:** `/root/.gemini/antigravity-cli/brain/35215276-e435-4003-a6c4-aaf8f0866cfe/scratch/dead_express_v0.5.3.2_p1_backup.tar.gz` (`128 MB`)

---

## 1. SCOPE COMPLIANCE & PRESERVED SYSTEMS

Phase 2 focused strictly on legacy background cleanup, Layer-5 modular 3D ground/railway geometry, deterministic chunk streaming with object pooling, and train movement synchronization:
- **Preserved:** Permanent 8-unit / 14-floor rightward-facing train, all Phase 1 fixes (per-model ORM & PBR material calibration, all 7 floor-aligned/collider-backed gangways, off-screen carriage label hiding & unfolded Overview framing), and all interior/survival/navigation/save systems.
- **Deferred to Phases 3 & 4 (Untouched):** 8 biome decorations, distant parallax scenery layers, atmospheric lighting rework, weather rework, and graphics preset rework.

---

## 2. `BACKGROUNDS/` ASSET USAGE AUDIT

All 7 files in `BACKGROUNDS/` were inspected individually and removed from the exterior background plane system:

| Source File (`BACKGROUNDS/`) | Dimensions | Disposition | Rationale & Action Taken |
|---|---|---|---|
| `1797335209335.jpg` | `1000×563` | **Rejected (Exterior BG)** | Perspective winter railway photograph with foreground rails; removed from exterior backdrop planes. |
| `1797335212341.jpg` | `1529×860` | **Rejected (Exterior BG)** | 1-point perspective industrial multi-track switchyard photo; caused duplicate tracks & vanishing-point conflict. |
| `AISelect_20261215_184639_ChatGPT.jpg` | `882×905` | **Rejected (Exterior BG)** | 1-point perspective autumn railway track photo; removed from exterior backdrop planes. |
| `AISelect_20261215_184645_ChatGPT.jpg` | `882×905` | **Rejected (Exterior BG)** | 1-point perspective ruined street/track photo; removed from exterior backdrop planes. |
| `AISelect_20261215_185253_ChatGPT.jpg` | `929×1455` | **Rejected (Exterior BG)** | 1-point perspective abandoned station photo with foreground tracks & oversized benches. |
| `AISelect_20261215_185236_ChatGPT.jpg` | `961×581` | **Rejected (Non-Exterior UI)** | Third-party copyrighted UI screenshot (*This War of Mine* Simple Workshop); strictly excluded from game & APK. |
| `AISelect_20261215_185244_ChatGPT.jpg` | `961×581` | **Reclassified (Surface Texture)** | Close-up ribbed/corrugated metal bellows photo; cropped cleanly to pure vertical corrugation and saved as seamless `512×512` VRAM-compressed `assets/textures/reclassified_corrugated_metal.jpg` for Phase 3 architectural surfaces (NEVER used as sky/background plane). |

**Legacy Nodes Removed from `scripts/exterior_world.gd`:** `ParallaxScenicFar`, `ParallaxForestMid`, `ParallaxDistantTerrain`, `RearTelegraphPoles`, `TrackVegetation`, `TrackDebris`, and `StationSurroundings`. Replaced with a clean, neutral `ProceduralSkyMaterial` placeholder sky/horizon backdrop (`active_background_path = ""`) so any ground or geometry gaps are immediately visible during Phase 2 testing.

**Reused & Optimized Layer-5 Surface Textures:** `assets/textures/wasteland_ground.png` and `assets/textures/track_ballast.png` upgraded to ETC2/ASTC VRAM compression (`compress/mode=2`) + mipmaps (`mipmaps/generate=true`).

---

## 3. LAYER 5 MODULAR 3D GROUND, RAILWAY & POOLED STREAMING ARCHITECTURE

### 3.1 Modular 24m Chunk Composition (`scripts/exterior_world.gd`)
Every pooled chunk (`CHUNK_WIDTH = 24.0m`) shares pre-built lightweight mesh & material resources (`6` draw calls/chunk, `cast_shadow = OFF`, **zero** `CollisionObject3D` or `NavigationRegion3D` nodes):
1. `WeatheredGround` (`PlaneMesh(24.0, 120.0)` at `y = -0.04m`, `z ∈ [-115.0 .. +5.0]`, integer `uv1_scale.x = 2.0`).
2. `ForegroundEmbankment` (`QuadMesh(24.0, 78.0)` pitched `-12°` at `(12.0, -38.20, 11.71)` — top edge tucked strictly at `(y = -0.05m, z = +3.60m)` beneath `WeatheredGround` with zero above-ground protrusion; bottom edge reaches `(y = -76.35m, z = +19.82m)`, eliminating all black voids beneath the train even in unfolded Galaxy Z Fold 6 Full Train Overview).
3. `TrackDirtShoulder` (open-ended trapezoidal `ArrayMesh` prism, `-X/+X/-Y` caps omitted → zero chunk-joint seams, integer `uv1_scale.x = 3.0`).
4. `TrackBallast` (open-ended sloped trapezoidal crushed-stone `ArrayMesh` prism, `6` triangles/chunk, `-X/+X/-Y` caps omitted → zero chunk-joint seams, integer `uv1_scale.x = 6.0`).
5. `RailwaySleepers` (`MultiMeshInstance3D` of `25` wooden sleepers per `24.0m` chunk at exact `0.960m` pitch → `25 × 0.96m = 24.000m`, zero seam across chunk boundaries).
6. `SteelRails` (single `ArrayMesh` containing both front `z = +0.77m` and back `z = -0.77m` matte steel rails, `RAIL_GAUGE = 1.54m`, top running surface strictly flush at `RAIL_TOP_Y = 0.240m`, open-ended for seamless rail welds and exact wheel-to-rail contact across all 8 railway units).

### 3.2 Object Pooling, Movement Sync & Save/Load Continuity
- **Pool Containers:** `RailwayChunkStream` (active chunks) and `RailwayChunkPool` (hidden idle pool). Chunks activate ahead on the RIGHT (`+X`) and recycle behind on the LEFT (`-X`) with a `±1` chunk hysteresis cushion; all active chunks (including hysteresis cushions) update `position.x = float(cidx) * 24.0 - _travel_x` in locked step.
- **Full Coverage Window:** Covers `min(train_min_x - 24m, cam_min_x - 30m)` through `max(train_max_x + 28m, cam_max_x + 36m)` (`[-157.1m .. +82.9m]` in Full Train Overview over the `[-92.6m .. +14.7m]` train). `scripts/main.gd` passes live `(cam_x, half_w)` via `exterior_world.set_camera_view()`.
- **Movement & Camera Independence:** Rightward train travel at `speed_mps` translates chunks coherently LEFT (`0.000m` drift when stationary or braked). Rapid camera panning and carriage switching update chunk coverage immediately without altering `_travel_x`.
- **Save/Load (`systems/game_state.gd`, `scripts/main.gd`):** Persists `environment_state.travel_x` cleanly inside schema v5 saves while maintaining 100% backward compatibility with V0.5.2 (v4), V0.5.3, V0.5.3.1, and V0.5.3.2-P1 saves.

---

## 4. VALIDATION RESULTS (`PASS` / `FAIL` / `BLOCKED` / `NOT TESTED`)

**Honesty Notice:** No physical Android device was attached via ADB in this environment. On-device visual inspection and live Galaxy Z Fold 6 FPS / frame-time measurements are honestly classified **NOT TESTED** — zero visual or 60 FPS claims are made from headless tests alone.

| Check | Classification | Evidence |
|---|---|---|
| Legacy background plane removal & reclassified corrugated metal surface | **PASS** (headless/asset) / **NOT TESTED** (Android visual) | `test_dead_express.gd` (`0` legacy photo/box planes, `active_background_path == ""`, `reclassified_corrugated_metal.jpg` verified) |
| Layer-5 24m chunk anatomy, seamless joints, `RAIL_TOP_Y=0.24m`, embankment bounds & zero physics/nav nodes | **PASS** (headless/geometry) / **NOT TESTED** (Android visual) | `test_dead_express.gd` (`25` MultiMesh sleepers/chunk, `24.000m` exact spacing, embankment `top <= -0.04m`, `bot <= -70m`, `0` colliders/nav) |
| Wheel-to-rail contact across all 8 railway units | **PASS** (headless/geometry) / **NOT TESTED** (Android visual) | `test_dead_express.gd` (`8/8` units flush on `RAIL_TOP_Y = 0.24m`, rail mesh `aabb.end.y = 0.240m`) |
| Stationary zero-drift, rapid carriage switching & Full Train Overview coverage | **PASS** (headless) / **NOT TESTED** (Android) | `test_dead_express.gd` (`0.000m` drift across `C7 ↔ Loco ↔ C4 ↔ Overview`, coverage `[-157.1..82.9]` > train `[-92.6..14.7]`) |
| Coherent leftward chunk motion, acceleration, cruising, braking & bounded object pooling | **PASS** (headless) / **NOT TESTED** (Android) | `test_dead_express.gd` (`dx = 3.0m → 12.0m`, brake drift `0.000m`, `5` recycles with `10` total allocated chunks) |
| Save/Load chunk state continuity & full regression (incl. all Phase 1 tests) | **PASS** | **`153 / 153 PASS`** (`0` failures; `travel_x = 136.1m` restored cleanly; all Phase 1 material/gangway/label & legacy save tests pass) |
| Galaxy Z Fold 6 live 60 FPS performance & visual gap/seam check | **NOT TESTED** | No physical Android device connected via ADB |
| Signed ARM64-v8a P2 test APK export & signature continuity | **PASS** | `aapt2 dump badging`, `apksigner verify`, ZIP payload audit |

---

## 5. TEST BUILD EXPORT & SIGNATURE VALIDATION

- **Output APK:** `/storage/emulated/0/Download/Dead Express/BUILDS/DEAD_EXPRESS_v0.5.3.2_P2.apk`
- **File Size:** `125,643,693 bytes` (`119.82 MB`, `428` ZIP entries)
- **Previous APKs Preserved:** All 13 prior builds (`v0.1.0` through `v0.5.3.2_P1`) remain intact in `BUILDS/`.
- **Badging (`aapt2 dump badging`):** `com.seaw.deadexpress` · `DEAD EXPRESS` · `versionName='0.5.3.2-P2'` · `versionCode='14'` · `arm64-v8a` · `minSdk 24` / `targetSdk 36`
- **Signature (`apksigner verify --verbose --print-certs`):** **`Verifies`** (v2: `true`, v3: `true`, preserved SHA-256 `46506638fd4063551dfcdfeab5dd010c90a36cc86f38bd914d11f77c9db09641`)
- **Excluded Payload Cleanliness:** `0` leaked files from `MODELS/`, `REFERENCES/`, `BACKGROUNDS/`, `REFS/`, `QA/`, `BUILDS/`, or `tests/`.
