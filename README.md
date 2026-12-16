# DEAD EXPRESS (v0.6.1 — "City-by-City Base Loop & 24/7 Loadout Scavenging")

Dark, realistic 3D side-view cutaway railway survival game inspired by *This War of Mine*, built with **Godot 4.7.2 (GL Compatibility)** for **Samsung Galaxy Z Fold 6** (ARM64-v8a, Landscape, Fullscreen Immersive, 100% Offline).

## What's New in V0.6.1 — City-by-City Base Loop & 24/7 Loadout Scavenging
- **9 Cities & 45 Persistent Districts (`data/city_districts_data.gd`, `systems/city_manager.gd`)**: Every railway stop now operates as a parked mobile-base **City** with **4–6 distinct Districts** (*Gas Station / Fuel Depot*, *Hospital / Clinic*, *Apartment Block*, *Supermarket*, *Mechanic Yard / Rail Depot*, and *Police / Checkpoint*), tracking `loot_remaining_pct` (`100% -> 0% CLEARED`), `danger_level`, `zombie_presence`, `locked_containers` (`Crowbar` / `Lockpick`), `dark_interior` (`Flashlight`), and **City Departure Gates** (`Route Diesel Fuel`, `Engine Health >= 40%`, and `City Rail Blockers`).
- **24/7 Continuous Hourly Loadout & Interactive Room-by-Room Scavenging (`systems/scavenging_manager.gd`, `ui/city_map_panel.gd`, `ui/scavenging_expedition_panel.gd`)**: Dispatch 1–2 survivors at **any hour (00:00–23:59)** with a TWOM-style **Backpack Loadout** packed from Train Storage (tools occupy real carry weight, trading off against loot capacity; `Empty Fuel Can` siphons 50L Diesel at Gas Stations), experience **Daytime (06:00–18:00)** vs. **Nighttime (18:00–06:00)** tactical modifiers, and step through **3–5 Rooms/Zones** (`Search Quietly`, `Loot Fast / Pry Lock`, `Check Survivors/Trader`, `Fight/Flee Ambushes`, and `Take vs. Leave Behind` backpack management).
- **Live Parked Train Base Synchronization & HUD City Strip (`systems/living_express_coordinator.gd`, `systems/objective_tracker.gd`)**: Room actions advance the continuous 24/7 game clock by 15–45 minutes while syncing remaining onboard crew tasks, power/heating grid, station production, and zombie threat/breach defense; HUD top bar and Objectives show **Current City**, **Districts Cleared (`e.g., 2/5`)**, and **Departure Readiness**.
- **Save Schema v8 & Bilingual VI/EN Localization (`systems/game_state.gd`, `localization/translations_data.gd`)**: Automatic `v3..v7 -> v8` save migration (parking legacy mid-route saves safely at their current City) and `848` bilingual Vietnamese (default) + English keys (`0` missing).

## Build & Export
- Package: `com.seaw.deadexpress` · Version: `0.6.1` (`versionCode 21`) · Architecture: `ARM64-v8a`
- Persistent Debug Keystore: `/root/.local/share/godot/keystores/dead_express_debug.keystore`
- Output APK: `BUILDS/DEAD_EXPRESS_v0.6.1.apk`
- Engineering & QA Report: `QA/DEAD_EXPRESS_v0.6.1_CITY_LOOP_REPORT.md`
