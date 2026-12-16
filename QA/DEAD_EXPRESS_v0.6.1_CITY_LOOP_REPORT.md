# DEAD EXPRESS V0.6.1 — CITY-BY-CITY BASE LOOP & 24/7 LOADOUT SCAVENGING REPORT

**Build:** `BUILDS/DEAD_EXPRESS_v0.6.1.apk` (`versionName="0.6.1"`, `versionCode=21`, `com.seaw.deadexpress`, `arm64-v8a`, `116.93 MB` / `122,614,647 bytes`)  
**Engine / Renderer:** Godot `4.7.2.stable` — `GL Compatibility` (Samsung Galaxy Z Fold 6, Landscape, 100% Offline)  
**Pre-Change Recoverable Backup:** `/root/.gemini/antigravity-cli/brain/b4cae8c0-24dd-4a85-9622-5a60b993a4d6/scratch/dead_express_v0.6.0_pre_v061_backup.tar.gz` (`217 MB`)

---

## 1. Summary of V0.6.1 Core Gameplay Overhaul

### 1.1 City-by-City Mobile Base & 45 Persistent Districts (`data/city_districts_data.gd`, `systems/city_manager.gd`)
- Mapped all **9 Railway Locations** into full **Cities** containing **4 to 6 distinct Districts** (`45` total districts):
  - **Gas Station / Fuel Depot:** Primary Diesel Fuel & Jerrycan supply; supports siphoning `50L` fuel cans using packed `empty_jerrycan`.
  - **Hospital / Clinic:** Medical bandages & antibiotics (`field_medkit`), clean water, elevated zombie/infection hazard.
  - **Apartment Block / Supermarket:** Food, clean water, seeds, timber/scrap, and highest probability of encountering Barter Traders or Recruitable Survivors.
  - **Mechanic Yard / Rail Depot:** Mechanical parts, electrical components, heavy construction steel, and switchyard clearance keys.
  - **Police / Checkpoint (mid/late cities):** Crowbars, heavy flashlights, railway wrenches, lockpicks, high zombie threat, and fortified armory locks.
- **Per-District State:** Tracks `loot_remaining_pct` (`100% -> 0%`, displaying **`CLEARED` / `ĐÃ DỌN SẠCH`** at `0%`), `danger_level` (`Low` / `Medium` / `High` / `Extreme`), `zombie_presence`, `locked_containers` (opened via `crowbar`, `lockpick`, or `mechanical_tools`), and `dark_interior` (`flashlight` recommended).
- **City Departure Gate (`CityManager.evaluate_departure_gate`, `LocomotiveSystem.depart_route`):**
  - Moving to the next City requires: **(1)** Minimum Diesel Fuel for the route, **(2)** Locomotive Engine Health `>= 40%`, and **(3)** Any City-specific rail blocker cleared (either by finding the clearance key in the key District or spending repair parts/materials).
  - Clicking **Depart to Next City** launches the 2.5D train travel sequence (triggering `1–2` travel events en route) and parks the train permanently at the newly reached City.

### 1.2 24/7 Continuous Loadout & Room-by-Room Tactical Scavenging (`systems/scavenging_manager.gd`, `ui/city_map_panel.gd`, `ui/scavenging_expedition_panel.gd`)
- **24/7 Launch & Day/Night Modifiers (`00:00–23:59`):**
  - **Daytime (`06:00–18:00`):** Clear outdoor visibility (no flashlight penalty outdoors), `-20%` zombie aggression, higher rival scavenger/bandit encounter rate.
  - **Nighttime (`18:00–06:00`):** Faster body warmth loss (`-0.68°C/h`), `+45%` zombie noise sensitivity, `flashlight` strongly recommended (`-35%` visibility & slower search if unlit), `+38%` stealth rare loot multiplier.
- **TWOM-Style Backpack Loadout Packer (`CityMapPanel`):**
  - Select `1–2` onboard survivors and pack tools from Train Storage (`crowbar`, `flashlight`, `railway_wrench`, `mechanical_tools`, `lockpick`, `field_medkit`, `empty_jerrycan`, `clean_water_bottle`, `backpack +6kg`).
  - Every packed tool occupies real kg carry capacity (`24 kg` Tomasz / `16 kg` Elena / `22 kg` Viktor / `15 kg` Maja), reducing free kg available for loot.
- **Interactive 3–5 Zone Tactical Modal (`ScavengingExpeditionPanel`):**
  - Step room-by-room (`15–45` in-game minutes per action): **Search Quietly**, **Loot Fast / Pry Locked Container**, **Check for Survivors / Trader**, **Use Medkit**, **Next Zone**, or **Retreat to Train**.
  - **Backpack Management:** Take vs. leave items behind (`+1` / `Take All Fitting` / `-1`) bounded strictly by remaining kg capacity.
  - **Dynamic Ambushes:** High noise or unlit dark rooms trigger Zombie/Bandit ambushes (**Fight Off** using equipped melee weapon/tool vs. **Flee Zone**).
  - Returning deposits all looted items and unconsumed gear directly into Train Storage and updates the District's `loot_remaining_pct`.

### 1.3 Parked Train Base Sync & HUD Updates (`systems/living_express_coordinator.gd`, `systems/objective_tracker.gd`)
- Every scavenging room action advances the continuous 24/7 clock across midnight boundaries while stepping remaining onboard crew tasks/AI, power/heating kW grid, station production (`water_purifier`, `vegetable_planter`), and parked station Threat/Zombie Breach checks.
- Updated top HUD status bar (`CityStatusHudButton`) and Objectives (`ObjectiveTracker.format_with_city_status`) to show **Current City Name**, **Districts Cleared (`e.g., 2/5`)**, and live **Departure Readiness**.

---

## 2. Verification & QA Matrix

| Gate | Status | Result & Evidence |
|---|---|---|
| Automated Regression & V0.6.1 Test Suite (`tests/test_dead_express.gd`) | **PASS** | **`197 passed, 0 failures`** (`EXIT_CODE=0`, `0` script errors, `0` ObjectDB leaks). Verified all 189 prior assertions + 8 comprehensive V0.6.1 suites. |
| City & District Generation / Depletion | **PASS** | All `9` Cities verified with `4–6` Districts (`45` total), `100% -> 0% CLEARED` depletion, and HUD/Objective `1/4` sync. |
| 24/7 Hourly Clock & Parked Base Sync | **PASS** | Launched expedition at `23:30`, crossed midnight to `Day 3`, and verified live onboard `Water Purifier` production advancement while Elena remained controllable aboard. |
| TWOM Loadout Weight, Siphon & Tool Modifiers | **PASS** | Verified gear weight deduction (`2.7 kg -> 21.3 kg` free), `backpack +6 kg`, overweight rejection, `empty_jerrycan -> diesel_jerrycan` pump siphoning, locked cache blocking without pry tools, and `crowbar` prying. |
| Day vs. Night Modifiers & City Departure Gate | **PASS** | Verified Day vs. Night modifiers, Flashlight dark-penalty negation, Departure Gate blocking (`Blocker`, `Engine < 40%`, `Fuel < Route`), `2` transit events, and permanent arrival parking. |
| Save Schema v8 & VI/EN Localization | **PASS** | `SAVE_SCHEMA_VERSION = 8` round-trip + automatic `v7 -> v8` migration safely parking legacy mid-route saves at their current City; `848` VI/EN translation keys (`0` missing). |
| Signed Android ARM64 APK (`aapt2` + `apksigner`) | **PASS** | `com.seaw.deadexpress`, `versionCode='21'`, `versionName='0.6.1'`, `arm64-v8a`, APK Signature Scheme v2 + v3 verified (`SHA-256: 46506638fd4063551dfcdfeab5dd010c90a36cc86f38bd914d11f77c9db09641`). |
