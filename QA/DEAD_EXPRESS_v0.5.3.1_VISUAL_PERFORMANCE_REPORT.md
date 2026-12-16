# DEAD EXPRESS V0.5.3.1 — VISUAL & PERFORMANCE FIX REPORT

**Date:** 2026-12-15  
**Version:** `0.5.3.1` (`versionCode 11`) · **Previous Version:** `0.5.3` (`versionCode 10`)  
**Engine:** Godot 4.7.2 (`GL Compatibility` / Android `ARM64-v8a`)  
**Target Device:** Samsung Galaxy Z Fold 6 (Snapdragon 8 Gen 3 / Adreno 750 — 60 FPS preferred target)  
**Recoverable Backup:** `/root/.gemini/antigravity-cli/brain/c08551fd-91c8-43c3-9959-57fa4de33317/scratch/dead_express_v0.5.3_backup.tar.gz` (`134 MB`)

---

## 1. OBSERVED ISSUES & INVESTIGATED ROOT CAUSES

Every observed Android gameplay issue from V0.5.3 footage and screenshots was investigated directly in the codebase and imported assets prior to making changes:

| # | Observed Gameplay Issue | Investigated Root Cause (Verified in V0.5.3 Code & Assets) |
|---|---|---|
| 1 | **~31–37 FPS on Galaxy Z Fold 6 (Adreno 750)** | Compounded GPU + fillrate bottleneck in GL Compatibility: **(a)** `carriage_2..6.glb` contain `287K–296K` triangles each (`1.45M` tris across 5 carriages), while `update_carriage_culling()` used an oversized `16.0 m` margin keeping `4–5` carriages rendered simultaneously (`~1.2M` tris/frame), and `Viewport.mesh_lod_threshold = 1.0` + `lod_bias = 1.0` prevented Godot's meshoptimizer LOD chain (`144K → 72K → 36K → 18K` tris) from ever activating; **(b)** all 15 extracted `carriage_2..6` PBR maps were imported with `compress/mode=0` (`vram_texture=false`, uncompressed `2048×2048` RGBA8 = ~320 MB VRAM bandwidth), and `meshes/create_shadow_meshes=true` duplicated 1.65M unused shadow triangles; **(c)** `AtmosphericPostLayer` ran a full-screen `hint_screen_texture` shader copy every frame at 100% 3D resolution (`2376×968` folded / `2160×1856` unfolded) with `2x MSAA` and a `2048×2048` directional shadow map pass active by default; **(d)** interior light culling margin (`half_w + 5.5`) kept `8–10` OmniLight3Ds active simultaneously. |
| 2 | **Dark rectangular background artifacts** | In `data/railway_network_data.gd`, both starting locations (`Krasny` and `Ashford`) had `biome_id = "rail_infra"` (`idx = 4 >= 2`), enabling `_biome_structures_mm` (`22` giant untextured dark-grey `BoxMesh(3.2, 8.5, 2.2)` slabs up to `12.3 m` tall at `z = -13.5..-9.0`). When docked, `_station_building` (`16m × 6.2m`, scaled up to `27m × 10.8m`), `_station_canopy` (`24m`), and `_station_platform` (`48m`) also spawned flat untextured dark-grey boxes directly behind Carriages 1–2 and the Locomotive. |
| 3 | **Oversized scenery, inconsistent perspective & seams** | All 5 raw `BACKGROUNDS/` photos are 1-point front-facing perspective shots with foreground railway tracks/sidewalk filling the lower 45–60%. V0.5.3 retained those foreground tracks, mirrored them horizontally (producing giant vertical V-shaped rails and mirrored benches), and mapped them onto a `320m × 42m` quad with `uv1_scale = 3.0` (`106.7m × 42m` per tile — 4×–6× oversized relative to the `4.76m` train). |
| 4 | **Large black areas underneath the railway** | With the orthographic camera at `z = +24` pitched `-4.6°`, the flat horizontal `WastelandGround` plane (`y = -0.04`) ended behind the camera near plane at screen `y = -1.99`. Pixels below `y = -1.99` missed the ground completely, exposing the bottom of `_far_plane` (`y = -7.5`, showing bright pavement beneath a black band) and empty near-black sky ground (`Color(0.04, 0.045, 0.05)`) below `y = -7.5`. |
| 5 | **Inconsistent visual dimensions between carriages** | `carriage_2..6` have steeper height-to-length ratios (`0.346–0.406`) than `double_decker_living_car.glb` (`0.309`), and `train_assembly.gd` capped them at `max_h = 5.20m` while Carriage 1 stood `4.76m` tall — causing Carriages 2–6 to tower `~0.44m` taller with higher lower floors (`1.36m` vs `1.24m`). `carriage_6.glb` also had nearly 2× shell depth (`0.405`), pushing naive `walk_z` too far forward. |
| 6 | **Dark & unclear carriage connections** | Inter-carriage accordion bellows (`Color(0.11, 0.115, 0.125)`) sat recessed at `z = -0.20` with no vestibule light or handrail contrast, creating dark gaps between neighboring carriage bulkheads. |
| 7 | **Excessively dark character silhouettes** | `survivor_controller.gd` left `dark_boost = 0.0` during daytime in carriages, and `survivor_outline.gdshader` had zero baseline local fill, causing Tomasz/Elena to crush into dark machinery and shadowed interiors. |
| 8 | **Overly reflective materials** | Carriage PBR overrides allowed `metallic` up to `0.35` with default `metallic_specular = 0.5`, and rails used `metallic = 0.85, roughness = 0.36`, creating unnatural glossy specular glare. |
| 9 | **Overlapping carriage labels** | In `main.gd` `_update_projected_markers()`, orthographic `is_position_behind()` was always `false`, so all 8 carriage badges stayed visible and `_push_rect_outside_hud()` clamped off-screen left carriages (`Toa 7..Toa 3`) onto `x = 8px`, stacking 4–5 labels directly on top of one another. |
| 10 | **Navigation staircase & floor mismatch** | `train_navigation.gd` hardcoded every carriage's staircase to Carriage 1's center-right L→R layout (`50%→60%`), ignoring actual GLB staircase geometry (`carriage_2, 3, 5, 6` ascend R→L on the left ~`32%→19%`; `carriage_4` ascends L→R on the right ~`73%→85%`). Additionally, `main.gd` `_refresh_survivor_action_ui()` cached only `(full_lbl, prog, busy)` and ignored floor/carriage/destination changes, freezing floor text on the prior floor while moving. |
| 11 | **Excessive camera zoom-out** | `camera_rig.gd` allowed `MAX_ORTHO_SIZE = 22.0` during normal play (zooming far out to tiny carriages), and Overview kept station markers active. |
| 12 | **Small HUD controls, thick survivor card border & Locomotive panel layout** | Top-right camera/time buttons were `38px` with `11px` text; `torn_photo_card.png` had a thick `14px` jagged white border; `ui/locomotive_panel.gd` stacked sections in a single narrow vertical column leaving wide horizontal space unused on landscape screens. |

---

## 2. ACTUAL FIXES IMPLEMENTED

### 2.1 Exterior Backgrounds, Ground & Railway (`scripts/exterior_world.gd`, `assets/backgrounds/`)
- **Reprocessed all 5 supplied `BACKGROUNDS/` images** into non-mirrored, horizontally seamless, horizon-aligned side-view panoramas (`2048×512` `bg_forest_autumn.jpg`, `bg_abandoned_station.jpg`, `bg_industrial_yard.jpg`, `bg_ruined_city.jpg`, `bg_winter_mountain.jpg`), cropping out conflicting 1-point foreground perspective railway tracks and oversized benches while preserving distant skies, forests, mountains, ruined skyline, and station rooflines.
- **Rebuilt into 6 strictly depth-ordered continuous layers:**
  1. **Sky:** `WorldEnvironment` + `ProceduralSkyMaterial` + biome-matched horizon fog.
  2. **Distant Terrain (`ParallaxDistantTerrain`, `z = -46.0`):** Subtle horizon ridge silhouette anchored at ground horizon.
  3. **Distant Forest / Buildings Panorama (`ParallaxScenicFar`, `z = -34.0`):** `420m × 22m` (`uv1_scale = 5.2` → believable `~80m × 22m` architectural tile scale), bottom strictly anchored at `y = -0.25m` behind the horizon so it never bleeds beneath the railway.
  4. **Midground Scenery (`ParallaxForestMid`, `z = -18.5`):** `380m × 11.5m` alpha treeline silhouette. **Completely removed** `_biome_structures_mm` (22 giant grey slabs) and oversized flat grey `_station_building`/`_station_canopy` walls.
  5. **Near-Track Scenery (`z = -6.4..-2.4`):** Scaled `5.8m` weathered telegraph poles, restrained low trackside brush/debris, and a low-profile weathered concrete station platform curb (`0.42m` high, textured) when docked at actual stations.
  6. **Continuous Ground & Railway (`540m` span):** Natural matte `WastelandGround`, crushed-stone `TrackBallast`, 380 pooled `RailwaySleepers`, matte-burnished `SteelRail`s (`RAIL_TOP_Y = 0.24`), and a **continuous sloped `ForegroundEmbankment` skirt** extending seamlessly downward from the front track shoulder to `y = -58m` — eliminating black voids beneath the railway at every zoom level including Full Train Overview.
- **Parallax Correction:** Strictly separates railway travel (`_travel_x`, `0.000` drift when stopped at `0 km/h`) from camera panning (`_camera_x`, zero jumping on carriage switch, zero environment reset, zero ambience restart).

### 2.2 Train Alignment, Scale, Gangways & Material Polish (`systems/train_assembly.gd`, `shaders/survivor_outline.gdshader`, `scripts/survivor_controller.gd`)
- **Uniform Measured Normalization:** Normalized Carriages 2–6 to harmonious `4.84m–4.86m` maximum height (preserving each model's authentic architectural proportions without unnatural stretching), placing every wheel bottom flush on `RAIL_TOP_Y = 0.24m` and narrowing double-deck lower-floor spread across all 7 passenger carriages to `0.11m` (`1.19m–1.30m`). Clamped `carriage_6`'s `walk_z` (`0.21` fraction) to account for its deeper shell.
- **Gangway Clarity:** Upgraded all 7 inter-carriage gangways with wider sloped weathered steel walkway transition plates bridging neighboring floor heights, safety handrails, flush ribbed accordion bellows, pneumatic hoses, and restrained warm emissive overhead vestibule lamp fixtures (plus culled local vestibule lights).
- **Material & Character Readability Polish:** Individually inspected imported carriage GLB materials (`roughness` clamped `0.84–0.96`, `metallic <= 0.22`, `metallic_specular <= 0.24`, `normal_scale <= 0.65`) and matte-weathered steel rails (`metallic = 0.52, roughness = 0.56`). Added restrained local interior readability lift (`0.07` baseline + grazing rim) to `survivor_outline.gdshader` and balanced local survivor key light (`1.45–2.08` energy) so characters read cleanly inside dark locomotive and compartment zones without neon bloom.

### 2.3 Navigation & Floor Accuracy (`systems/train_navigation.gd`, `scripts/survivor_controller.gd`, `scripts/main.gd`)
- **Geometry-Accurate Per-Carriage Anchors:** Measured every imported carriage GLB directly via orthographic vertex-depth projection and fed exact floor heights, interior margins, and staircase endpoints from `TrainAssembly` into `TrainNavigation`:
  - Carriage 1 (`living_double_decker`): L→R staircase (`49% → 60%`)
  - Carriages 2, 3, 5, 6, 7: R→L staircases on left (`~32% → ~19%`)
  - Carriage 4: L→R staircase on right (`73% → 85%`)
- Fixed staircase protection bounds to use `minf`/`maxf` so landing clearance works accurately for both L→R and R→L staircases.
- Transitioned `region_id` cleanly at mid-flight on stairs and threshold on gangways, added `resolve_region_for_world_pos()`, tracked `target_region_id`/`target_car_id`/`target_floor` in `SurvivorController`, and fixed `_refresh_survivor_action_ui()` + `_on_survivor_region_changed()` so HUD and minimap update immediately and clearly distinguish **Current Floor** from **Destination Floor** (`Toa 1 (Sinh hoạt) · Tầng 1 → Đích: Tầng 2`).

### 2.4 Performance Optimizations & Mobile Graphics Presets (`project.godot`, `assets/models/*.import`, `systems/settings_manager.gd`, `scripts/settings_menu.gd`, `scripts/perf_overlay.gd`, `scripts/main.gd`)
- **VRAM Texture Compression & Sizing:** Switched all 15 extracted `carriage_2..6` textures and all 5 `bg_*.jpg` panoramas from uncompressed RGBA8 (`compress/mode=0`) to VRAM-compressed ETC2/ASTC (`compress/mode=2`) with mipmaps, capping NormalGL (marked `compress/normal_map=1`) and ORM maps to `1024px` while keeping Color maps at full `2048px`.
- **Shadow Mesh Removal & LOD Activation:** Disabled `meshes/create_shadow_meshes=false` across all 8 carriage/loco GLB imports (saving ~1.65M unused shadow triangles), preserved `meshes/generate_lods=true`, and wired `Viewport.mesh_lod_threshold` (`5.0 / 3.2 / 1.6`) + per-mesh `lod_bias` (`0.30 / 0.50 / 0.85`) so Godot's meshoptimizer LOD levels (`72K / 36K / 18K` tris) actually engage on mobile.
- **Tighter Culling & Light Budget:** Reduced carriage frustum margin (`16.0m → 3.2m`, culling couplers too; renders `2–3/8` carriages in focused play while off-screen simulation/production keeps running), strictly capped simultaneous active interior OmniLight3Ds (`4 / 6 / 8` by preset), disabled daytime stationary locomotive SpotLight, and bypassed the expensive full-screen `hint_screen_texture` post-process resolve pass on Performance & Balanced presets unless Film Grain is enabled.
- **CPU Overhead Reduction:** Throttled projected marker updates during subtle train sway, cached camera/light culling checks, and halved rain MultiMesh update rate on Low weather quality.
- **3 Mobile Graphics Presets + Optional 30/60 FPS Limit:**
  - **Performance:** `75%` 3D scale (native crisp 2D UI/text), MSAA Off, Shadows Off, Low weather, `4` max interior lights, `lod_bias = 0.30`, post-pass Off.
  - **Balanced (Default):** `85%` 3D scale (native crisp 2D UI/text), MSAA Off, Balanced contact lighting, Medium weather, `6` max interior lights, `lod_bias = 0.50`, post-pass Off.
  - **Quality:** `100%` 3D scale, 2x MSAA, High directional shadows (`1024px`), High weather + dust motes, `8` max interior lights, `lod_bias = 0.85`, post-pass On.
  - **Frame Rate Limit:** Persisted `30 FPS` or `60 FPS` option (default `60 FPS`).

### 2.5 Camera, Overview, Minimap, HUD & Locomotive UI (`scripts/camera_rig.gd`, `scripts/main.gd`, `ui/train_minimap.gd`, `ui/locomotive_panel.gd`, `assets/textures/torn_photo_card.png`)
- **Camera:** Tightened normal max zoom (`22.0 → 15.8`) to prevent excessive zoom-out during normal play, refined vertical bounds, kept dedicated Full Train Overview (`OVERVIEW_MAX_ORTHO_SIZE = 62.0`), and returned cleanly to readable interaction scale when selecting a carriage from Overview (never teleporting the survivor).
- **Non-Overlapping Carriage Labels:** Hidden off-screen carriage badges completely instead of clamping them to screen edges; in Full Train Overview, displayed compact short codes (`T7..T1, ĐM`) with horizontal collision avoidance and hid unnecessary individual station markers.
- **HUD & Minimap Polish:** Increased camera, time, manage, floor-filter, and minimap button sizes (`40–42px` height, `12px` font, generous padding); replaced the thick `14px` white border on `torn_photo_card.png` with a restrained `3px` weathered edge; upgraded `ui/train_minimap.gd` with distinct borders/colors for Viewed, Selected, Survivor (`●1F`/`●2F`), and Active Task (`⚙`) states plus live survivor location readout.
- **Locomotive Panel Redesign:** Converted `ui/locomotive_panel.gd` to a 2-column landscape layout eliminating wasted screen space, with larger typography (`13–18px`), complete telemetry (engine state, actual/target speed, fuel & range, engine %, electrical %, destination, remaining km, ETA), distinct Driving vs Maintenance grids, and an isolated two-tap Emergency Brake panel.

---

## 3. MODIFIED FILES

- `project.godot`, `export_presets.cfg`, `README.md`
- `scripts/exterior_world.gd`
- `systems/train_assembly.gd`
- `systems/train_navigation.gd`
- `scripts/survivor_controller.gd`
- `shaders/survivor_outline.gdshader`
- `scripts/camera_rig.gd`
- `systems/settings_manager.gd`
- `scripts/settings_menu.gd`
- `scripts/perf_overlay.gd`
- `scripts/main.gd`
- `ui/train_minimap.gd`
- `ui/locomotive_panel.gd`
- `localization/translations_data.gd`
- `tests/test_dead_express.gd`
- `assets/backgrounds/bg_*.jpg` (5 reprocessed side-view seamless panoramas + `.import`)
- `assets/textures/torn_photo_card.png` (refined thin border)
- `assets/models/*.glb.import` & `assets/models/carriage_*_*.import` (23 optimized import configs)

---

## 4. BEFORE-AND-AFTER MEASUREMENTS & VALIDATION MATRIX

**Important Honesty Notice:** No physical Android device was attached via ADB in this environment (`adb devices` = 0). Therefore, live Samsung Galaxy Z Fold 6 runtime FPS, frame-time percentiles, visual rendering inspection on device, touch feel, and audio listening are honestly classified **NOT TESTED** — we make **zero** fabricated 60 FPS claims.

### 4.1 Measurable Build / Static / Headless Before-vs-After Metrics

| Metric | V0.5.3 Baseline | V0.5.3.1 Result | Status |
|---|---|---|---|
| Signed ARM64 APK Size | `225,331,702 bytes` (`214.89 MB`) | `153,795,162 bytes` (`146.67 MB`, **`-31.7%` / `-71.5 MB`**) | **PASS** |
| Carriage Texture Compression | Uncompressed RGBA8 (`compress/mode=0`) | VRAM-Compressed ETC2/ASTC (`compress/mode=2`, `1024px` Normal/ORM, `2048px` Color) | **PASS** |
| Unused Carriage Shadow Meshes | Enabled (`~1.65M` unused shadow tris) | Disabled (`meshes/create_shadow_meshes=false`) | **PASS** |
| Focused Frustum Culling Window | `16.0m` margin (`3–5/8` carriages) | `3.2m` margin (`2–3/8` carriages + couplers culled) | **PASS** |
| Active Interior Light Cap (Focused) | Uncapped (`6–10` OmniLights) | Strictly capped (`4 / 6 / 8` by preset; `3` active in test) | **PASS** |
| Default Post-Process Screen Copy | Always ON (`hint_screen_texture` @ 100% + 2x MSAA) | Bypassed on Performance & Balanced (3D `75%`/`85%`, MSAA Off) | **PASS** |
| Double-Deck Lower Floor Spread | `~0.16m+`, heights up to `5.20m` | `0.11m`, harmonious heights `<= 4.86m`, flush at `RAIL_TOP_Y = 0.24m` | **PASS** |
| Headless Automated Tests | `128 / 128 PASS` | **`143 / 143 PASS`** (`0` failures, `0` script errors) | **PASS** |
| Static Localization Audit | `627` keys, `0` missing | **`635` keys, `0` missing** (`376` static `tr()` keys verified) | **PASS** |
| Galaxy Z Fold 6 Live Runtime FPS | ~31–37 FPS (sampled footage) | **NOT TESTED** (no ADB device attached) | **NOT TESTED** |

### 4.2 Validation Classification Table

| Area | Classification | Evidence |
|---|---|---|
| Exterior 6-layer continuity, embankment skirt & zero dark grey boxes | **PASS** (headless/asset) / **NOT TESTED** (Android GPU) | `test_dead_express.gd`, visual inspection of regenerated `bg_*.jpg` |
| Parallax separation & stationary zero-drift | **PASS** (headless) / **NOT TESTED** (Android) | `test_dead_express.gd` (`0.000` drift at `0 km/h`, camera pan independent) |
| Train alignment, harmonized heights & 7 lit gangways | **PASS** (headless/geometry) / **NOT TESTED** (Android) | Measured GLB audit + `test_dead_express.gd` |
| Per-carriage geometry staircases & current/target floor sync | **PASS** (headless) / **NOT TESTED** (Android) | `test_dead_express.gd` (`C1 L→R`, `C2 R→L`, `C4 L→R`, HUD `1F → 2F`) |
| Camera zoom cap, Overview cleanliness & non-overlapping labels | **PASS** (headless) / **NOT TESTED** (Android) | `test_dead_express.gd` (`<=15.8`, `0` badge overlaps, `0` overview stations) |
| Graphics presets (`Performance/Balanced/Quality`) & `30/60 FPS` cap | **PASS** (headless) / **NOT TESTED** (Android) | `test_dead_express.gd` |
| V0.5.3 + V0.5.2 save compatibility & off-screen production | **PASS** (headless) | `test_dead_express.gd` (`v4→v5` & `v5` reload, `0` duplication) |
| Galaxy Z Fold 6 runtime performance benchmark (all 11 scenarios) | **NOT TESTED** | No physical Android device connected (`adb devices` = 0) |
| Android APK Export, Architecture & Signing | **PASS** | `aapt2 dump badging`, `apksigner verify`, ZIP payload audit |

---

## 5. MISSING ASSETS & REMAINING LIMITATIONS

1. **Missing Asset — `MODELS/toa_7.glb`:** Still absent from `MODELS/`. Carriage 7 (`carriage_7`) cleanly retains its labeled structural double-deck placeholder (`is_placeholder = true`) with aligned staircase geometry; dropping `carriage_7.glb` into `assets/models/` will auto-load without code changes.
2. **Temporary Furniture Prototypes:** All 9 craftable furniture items preserve their V0.5.3 weathered 3D prototypes per scope restrictions (see `QA/V0.5.3_REQUIRED_ASSETS.md`).
3. **Pending On-Device Galaxy Z Fold 6 Profiling:** All 11 runtime scenarios (Idle Living, Idle Empty, Locomotive, Walking Between Carriages, Stairs, Travel, Rain, Night, Construction Preview, Overview, Minimap) should be verified on the physical Galaxy Z Fold 6 with the Developer Performance Overlay enabled (now displaying Preset, 3D Render Scale %, FPS/Cap, Frame ms, Draws, Objects, and Memory).

---

## 6. ANDROID APK EXPORT & SIGNING VALIDATION

- **Output Path:** `/storage/emulated/0/Download/Dead Express/BUILDS/DEAD_EXPRESS_v0.5.3.1.apk`
- **File Size:** `153,795,162 bytes` (`146.67 MB`, `426` ZIP entries — **`-71.5 MB` smaller than V0.5.3**)
- **Previous Builds Preserved:** `DEAD_EXPRESS_v0.1.0.apk` through `DEAD_EXPRESS_v0.5.3.apk` remain untouched.
- **Package Badging (`aapt2 dump badging`):**
  - Application Label: `DEAD EXPRESS`
  - Package: `com.seaw.deadexpress`
  - Version Name: `0.5.3.1` · Version Code: `11`
  - Architecture: `arm64-v8a` (`libgodot_android.so`, `libc++_shared.so`)
  - Min SDK: `24` · Target SDK: `36`
- **Signature Verification (`apksigner verify --verbose --print-certs`):**
  - Status: **`Verifies`** (APK Signature Scheme v2: `true`, v3: `true`)
  - Signer DN: `CN=DEAD EXPRESS Debug, OU=Mobile, O=SEAW, L=Unknown, ST=Unknown, C=US`
  - Certificate SHA-256: `46506638fd4063551dfcdfeab5dd010c90a36cc86f38bd914d11f77c9db09641` (preserved)
- **Payload Cleanliness:** `0` leaked excluded files (`MODELS/`, `REFERENCES/`, `BACKGROUNDS/`, `REFS/`, `QA/`, `tests/`, `BUILDS/`).
