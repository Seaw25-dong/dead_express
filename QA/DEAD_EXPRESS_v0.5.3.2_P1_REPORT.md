# DEAD EXPRESS V0.5.3.2 (PHASE 1 OF 4) — CORE TRAIN POLISH & UI FIXES REPORT

**Date:** 2026-12-15  
**Version:** `0.5.3.2-P1` (`versionCode 13`) · **Baseline:** `0.5.3.1` (`versionCode 11`)  
**Engine:** Godot 4.7.2 (`GL Compatibility` / Android `ARM64-v8a`)  
**Target Device:** Samsung Galaxy Z Fold 6 (60 FPS preferred target)  
**Recoverable Backups:**  
- Pre-P1 workspace backup: `/root/.gemini/antigravity-cli/brain/35215276-e435-4003-a6c4-aaf8f0866cfe/scratch/dead_express_pre_p1_v0.5.3.2_backup.tar.gz` (`128 MB`)  
- Clean V0.5.3.1 baseline archive: `/root/.gemini/antigravity-cli/brain/c08551fd-91c8-43c3-9959-57fa4de33317/scratch/dead_express_v0.5.3.1_backup.tar.gz` (`133 MB`)

---

## 1. SCOPE COMPLIANCE VERIFICATION

Per Phase 1 constraints, the project was cleanly restored to the V0.5.3.1 baseline first, and **zero** exterior environment files were modified:
- `scripts/exterior_world.gd`: **IDENTICAL** to V0.5.3.1 (MD5 `f95dd1b2807b5f63a8e95bfb66caf15e`)
- `assets/backgrounds/bg_*.jpg` (all 5): **IDENTICAL** to V0.5.3.1
- `assets/textures/wasteland_ground.png`, `track_ballast.png`, `forest_midground.png`, `horizon_ruins_far.png`: **IDENTICAL** to V0.5.3.1
- Train configuration preserved: 1 rightward-facing locomotive + 1 furnished double-deck living carriage + 6 empty double-deck carriages (8 units, 14 functional floors); no GLB models regenerated or replaced.

---

## 2. IMPLEMENTED PHASE 1 FIXES

### 2.1 Individual Locomotive & Carriage Material Correction
- **Investigated Root Cause:** Per-model pixel audit of all 8 extracted `assets/models/*_ORM_*.jpg` textures revealed severe low-roughness green channels in `locomotive` (`avg G = 89.5/255`, `99.8% < 0.55`), `carriage_3` (`avg G = 101.3`, `89.9% < 0.55`), `double_decker_living_car` (`avg G = 132.7`, `71.2% < 0.55`), `carriage_2` (`avg G = 129.4`, `70.6% < 0.55`, `Metal max = 234`), and `carriage_4` (`avg G = 139.9`, `33.7% < 0.55`, `Metal max = 226`). Because Godot multiplies `StandardMaterial3D.roughness × ORM.g`, scalar clamping alone still left glossy plastic highlights.
- **Individualized Calibration:** Applied per-unit non-destructive G (Roughness) and B (Metallic) LUT curves while preserving 100% of Red (Ambient Occlusion), Color albedo weathering, and NormalGL detail:

| Unit ORM Texture | Before `Rough(G)` Avg (`<0.55%`) | After `Rough(G)` Avg (`<0.55%`) | After `Metal(B)` Max | Material Profile |
|---|---|---|---|---|
| `locomotive_ORM` | `89.5` (`99.8%`) | **`195.9` (`0.0%`)** | `96` | Heavy weathered diesel steel |
| `carriage_3_ORM` | `101.3` (`89.9%`) | **`202.4` (`0.0%`)** | `109` | Matte rusted/painted steel |
| `double_decker_living_car_ORM` | `132.7` (`71.2%`) | **`214.1` (`0.0%`)** | `68` | Warm matte timber/painted interior |
| `carriage_2_ORM` | `129.4` (`70.6%`) | **`211.9` (`0.0%`)** | `135` | Weathered iron, specular spikes tamed |
| `carriage_4_ORM` | `139.9` (`33.7%`) | **`214.7` (`0.0%`)** | `140` | Weathered steel, chrome spikes tamed |
| `carriage_5_ORM` | `174.0` (`13.6%`) | **`223.2` (`0.0%`)** | `80` | Preserved dark matte weathering |
| `carriage_6_ORM` | `171.8` (`22.5%`) | **`222.5` (`0.0%`)** | `75` | Preserved dark matte weathering |
| `railway_living_car_ORM` | `167.4` (`13.2%`) | **`221.3` (`0.0%`)** | `140` | Preserved dark matte weathering |

- **Per-Unit PBR Bounds (`systems/train_assembly.gd`):** Updated `_enhance_carriage_materials(node, car_id)` to tune `roughness`, `metallic`, and `metallic_specular` individually per unit (`locomotive`: `metallic <= 0.28, spec <= 0.24`; `living_double_decker`: `metallic <= 0.16, spec <= 0.18`; `carriage_2..6`: `metallic <= 0.20, spec <= 0.20`) without replacing any original textures or shaders.
- **Train/Character Mobile VRAM Optimization:** Enabled ETC2/ASTC VRAM compression (`compress/mode=2`) + mipmaps on the remaining 15 train and character `.import` files (`locomotive_*`, `double_decker_living_car_*`, `railway_living_car_*`, `tomasz_kowalski_*`, `elena_markovic_*`), shrinking APK size by **`-28.42 MB`** (`-18.5%`) vs V0.5.3.1 while keeping all Color maps at `2048px`.

### 2.2 All 7 Inter-Unit Carriage Connections (`systems/train_assembly.gd`, `systems/train_navigation.gd`)
- **Investigated Root Cause:** In V0.5.3.1, the physical `GangwayWalkwayPlate` (`1.22m` span, top surface `2.5cm` off midpoint) did not match `TrainNavigation`'s `2.90m` linear gangway edge (`lr.max_x → rr.min_x`), causing up to `11.6cm` vertical foot clipping on the `0.46m` rise into the Locomotive, while `walk_z` (`0.85..0.96m`) intersected `GangwayHandrail` (`z = 0.96m`), and couplers lacked 3D physics colliders and stanchions.
- **Actual Fixes Across All 7 Connections (`MechanicalCouplerGangway_0..6`):**
  - Built floor-aligned modular gangway bridges (`GangwayWalkwayPlate`, `thickness = 0.12m`, top surface passing flush through `(left_thresh_x, left_floor_y)` and `(right_thresh_x, right_floor_y)`), paired with threshold lips (`GangwayThreshold_L/R`), top handrail (`GangwayHandrail`, `z = 1.08m`), protective mid-rail (`GangwayMidRail`), left/right vertical stanchions (`GangwayStanchion_L/R`), doorway frame jambs (`GangwayDoorJamb_L/R`), rear bulkhead, roof canopy, accordion bellows, hoses, and overhead vestibule lamp.
  - Added exact-transform `StaticBody3D` (`GangwayCollisionBody`) with `WalkwayFloorCollider` and `ProtectiveRailCollider` on all 7 connections.
  - Exported `gangway_specs` (`get_gangway_specs()`, `get_gangway_surface_y()`) directly into `TrainNavigation`, routing survivors along `walk_z = 0.68m` (`0.40m` safely behind the front handrail) flat to each doorway threshold and then flush along the sloped steel walkway (`0.0000m` measured vertical error across all 7 crossings).

### 2.3 Carriage Labels & Overview Projection (`scripts/main.gd`, `scripts/camera_rig.gd`)
- **Investigated Root Cause:** Partially off-screen carriage anchors (`sp.x < 0` with `sp.x + bsz.x * 0.35 >= 8.0`) bypassed visibility hiding and got clamped onto `x = 8px` by `_push_rect_outside_hud()`; shrinking text in Overview left stale button widths; `sel_sig` ignored locale/custom-name changes; and `OVERVIEW_MAX_ORTHO_SIZE = 62.0` clipped the 8-unit train (`107.3m`) on unfolded Galaxy Z Fold 6 displays (`2160×1856`).
- **Actual Fixes:**
  - Enforced strict in-viewport anchor hiding (`sp.x < edge_pad_x` or `sp.x > vp_size.x - edge_pad_x`) so off-screen carriage labels hide immediately with zero edge clamping/stacking.
  - Applied explicit `badge.size = bsz`, multi-pass horizontal & HUD anti-overlap checks, and live locale + custom-name cache invalidation.
  - Preserved simplified short codes (`T7..T1, ĐM` / `C7..C1, LOCO`) in Full Train Overview and detailed/custom localized names when focusing individual carriages (down to `cam.size >= 5.6`).
  - Raised `OVERVIEW_MAX_ORTHO_SIZE` (`62.0 → 102.0`, keeping normal gameplay zoom capped at `15.8`) so Full Train Overview frames `100%` of the 8-unit train on both folded and unfolded Galaxy Z Fold 6 screens.

---

## 3. VALIDATION RESULTS (`PASS` / `FAIL` / `BLOCKED` / `NOT TESTED`)

**Honesty Notice:** No physical Android device was attached via ADB (`adb devices` empty / daemon unreachable). Therefore, on-device visual quality (matte material appearance, visual gangway aesthetics, live touch feel) and Galaxy Z Fold 6 runtime 60 FPS performance are classified **NOT TESTED** — zero visual or FPS claims are made from headless tests alone.

| Check | Classification | Evidence |
|---|---|---|
| Scope constraint: zero exterior environment/background/weather/biome edits | **PASS** | Byte-for-byte MD5 match against V0.5.3.1 backup (`10/10` exterior files identical) |
| Headless full regression + Phase 1 automated test suite (`tests/test_dead_express.gd`) | **PASS** | **`148 / 148 PASS`** (`0` failures, `0` script parse errors) |
| Per-unit ORM & PBR material audit (original textures preserved, zero `<0.55` gloss) | **PASS** (asset/headless) / **NOT TESTED** (Android visual) | `8/8` ORM histograms (`0.0%` `<0.55` gloss) + `7/7` GLB surface override audit |
| All 7 inter-unit gangways: structure, 3D colliders & continuous survivor traversal | **PASS** (headless/physics) / **NOT TESTED** (Android visual) | End-to-end `C7 → Loco` walk crossed `7/7` gangways, `max Y error = 0.0000m`, `safe Z clearance = true` |
| Carriage labels: pan/zoom off-screen hiding, custom names, localization & Overview (`1280×720` + `2160×1856`) | **PASS** (headless) / **NOT TESTED** (Android visual) | All 8 carriage focus checks (`0` edge clamps/overlaps) + unfolded Overview `111.3m >= 107.3m` (`8/8` clean badges) |
| Save/load compatibility (V0.5.2 schema v4 migration & V0.5.3/V0.5.3.1 schema v5) | **PASS** | Verified in `test_dead_express.gd` (`0` duplication, custom names & positions preserved) |
| Galaxy Z Fold 6 live runtime FPS (60 FPS target) & visual appearance | **NOT TESTED** | No physical Android device attached via ADB |
| Signed ARM64-v8a P1 test APK export & signature continuity | **PASS** | `aapt2 dump badging`, `apksigner verify`, ZIP payload audit |

---

## 4. TEST BUILD EXPORT & SIGNATURE VALIDATION

- **Output APK:** `/storage/emulated/0/Download/Dead Express/BUILDS/DEAD_EXPRESS_v0.5.3.2_P1.apk`
- **File Size:** `125,373,093 bytes` (`119.57 MB`, `426` ZIP entries — **`-28.42 MB` smaller than V0.5.3.1**)
- **Previous APKs Preserved:** All 12 previous APKs (`v0.1.0` through `v0.5.3.2`) remain untouched in `BUILDS/`.
- **Badging (`aapt2 dump badging`):** `com.seaw.deadexpress` · `DEAD EXPRESS` · `versionName='0.5.3.2-P1'` · `versionCode='13'` · `arm64-v8a` · `minSdk 24` / `targetSdk 36`
- **Signature (`apksigner verify --verbose --print-certs`):** **`Verifies`** (v2: `true`, v3: `true`, preserved SHA-256 `46506638fd4063551dfcdfeab5dd010c90a36cc86f38bd914d11f77c9db09641`)
- **Excluded Payload Cleanliness:** `0` leaked files from `MODELS/`, `REFERENCES/`, `BACKGROUNDS/`, `REFS/`, `QA/`, `BUILDS/`, or `tests/`.
