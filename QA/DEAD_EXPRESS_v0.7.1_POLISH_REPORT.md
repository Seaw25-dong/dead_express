# DEAD EXPRESS V0.7.1 — SCAVENGE DEATH/GAMEOVER FIX, ANATOMICAL ZOMBIE MESHES & WEATHERED 2.5D BUILDING VISUALS REPORT

**Build:** `BUILDS/DEAD_EXPRESS_v0.7.1.apk` (`versionName="0.7.1"`, `versionCode=23`, `com.seaw.deadexpress`, `arm64-v8a`, `117.08 MB` / `122,771,597 bytes`)  
**Engine / Renderer:** Godot `4.7.2.stable` — `GL Compatibility` (Samsung Galaxy Z Fold 6, Landscape, Locked 60 FPS Budget, 100% Offline)  
**Pre-Change Recoverable Backup:** `/root/.gemini/antigravity-cli/brain/b4cae8c0-24dd-4a85-9622-5a60b993a4d6/scratch/dead_express_v0.7.0_pre_v071_backup.tar.gz` (`476 MB`)

---

## 1. Summary of V0.7.1 Bug Fixes & Visual/UX Upgrades

### 1.1 Fixed Scavenge Death & Game Over Flow (`systems/scavenge_session_controller.gd`, `systems/living_express_coordinator.gd`, `systems/endgame_manager.gd`)
- **Root Cause Identified & Resolved:** `SurvivorController.survivor_died` emitted `(self, cause)` (`2` parameters), whereas V0.7.0's `_on_scavenge_survivor_died` only took `1` parameter (`cause`) while `mark_dead()` hid `scavenge_survivor.visible = false` immediately.
- **V0.7.1 Mortality & Game Over Behavior:**
  - Intercepts fatal vitals immediately during 2.5D scavenging (`health <= 0.0`, `infection >= 100.0`, or `body_temp_c <= 34.0°C`) via both the 2-argument `survivor_died` signal and authoritative vital checks in `step_session()`.
  - Plays a **`0.8s` collapse feedback** (`model_pivot.rotation.z -> 1.48`, `position.y -> 0.14`, red collapse toast) while disabling further movement/loot input, **forfeits all gear and loot carried in the fallen survivor's backpack**, and cleanly tears down the 2.5D District level.
  - **When other crew remain alive on the train:** Opens the somber **Survivor Lost on Expedition** dossier modal (`SurvivorLostExpeditionModal`), applies a heavy crew morale shock (`-21.6` empathetic / `-15.3` pragmatic), removes the deceased survivor from the active roster, and returns camera & control to the surviving crew aboard the parked 8-unit train.
  - **When no survivors remain alive:** Immediately triggers the full **Endgame / Game Over Dossier** (`ui/endgame_panel.gd`) with the location-specific cause of death (e.g., *"Killed by Infected at Krasny Marshland Clinic"* / *"Bị xác sống hạ gục tại Trạm Xá Đầm Lầy Krasny"*).

### 1.2 Anatomical 3D Zombie Meshes, Shaders & Animations (`systems/zombie_unit.gd`, `shaders/zombie_infected.gdshader`, `shaders/zombie_outline_hull.gdshader`)
- Replaced the V0.6.0/V0.7.0 `100`-triangle rectangular stick blocks with an **articulated `1,068`-triangle anatomical 3D infected rig** (`<= 1,100` tris per zombie, shared static `ShaderMaterial`s, `cast_shadow = OFF`):
  - **Multi-Segment Organic Proportions:** Pelvis & tattered waistband, hunched ribcage/chest with open stained undershirt and ragged overcoat lapels/tails, craned neck & gaunt cranium/jaw, sunken eye sockets with faint pale/bloodshot eyes, articulated shoulders + elbows + torn cuffs + gaunt forearms + 3-clawed reaching hands, and hip/knee-articulated tattered trousers & heavy boots.
  - **TWOM Shaders:** Procedural weathered necrotic skin & blood/grime-stained cloth shader (`zombie_infected.gdshader`) with a subtle grazing-rim lift for dim-room readability, paired with an inverted-hull dark charcoal contour pass (`zombie_outline_hull.gdshader`).
  - **Menacing Multi-Joint Animations:** Asymmetric dragging-leg shambling limp (`patrol`), neck-craning left/right head scan (`?` `alert`), deep hunched predatory loping lunge with outstretched claws (`!` `chase`), and alternating double-jointed overhead claw slashes (`attack`).

### 1.3 Weathered 2.5D Building Architecture, Connected Staircases, Props & Daylight (`shaders/weathered_building_surface.gdshader`, `systems/scavenge_level_builder.gd`, `systems/scavenge_lighting.gd`)
- **Procedural Architectural Weathering Shader (`weathered_building_surface.gdshader`):** Zero-extra-triangle world-space triplanar-lite shader providing `4` surface modes: **(0)** Cracked plaster & vertical water-drip stained walls with floor dampness, **(1)** Scuffed tile & worn wood plank flooring, **(2)** Spalled formwork concrete slabs, and **(3)** Oxidized rusted industrial metal.
- **Connected Diagonal Staircases & Ladders:** Replaced floating step blocks with twin continuous diagonal steel stringer beams (`atan2(dy, dx)`), solid horizontal treads, continuous diagonal metal handrails with vertical stanchion posts, and wall-bracketed steel ladders extending onto upper landings.
- **Recognizable District Props (`2,688..4,308` tris across all 6 archetypes — strictly `<= 4,500` tris):**
  - *Gas Station:* Raised concrete pump island + twin fuel dispenser with dual meter dials, nozzle holsters & hanging black rubber hoses, weathered canopy fascia, `200L` oil drums, cashier counter with CRT register, and stocked 3-tier metal shelves.
  - *Hospital / Apartments / Supermarket / Mechanic Yard / Police:* Steel-frame hospital beds & IV drip stands, glass-top red-cross medical lockers, worn fabric couches & tall wooden wardrobes, checkout conveyor counters, heavy workbenches with vises & tool pegboards, rolling red mechanic tool chests, stacked sandbag barricades, and steel-bar holding cell partitions.
- **Crisp Overcast Daytime Lighting (`06:00–18:00`):** Added dual zero-shadow directional overcast sky + frontal cutaway bounce lighting (`2.80` combined energy at `09:31` morning vs. `0.36` at `22:30` night — `7.8x` separation) plus slanted translucent **Daylight Window Shafts** streaming into visible windowed rooms during daytime while keeping unopened closed-door rooms shrouded in Fog of War (`alpha = 0.95`).

### 1.4 Combat Touch Targets & Clean Disengage Ergonomics (`systems/scavenge_ai_manager.gd`, `ui/scavenge_hud.gd`, `systems/scavenge_session_controller.gd`)
- **Combat Target Prioritization:** Whenever an `alert` or `chase` zombie is within `3.5m` on the survivor's floor (or locked for melee), a **pulsing crimson ground target ring** illuminates beneath the zombie, its Layer-8 touch capsule expands (`1.22m × 1.88m × 1.35m` + `0.92m` plane snap), and overlapping nearby `loot_container` floating icons/popovers are temporarily suppressed so combat taps never open loot menus accidentally.
- **Instant Double-Tap Melee Disengage:** Double-tapping empty floor away from a zombie immediately breaks `target_combat_zombie_id`, cancels any active interaction, and sprints the survivor away to shut a door or slip into a shadow Hiding Spot.

---

## 2. Verification & QA Matrix

| Verification Gate | Status | Result & Evidence |
|---|---|---|
| Full Automated Test Suite (`tests/test_dead_express.gd`) | **PASS** | **`211 passed, 0 failures`** (`EXIT_CODE=0`, `0` script errors, `0` ObjectDB leaks, `0` network nodes). |
| Scavenge Death (`HP <= 0`) — Surviving Crew Onboard | **PASS** | Verified `0.8s` collapse pose, forfeited packed Crowbar, **Survivor Lost on Expedition** dossier modal, Elena morale shock (`74.0 -> 52.4`), roster update (`1` living), and camera/control return to Elena. |
| Scavenge Death (`HP <= 0`) — Sole Survivor Game Over | **PASS** | Verified immediate **Endgame / Game Over Dossier** (`endgame_panel.visible == true`) with location-specific cause `"Killed by Infected at Krasny Marshland Clinic"`. |
| Zombie & Building Mobile Triangle Budgets | **PASS** | Anatomical 3D Zombie = **`1,068` tris** (`<= 1,100` / `<= 1,200`); all `6` weathered District building archetypes = **`2,688..4,308` tris** (`<= 4,500` / `<= 5,000`). |
| Daytime (`09:31`) vs. Nighttime (`22:30`) Lighting & Disengage | **PASS** | Verified `09:31` overcast energy `2.80` + window daylight shaft ON + clear active room (`0.00`) + shrouded closed room (`0.95`) vs. `22:30` night energy `0.36`; verified pulsing combat ring, loot suppression, and instant double-tap sprint disengage. |
| Bilingual VI/EN Localization (`localization/translations_data.gd`) | **PASS** | `904` bilingual Vietnamese (default) + English keys (`0` missing keys across all `.gd` scripts). |
| Signed Android ARM64 APK (`aapt2` + `apksigner`) | **PASS** | `com.seaw.deadexpress`, `versionCode='23'`, `versionName='0.7.1'`, `arm64-v8a`, APK Signature Scheme v2 + v3 verified (`SHA-256: 46506638fd4063551dfcdfeab5dd010c90a36cc86f38bd914d11f77c9db09641`). |
