# DEAD EXPRESS V0.5.3.2 (Final Release) — Photorealistic 2.5D Environment Rework & QA Report

**Final Build:** `DEAD_EXPRESS_v0.5.3.2.apk` (`versionName="0.5.3.2"`, `versionCode=16`, `com.seaw.deadexpress`, `arm64-v8a`)  
**Previous Milestone:** `V0.5.3.2-P3` (`versionCode=15`)  
**Engine / Renderer:** Godot `4.7.2.stable` — `GL Compatibility` (target: Samsung Galaxy Z Fold 6)  
**Pre-Change Backup:** `dead_express_v0.5.3.2_p3_backup.tar.gz` (`206 MB`) + archived legacy `DEAD_EXPRESS_v0.5.3.2_legacy_vc12.apk` in session scratch directory

---

## 1. Auto-Inspected `BACKGROUNDS/` Image Classification

All 6 source PNGs discovered under `BACKGROUNDS/LAYERS/` (`1672×941` each) were inspected both visually and programmatically (pixel mode, corner values, alpha channels, and column/row occupancy). Legacy 1-point vanishing perspective railway photos and UI screenshots remain excluded (`BACKGROUNDS/.gdignore` prevents raw source bundling).

| Source File (`BACKGROUNDS/LAYERS/`) | Input Format / Background | Classified Layer | Generated Runtime VRAM Assets (`assets/textures/`, ETC2/ASTC + Mipmaps) |
|---|---|---|---|
| `file_0000000058348211996a0177cbf08374.png` | `1672×941` RGB (overcast sky, ruined city skyline, dual misty pine horizons) | **Layer 1 — Far Background** | `p4_layer1_far_sky.png` (`2048×1024` RGB, trimmed vignette border & horizontally seamless wrap) |
| `file_000000004af08211b4d92f6a0340b380.png` | `1672×941` RGBA (pre-cut alpha; ruined concrete warehouse, transformer poles, dead trees, torn chainlink fences) | **Layer 2 — Midground Modular Props** | `p4_prop_warehouse_compound.png` (`1536×512` RGBA, edge-decontaminated) + `p4_prop_utility_pole_fence.png` (`512×640` RGBA, standalone pole/tree/fence slice) |
| `file_00000000fafc8211898844dd72760f77.png` | `1672×941` RGB (**solid white bg**; water tower, signal S-3, wrecked freight boxcar) | **Layer 2 — Midground Modular Props** | Sliced & white-unmatted into 3 independent props: `p4_prop_water_tower.png` (`640×896`), `p4_prop_rail_signal.png` (`384×896`), `p4_prop_boxcar_wreck.png` (`1024×384`) |
| `file_0000000041ec8211b0e15585e74a6faf.png` | `1672×941` RGB (**solid white bg**; bare dead oak, dark spruce, weathered Scots pine & snag) | **Layer 2 — Midground Modular Props** | Sliced & white-unmatted into 3 independent tree clusters: `p4_prop_dead_oak.png` (`512×896`), `p4_prop_spruce_cluster.png` (`512×896`), `p4_prop_pine_snag.png` (`896×768`) |
| `file_0000000036648211913ec760cd6bc4d0.png` | `1672×941` RGB (**baked fake light-gray checkerboard** above `y=635` & below `y=856`; gravel ballast, dry grass tufts, sky-reflecting muddy puddles) | **Layer 3 — Ground Embankment** | `p4_layer3_ground_embankment.png` (`1536×512` RGB seamless gravel/puddles top + deep reflection-suppressed dark wet mud skirt) + `p4_layer3_ridge_tufts.png` (`1536×192` RGBA seamless dry grass ridge crest with checkerboard removed) |
| `file_000000006ee482119427df43dc067b6d.png` | `1672×941` RGBA (pre-cut alpha; out-of-focus dark weeds, wild grass & `km 217`/`km 218` posts) | **Layer 4 — Foreground Silhouettes** | `p4_layer4_foreground_weeds.png` (`1536×384` RGBA, cropped to active bottom band, horizontally seamless & RGB-dilated) |

---

## 2. White-Background Cutout & Shader Architecture

- **Optical White-Matte Decontamination (Offline Pipeline + QA Sheet Verification):**
  - Solid-white RGB prop sheets and the fake-checkerboard embankment grass crest were processed with optical white un-premultiplication ($C_{fg} = (C_{obs} - (1 - \alpha) W) / \max(\alpha, 0.22)$) plus chroma-aware edge luminance capping so delicate 1–2 px bare twigs, steel ladders, and dry grass blades retain dark weathered tones instead of frosted white fringes.
  - Applied **5–6 iterations of 8-neighbor RGB dilation** into all `alpha == 0` pixels + Godot `process/fix_alpha_border=true` so GPU bilinear filtering and mipmaps sample pure bark/rust/foliage RGB with zero white-edge bleeding.
  - Visually verified all 12 processed textures composited against a dark storm-slate QA sheet (`p4_cutout_qa_sheet.png`) prior to engine import.
- **Custom Mobile 2.5D Cutout Shader (`shaders/photoreal_25d_cutout.gdshader`):**
  - `render_mode unshaded, cull_disabled, fog_disabled;` eliminates all dynamic per-pixel PBR light evaluation on exterior cutouts.
  - Includes per-depth atmospheric fog blending (`near_mid: 0.14` vs `far_mid: 0.38`), unified biome/day-night tinting, subtle bottom-edge ground-contact darkening (`UV.y -> 1.0`), and an optional runtime `white_matte_guard` parameter.
- **4-Layer Photorealistic Integration (`scripts/exterior_world.gd` & `systems/exterior_prop_library.gd`):**
  - **Layer 1 (`DistantHorizonBand`):** Single **opaque unshaded** quad (`560×62 m`, `z = -48 m`) replacing Phase 3's procedural mountains and dual alpha-blended horizon/cloud quads. Scrolls slower than the railway (`0.00085×`) across full viewport and Full Train Overview.
  - **Layer 2 (Weighted Modular Midground Spawner):** Integrated into Phase 2's deterministic 24 m pooled chunk streamer. Uses weighted anti-repetition distribution (leaving natural breathing gaps while preventing consecutive 48 m empty voids), random `flip_h` (disabled on `rail_signal_s3` so `"S-3"` remains legible), ±12–14% scale variation, dual Z-depth fog bands (`z = -4.5..-7.8` near vs `z = -10.2..-16.2` far), and bottom-origin quads anchored flush at `y = -0.05 m`. All 8 location biomes remain distinct and connected to railway map locations.
  - **Layer 3 (Photorealistic Ground Embankment):** Maps `p4_layer3_ground_embankment.png` across the sculpted upper gravel/puddle slope and continuous deep mud skirt (`y = -2.20..-78.0 m`, zero black void) plus `EmbankmentRidgeTufts` along `z = -2.35 m`, preserving exact 3D rail top height (`RAIL_TOP_Y = 0.24 m`) and 25 MultiMesh sleepers/chunk.
  - **Layer 4 (`ForegroundSilhouetteBand`):** Single scrolling alpha-blended quad (`z = +2.85 m`, `y = -1.68..+0.44 m`, strictly below all carriage floors `y >= 0.72 m` and zero collision) scrolling `1.18×` faster than the railway to ground the 3D train without obstructing clickable interiors or HUD buttons. Automatically hides during extreme Full Train Overview zoom-out (`half_visible_w > 28 m`).

---

## 3. Visual Cohesion, UI Fix & Mobile Performance (Galaxy Z Fold 6)

- **Unified Atmosphere (`WorldEnvironment` + Zero-Copy Balanced Vignette/Grain):**
  - Enabled native zero-copy `WorldEnvironment` adjustment grading (`ACES` tonemap, `saturation = 0.80`, `contrast = 1.06`) synchronized with `_prop_lib.update_atmosphere(...)` across Dawn, Day, Sunset, Night, and all 8 biomes.
  - Added `shaders/atmospheric_vignette_light.gdshader` (`AtmosphericVignetteOverlay`): zero `hint_screen_texture` framebuffer copy, giving the **Balanced** preset cohesive vignette + subtle monochrome film grain at minimal GPU cost while preserving full split-tone `PostGradeRect` on **Quality** and zero post-pass overhead on **Performance**.
- **Speech Bubble Overlap Fix (`scripts/main.gd`):**
  - Anchored `speech_bubble_panel` in screen space strictly **12.0 px above `survivor_name_tag.position.y`**, added `reset_size()` and immediate cache invalidation on `_on_dialogue_displayed()`, and tracked bubble visibility/size in `_update_survivor_floating_elements()`. Verified `12.0 px` vertical clearance (zero overlap).
- **60 FPS Optimizations Addressing the Phase 3 56 FPS Dip:**
  1. Replaced 2 massive alpha-blended Layer-1 quads with **1 opaque unshaded quad** (eliminating full-screen sky/cloud TBDR overdraw).
  2. Replaced 88+ PBR-lit procedural Phase 3 props with **~10–26 unshaded fog-tinted photorealistic cutouts** across active chunks (eliminating per-pixel evaluation of 8 dynamic lights on midground geometry).
  3. Merged `TrackDirtShoulder` into `TrackBallast` (`-1` draw call per chunk across the stream), capped all 12 new textures `<= 2048 px` with VRAM `ETC2/ASTC` + mipmaps, gated idle material lerping with `_atmo_dirty`, hoisted snow `Basis` calculation outside `_update_rain()`, and scaled prop density + rain streak count (`42 / 68 / 128`) + interior light cap (`4 / 6 / 8`) cleanly across **Performance / Balanced / Quality** presets.

---

## 4. Validation Results

| Category / Check | Status | Evidence & Notes |
|---|---|---|
| Full automated regression & Phase 4 suite (`tests/test_dead_express.gd`) | **PASS** | `159 passed, 0 failures`, exit code `0`, zero ObjectDB leaks, zero script errors. |
| Phase 1–3 preservation (8 units, matte materials, 7 gangways, carriage labels, 3D railway, streaming/pooling, TWOM Survivor Selection Menu, Save/Load) | **PASS** | All Phase 1, 2, and 3 regression checks passed unchanged (including exact `travel_x` save/load continuity and Fold 6 dossier layout checks). |
| Layer 1–4 photorealistic 2.5D integration & parallax speed hierarchy | **PASS** | Verified opaque Layer 1 far sky (`p4_layer1_far_sky.png`), 8 modular Layer 2 cutout props (`0` physics/nav nodes), Layer 3 embankment + ridge tufts (`0` lower gap), and Layer 4 foreground parallax (`1.18×` faster than track, strictly below carriage floors). |
| 8 location biomes & anti-repetition spawner (`flip_h`, scale variation, dual Z-depth fog) | **PASS** | All 8 map-connected biomes verified with active `flip_h`, far-depth fog band props, and Krasny Yard marsh water. |
| Cutout alpha halo inspection (offline QA composite sheet) | **PASS** | Visually verified all 12 processed textures composited over dark storm slate (`p4_cutout_qa_sheet.png`): zero white-edge halos, seamless Layer 1/3/4 wrap, zero mirrored mud puddles. |
| Speech bubble non-overlap above survivor nameplate | **PASS** | Automated screen-space bounds check confirmed `12.0 px` vertical clearance (`bub_r.end.y <= name_r.position.y - 6.0`, zero intersection). |
| Graphics Presets (`Performance`, `Balanced`, `Quality`) & unified atmosphere | **PASS** | Verified monotonic prop density scaling (`Perf <= Bal <= Qual`), weather particle tiers (`42/68/128`), interior light limits (`4/6/8`), `Perf` 0 post-pass, `Bal` zero-copy `WorldEnvironment` + `AtmosphericVignetteOverlay`, `Qual` full `PostGradeRect`. |
| Final APK export, signature & ZIP payload hygiene | **PASS** | `DEAD_EXPRESS_v0.5.3.2.apk` (`138,911,594 bytes` / `133 MB`, `versionCode=16`, `versionName=0.5.3.2`, `com.seaw.deadexpress`, `arm64-v8a`), v2+v3 signed with preserved `SEAW` keystore (`SHA-256: 46506638...`), `0` leaked excluded folders, all 12 `.etc2.ctex` VRAM textures + 2 shaders packaged, all prior APKs preserved. |
| Live on-device visual check on Galaxy Z Fold 6 (4-layer parallax aesthetics, zero in-engine cutout halos, day/night mood cohesion, speech bubble rendering) | **NOT TESTED** | No physical Android device attached (`adb` unavailable in headless environment). Requires manual on-device visual inspection. |
| Live Galaxy Z Fold 6 60 FPS frame-time benchmark (Balanced & Quality normal gameplay, Full Train Overview, rapid panning, thermal stability) | **NOT TESTED** | Headless validation cannot measure Adreno GPU frame timing or confirm locked 60 FPS on physical Galaxy Z Fold 6 hardware. |

---

## 5. Final Release Artifact Summary

- **APK Path:** `/storage/emulated/0/Download/Dead Express/BUILDS/DEAD_EXPRESS_v0.5.3.2.apk`
- **Size:** `138,911,594 bytes` (`~133 MB`)
- **Package / Version:** `com.seaw.deadexpress` / `versionName="0.5.3.2"` / `versionCode="16"` / `arm64-v8a`
- **Signing Key:** Preserved `CN=DEAD EXPRESS Debug, O=SEAW` (APK Signature Scheme v2 + v3 verified, `SHA-256: 46506638fd4063551dfcdfeab5dd010c90a36cc86f38bd914d11f77c9db09641`)
- **Prior Builds Preserved:** All previous APKs (`v0.1.0` through `v0.5.3.2_P3`) intact in `BUILDS/`, with pre-phase `vc12` archived in session backup.
