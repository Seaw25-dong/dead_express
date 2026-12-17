# DEAD EXPRESS V0.8.3 — 4-Layer Diorama, Height-Matched Tripo Zombies, Stealth, Loot & Synchronized Combat Report

**Date:** 2026-12-16
**Version:** `0.8.3` (`versionCode = 28`)
**Package:** `com.seaw.deadexpress` (`ARM64-v8a`, `gl_compatibility`, 100% offline, locked 60 FPS target on Samsung Galaxy Z Fold 6)
**Exported Signed APK:** `/storage/emulated/0/Download/Dead Express/BUILDS/DEAD_EXPRESS_v0.8.3.apk` (`134 MB`)
**APK SHA-256:** `af2c64186be9b4c5c6bd64a27c24fbdfd5c5ece5a67b5c1a6c9e02ac06dceb6d`
**Signer Certificate SHA-256:** `46506638fd4063551dfcdfeab5dd010c90a36cc86f38bd914d11f77c9db09641` (`v2 + v3` verified)
**Automated Test Suite (`tests/test_dead_express.gd`):** **PASS — `218 / 218` checks passed (`0` failures)**

---

## 1. Auto-Discovered & Integrated 4-Layer Gas Station Diorama (`BACKGROUNDS/Tram_xang`)

The automated asset pipeline scanned `/storage/emulated/0/Download/Dead Express/BACLGROUNDS/Tram_xang/` with fallback to `/storage/emulated/0/Download/Dead Express/BACKGROUNDS/Tram_xang/`, classified all three `3141 × 1280` source plates via pixel brightness/alpha analysis, stripped residual white sky/window panes and corner watermark sparkles, generated a Sobel tangent-space normal relief map, and imported `2560 × 1044` mobile-optimized plates into `res://assets/scavenge_art/tram_xang/`:

| Layer | Discovered Source File (`BACKGROUNDS/Tram_xang/`) | Imported Resource (`res://assets/scavenge_art/tram_xang/`) | Z-Depth | Visual & Shader Integration |
| :--- | :--- | :--- | :--- | :--- |
| **Layer 1 — Backdrop** | `Gas_station_backdrop.png` (`3141×1280`, opaque) | `gas_station_backdrop.png` (`2560×1044`) | `Z = -5.80m` | Rainy ruined cityscape + abandoned van/sedan + puddles; subtle `0.30x` horizontal camera parallax (`step_diorama_parallax`). |
| **Layer 2 — Cutaway Building** | `Gas_station_building.png` (`3141×1280`) | `gas_station_building.png` + `gas_station_building_normal.png` | `Z = -0.55m` | Exterior sky, shattered window panes & corner sparkle stripped to anti-aliased alpha; lit dynamically via `shaders/diorama_lit_plate.gdshader` by flickering warm overhead bulbs + narrow volumetric Flashlight cone; shrouded per room by `shaders/diorama_fog_shroud.gdshader`. |
| **Layer 3 — Playable 3D Stage** | *(Live 3D Scene Nodes)* | `SurvivorController` + `ZombieUnit3D` + Floor Sound Ripples + 2.5D Rain Streaks | `Z = +0.45m` | Piecewise sloped-floor navigation (`scavenge_navigation.gd:get_floor_y_at`) + orthographic camera elevation compensation (`1.95 / 24.0`) keeping feet flush on painted concrete floors and diagonal iron stairs. Total level geometry: **`900` triangles** (`< 4,500` budget; all procedural greybox blocks removed). |
| **Layer 4 — Foreground Framing** | `Scavenge_rail_fg.png` (`3141×1280`) | `scavenge_rail_fg.png` (`2560×1044`, upper ~80% transparent alpha) | `Z = +1.45m` | Bottom railway track + wet ballast/rubble framing the lower camera edge cleanly. |

---

## 2. Auto-Discovered, Decimated & Height-Matched Tripo 3D Zombies (`MODELS/`)

All four zombie `.glb` files in `/storage/emulated/0/Download/Dead Express/MODELS/` (excluding non-zombie wagon/survivor assets) were decoded from `EXT_meshopt_compression` + `KHR_mesh_quantization`, rotated to Godot `+Z` forward with boot soles grounded at `Y = 0.0`, UV-preservingly decimated below `3,500` triangles, rigged with a 15-bone humanoid `Skeleton3D`, shaded with desaturated wet-grime PBR + dark inverted-hull outline (`shaders/tripo_zombie_pbr.gdshader`), and imported into `res://assets/characters/zombies/`:

| Variant ID | Discovered Source File (`MODELS/`) | Imported GLB (`res://assets/characters/zombies/`) | Original Tris | Decimated Tris (`<= 3,500`) | Rigged `Skeleton3D` | Normalized World Height vs. Survivor (`1.434m` headless / `~1.76m` runtime) |
| :--- | :--- | :--- | :---: | :---: | :---: | :---: |
| `zombie_character` | `zombie character 3d model.glb` | `zombie_character.glb` (`720.4 KB`) | `99,812` | **`2,784`** | 15 bones | **`98.8%`–`99.0%`** (`±5%` target, `Y = 0.0` grounded) |
| `zombie_doctor` | `zombie doctor 3d model.glb` | `zombie_doctor.glb` (`702.0 KB`) | `97,726` | **`2,770`** | 15 bones | **`98.8%`–`99.0%`** (`±5%` target, `Y = 0.0` grounded) |
| `zombie_man` | `zombie man 3d model.glb` | `zombie_man.glb` (`689.6 KB`) | `98,608` | **`2,794`** | 15 bones | **`98.8%`–`99.0%`** (`±5%` target, `Y = 0.0` grounded) |
| `zombie_soldier` | `zombie soldier 3d model.glb` | `zombie_soldier.glb` (`638.0 KB`) | `99,830` | **`2,790`** | 15 bones | **`98.8%`–`99.0%`** (`±5%` target, `Y = 0.0` grounded) |

- Runtime height sync (`ZombieUnit.normalize_height_to_survivor` + `ScavengeAIManager.sync_zombie_heights_to_survivor`) queries `SurvivorController.get_visual_world_height()` on expedition spawn and scales every zombie uniformly into `98%–103%` of the active survivor's exact standing height.

---

## 3. Stealth (`Đi rón rén`), Floor Sound Ripples, Physical Loot & Synchronized `~42%` Hit-Frame Combat

- **Sneak Gait (`0.58x` Walk Speed):** Toggling `[Đi rón rén]` transitions the survivor into hunched `sneak_idle` / `sneak_walk` skeletal animations holding their flashlight and melee weapon low.
- **Floor-Projected Concentric Golden-Amber Sound Ripples:** Projected flat onto the floor plane (`rotation_degrees.x = 0.0`, `Y = floor_y + 0.03m`, `alpha <= 0.24`):
  - **Sneaking:** `0.95m` (`< 1.2m` — undetected by zombies in adjacent rooms or facing away).
  - **Normal Walk:** `2.80m`.
  - **Running / Prying / Combat:** `8.40m–9.80m` (triggers `?` Alert -> `!` red Chase state).
- **Physical Diorama Loot & Interactables:** TWOM circular world markers anchored onto the Fuel Pump (siphons Diesel with Empty Jerrycan), Cashier Counter, Grocery Shelves, Inner Oil Shelf, Rear Tool Crib, Upper Office Cabinet, Upstairs Bedside Drawers, Wooden Doors (Open/Close/Peek/Pry), Under-Stair & Upper-Landing Shadow Hiding Spots, and Left Road Exit Zone (`◀ Rút về Đoàn tàu`).
- **Synchronized Combat & Hand Props (`0` Ghost/Idle Proximity Damage Ticks):**
  - `BoneAttachment3D` equips 3D right-hand melee weapons (`crowbar`, `railway_wrench`, `mechanical_tools`) and a left-hand lit flashlight on `SurvivorController`.
  - Both survivor strikes (`melee_swing` / `melee_punch`) and zombie claw lunges execute full wind-up -> **`42%` impact frame** -> recovery animations, dealing `0` damage on proximity/frame 0 (`idle_ghost_damage_ticks == 0`) and applying damage strictly at the `42%` impact frame with `0.04s` hit-stop, `0.07s` micro camera shake (`CameraRig.trigger_camera_shake`), blood/hit-spark burst, zombie knockback stagger, survivor `hit_recoil`, and grounded floor corpse topple on death.

---

## 4. Minimalist Cinematic HUD & Day/Night Clock Fix (`ui/scavenge_hud.gd`)

- **Borderless Top-Left Drop-Shadow Info Overlay (`StyleBoxEmpty`):**
  1. `<District Name> • <Current Room Name>` (bold)
  2. `NGÀY <Day> • <HH:MM> (<Ban ngày / Ban đêm>)` — strictly verified across boundary minutes (`05:59` -> `Ban đêm`, `06:00` -> `Ban ngày`, `17:59` -> `Ban ngày`, `18:00` -> `Ban đêm`)
  3. `HP <hp> | Thể lực <en> | <temp>°C`
  4. `Ba lô: <used> / <max> kg`
- **Sleek Translucent Charcoal Action & Gear Bars (`alpha ~0.68`, `1px` muted grey border):**
  - Top-Right: `[Đi rón rén]` (amber highlight when active), `[Bật đèn]` / `[Tắt đèn]`, `[← Rút về Đoàn tàu]`, `[||]`
  - Bottom-Right: `[Tay không (12)]` (or active weapon + damage), `[Ba lô (<used>kg)]`
  - Left Edge Physical Extraction Prompt: glowing warm-amber `◀ Rút về Đoàn tàu`.
