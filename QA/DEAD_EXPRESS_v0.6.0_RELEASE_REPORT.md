# DEAD EXPRESS V0.6.0 ("THE LIVING EXPRESS") — Engineering & QA Release Report

**Build:** `DEAD_EXPRESS_v0.6.0.apk` (`versionName="0.6.0"`, `versionCode=20`, `com.seaw.deadexpress`, `arm64-v8a`)  
**Engine / Renderer:** Godot `4.7.2.stable` — `GL Compatibility` (target: Samsung Galaxy Z Fold 6, 100% Offline)  
**Pre-Change Recoverable Backup:** `/root/.gemini/antigravity-cli/brain/8260678b-8a92-48ea-9fd6-b7b3d163b717/scratch/dead_express_v0.5.3.2_anim_pre_v060_backup.tar.gz` (`459 MB`)

---

## 1. Architectural Overview & Guardrail Compliance

- **Preserved Core Visuals & Topology:** Permanent 8-unit train (`carriage_7` -> `carriage_2` -> `living_double_decker` -> `locomotive`), 4-layer photorealistic 2.5D exterior parallax across 8 biomes, 15-region navigation graph, 7 physical gangways, 30 cubic-interpolated procedural animation clips, and TWOM-style weathered paper & charcoal UI aesthetic remain 100% intact.
- **Modular Coordinator Architecture (Zero `main.gd` Bloat):** All V0.6.0 gameplay loops and UI modals are implemented as dedicated scripts in `systems/` and `ui/`, orchestrated by `systems/living_express_coordinator.gd` via clean signals rather than bloating `scripts/main.gd`.
- **Complete Bilingual Localization (Vietnamese Default + English):** Added ~135 new bilingual translation entries (`747` total keys in `localization/translations_data.gd`) plus localized survivor dialogues (`data/dialogue_data.gd`), narrative dilemmas (`data/narrative_events_data.gd`), trader identities, tooltips, and endgame dossiers. Audited statically across all `.gd` scripts (`0` missing keys).
- **Save Schema v7 with Automatic Legacy Migration:** Upgraded `systems/game_state.gd` to `SAVE_SCHEMA_VERSION = 7`, seamlessly migrating `v3`, `v4`, `v5`, and `v6` saves into multi-survivor party + utilities + trading + threat + breach + endgame structures with zero progress loss.

---

## 2. Implemented V0.6.0 Gameplay Pillars

### Pillar 1 — Multi-Survivor Party, Recruitment & Autonomous Needs AI
- **4-Survivor Roster (`data/character_roster_data.gd`, `data/survivor_profile.gd`, `data/dialogue_data.gd`):**
  1. **Tomasz Kowalski** (`pragmatic`, Master Railway Mechanic, `22 kg` carry, wrench melee proficiency).
  2. **Elena Markovic** (`empathetic`, Former Clinic Nurse & Quartermaster, `16 kg` carry, cooking/medical/barter bonuses).
  3. **Viktor Novak** *(New — Former Night Watchman)*: `pragmatic`, `+35%` combat/guard defense bonus, high morale resilience (`84`), slower mechanical repair & cooking, starts with `crowbar` + `flashlight`.
  4. **Maja Zielinska** *(New — Botanist & Field Nurse)*: `empathetic` (`1.5x` cruel-choice morale sensitivity), `+1` extra `vegetable_planter` harvest yield, `+35%` `medical_station` healing bonus, `15 kg` carry limit, starts with `seeds` + `field_medkit`.
- **Flexible Party Start & Event Recruitment (`ui/character_select.gd`, `systems/party_manager.gd`):**
  - Added `PartnerToggleButton` in the Survivor Dossier screen allowing runs to start solo (1 survivor) or as a 2-survivor duo, and added station/radio recruitment events (`ev_recruit_watchman_platform`, `ev_recruit_hidden_sick_traveler`) expanding the onboard crew up to **4 active survivors**.
- **Party Switching, Simultaneous Execution & Daytime Autonomous AI (`ui/party_hud_strip.gd`, `scripts/survivor_controller.gd`):**
  - Compact clickable HUD portrait cards display each crew member's mini HP/Energy bars and live activity badge; tapping switches active control and smoothly focuses the camera while unselected survivors continue executing queued tasks independently.
  - Unselected idle crew with critical needs (`body_temp_c < 35.5°C`, `hydration < 25%`, `satiety < 25%`, or `energy < 25%`) autonomously walk to an unoccupied bed, dining water/food stock, or warm living carriage unless overridden by manual player commands.
- **Multi-Role Night Cycle & 1–2 Survivor Scavenging (`systems/night_cycle_manager.gd`, `ui/night_prep_panel.gd`, `systems/scavenging_manager.gd`, `ui/scavenging_panel.gd`):**
  - Individual overnight role selectors per living survivor (`Sleep`, `Guard`, `Repair`, `Drive`, `Rest/Heal`).
  - Expedition preparation supports dispatching **1–2 survivors** together (combining carry capacities and skills) while remaining crew stays controllable aboard the train.

### Pillar 2 — Dynamic Power Grid, Cabin Heating, Cold Hazards & Lv.2 Upgrades
- **Real Electrical Supply/Demand Grid (`systems/train_utilities_manager.gd`, `ui/locomotive_panel.gd`):**
  - Live `supply_kw` from locomotive prime mover (`3.2 kW` scaled by electrical health when running; `1.15 kW` battery standby) + active `generator` stations (`+2.5 kW` at Lv.1, `+4.0 kW` at Lv.2, burning diesel/h when ON).
  - Live `demand_kw` from carriage circuits, headlights (`0.45 kW`), Cabin Heating (`OFF: 0.0 kW`, `ECO: 1.10 kW`, `HIGH: 2.40 kW`), and active powered stations (`water_purifier`, `vegetable_planter`, `cooking_stove`, `medical_station`, `mechanical_workbench`).
  - Computes `electrical_load_pct = (demand_kw / max(supply_kw, 0.1)) * 100.0`. Overload (`> 100%`) accelerates locomotive electrical wear, cuts non-essential station production speed by `50%`, and illuminates an interactive HUD Overload Alert chip.
  - Added quick toggles in `LocomotivePanel` for **Aux Generators ON/OFF**, **Cabin Heating (`OFF` / `ECO` / `HIGH`)**, and **Silent Running**.
- **Cabin Temperature & Hypothermia (`scripts/survivor_controller.gd`):**
  - Interior `cabin_temp_c` responds to biome, weather (`snow`/`storm`/`rain`/`fog`), time of day, engine waste heat, stoves, and Cabin Heating mode.
  - When `cabin_temp_c < 10°C`, unbedded survivors lose `body_temp_c` -> `< 35.0°C` triggers **Hypothermia Warning** and progressive HP drain -> sustained `<= 34.0°C` is fatal. Warmth recovers at `cabin_temp_c >= 16°C`, in beds, or via hot meals.
- **Lv.2 Station Upgrades (`data/construction_catalog.gd`, `systems/construction_manager.gd`):**
  - Enabled **Upgrade to Lv.2** (`max_level = 2`) across all buildable stations with balanced material costs, increased durability (`150–220`), doubled shelf capacity (`+25 -> +50`), higher generator output (`2.5 -> 4.0 kW`), faster/higher purifier & planter yields, `+1` extra cooked meal/boiled water on Lv.2 stoves, `+3` heavy parts on Lv.2 mechanical workbenches, and stronger Lv.2 medical treatment.

### Pillar 3 — TWOM-Style Barter Trading & +10 Moral Dilemma Events
- **No-Currency Station Barter (`systems/trading_manager.gd`, `ui/trading_panel.gd`, `ui/station_panel.gd`):**
  - Probabilistic traders at regular stops and guaranteed traders at major hubs/settlements (`rural_farming_settlement`, `blackwood_town`, `evacuation_center`).
  - Dynamic location scarcity multipliers (`1.50x` medicine & clean water at flooded/hospital stops; `1.45x` mechanical parts, tools & diesel at industrial/fuel depots; `1.35x` seeds & food at urban stops).
  - Two-column barter UI (Train Stock vs. Trader Stock) with scarcity badges, live **Fairness Meter** (`Unacceptable` -> `Slightly Unfair` -> `Fair Deal` -> `Generous`), and atomic inventory swap.
- **Expanded Narrative & Moral Dilemmas (`data/narrative_events_data.gd`, `systems/narrative_event_engine.gd`):**
  - Expanded narrative catalog from `18` to **`28` events** (+10 high-stakes moral, recruitment, bandit toll, refugee medicine/fuel plea, rear-carriage noise, and horde sighting dilemmas) with delayed follow-up chains (`ev_refugee_ambush_cache`) and personality-driven per-survivor morale impacts (`empathetic` vs `pragmatic`).

### Pillar 4 — Zombie Threat Meter, Fortifications & Tactical Train Breach Defense
- **Live Threat Meter (`systems/threat_manager.gd`):**
  - `0–100` Threat across 4 tiers (`Calm 0–24`, `Alert 25–54`, `Hunted 55–79`, `Swarm Imminent 80–100`) with top HUD Threat chip and active-factor breakdown tooltip.
  - Increases while parked (faster at night and high-danger stops), at `fast`/`max` speed tiers, with active auxiliary generators, night headlights, and noisy scavenging; decays upon station departure, Silent Running, and guarded nights.
- **Carriage Fortifications (`systems/construction_manager.gd`, `systems/train_navigation.gd`):**
  - Added buildable **Window Barricade** (`window_barricade`, `140 HP` Lv.1 / `220 HP` Lv.2) absorbing zombie breach damage in reinforced carriages.
  - Added 7 interactive **Bulkhead Lock** stations (`gangway_lock_0`..`gangway_lock_6`) across all inter-unit gangways, sealing rear carriages to contain zombies while blocking crew pathfinding across locked doors until unlocked or bashed open.
- **Real-Time 3D Tactical Train Breaches (`systems/breach_manager.gd`, `systems/zombie_unit.gd`):**
  - Triggered at `threat >= 80` while stationary; spawns **3 to 6** ultra-low-poly 3D `ZombieUnit`s (**`100` triangles each** — well below the `3,000`-tri budget — using static shared materials, `cast_shadow = OFF`, and procedural shambling/clawing animation) advancing from `carriage_7`/`carriage_6` toward `living_double_decker`.
  - Defenders intercept in melee using equipped tools/weapons (`crowbar`, `railway_wrench`, `mechanical_tools` + Viktor combat bonus), trading blows with bite `infection` risk, OR escape via **Emergency Depart** surge from the locomotive. Resolving a breach drops Threat by `38–42` points and logs a bilingual Journal entry.

### Pillar 5 — Win / Loss Stakes & Run Summary Dossier
- **Individual Mortality vs. Full Crew Game Over (`systems/party_manager.gd`, `systems/endgame_manager.gd`):**
  - Losing 1 crew member in a multi-survivor party triggers a somber **Survivor Lost** notification, logs their cause of death (`health`, `infection`, or `hypothermia`), applies a heavy crew morale shock, and continues the journey until 0 living crew remain.
  - **Defeat Triggers:** All active survivors dead, OR **Stranded** mid-route (`0L` fuel + `0` jerrycans while halted between stations -> exposes `Send Distress Signal / Abandon Train` defeat action).
  - **Victory Triggers:** Survive to **Day 100** OR complete all **Settlement Reserve** milestones.
- **Endgame Run Summary Dossier (`ui/endgame_panel.gd`):**
  - Displays outcome, cause, Days Survived, km Traveled, Survivors Saved/Lost/Recruited, Expeditions, Barter Trades, Zombie Breaches Survived, and Stations Built, with **New Journey**, **Main Menu**, and **Continue Endless** (lifting the Day 100 cap on Victory).

---

## 3. Optimization, Automated Test Matrix & APK Verification

### 3.1 Export Asset Cleanup & Payload Breakdown
- Configured `exclude_filter` in `export_presets.cfg` to strip unreferenced legacy assets (`assets/models/railway_living_car*`, `assets/backgrounds/*`, `assets/textures/env_*`, legacy ground/paper prototypes, unused serif/bold font variants, and superseded color portraits).
- **APK Size Reduction:** Reduced signed APK size from **`132.50 MB`** (`DEAD_EXPRESS_v0.5.3.2_ANIM.apk`) to **`116.80 MB`** (`122,470,629` bytes) — a **`-15.70 MB` (`-11.8%`)** reduction with `0` unreferenced legacy assets remaining in the ZIP payload. The remaining `116.80 MB` consists exclusively of the ARM64 Godot 4.7.2 native engine (`24.29 MB`) plus active 8-unit train/character `.scn` meshes (`37.3 MB`) and active `ETC2` VRAM-compressed `.ctex` textures (`49.8 MB`) stored with `ZIP_STORED` so Android NDK `AAsset_openFileDescriptor` can stream resources via zero-copy `mmap`.

### 3.2 Validation Matrix

| Test / Verification Gate | Status | Evidence & Notes |
|---|---|---|
| Full Automated Test Suite (`tests/test_dead_express.gd`) | **PASS** | **`189 passed, 0 failures`** (`EXIT_CODE=0`, zero script/runtime errors). Preserved all 164 existing tests + 25 new V0.6.0 assertions. |
| Pillar 1: 4-Survivor Roster, Duo Start, Recruitment, Switching, Autonomous AI, Multi-Role Night & 2-Crew Scavenging | **PASS** | Verified Viktor & Maja traits, 2-crew start, recruitment to 4/4 + 4 HUD portrait cards, simultaneous movement, low-hydration autonomous AI + manual override, 4-role overnight simulation, and 2-crew scavenging while 2 crew remain controllable aboard. |
| Pillar 2: Dynamic Power Grid, Overload, Cabin Heating, Hypothermia & Lv.2 Station Upgrades | **PASS** | Verified real kW load/overload (`-50%` efficiency, electrical wear, HUD alert), Lv.2 Generator (`+4.0 kW`) grid recovery, Lv.2 Shelf (`145 -> 170` cap), Lv.2 Planter + Maja bonus (`+4` yield), winter snow night `-12.0°C` hypothermia warning/HP drain, and `+17.0°C` HIGH heating recovery. |
| Pillar 3: TWOM Barter Trading & +10 Moral Dilemmas | **PASS** | Verified `1.50x` hospital med multiplier, `1.45x` industrial parts multiplier, Fairness Meter tiers (`unacceptable` -> `fair` -> `generous`), atomic barter swap, `28` total events, and empathetic Maja vs. pragmatic Tomasz morale divergence. |
| Pillar 4: Threat Meter, Barricades, Bulkhead Locks & 3D Zombie Breaches | **PASS** | Verified Threat rise/decay, `140 HP` Window Barricade absorption, locked Bulkhead #1 navigation blocking, `100`-triangle 3D `ZombieUnit`s (`<= 3,000` budget), melee repel + bite infection (`Threat -> 42.0`), and Emergency Depart escape (`-38` Threat). |
| Pillar 5 & Save Schema v7: Mortality, Stranded, Victory, Endless & `v5 -> v7` Migration | **PASS** | Verified single-survivor death morale shock (`82 -> 60.4`) with run continuation, all-dead Game Over dossier, Stranded mid-route defeat, Settlement Reserves Victory + Continue Endless (`Day 101+`), full v7 Save/Load round-trip, and `v5 -> v7` legacy migration. |
| Bilingual VI/EN Localization Audit | **PASS** | `747` bilingual keys in `localization/translations_data.gd`; `0` missing `tr()` keys across all scripts. |
| Signed Android ARM64 APK Verification (`aapt2` + `apksigner`) | **PASS** | `com.seaw.deadexpress`, `versionCode='20'`, `versionName='0.6.0'`, `arm64-v8a`, APK Signature Scheme v2 + v3 verified with preserved `CN=DEAD EXPRESS Debug, OU=Mobile, O=SEAW` certificate (`SHA-256: 46506638fd4063551dfcdfeab5dd010c90a36cc86f38bd914d11f77c9db09641`). All prior APKs in `BUILDS/` preserved. |
| Live Physical Hardware Visual & 60 FPS Profiling on Samsung Galaxy Z Fold 6 | **NOT TESTED** | No physical Android device attached via ADB in the headless build environment; requires on-device playtest verification on Galaxy Z Fold 6 (folded & unfolded displays). |

---

## 4. New & Updated Files Summary

- **New Modular Systems (`systems/`):**
  - `systems/living_express_coordinator.gd`
  - `systems/party_manager.gd`
  - `systems/train_utilities_manager.gd`
  - `systems/trading_manager.gd`
  - `systems/threat_manager.gd`
  - `systems/zombie_unit.gd`
  - `systems/breach_manager.gd`
  - `systems/endgame_manager.gd`
- **New UI Panels (`ui/`):**
  - `ui/party_hud_strip.gd`
  - `ui/trading_panel.gd`
  - `ui/endgame_panel.gd`
- **Updated Core Scripts, Data & UI:**
  - `scripts/main.gd`, `scripts/survivor_controller.gd`
  - `systems/game_state.gd`, `systems/day_night_cycle.gd`, `systems/night_cycle_manager.gd`, `systems/scavenging_manager.gd`, `systems/construction_manager.gd`, `systems/narrative_event_engine.gd`, `systems/train_navigation.gd`
  - `data/survivor_profile.gd`, `data/character_roster_data.gd`, `data/item_database.gd`, `data/journey_balance.gd`, `data/construction_catalog.gd`, `data/dialogue_data.gd`, `data/narrative_events_data.gd`
  - `localization/translations_data.gd`
  - `ui/character_select.gd`, `ui/intro_sequence.gd`, `ui/locomotive_panel.gd`, `ui/station_panel.gd`, `ui/night_prep_panel.gd`, `ui/scavenging_panel.gd`
  - `project.godot`, `export_presets.cfg`, `README.md`, `tests/test_dead_express.gd`
