# DEAD EXPRESS V0.7.0 — TRUE "THIS WAR OF MINE" REAL-TIME 2.5D PLAYABLE SCAVENGING REPORT

**Build:** `BUILDS/DEAD_EXPRESS_v0.7.0.apk` (`versionName="0.7.0"`, `versionCode=22`, `com.seaw.deadexpress`, `arm64-v8a`, `117.06 MB` / `122,742,655 bytes`)  
**Engine / Renderer:** Godot `4.7.2.stable` — `GL Compatibility` (Samsung Galaxy Z Fold 6, Landscape, Locked 60 FPS Budget, 100% Offline)  
**Pre-Change Recoverable Backup:** `/root/.gemini/antigravity-cli/brain/b4cae8c0-24dd-4a85-9622-5a60b993a4d6/scratch/dead_express_v0.6.1_pre_v070_backup.tar.gz` (`217 MB`)

---

## 1. Architectural & Gameplay Overhaul Summary

### 1.1 Replaced Text-Modal Scavenging with Real-Time 2.5D Playable Exploration (`systems/scavenge_session_controller.gd`, `systems/living_express_coordinator.gd`, `scripts/main.gd`)
- Removed the V0.6.1 full-screen text-log / button-clicking scavenging modal as the main exploration loop.
- Launching an expedition from the **City Map Panel** (with chosen Survivor + TWOM Backpack Loadout) now seamlessly switches the active scene into a **real-time 2.5D side-view cutaway District level** framed by the exact same orthographic `CameraRig` and controlled by the exact same **single-tap to walk / double-tap to run** gesture pipeline as the train.
- Spawns a live 3D `SurvivorController` instance (`15`-bone procedural skeletal rig, `30` animations, footstep surfaces, inverted-hull silhouette outline, sneak gait, and hiding pose) bound to `ScavengeNavigation`.

### 1.2 Modular 2.5D Building Generator & Multi-Floor Navigation (`systems/scavenge_level_builder.gd`, `systems/scavenge_navigation.gd`)
- Procedural 2.5D cross-section building generator tailored to all 6 District archetypes (**Gas Station**, **Hospital**, **Apartment Block**, **Supermarket**, **Mechanic Yard**, **Police Checkpoint**):
  - **Multi-Floor Cutaway Layout:** Ground exterior entry yard + `2–3` interior floors × `4–5` rooms per floor (`9–16` navigable regions), connected by **primary staircases**, **secondary far-wing flanking ladders**, and **3D hinged interior doors** (`open`, `closed`, `locked` requiring `Crowbar`/`Lockpick`, and `rubble` blockades).
  - **Mobile 60 FPS Geometry Budget:** Uses shared static `StandardMaterial3D` caches and `cast_shadow = OFF` (`~1,740–2,850` triangles per generated building — well below the `3,600`-tri mobile budget on Galaxy Z Fold 6).
- **Physical Interactive Props (with floating circular TWOM world icons):**
  - **Loot Piles / Cabinets / Fuel Pumps / Medical Lockers:** Survivor physically walks over and performs a real-time kneeling search with a live circular radial progress ring (`CircularStationButton`), siphoning `+1` `50L` `diesel_jerrycan` at Gas Station pumps when packing an `empty_jerrycan` and unlocking City Rail Departure Blockers when finding key caches, then opening a **compact side-by-side Loot & Backpack Transfer Overlay** (`0.15x` gentle time dilation while open).
  - **Doors:** Contextual popover supporting **Open Quietly**, **Shut Door** (blocks zombie LoS & slows pursuit), **Pry Lock with Crowbar** (loud), **Pick Lock Quietly**, **Clear Rubble**, and **Peek Through Doorway** (reveals the adjacent room for `12s` without opening the door).
  - **Shadow Hiding Spots:** Alcoves (`1–2` per floor) where survivors slip into darkness so patrolling and investigating zombies walk past undetected.
  - **Physical Exit Zone (`Rút về Đoàn tàu` / `Exit to Train`):** Glowing lantern & ground beacon at the left yard edge (`X <= -14.9m`, Floor `0`). Survivors **must physically walk or sprint back to the Exit Zone** to extract safely to the train with their loot.

### 1.3 Fog of War, 24/7 Hourly Lighting & Directional Flashlight (`systems/scavenge_lighting.gd`)
- **Per-Room Fog of War Shrouds:** Closed and unexplored rooms are shrouded in dark fog (`alpha = 0.94`) until the survivor peeks through the doorway, opens the door with horizontal Line of Sight, or enters.
- **24/7 Hourly Lighting & Directional 2.5D Flashlight:**
  - **Daytime (`06:00–18:00`):** Overcast daylight through broken outer windows while windowless inner vaults remain dim.
  - **Nighttime (`18:00–06:00`):** Pitch-dark interiors and colder ambient temperatures; toggling the **Flashlight** (`SpotLight3D` + translucent 2.5D volumetric beam cone) extends forward sight range (`4.0m -> 9.6m`) to reveal loot and zombies earlier, while adding `+2.6m` to zombie visual detection range.

### 1.4 Visible Sound Ripples, Stealth & Real 3D Patrolling Zombies (`systems/scavenge_ai_manager.gd`, `systems/zombie_unit.gd`, `scripts/survivor_controller.gd`)
- **Pooled 2.5D Sound-Wave Ripples:** `14`-slot zero-allocation `TorusMesh` ring pool expanding in the X–Y cutaway plane whenever sprinting (`7.8m`), prying locked doors/safes (`9.8–10.2m`), or fighting in melee (`8.2m`), while normal walking emits subtle `2.4m` ripples and **Sneak Mode** (`0.62x` speed) moves silently.
- **Real 3D Patrolling Zombies:** Spawns `2–5` lightweight 3D `ZombieUnit`s (`< 200` tris each) patrolling floors based on District `danger_level`. Zombies react to Line of Sight and Sound Ripples (`patrol` -> `?` `alert` investigation -> `!` `chase` pursuit, pushing open unlocked doors after `0.65s`).
- **Tactical Melee Combat or Escape:** Tap a zombie to engage in real-time melee using equipped tools (`Crowbar`, `Railway Wrench`, `Mechanical Tools`, or `Bare Hands`), OR double-tap away to sprint, shut a door behind you, hide in a shadow alcove, or extract via the Physical Exit Zone.

### 1.5 Atmospheric TWOM Scavenge HUD & Parked Train Base Sync (`ui/scavenge_hud.gd`)
- **Top-Left:** District & Current Room Name, Live 24/7 Clock (`Day • HH:MM`), Survivor `HP / Energy / Body Temp (°C)` + `[HIDDEN]` / `[SNEAKING]` badge, and live Backpack Weight (`used_kg / max_kg`).
- **Top-Right:** **Sneak / Walk** toggle, **Flashlight ON/OFF**, **Return to Train** (guides path & lights directional beacon toward Physical Exit Zone), and **Pause**.
- **Bottom-Right:** Quick **Field Medkit** heal button, **Equipped Weapon/Tool** cycling slot, and **Backpack** button.
- **Continuous Parked Train Base Sync:** While exploring in 2.5D, the 24/7 clock ticks smoothly in real time, advancing onboard crew tasks/AI, power/heating grid kW balance, station production (`water_purifier`, `vegetable_planter`), and station Threat. Reaching the Exit Zone deposits all backpack loot and remaining gear into Train Storage, depletes District `loot_remaining_pct`, auto-saves cleanly, and restores the 3D 8-unit Train view.

---

## 2. Verification & QA Matrix

| Verification Gate | Status | Result & Evidence |
|---|---|---|
| Full Headless Automated Test Suite (`tests/test_dead_express.gd`) | **PASS** | **`206 passed, 0 failures`** (`EXIT_CODE=0`, `0` script errors, `0` ObjectDB leaks, `0` network nodes). |
| 2.5D Level Generation, Triangle Budget & Multi-Floor Nav | **PASS** | Verified `9` regions (`room_yard` + `2×4` rooms), stairs + flanking ladders, `1,740` tris (`< 3,600` mobile budget), multi-floor pathing, and strict locked/rubble door blocking. |
| Fog of War, Doorway Peek & Night Flashlight Cone | **PASS** | Verified closed interior rooms start shrouded, doorway `Peek` reveals room without opening door, and Night Flashlight extends sight (`4.0m -> 9.6m`) + zombie detection (`+2.6m`). |
| Physical Prop Radial Search & Backpack `kg` Transfer | **PASS** | Verified walking to Fuel Pump, real-time radial search progress, `empty_jerrycan -> diesel_jerrycan` siphoning, side-by-side Loot Overlay (`0.15x` clock slow), `+1 / Take All / -1`, and strict `24.0 kg` overweight rejection. |
| Sound Ripples, 3D Zombies, Stealth Hiding & Melee | **PASS** | Verified visible 2.5D `TorusMesh` sound ripple alerting patrolling 3D zombie to `?` Alert state, shadow Hiding Spot invisibility at `2.0m`, Crowbar door prying, and real-time melee damage (`43` dmg). |
| Real-Time Train Sync & Physical Exit Zone Return | **PASS** | Verified live 24/7 clock & onboard `Water Purifier` production during 2.5D scavenging, non-teleporting `Return to Train` guide, physical Exit Zone extraction, Train Storage loot deposit (`3 -> 8` cans), District depletion, and 3D Train restoration. |
| Bilingual Localization (VI Default + EN) & Save Compatibility | **PASS** | `895` defined translation keys (`0` missing keys across all `.gd` scripts); verified live VI/EN switching and clean post-scavenge save/reload compatibility (`SAVE_SCHEMA_VERSION = 8`). |
| Signed Android ARM64 APK (`aapt2` + `apksigner`) | **PASS** | `com.seaw.deadexpress`, `versionCode='22'`, `versionName='0.7.0'`, `arm64-v8a`, APK Signature Scheme v2 + v3 verified with persistent keystore (`SHA-256: 46506638fd4063551dfcdfeab5dd010c90a36cc86f38bd914d11f77c9db09641`). |
