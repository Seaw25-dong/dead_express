# DEAD EXPRESS V0.5.3 — THE MOBILE BASE ENGINEERING REPORT

**Date:** 2026-12-15  
**Version:** `0.5.3` (`versionCode 10`) · **Previous Version:** `0.5.2` (`versionCode 9`)  
**Engine:** Godot 4.7.2 (GL Compatibility / Android ARM64-v8a)  
**Target Device:** Samsung Galaxy Z Fold 6 (60 FPS preferred / 30 FPS min demanding scenes)  
**Backup Checkpoint:** `/root/.gemini/antigravity-cli/brain/163c7536-5774-4285-93be-9a4032ee1406/scratch/dead_express_v0.5.2_backup.tar.gz` (41 MB)

---

## 1. EXECUTIVE SUMMARY

DEAD EXPRESS V0.5.3 upgrades the train from a 2-unit composition into a **permanent 8-unit customizable mobile survival base** (`Carriage 7 → Carriage 6 → Carriage 5 → Carriage 4 → Carriage 3 → Carriage 2 → Carriage 1 (Living Car) → Locomotive`, Locomotive facing RIGHT) fixed from Day 1 to Day 100 with zero carriage purchasing/expansion mechanics. All 6 additional double-deck carriages start completely empty (14 functional floors total, 12 empty buildable floors) with zero forced carriage roles, full connected 15-region multi-carriage/multi-floor navigation, collapsible 8-unit interactive minimap with custom carriage naming, functional 9-object construction with translucent 3D placement validation and off-screen timed production, 5 location-based seamless parallax exterior panoramas, per-carriage frustum visibility culling, and backward-compatible v5 save migration.

All **128/128 automated headless regression checks** (all 96 preserved V0.5.1/V0.5.2 checks + 32 new V0.5.3 checks) passed with **0 failures and 0 script errors**, and the signed ARM64 APK exported cleanly to `BUILDS/DEAD_EXPRESS_v0.5.3.apk`.

---

## 2. INTEGRATED CARRIAGE MODELS & ASSET AUDIT

### 2.1 Permanent 8-Unit Composition (Left → Right)

| Order | Permanent ID | Default Name (VI / EN) | Source Model | Import / Asset Status |
|---|---|---|---|---|
| 1 (Tail) | `carriage_7` | `Toa 7` / `Carriage 7` | **MISSING (`MODELS/toa_7.glb` absent)** | **Development Placeholder (`is_placeholder = true`)**: Structural double-deck cutaway shell (floors, walls, roof, windows, internal staircase, NO pre-installed furniture). Full 2-floor navigation & construction functional pending final GLB. |
| 2 | `carriage_6` | `Toa 6` / `Carriage 6` | `MODELS/toa_6.glb` → `assets/models/carriage_6.glb` | **Integrated** (decoded from `EXT_meshopt_compression` + `KHR_mesh_quantization` → standard glTF 2.0; ~296K tris, 2048px Color/NormalGL/ORM). |
| 3 | `carriage_5` | `Toa 5` / `Carriage 5` | `MODELS/toa_5.glb` → `assets/models/carriage_5.glb` | **Integrated** (decoded to standard glTF 2.0; ~295K tris, 2048px PBR). |
| 4 | `carriage_4` | `Toa 4` / `Carriage 4` | `MODELS/toa_4.glb` → `assets/models/carriage_4.glb` | **Integrated** (decoded to standard glTF 2.0; ~287K tris, 2048px PBR). |
| 5 | `carriage_3` | `Toa 3` / `Carriage 3` | `MODELS/toa_3.glb` → `assets/models/carriage_3.glb` | **Integrated** (decoded to standard glTF 2.0; ~294K tris, 2048px PBR). |
| 6 | `carriage_2` | `Toa 2` / `Carriage 2` | `MODELS/toa_2.glb` → `assets/models/carriage_2.glb` | **Integrated** (decoded to standard glTF 2.0; ~288K tris, 2048px PBR). |
| 7 | `living_double_decker` | `Toa 1 (Toa Sinh Hoạt)` / `Carriage 1 (Living)` | `assets/models/double_decker_living_car.glb` | **Preserved** (legacy ID & all 13 baked interior stations intact). |
| 8 (Front →) | `locomotive` | `Đầu Máy` / `Locomotive` | `assets/models/locomotive.glb` | **Preserved** (legacy ID, facing RIGHT, all 8 locomotive stations intact). |

- **Technical Compatibility Resolution:** Inspection revealed that `MODELS/toa_2.glb`–`toa_6.glb` were packed with `gltfpack 1.2` using `EXT_meshopt_compression` + `KHR_mesh_quantization`, which Godot 4.7.2 cannot import directly (`valid=false`). Original files in `MODELS/` were preserved untouched; clean standard glTF 2.0 copies were decoded via MIT-licensed `MeshoptDecoder` into `assets/models/carriage_2..6.glb` with full Color, NormalGL, and ORM maps intact.
- **Gangways & Couplers:** All 7 neighboring junctions feature steel knuckle couplers, continuous bridged steel floor walkway plates matching neighboring deck elevations, rear bulkheads, roof canopies, ribbed rubber accordion bellows (matching reference photo `AISelect_20261215_185244_ChatGPT.jpg`), and twin curved pneumatic/power coupling hoses.

### 2.2 Reference Images Inspected (`REFERENCES/` & `BACKGROUNDS/`)
- **9 Furniture Reference Images (`REFERENCES/`):** Visually inspected and mapped 1:1 to the 9 catalog items, generating 192×192 UI thumbnails in `assets/icons/furniture/furn_<id>.jpg`:
  - `AISelect_20261215_184546_ChatGPT.jpg` → Iron Frame Bed (`bed`)
  - `AISelect_20261215_184550_ChatGPT.jpg` → Water Purifier (`water_purifier`)
  - `AISelect_20261215_184556_ChatGPT.jpg` → Vegetable Planter (`vegetable_planter`)
  - `AISelect_20261215_184601_ChatGPT.jpg` → Basic Workbench (`basic_workbench`)
  - `AISelect_20261215_184606_ChatGPT.jpg` → Industrial Storage Shelf (`storage_shelf`)
  - `AISelect_20261215_184611_ChatGPT.jpg` → Field Cooking Stove (`cooking_stove`)
  - `AISelect_20261215_184614_ChatGPT.jpg` → Backup Diesel Generator (`generator`)
  - `AISelect_20261215_184623_ChatGPT.jpg` → Field Medical Station (`medical_station`)
  - `AISelect_20261215_184631_ChatGPT.jpg` → Mechanical Workbench (`mechanical_workbench`)
- **2 Non-Background Reference Images Found Inside `BACKGROUNDS/`:**
  - `AISelect_20261215_185236_ChatGPT.jpg`: Qualitative survival workshop UI layout reference (informed left category/item grid + right detail/cost card in `ui/construction_panel.gd`).
  - `AISelect_20261215_185244_ChatGPT.jpg`: Ribbed rubber accordion railway gangway & twin hanging coupling hoses reference (informed `_build_mechanical_coupler_and_gangway()` in `systems/train_assembly.gd`).

### 2.3 Integrated Exterior Background Images (`BACKGROUNDS/` → `assets/backgrounds/`)
All 5 genuine exterior backgrounds were cleanly cropped (removing black letterboxing) and processed into horizontally seamless panoramic textures (`assets/backgrounds/bg_*.jpg`), excluded from raw `BACKGROUNDS/` via `.gdignore` and `export_presets.cfg`:

| Source File (`BACKGROUNDS/`) | Processed Texture (`assets/backgrounds/`) | Resolution | Mapped Biomes / Railway Locations |
|---|---|---|---|
| `AISelect_20261215_184639_ChatGPT.jpg` | `bg_forest_autumn.jpg` | `2048 × 512` | `dead_forest`, `forest_siding` (Krasny starting siding & wooded segments) |
| `AISelect_20261215_185253_ChatGPT.jpg` | `bg_abandoned_station.jpg` | `1926 × 512` | `countryside`, `abandoned_station`, `rural_settlement` (Ashford, Oakhaven) |
| `1797335212341.jpg` | `bg_industrial_yard.jpg` | `2048 × 512` | `industrial`, `industrial_depot`, `fuel_storage` |
| `AISelect_20261215_184645_ChatGPT.jpg` | `bg_ruined_city.jpg` | `1938 × 512` | `ruined_urban`, `hospital_district`, `urban_outskirts`, `evacuation_center` |
| `1797335209335.jpg` | `bg_winter_mountain.jpg` | `2048 × 512` | `rail_infra`, `mountain_pass`, `winter_outpost` |

---

## 3. SYSTEMS & ARCHITECTURE CHANGES

### 3.1 Connected 15-Region Navigation Architecture (`systems/train_navigation.gd`)
- Rebuilt into a unified BFS graph linking all **15 walkable regions**: `carriage_7_lower/upper` through `carriage_2_lower/upper`, `dd_lower/upper` (Carriage 1 legacy IDs preserved), and `loco_deck`.
- Each double-deck carriage features a 4-step diagonal staircase (`stairs_metal` surface) with protected landing clearance (`stair_zone_min_x..max_x`).
- All 7 neighboring carriages connect at lower-deck height via `gangway_plate` edges; tapping any room, floor, or built furniture item anywhere on the 113 m train automatically routes through stairs, doorways, and intermediate carriages with walk/double-tap run preserved.
- Added `set_dynamic_obstacles()` so constructed furniture registers cleanly without blocking foreground aisles or stairs.

### 3.2 Extended Camera & Interactive Train Minimap (`scripts/camera_rig.gd`, `ui/train_minimap.gd`)
- Extended horizontal camera bounds across the entire 8-unit train (`~113 m` span) with `MAX_ORTHO_SIZE = 22.0` (normal) and `OVERVIEW_MAX_ORTHO_SIZE = 76.0` (Full Train Overview frames the complete 8-unit train cleanly).
- Added `focus_carriage()`, `return_to_previous_position()`, `is_overview_active()`, `snap_to_target()`, and `export/import_camera_state()`.
- Added collapsible **Interactive Train Minimap** (`ui/train_minimap.gd`) showing `[T7][T6][T5][T4][T3][T2][T1][ĐM→]`, viewed carriage highlight, survivor location + floor indicator (`●1F`/`●2F`), active build/production task markers (`⚙`), `Previous View` return, and inline **Custom Carriage Naming** (persisted to v5 saves and synced to roof badges). Tapping any carriage pans the camera **only** and never teleports the survivor.

### 3.3 Construction System, Catalog & Temporary Prototypes (`data/construction_catalog.gd`, `systems/construction_manager.gd`, `ui/construction_panel.gd`)
- **Building Mode** accessible from the collapsible Management Drawer (`Xây dựng & Trang bị` / `Build Mode`).
- **9 Craftable Objects across 7 Categories** (`All`, `Survival`, `Furniture`, `Food & Water`, `Medical`, `Storage`, `Workshop`, `Utilities`):
  1. `basic_workbench` (crafting & tool maintenance)
  2. `bed` (stamina recovery with supine mattress anchor)
  3. `water_purifier` (timed `+1 Clean Water / 4h` + `Boil Rainwater`)
  4. `vegetable_planter` (timed `+2 Raw Ingredients / 6h` running even off-screen)
  5. `storage_shelf` (`+25` shared storage capacity bonus + quick inventory)
  6. `cooking_stove` (`Cook Hot Meal` + `Boil Rainwater` on any floor)
  7. `generator` (`2.5 kW` power foundation ready for upcoming utility grid)
  8. `medical_station` (`+45%` enhanced medical treatment & infection reduction)
  9. `mechanical_workbench` (`1 Scrap → 2 Mechanical Parts` high-yield fabrication)
- **Validated 3D Translucent Preview:** Green (valid) / Red (invalid) translucent 3D mesh positioned directly in the carriage via bottom nudge bar (`◀ -0.8m` / `+0.8m ▶`), carriage/floor picker, or direct 3D floor tapping. Strictly rejects Locomotive placement, doorway clearance violations (`0.72 m`), staircase landing obstructions, overlaps with existing/permanent furniture (`0.22 m` gap), and insufficient materials.
- **Full Furniture Lifecycle:** Real survivor physical construction (cancelling unfinished build refunds 100% materials once), Move/Relocate (re-validates destination), Repair (`1 Scrap → 100% durability`), Dismantle (50% material refund, cleanly removes dynamic station & updates storage capacity), and off-screen `step_production(game_hours)` ticking continuously regardless of camera culling.
- **Temporary 3D Prototypes:** All 9 furniture objects use recognizable multi-part weathered temporary 3D meshes (`is_temporary_prototype = true`) sized to their exact catalog footprints. Full asset specifications for replacing all 9 prototypes + missing `toa_7.glb` are documented in `QA/V0.5.3_REQUIRED_ASSETS.md`.

### 3.4 Layered Parallax Exterior World & Audio (`scripts/exterior_world.gd`, `scripts/main.gd`)
- Expanded trackbed, rails, sleepers (`340` instances), poles, vegetation, debris, and distant biome silhouettes across `340 m` (all O(1) shifted with zero per-frame MultiMesh re-uploads).
- Built layered parallax backdrops (`ParallaxScenicFar` with lazy-loaded `bg_*.jpg` panoramas + `ParallaxForestMid` alpha treeline + near trackside silhouettes) with **independent camera parallax vs railway travel scrolling** (`_camera_x` vs `_travel_x`), ensuring zero scenery jumping when jumping between carriages on the minimap and immediate halt at `0 km/h`.
- Added day/night tinting across Dawn/Morning/Afternoon/Sunset/Night plus weather profiles (`clear`, `rain`, `fog`, `storm`, `snow`) with camera-following precipitation strictly excluded from all 8 carriages (`get_rain_interior_overlap_count() == 0`).
- Preserved the V0.5.2 8-bus audio architecture (`Master`, `Music`, `Ambience`, `CharacterFoley`, `InteractionSFX`, `Locomotive`, `Radio`, `UI`), routing built furniture construction/dismantle/repair/cooking/medical/storage actions into existing surface- and action-aware audio triggers.

### 3.5 Save System Migration (Schema v5 — `systems/game_state.gd`)
- Extended save schema to `SAVE_SCHEMA_VERSION = 5` persisting `custom_carriage_names`, `construction` (`next_uid_num` + stable UID `instances` with position, level, durability, production progress/buffers), and `camera_state`.
- Seamless backward migration from **schema v3 (V0.4.x)** and **schema v4 (V0.5.0–V0.5.2)**: existing saves retain all survivor, inventory, locomotive, journal, and route progress while immediately unlocking all 6 empty customizable carriages.
- Interrupted builds on save/load auto-reconcile cleanly without duplicating furniture or losing reserved materials.

### 3.6 Optimization for Galaxy Z Fold 6 (`systems/train_assembly.gd`, `scripts/exterior_world.gd`)
- Added **per-carriage frustum visibility culling** (`train_assembly.update_carriage_culling(cam_x, half_w, is_overview)`): focused gameplay renders only `~2–3 / 8` carriages at a time while Overview displays all 8 units and off-screen production/survival simulation never pauses.
- Added **per-carriage interior lamp culling** (`exterior_world.cull_lights_for_camera`) keeping only visible carriage lamps active (`2–4` lights on screen out of `18` total).
- Lazy-loaded & cached exterior panorama textures on demand rather than loading all 5 simultaneously.

---

## 4. MODIFIED & CREATED FILES

- **Created:**
  - `data/construction_catalog.gd` — 9-item construction catalog with footprints, costs, production configs, and localized metadata.
  - `systems/construction_manager.gd` — Placement validation, translucent 3D preview, prototype builder, build/move/dismantle/repair lifecycle, off-screen production, and save/load.
  - `ui/construction_panel.gd` — Category/item construction catalog modal + non-blocking 3D placement bar.
  - `ui/train_minimap.gd` — Collapsible 8-unit interactive minimap with survivor/task indicators and inline carriage renaming.
  - `assets/models/carriage_2.glb`..`carriage_6.glb` — Decoded standard glTF 2.0 empty double-deck carriages (originals in `MODELS/` untouched).
  - `assets/backgrounds/bg_*.jpg` (5 files) — Cropped, horizontally seamless exterior panoramas from `BACKGROUNDS/`.
  - `assets/icons/furniture/furn_*.jpg` (9 files) — 192×192 catalog thumbnails from `REFERENCES/`.
  - `QA/DEAD_EXPRESS_v0.5.3_MOBILE_BASE_REPORT.md` & `QA/V0.5.3_REQUIRED_ASSETS.md`.
- **Modified:**
  - `systems/train_assembly.gd` — Permanent 8-unit train assembly, 7 accordion gangways, custom naming, per-carriage frustum culling.
  - `systems/train_navigation.gd` — Unified 15-region BFS navigation graph, dynamic furniture obstacle support.
  - `scripts/camera_rig.gd` — Extended full-train camera bounds, `focus_carriage()`, `return_to_previous_position()`, `snap_to_target()`, camera state persistence.
  - `scripts/exterior_world.gd` — 340 m trackbed, 5 location-mapped seamless parallax backgrounds, independent camera/train scrolling, snow/fog/storm/rain weather profiles, culled multi-carriage lighting, strict 8-carriage precipitation exclusion.
  - `systems/inventory_system.gd` — Shared storage capacity bonus (`+25` per built storage shelf).
  - `systems/game_state.gd` — Schema v5 persistence + v3/v4 save migration.
  - `scripts/main.gd` — Wired 8-unit train, minimap, Building Mode, 3D tap placement, dynamic built stations/actions, off-screen production stepping, frustum culling, and v5 save/load.
  - `localization/translations_data.gd` — Added 68 new VI/EN keys (`627` total keys, `0` missing static `tr()` keys).
  - `tests/test_dead_express.gd` — Expanded to `128` automated checks covering all V0.5.3 + V0.5.1/V0.5.2 requirements.
  - `project.godot`, `export_presets.cfg`, `README.md` — Bumped to `0.5.3` (`versionCode 10`), excluded `REFERENCES/*` and `BACKGROUNDS/*` from APK.

---

## 5. VALIDATION MATRIX (HEADLESS AUTOMATED VS ANDROID RUNTIME)

**Important Distinction:** No physical Android device was connected via ADB in this environment (`adb devices` = 0). Automated logic/scene/headless checks below are verified directly in Godot 4.7.2 (`tests/test_dead_express.gd` — **128 passed, 0 failures, 0 script errors**). Physical Android visual rendering, touch feel, audio listening, and Galaxy Z Fold 6 FPS profiling are honestly marked **NOT TESTED**.

| # | Acceptance Criterion / Regression Check | Headless Automated Validation | Physical Android Runtime | Evidence |
|---|---|---|---|---|
| 1 | Permanent 8-unit order (`C7..C1 → Locomotive`), 7 gangways, 5 distinct new GLBs + C7 placeholder flag | **PASS** | NOT TESTED | `test_dead_express.gd` (monotonic X, 7 distinct GLBs, `is_placeholder = true` on C7) |
| 2 | Full 15-region navigation (`Locomotive ↔ Carriage 7 2F`, stairs & all 7 gangways) | **PASS** | NOT TESTED | `test_dead_express.gd` (`38` waypoints, `7` gangways, `4` stair steps + return) |
| 3 | Interactive Minimap camera-only focus (never teleports survivor), Previous View, Full Train Overview | **PASS** | NOT TESTED | `test_dead_express.gd` (camera centered on C7, survivor stationary on C1; Overview `vis_w=117.0 vs train_w=113.0`) |
| 4 | Custom carriage names persist across save/load | **PASS** | NOT TESTED | `test_dead_express.gd` (`"Kho y tế Toa 4"` restored cleanly) |
| 5 | Translucent 3D preview & invalid placement rejection (Locomotive, stairs, doorway, overlap) | **PASS** | NOT TESTED | `test_dead_express.gd` (all 4 invalid cases rejected cleanly) |
| 6 | Build deducts materials once; cancel build refunds 100%; completed furniture interactive | **PASS** | NOT TESTED | `test_dead_express.gd` (`storage_shelf` expanded cap `120 → 145` & spawned `built_furn_*`) |
| 7 | Off-screen production, Move, Repair & Dismantle (50% refund) | **PASS** | NOT TESTED | `test_dead_express.gd` (C5 2F planter `+2` raw ingredients off-screen; shelf moved C3→C6, repaired, dismantled) |
| 8 | Schema v5 save/load & legacy v4 (V0.5.2) / v3 (V0.4.3) migration | **PASS** | NOT TESTED | `test_dead_express.gd` (0 duplicates; v4 save preserves progress & unlocks empty carriages) |
| 9 | Location-based seamless parallax backgrounds, train speed sync, stop halt, weather & zero interior rain | **PASS** | NOT TESTED | `test_dead_express.gd` (3 distinct station BGs, `0.000` drift at `0 km/h`, `0` snow overlap) |
| 10 | Per-carriage frustum culling (`3/8` focused, `8/8` Overview) | **PASS** | NOT TESTED | `test_dead_express.gd` (`update_carriage_culling`) |
| 11 | Preserved V0.5.1 & V0.5.2 fixes (`DE-01..DE-04`, `DX-01`, `DX-02`, Elena parity, animations, audio buses, camera gestures) | **PASS** | NOT TESTED | `test_dead_express.gd` (`96/96` preserved checks passed) |
| 12 | Localization completeness (`627` keys VI/EN, `0` missing static `tr()` keys) | **PASS** | NOT TESTED | Python static audit + VI/EN roundtrip tests |
| 13 | Galaxy Z Fold 6 physical FPS (60 FPS target / 30 FPS min), live 3D visual check, touch feel, audio listening | **NOT TESTED** | **NOT TESTED** | No physical Android device attached (`adb` unavailable) |

---

## 6. KNOWN LIMITATIONS & PERFORMANCE OBSERVATIONS

1. **Missing Final Assets (Documented in `QA/V0.5.3_REQUIRED_ASSETS.md`):**
   - `MODELS/toa_7.glb` was not present; `carriage_7` runs with a clearly flagged structural cutaway placeholder.
   - All 9 craftable furniture items currently use recognizable weathered temporary 3D prototypes (`is_temporary_prototype = true`) matching `REFERENCES/` footprints until final furniture GLBs are provided.
2. **APK Size & High-Poly Carriage Shells (`214.89 MB`):**
   - Because `toa_2.glb`–`toa_6.glb` each contain ~287K–296K triangles and three 2048px textures (~1.46M triangles total), the APK grew from `95 MB` (V0.5.2) to `214.89 MB` (V0.5.3). Per-carriage frustum culling mitigates runtime draw cost during normal focused play (rendering only `2–3` carriages at once), but decimating `carriage_2..6.glb` to ~35K–55K triangles each is strongly recommended for faster Full Train Overview frame times and smaller downloads on Galaxy Z Fold 6.
3. **Device Runtime Benchmarking Pending:** Real Adreno GPU frame times, memory footprint, and folded/unfolded ergonomics must be measured directly on a physical Galaxy Z Fold 6 device.

---

## 7. ANDROID APK EXPORT & SIGNING VALIDATION

- **Output Path:** `/storage/emulated/0/Download/Dead Express/BUILDS/DEAD_EXPRESS_v0.5.3.apk`
- **File Size:** `225,331,702 bytes` (`214.89 MB`, `426` ZIP entries)
- **Previous Builds Preserved:** `DEAD_EXPRESS_v0.5.0.apk`, `v0.5.1.apk`, `v0.5.2.apk` (and earlier) remain untouched.
- **Package Badging (`aapt2 dump badging`):**
  - Application Name: `DEAD EXPRESS`
  - Package: `com.seaw.deadexpress`
  - Version Name: `0.5.3` · Version Code: `10`
  - Architecture: `arm64-v8a` (`libgodot_android.so`, `libc++_shared.so`)
  - Min SDK: `24` · Target SDK: `36`
- **Signature Verification (`apksigner verify --verbose --print-certs`):**
  - Status: **`Verifies`** (APK Signature Scheme v2: `true`, v3: `true`)
  - Signer DN: `CN=DEAD EXPRESS Debug, OU=Mobile, O=SEAW, L=Unknown, ST=Unknown, C=US`
  - Certificate SHA-256: `46506638fd4063551dfcdfeab5dd010c90a36cc86f38bd914d11f77c9db09641` (preserved)
- **Payload Cleanliness Check:**
  - Bundled new carriage `.scn`: `5` (`carriage_2..6.glb`)
  - Bundled seamless exterior backgrounds `.ctex`: `5` (`bg_*.jpg`)
  - Bundled furniture catalog thumbnails `.ctex`: `9` (`furn_*.jpg`)
  - Leaked excluded files (`MODELS/`, `REFERENCES/`, `BACKGROUNDS/`, `QA/`, `tests/`, `BUILDS/`): **`0`**
