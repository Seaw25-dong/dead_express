# DEAD EXPRESS V0.8.0 — CINEMATIC "THIS WAR OF MINE" 2.5D VISUAL OVERHAUL & TRIPO-STYLE HORROR ZOMBIE REPORT

- **Build Version:** `0.8.0` (`versionCode = 25`)
- **Package Name:** `com.seaw.deadexpress`
- **Engine & Renderer:** Godot `4.7.2-stable` (`gl_compatibility`, ARM64-v8a, Locked 60 FPS Mobile Budget for Samsung Galaxy Z Fold 6)
- **Signed APK Output:** `/storage/emulated/0/Download/Dead Express/BUILDS/DEAD_EXPRESS_v0.8.0.apk` (`118 MB`)
- **APK SHA-256:** `98bdbcbb568f97967c5f5e77accd501539f856b2397a39a9e02c82f0dad4d103`
- **Signing Certificate SHA-256:** `46506638fd4063551dfcdfeab5dd010c90a36cc86f38bd914d11f77c9db09641` (`CN=DEAD EXPRESS Debug, OU=Mobile, O=SEAW`, APK Signature Scheme v2 + v3 verified)
- **Recoverable Pre-V0.8.0 Backup:** `/root/.gemini/antigravity-cli/brain/b4cae8c0-24dd-4a85-9622-5a60b993a4d6/scratch/dead_express_v0.7.1_pre_v080_backup.tar.gz`

---

## 1. Pillar 1 — Tripo-Style Anatomical Horror Zombie (`systems/zombie_unit.gd`, `assets/characters/zombie_tripo_sculptor.gd`, `shaders/zombie_infected.gdshader`)
- **Automatic Tripo GLB Hook + Sculpted Fallback (`ZombieUnit3D_*`):**
  - Checks `res://MODELS/zombie_tripo.glb` and `res://assets/characters/zombie_tripo.glb` at startup; when absent, synthesizes static cached `SurfaceTool` vertex-displaced organic `ArrayMesh` body segments via `ZombieTripoSculptor` at **`822` triangles per zombie** (`< 1,400` budget, shared static materials for low drawcalls).
- **Horror Anatomy & Weathered Shading:**
  - Hunched twisted spine with scapula ridge, emaciated exposed ribcage, asymmetric gnarled neck, hollowed gaunt skull with sunken cheekbones/jaw, asymmetric pale milky left eye + bloodshot right eye, tattered winter coat with procedural `ragged_alpha_clip` torn hem/cuff shreds, wet blood/dirt roughness modulation (`roughness 0.34..0.96`), and dark inverted-hull contour outline matching Tomasz/Elena.
- **All 6 Named Organic Horror Animations Verified:**
  1. `zombie_idle`: Hunched spasmodic twitching/breathing and low-hanging head when paused on patrol.
  2. `zombie_alert`: Sharp head snap and jerky sniffing scan with a red-amber `?` warning indicator.
  3. `zombie_shamble`: Unbalanced dragging-foot limp and erratic forward shoulder lurch.
  4. `zombie_lunge_chase`: Ferocious outstretched-claw sprint (`!` indicator).
  5. `zombie_attack`: Vicious asymmetric claw slash + biting neck lunge.
  6. `zombie_death`: Collapsing gnarled heap sliding into stillness.

---

## 2. Pillar 2 — 2.5D Cutaway Architecture, Triplanar Grunge Shaders & Exterior Rain (`systems/scavenge_level_builder.gd`, `shaders/weathered_building_surface.gdshader`)
- **Triplanar Weathered Materials:**
  - *Walls (`surface_mode = 0`):* Dark water-damaged concrete/plaster with jagged structural cracks, chipped plaster exposing staggered brick & mortar courses, vertical damp water streaks, and lower-wall mold.
  - *Floors (`surface_mode = 1`):* Dirty tile/stained linoleum with grout seams, debris/rubble piles, and glossy wet puddle specular reflections (`roughness -> 0.15`, `specular -> 0.64`).
  - *Cutaway Edge (`surface_mode = 2` & `3`):* Spalled concrete slabs, exposed rust-stained steel I-beams, continuous dripping ceiling pipes, and sagging hanging wire conduits.
- **Connected Steel Staircases & Balcony Railings:**
  - Continuous diagonal steel stair stringers, dark treads, inclined handrails, and open upper-floor balcony safety railings with vertical iron posts (`_build_upper_balcony_railing`).
- **District Props & Exterior Rain/Vehicles:**
  - Tattered dual fuel dispenser with hose/nozzle & canopy, convenience store counter, rusted stocked/broken shelves, oil drums, `PrismMesh` shattered window glass shards, fallen ceiling panels, crumbling hospital beds & IV stands, overturned apartment furniture.
  - Exterior driving rain particle emitter (`ScavengeExteriorRainParticles`), low drifting ground mist, and dark silhouettes of 2 abandoned rusted vehicles in the left entry yard.

---

## 3. Pillar 3 & 4 — Low-Key Atmospheric Lighting, Concentric Ripples, Hiding Veil & Gameplay Flow
- **Volumetric Darkness, Flickering Amber Lamps & Dusty Flashlight (`systems/scavenge_lighting.gd`):**
  - Dual-cone volumetric Flashlight rig (`FlashlightInnerBeam` + `FlashlightOuterHaze`) with drifting dust motes (`FlashlightDustParticles`) piercing pitch-dark nighttime interiors; unopened/unlit rooms remain shrouded in `0.95` murky Fog of War; warm flickering emergency amber ceiling lights (`OmniLight3D` + glow halo) create deep contrast behind counters and in upper corridors.
- **Zero-Copy Moody Vignette & Film Grain (`ui/scavenge_hud.gd`, `shaders/atmospheric_vignette_light.gdshader`):**
  - Heavy edge vignette (`0.54`), subtle monochrome film grain (`0.022`), and gritty desaturated olive/amber/charcoal wash (`< 0.2ms` GPU cost, zero framebuffer screen-copy) paired with dark charcoal/amber TWOM HUD panels.
- **Thin Translucent Concentric Sound Ripples & Shadow Hiding Veil (`systems/scavenge_ai_manager.gd`, `systems/scavenge_session_controller.gd`):**
  - 3-ring concentric amber acoustic waveforms (`alpha ~0.20..0.26`) blending naturally into the dark floor; shadowed hiding alcoves activate `[ĐANG ẨN NẤP]` / `[HIDDEN]` badges with a dark particle veil (`HidingShadowVeilParticles`).
- **Combat Priority & Mortality Flow:**
  - Preserved `< 3.5m` close-combat zombie tap priority with pulsing red target ring + double-tap disengage/flee, and `HP <= 0.0` `0.8s` death collapse -> forfeited carried loot -> *Survivor Lost on Expedition* dossier (with crew morale penalty) or full *Endgame / Game Over Dossier* (`"THẤT BẠI — TOÀN BỘ ĐỘI TÀU ĐÃ NGÃ XUỐNG"`).

---

## 4. Performance Budgets & Automated Test Suite (`tests/test_dead_express.gd`)
| Metric | V0.8.0 Target | Measured Result | Status |
| :--- | :---: | :---: | :---: |
| `ZombieUnit3D` Triangle Count | `< 1,400` tris | **`822` tris** | PASS |
| 2.5D District Level Triangle Count (All 6 Archetypes) | `< 5,000` tris | **`2,854 .. 4,342` tris** | PASS |
| Automated Headless Test Suite (`test_dead_express.gd`) | `0` failures | **`213 / 213` passed (`0` failures)** | PASS |
| Script / Shader Errors & ObjectDB Leaks | `0` | **`0` errors, `0` leaks** | PASS |
| Offline Integrity (Network Nodes) | `0` | **`0` network nodes** | PASS |
