# DEAD EXPRESS V0.9.0 — WEAPONS, ODD-DAY TRADER, SLEEP/MADNESS, TRAIN EVENTS & MORNING REPORT

- **Version:** `0.9.0` (`versionCode = 34`, `package = com.seaw.deadexpress`)
- **Engine & Renderer:** Godot `4.7.2.stable` (`gl_compatibility`, ARM64-v8a, 100% offline)
- **Target Hardware:** Samsung Galaxy Z Fold 6 (Cover `23:9` & Unfolded `2160x1856`, locked `60 FPS`)
- **UI Aesthetic:** Strict stark black-and-white monochrome *This War of Mine* theme (`#070707` charcoal fills, `#111111` slots, `1px #3E3E3E` ash borders, `2px #EAEAEA` chalk-white active borders, `#E2E2E2` distressed off-white primary CTAs with `#0B0B0B` black typography)

---

## 1. Pillar 1 — Auto-Sliced Weapon & Ammo Icons + Morning Event Banners
- Auto-discovered and sliced `BACKGROUNDS/UI/Icons_weapons_4x2.png` via Python/PIL (background flood-stripped to clean alpha, trimmed and center-padded to `128x128` RGBA PNGs) into `res://assets/icons/items/`:
  1. `fire_axe.png` (*Rìu cứu hỏa*)
  2. `kitchen_knife.png` (*Dao làm bếp*)
  3. `combat_knife.png` (*Dao găm quân đội*)
  4. `machete.png` (*Dao rựa*)
  5. `pistol_9mm.png` (*Súng ngắn 9mm*)
  6. `hunting_rifle.png` (*Súng trường*)
  7. `ammo_rifle.png` (*Đạn súng trường*)
  8. `gunpowder_casings.png` (*Thuốc súng & Vỏ đạn*)
- Cleaned corner watermarks and imported 3 `1280x720` (`16:9`) monochrome event banners into `res://assets/ui/`: `morning_event_bandits.png`, `morning_event_zombies.png`, and `morning_event_calm.png`.
- Registered all 8 weapon/ammo icons in `data/item_icon_db.gd` (`ALL_8_WEAPON_ICON_NAMES`) so they render across Inventory, Workbench, Station Build, Trading, City Map Loadout, Scavenge Loot Transfer, and the 2.5D Scavenge HUD weapon slot.

## 2. Pillar 2 — Full Weapon Arsenal, Strict 0-Ammo Lock, Ammo Crafting & Location Loot
- **Item Database (`data/item_database.gd`):**
  - **Melee:** `kitchen_knife` (`0.3 kg`, `18 DMG`, `0.6m` silent noise), `combat_knife` (`0.4 kg`, `26 DMG`, `0.8m` silent noise), `machete` (`0.9 kg`, `34 DMG`, `1.8m` noise), `fire_axe` (`2.2 kg`, `44 DMG`, `4.2m` noise + chops/pries locked doors & barricades).
  - **Firearms:** `pistol_9mm` (`1.1 kg`, `48 DMG`, `7.8m` range, requires `ammo_9mm`, emits `14.0m` gunshot ripple) and `hunting_rifle` (`3.4 kg`, `78 DMG`, `11.5m` range, requires `ammo_rifle`, emits `18.0m` gunshot ripple).
  - **Ammunition & Propellant:** `ammo_9mm` (`0.08 kg`), `ammo_rifle` (`0.12 kg`), and `gunpowder_casings` (`0.25 kg`).
- **Strict 0-Ammo Lock & Ranged Firing (`systems/scavenge_session_controller.gd`, `systems/scavenge_ai_manager.gd`, `scripts/survivor_controller.gd`, `ui/scavenge_hud.gd`):**
  - Firearms strictly refuse to fire when matching ammo count in the expedition pack is `0` (`try_fire_equipped_firearm_at_zombie` plays dry-fire click SFX, displays `"Hết đạn!"` / `"Out of ammo!"` toast, deals `0` firearm damage, and allows close-quarters melee/fists fallback or weapon cycling).
  - Live shots consume `1` round, trigger a 3D barrel `OmniLight3D` muzzle flash + impact spark + survivor recoil pose + camera shake, and project a `14.0m` (`pistol_9mm`) or `18.0m` (`hunting_rifle`) floor sound ripple alerting nearby zombies.
  - Added procedural 3D right-hand weapon meshes for all 6 new weapons on `SurvivorController`.
- **Workbench Ammo Crafting (`ui/workbench_panel.gd`, `ui/station_build_panel.gd`):**
  - **Chế tạo Đạn 9mm (x4):** `1 Thuốc súng & Vỏ đạn + 1 Nguyên liệu thô` -> `+4 ammo_9mm`.
  - **Chế tạo Đạn súng trường (x3):** `2 Thuốc súng & Vỏ đạn + 1 Nguyên liệu thô` -> `+3 ammo_rifle`.
- **Location-Authentic Weapon & Ammo Distribution (`systems/scavenge_level_builder.gd`, `data/city_districts_data.gd`):**
  - `police_station`: High spawn rate for `pistol_9mm`, `hunting_rifle`, `ammo_9mm`, `ammo_rifle`, `combat_knife`, `gunpowder_casings`.
  - `supermarket`: Spawns `kitchen_knife` and `machete` alongside food/water.
  - `apartment`: Spawns occasional `kitchen_knife`, rare `fire_axe`, and locked drawers concealing `pistol_9mm` + `ammo_9mm`.
  - `workshop` & `gas_station`: Spawns `fire_axe`, `crowbar`, `railway_wrench`, and `gunpowder_casings`.

## 3. Pillar 3 — Odd-Day Trader Marek Schedule (3-Day Cooldown)
- Updated `systems/trading_manager.gd` (`is_trader_eligible_on_day`, `notify_city_arrival`, `get_next_expected_trader_day`):
  - Marek spawns strictly on odd days (`day % 2 == 1`) with `day - city_arrival_day >= 3` and `day - last_trader_visit_day >= 3` (producing `Day 5 -> Day 9 -> Day 13...` from Day 1, and first odd day `>= D + 3` upon arriving at a new city on Day `D`).
  - Surfaced next expected trader visit day in `ui/radio_panel.gd` (`94.2 MHz`), `ui/city_map_panel.gd`, and `ui/station_panel.gd`.

## 4. Pillar 4 — Half-Day Bed Sleep & Fatigue -> Madness (`Điên loạn`) -> Death
- **Half-Day Bed Sleep (`scripts/survivor_controller.gd`, `scripts/main.gd`):**
  - Sleeping in an onboard Bed advances the 24/7 clock by **`11.0` in-game hours** (`10–12h` half-day), restores `+74%–82%` Stamina, clears `hours_without_sleep = 0.0` & `madness_hours = 0.0`, steps passive rainwater/garden stations, and heals HP strictly when wounds are bandaged and uninfected.
- **Sleeplessness & Overwork Escalation:**
  - `Mệt mỏi` (`18h+` awake or low stamina): slower movement (`0.80x`) and `+24%` crafting/action duration.
  - `Kiệt sức` (`28h+` awake): heavy dark vignette boost (`+0.24`) and rapid morale decay (`+2.4/h`).
  - `Điên loạn` (`40h+` awake or `Morale <= 10%`): monochrome hallucination whisper bubbles, complex-task refusal (`can_perform_complex_tasks() == false`), heavy stamina/HP drain, and fatal collapse (`death_cause = "madness"`) if left untreated (`>= 6.0h`).

## 5. Pillar 5 — Train Electrical Failures & Sudden External Attacks
- **Electrical Failures (`systems/train_events.gd`, `systems/train_utilities_manager.gd`):**
  - Periodic short-circuits (elevated risk during `QUÁ TẢI ĐIỆN` or worn electrical health `< 55%`) dim and flicker interior carriage `Light3D`s, disable electric cabin heating/stations, pulse `loco_electrical`, and show `⚡ SỰ CỐ ĐIỆN TRÊN TÀU — Kiểm tra & sửa tủ điện ngay!`.
  - Repaired via Walk-to-Interact at `loco_electrical` (consuming `1 electrical_components` when available) to restore full lighting and heating.
- **Sudden External Attacks (`systems/train_raid_system.gd`):**
  - Triggers urgent monochrome defense modal (`⚠ BỊ TẤN CÔNG NGOÀI TÀU — Xác sống / Kẻ cướp đang áp sát toa!`) while parked, allowing armed defense (consuming `1` round with firearms or fighting with melee weapons), holding reinforced carriage doors (`Gia cố Toa`), or hiding in the dark.

## 6. Pillar 6 — Post-Scavenge New-Day Transition & 2-Column Illustrated Morning Report
- Extracting from a 2.5D scavenging run advances the calendar to **`Day + 1, 06:30`** (`trigger_post_scavenge_morning_transition`) and opens the 2-column stark monochrome Morning Report (`ui/morning_report_panel.gd`):
  - **Left 52% (`SỰ KIỆN ĐÊM QUA`):** Framed `16:9` monochrome event banner (`morning_event_bandits.png` / `morning_event_zombies.png` / `morning_event_calm.png`) + bordered event cards for overnight security, deposited expedition loot, and Trader Marek's odd-day arrival.
  - **Right 48% (`THÀNH VIÊN ĐOÀN TÀU` & `SẢN XUẤT & HỆ THỐNG QUA ĐÊM`):** Crew portrait cards (HP bar, wound state, fatigue/madness badge), overnight rainwater/garden/electrical status, and `BẮT ĐẦU NGÀY MỚI ▶`.

## 7. Automated Verification & Signed APK Build
- **Headless Test Suite (`tests/test_dead_express.gd`):** **`240 passed, 0 failures, 0 ObjectDB leaks`**.
- **Signed Android Export:** `/storage/emulated/0/Download/Dead Express/BUILDS/DEAD_EXPRESS_v0.9.0.apk` (`ARM64-v8a`, `versionCode = 34`, `versionName = "0.9.0"`, `v1 + v2 + v3` APK signatures verified).
