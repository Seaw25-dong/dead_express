# DEAD EXPRESS V0.5.3.2 (Phase 3 of 4) — QA & Verification Report

**Build:** `DEAD_EXPRESS_v0.5.3.2_P3.apk` (`versionName="0.5.3.2-P3"`, `versionCode=15`)  
**Previous Build:** `V0.5.3.2-P2` (`versionCode=14`)  
**Engine / Renderer:** Godot `4.7.2.stable` — `GL Compatibility` (ARM64-v8a, target: Samsung Galaxy Z Fold 6)  
**Pre-Change Backup:** `dead_express_v0.5.3.2_p2_backup.tar.gz` (`128 MB`, preserved in session scratch directory)

---

## 1. Scope Compliance & Preservation Audit

- **Phase 1 & Phase 2 Preservation:** Confirmed intact. Permanent 8-unit / 14-floor right-facing train configuration, Phase 1 matte material tuning, 7 physical/navigable gangways, off-screen carriage label hiding, Phase 2 Layer-5 3D railway (`MultiMeshInstance3D` sleepers, `RAIL_TOP_Y = 0.24 m`), 24 m pooled leftward chunk streaming, train-speed synchronization, and schema v5 save/load continuity all remain functional (`157/157` automated tests passing).
- **Phase 4 Isolation (Graphics Presets Untouched):** Verified via SHA-256 comparison against the `V0.5.3.2-P2` backup that `systems/settings_manager.gd` (`95b3abd506`) and `scripts/settings_menu.gd` (`435044bff9`) are byte-for-byte identical. No Graphics Presets or Phase 4 multi-preset benchmarking changes were introduced.
- **Asset & Credits Discipline:** Zero Tripo credits spent; zero copyrighted assets copied; zero legacy 1-point vanishing perspective background photos reintroduced.

---

## 2. Summary of Phase 3 Changes

### 2.1 Extended Layer-5 Ground Embankment (Eliminated Lower ~20% Black Void)
- **Root Cause Identified:** In Phase 2, `assets/textures/wasteland_ground.png` had an average brightness of `RGB(23.6, 24.6, 25.6)` (`~0.0053` linear), multiplied by dark albedo `Color(0.28, 0.27, 0.25)` (`~0.056` linear), yielding `~0.0003` linear (`RGB(0,0,0)` solid black on OLED across the lower ~20% viewport).
- **Fix Implemented:**
  - Rebuilt `assets/textures/wasteland_ground.png` (weathered gravel, pebbles, dirt, dry grass tufts; average `RGB ~114`) and brightened `assets/textures/track_ballast.png`, both imported with mobile VRAM compression (`ETC2/ASTC`) + mipmaps.
  - Upgraded every pooled 24 m chunk in `scripts/exterior_world.gd` with a 2-tier foreground embankment:
    1. `ForegroundEmbankmentSlope` (`z = +2.55..+6.45`, `y = -0.04..-2.10`): high-detail tiled gravel/dirt/grass/snow slope directly below the track.
    2. `ForegroundEmbankment` (`z = +6.35..+19.7`, `y = -2.05..-77.9`): continuous deep skirt covering full viewport height even during maximum zoom-out and Full Train Overview, with readable biome-tinted albedo (`0.48..0.80`).

### 2.2 Hybrid 2.5D Exterior Scenery (Layers 1–3)
- **Layer 1 — Distant Background (`DistantHorizonBand` + `DistantCloudBand`):**
  - Generated `assets/textures/env_horizon_bands.png` (`2048×1024` RGBA, 4 seamless strict side-view orthographic silhouette bands: forest/mountains, countryside/silos, ruined city/smokestacks, snow-capped winter ridges) and `assets/textures/env_clouds_far.png` (`1024×256` RGBA).
  - Driven via UV-scroll parallax slower than railway chunk speed (`0.00058` / `0.00036` factor) with camera-pan independence.
- **Layer 2 — Midground Modular Architecture & Layer 3 — Natural 2.5D Environment:**
  - Created `systems/exterior_prop_library.gd`: 24 single-surface procedural 2.5D meshes sharing 3 lightweight materials (`mat_arch`, `mat_nature` alpha-scissor, `mat_marsh_water`), with hidden `-Z`/`-Y` back/bottom faces omitted and zero physics/navigation nodes.
  - Generated `assets/textures/env_arch_p3_atlas.png` (`1024×1024` RGB, directly reusing Phase 2's reclassified `reclassified_corrugated_metal.jpg` alongside Eastern weathered plaster, window frames, brick, timber, slate roof, concrete, and rusted signage) and `assets/textures/env_nature_p3_cards.png` (`1024×512` RGBA alpha-scissor cutout sheet: gnarled hardwood, organic pine, snow pine, marsh snag, scrub bush, reeds, chainlink fence, broken wood fence).
  - Streamed via object-pooled `SceneryPropPool` synced to each 24 m chunk strictly behind the train (`z <= -3.65`), never obscuring train interiors or clickable stations.

### 2.3 Eight Deterministic Location-Based Biomes
All 8 biomes are configured in `scripts/exterior_world.gd` (`ENV_CONFIGS`) and connected directly to `railway_network_data.gd` locations via `scripts/main.gd`:
1. `forest_railway` (e.g., `pinecrest_overpass`, `forest_siding`)
2. `abandoned_station` (e.g., `ashford_station`, `oakhaven_junction`)
3. `industrial_district` (e.g., `industrial_freight_depot`)
4. `flooded_railway_yard` (e.g., `starting_siding` / Krasny Yard — includes pooled `marsh_water_patch` puddles and reeds)
5. `countryside` (e.g., `rural_farming_settlement`)
6. `ruined_city` (e.g., `blackwood_town`)
7. `fuel_depot` (e.g., `diesel_fuel_depot`)
8. `winter_landscape` (e.g., `mountain_pass`)

- Chunks smoothly transition between biomes during railway travel via `_chunk_env_history` and spawn recognizable destination station structures/platforms upon arrival.

### 2.4 Atmospheric Lighting & 5-Mode Weather Integration
- **Lighting:** Tuned Dawn, Day, Sunset, and Night profiles with restrained muted exterior palette, directional sunlight, distance fog, readable survivor silhouettes, warm interior train lights, and zero bloom/neon/gloss. Ambient energy stays readable (`>= 0.36`) at night without making the scene pitch black.
- **Weather:** Integrated `clear`, `rain`, `fog`, `storm`, and `snow` profiles with color grading shifts, fog density changes, optimized precipitation particles strictly excluded outside all 8 carriages (`0` interior overlaps verified across carriage switches), and `ambient_audio` rain/storm intensity synchronization in `scripts/main.gd`.

### 2.5 TWOM-Style Survivor Selection Menu (`ui/character_select.gd`)
- Reworked `"HỒ SƠ NGƯỜI SỐNG SÓT"` into a tactile weathered-charcoal dossier while preserving 100% of survivor profiles, selection API, stats, traits, equipment, VI/EN localization (`0` missing keys out of `376` static keys), and navigation buttons (`QUAY LẠI` / `BẮT ĐẦU HÀNH TRÌNH`).
- Added original 2D textures: `dossier_paper_bg.png`, `dossier_polaroid_frame.png`, `dossier_skill_bg.png`, and `dossier_skill_fill.png`.
- Implemented distressed header banner, clean highlighted top survivor selector cards, enlarged `146×170` taped Polaroid portrait frame, journal-entry quote callout and biography hierarchy, and 6 distressed sketched charcoal `TextureProgressBar` survival skill bars (`Tốc độ`, `Sinh tồn`, `Cơ khí`, `Nấu ăn`, `Y tế`, `Tinh thần`).
- Fixed immediate child detachment (`remove_child` before `queue_free`) on live language rebuilds so widget names and layout never collide after VI/EN toggles.

---

## 3. Validation Results

| Category / Check | Status | Evidence & Notes |
|---|---|---|
| Full automated regression & Phase 3 suite (`tests/test_dead_express.gd`) | **PASS** | `157 passed, 0 failures`, exit code `0`, zero ObjectDB leaks. |
| Phase 1–2 preservation (8 units, materials, 7 gangways, labels, Layer-5 streaming, save/load) | **PASS** | All Phase 1 & Phase 2 checks passed cleanly; schema v5 travel state (`travel_x`) restored identically. |
| Extended Layer-5 embankment (2-tier geometry + readable albedo) | **PASS** | Verified `ForegroundEmbankmentSlope` + `ForegroundEmbankment`, readable biome-tinted albedo (`>= 0.48`), zero physics/nav nodes. |
| Hybrid 2.5D Layers 1–3 & prop library (`24` modular props) | **PASS** | Verified Layer-1 horizon/cloud UV parallax, 24 modular props (`0` physics bodies), pooled chunk placement behind train. |
| 8 location-based biomes + Krasny marsh water + arrival landmarks | **PASS** | All 8 biomes resolved from map locations (`88` active streamed props; `marsh_water_patch` confirmed in `flooded_railway_yard`). |
| Atmospheric lighting (Dawn/Day/Sunset/Night) & 5 weather modes | **PASS** | Ambient energy `>= 0.36` across all 4 times of day; `0` interior precipitation overlaps across `clear`/`rain`/`fog`/`storm`/`snow` and carriage switches. |
| TWOM Survivor Dossier UI (layout, Polaroid, 6 sketched bars, selection, Fold 6 ratios) | **PASS** | Verified charcoal backdrop, Polaroid frame, journal quote, `6/6` sketched bars, Tomasz/Elena selection, and non-overlapping button bounds at `968×420`, `1280×720`, and `2160×1856` logical viewports. |
| Localization static audit (VI/EN) | **PASS** | `635` defined keys, `376` static `tr()` keys used, `0` missing keys. |
| Phase 4 scope guard (Graphics Presets unmodified) | **PASS** | `systems/settings_manager.gd` and `scripts/settings_menu.gd` SHA-256 unchanged from P2 backup. |
| Android APK export, signature & payload hygiene | **PASS** | `DEAD_EXPRESS_v0.5.3.2_P3.apk` (`130,421,632 bytes`, `versionCode=15`, `versionName=0.5.3.2-P3`, `arm64-v8a`), v2+v3 verified with preserved `SEAW` debug keystore (`SHA-256: 46506638...`), `0` leaked source/excluded directories, all 14 prior APKs preserved. |
| Live visual inspection on Galaxy Z Fold 6 (embankment void, 2.5D depth/art cohesion, dossier visual aesthetics, folded/unfolded typography) | **NOT TESTED** | No physical Android device attached (`adb` daemon unavailable in headless environment). Requires manual on-device verification. |
| Live Galaxy Z Fold 6 runtime performance (60 FPS normal gameplay & Full Train Overview thermal/frame pacing) | **NOT TESTED** | Headless validation cannot measure mobile GPU frame timing or sustained 60 FPS on Galaxy Z Fold 6. |

---

## 4. Exported Artifact Summary

- **APK Path:** `/storage/emulated/0/Download/Dead Express/BUILDS/DEAD_EXPRESS_v0.5.3.2_P3.apk`
- **APK Size:** `130,421,632 bytes` (`~125 MB`)
- **Package / Version:** `com.seaw.deadexpress` / `versionName="0.5.3.2-P3"` / `versionCode="15"`
- **Signing Key:** Preserved `CN=DEAD EXPRESS Debug, O=SEAW` (APK Signature Scheme v2 + v3 verified, `SHA-256: 46506638fd4063551dfcdfeab5dd010c90a36cc86f38bd914d11f77c9db09641`)
- **Prior APKs:** All 14 earlier builds (`v0.1.0` through `v0.5.3.2_P2`) preserved intact in `BUILDS/`.
