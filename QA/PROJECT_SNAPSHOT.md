# DEAD EXPRESS — Technical & Gameplay Project Snapshot

*Read-only audit (`2026-12-16`) | Root: `/storage/emulated/0/Download/Dead Express/`*

## 1. PROJECT META & ARCHITECTURE
- **Version & Build:** Latest APK `0.5.3.2-ANIM` (`versionCode=18`, `133 MB`, `com.seaw.deadexpress`); `project.godot` says `0.5.3.2`; `README.md` says `0.5.3.1`. **No `.git` repo** in project root.
- **Engine & Target:** Godot `4.7.2.stable`, `GL Compatibility`, Android `ARM64-v8a` landscape (`1280×720` `canvas_items`/`expand`), **100% offline**, target **Galaxy Z Fold 6**.
- **Main Scene:** `res://scenes/main.tscn` (`Node3D` -> `scripts/main.gd`; entire 3D world & UI built procedurally in GDScript).
- **Directory Map (66 code/shader/scene files, 26,590 LOC, 2.3 GB):**
  - `scenes/` (1, 6 L): `main.tscn`.
  - `scripts/` (6, 8,442 L): Master controller, exterior world, survivor controller, camera rig, settings menu, perf overlay.
  - `systems/` (22, 7,812 L): Autoloads + train, nav, animation, locomotive, construction, scavenging, map, event, audio, night, settlement, journal, inventory, save managers.
  - `ui/` (17, 5,040 L): Programmatic menus, HUD widgets, modal panels.
  - `data/` (9, 2,555 L): Survivors, items/recipes, construction catalog, railway graph, events, dialogues, balance resources.
  - `localization/` (1, 717 L): `635` VI/EN keys (Vietnamese default).
  - `shaders/` (9, 418 L): Post, 2.5D cutout, silhouette, contact shadow, outline, weathered ground/rail/sleeper shaders.
  - `tests/` (1, 1,600 L): `test_dead_express.gd` (latest QA report `164 passed, 0 failures`).
  - `assets/` (`184 MB`) + excluded dirs: `BUILDS/` (`1.8 GB`, 16 APKs), `.godot/` (`306 MB`), `MODELS/` (`65 MB`), `BACKGROUNDS/` (`9.9 MB`), `REFERENCES/` (`2.6 MB`), `REFS/` (`2.0 MB`), `QA/` (10 reports).
- **Autoloads:**
  - `LocalizationManager` (`systems/localization_manager.gd`): Loads VI/EN translations and broadcasts live locale switches.
  - `SettingsManager` (`systems/settings_manager.gd`): Persists/applies 7-tab settings (`dead_express_settings.json`, v4), 3 graphics presets, `30/60 FPS` cap.
  - `GameState` (`systems/game_state.gd`): Atomic JSON save/load (`dead_express_save.json`, v5), v3/v4 migration, debug QA save isolation.
- **Main Controllers:**
  - `scripts/main.gd` (4,333 L): Master orchestrator for app modes (`MAIN_MENU`, `CHARACTER_SELECT`, `INTRO`, `GAMEPLAY`), 3D setup, HUD, stations, sim tick, modals.
  - `scripts/exterior_world.gd` (1,782 L): 4-layer photoreal 2.5D pooled `24m` chunk streamer, 8 biomes, lighting, weather, track shaders.
  - `scripts/survivor_controller.gd` (1,017 L): Pathing, action queue, stat decay, smooth furniture anchors, `AnimationTree` TimeScale.
  - `scripts/camera_rig.gd` (636 L): Side-view ortho camera, Android gesture state machine, Full Train Overview.
  - `systems/train_assembly.gd` (772 L) & `systems/train_navigation.gd` (446 L): 8-unit train builder (7 collided gangways, culling) and 15-region nav graph.
  - `systems/humanoid_animations.gd` (890 L): 15-bone procedural rig (`30` cubic clips + `AnimationNodeBlendTree`).

## 2. CORE GAMEPLAY SYSTEMS
- **Train & Locomotive (PARTIAL):** Permanent 8-unit rightward train (`Carriage 7` placeholder, `Carriages 6–2` empty double-deck, `Carriage 1` living car, `Locomotive`) = **14 carriage floors + 1 loco deck (15 regions)** linked by 7 gangways. Implements 4 speed tiers (`economy 25`, `normal 40`, `fast 60`, `max 80 km/h`), `400L` diesel tank (`160L` start, `50L` jerrycans, idle/accel/tier burn), emergency brake, supervised cruise, 5 engine wear states (`normal >=80%` to `breakdown <15%`), `mechanical_parts` repairs, `electrical_health` wear/repair via `electrical_components` (`<30%` blocks cruise). *Missing/Stub:* `electrical_load_pct` is static (`58%`); **no carriage power grid**; **no heating or cabin temp system** (`body_temp_c` only drifts `36.2–36.6°C`).
- **Map, Travel & Route Events (COMPLETE):** Dijkstra railway graph (`railway_network_manager.gd`) across **9 locations**, **11 routes** (`1` blocked, event-unlockable), 5 map `biome_id`s mapped to **8 exterior biomes** (`ENV_CONFIGS`). Travel events check after `>=9.0 km` (`chance = 0.032 × km_accum`). **18 events** (`5` travel, `6` station, `7` scavenging; `1` `followup_only`) use skill/item-weighted outcomes affecting loot, stats, fuel/engine/electrical, headlights, speed tier, emergency stop, location discovery, edge unblocking, follow-ups, or expedition abort.
- **Arrival & Scavenging (COMPLETE — Text/Timed; No Real-Time Combat):** Arrival unlocks `StationPanel` (`Observe`, `Check Radio`, `Prepare Expedition`, `Wait 1h`, `Depart`). `scavenging_manager.gd` runs off-screen timed runs (`quick 1h`, `standard 2h`, `extended 4h`) across **15 finite search areas** with depletion. Real gear reservation (`backpack +6kg`, `flashlight`, `field_medkit`, `clean_water_bottle`, `mechanical_tools`, `railway_wrench`), carry limits (`24kg` Tomasz / `16kg` Elena), weighted loot tables, mid-run radio events, and probabilistic injury/infection/failure rolls. **No real-time combat.**
- **Construction & Crafting (PARTIAL):** **9 craftable stations** (`basic_workbench`, `bed`, `water_purifier`, `vegetable_planter`, `storage_shelf`, `cooking_stove`, `generator`, `medical_station`, `mechanical_workbench`) built via 3D preview/nudge on any floor of Carriages 1–7, with relocate/repair/dismantle. Off-screen production on `water_purifier` (`+1 water/4h`) and `vegetable_planter` (`+2 raw ingredients/6h`); `storage_shelf` grants `+25` storage. **3 `RECIPES`** (`cook_hot_meal`, `boil_water`, `craft_parts`) + `Fabricate Heavy Parts` (`1 scrap -> 2 parts`). *Missing/Stub:* **no carriage specialization**, **no upgrade action** (`max_level=2` unused), **no power/heat draw** (`generator.power_kw=2.5` unused).
- **Survivors & Survival Loop (PARTIAL):** **2 selectable survivors** (`Tomasz Kowalski`, `Elena Markovic`), **1 active/run**. **7 stats** (`health`, `satiety`, `hydration`, `energy`, `morale`, `infection`, `body_temp_c`), 6 functional skills, and character modifiers affecting speed, work time, cooking/meds, carry weight, and events. **100% manual commands + action queue**; End-Day (`night_cycle_manager.gd`) simulates overnight `sleep`, `guard`, `drive`, or `repair` roles + Morning Report. *Missing:* **no autonomous daytime AI**, **no death/Game Over** (`health` clamps at `0.0`), **no separate wound tracker** (only `health <45%` tag).
- **Trading, Recruitment & Moral Dilemmas (STUB / MISSING):** *Trading/NPCs:* **MISSING** (`0` traders/NPCs). *Recruitment:* **MISSING** (`active_survivor_count=1`; 6-survivor goal marked `planned_future`). *Moral Dilemmas:* **PARTIAL** (text choices + morale shifts in radio events; no faction/companion morale). *Objectives/Endgame:* **PARTIAL/STUB** (13-step tutorial -> `"Survive 100 Days"` + 10 settlement requirements, 2 `planned_future`; **no win/loss endgame screen**).

## 3. UI, AUDIO & PERSISTENCE
- **Active UI (17 `ui/*.gd` + 2 `scripts/*.gd`):** `MainMenu`, `CharacterSelect` (dossier), `IntroSequence`; HUD (clock/weather strip, `||/1×/3×` speed, survivor card/stats, objective tracker, `CircularStationButton`, nameplate/speech bubble, collapsible 8-unit `TrainMinimap`); modals: `RailwayMapPanel`, `StationPanel`, `LocomotivePanel`, `InventoryPanel`, `ConstructionPanel`, `ScavengingPanel`, `RadioEventPanel`, `SettlementPanel`, `JournalPanel`, `NightPrepPanel`, `MorningReportPanel`, `SettingsMenu` (7 tabs), `PerfOverlay`, debug `QaDebugPanel` (18 scenarios).
- **Audio (`systems/ambient_audio.gd`):** 100% offline procedural PCM (`22050Hz`), 8 buses (`Master` -> `Music`, `Ambience`, `CharacterFoley`, `InteractionSFX`, `Locomotive`, `Radio`, `UI`) covering drone BGM, weather ambience, surface footsteps, interaction SFX, diesel/rail/brake audio, radio static, UI clicks. *Missing:* voice/dialogue audio (`audio_voice` reserved), recorded music/foley, bespoke construction/generator/purifier samples.
- **Persistence (`GameState`, Schema v5):** Saves/loads character choice, day/hour, survivor stats/pos/away state, shared & personal inventory, locomotive route/fuel/wear, objectives, dialogues, bilingual journal, railway discovery/depletion/unblocked edges, scavenging state/reports, events/follow-ups, settlement reserves, night history, custom carriage names, constructed furniture (pos/durability/timers), camera state, exterior `travel_x`, `story_progression`, and unused `future_modules` dicts. Migrates v3/v4 saves.

## 4. DATA & CONTENT INVENTORY
- **Playable Survivors:** `2` (`Tomasz Kowalski`, `Elena Markovic`), `1` active/run.
- **Map & Biomes:** `9` locations, `11` routes (`1` blocked), `15` search areas; `5` map `biome_id`s -> `8` exterior `ENV_CONFIGS` biomes.
- **Events:** `18` (`5` travel, `6` station, `7` scavenging; `1` `followup_only`).
- **Stations & Crafting:** `21` built-in train stations (`13` Living Car, `8` Loco); `9` craftable stations (prototypes); `3` `RECIPES` + `1` heavy fabrication action.
- **Items & Objectives:** `20` items across `12` categories (`6` expedition-equipable); `13` tutorial steps; `10` settlement requirements (`8` item reserves, `2` future stubs).

## 5. KNOWN GAPS, TODOS & BOTTLENECKS
1. **No Win/Loss Loop or Party Scaling:** Missing death/Game Over, Day-100 victory/expiry screen, multi-survivor party, recruitment, autonomous AI, and trading.
2. **Unwired Simulation Fields:** `generator.power_kw` (`2.5`), `electrical_load_pct` (`58%`), furniture `max_level: 2`, cabin heating/`body_temp_c` cold hazards, and `future_modules.gd` (`settlement_tech`, `threat_state`) have no runtime logic.
3. **Placeholder 3D Models:** `carriage_7.glb` is missing (structural placeholder); all `9` craftable stations use procedural prototype meshes.
4. **High-Poly Carriage Bottleneck:** `carriage_2..6.glb` are `17.6–20.0 MB` / `~287K–296K` tris each (`~1.46M` tris total), inflating APK (`133 MB`) and Overview GPU load.
5. **Unreferenced Legacy Assets Bundled:** `export_filter="all_resources"` packages unused `assets/` files (`railway_living_car.glb` + PBRs `~9 MB`, 5 legacy `bg_*.jpg`, superseded P1–P3 textures `~2.4 MB`, 3 unused fonts `~1.2 MB`, 2 color portraits).
6. **Monolith & Versioning Hygiene:** `main.gd` is `4,333` lines; **no `.git` repo**; version drift across `README.md` (`0.5.3.1`), `project.godot` (`0.5.3.2`), and `export_presets.cfg` (`0.5.3.2-ANIM`).
7. **Unverified Device Telemetry:** All QA ran headless; live 60 FPS GPU/thermal behavior, touch ergonomics, and Dec 16 shaders/animations remain **NOT TESTED** on physical Galaxy Z Fold 6.
