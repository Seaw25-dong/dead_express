# DEAD EXPRESS V0.8.7 — STARK MONOCHROME "THIS WAR OF MINE" UI THEME, 28 ILLUSTRATED ITEM ICONS, 5 FULL TRAIN STATION UIs & WORKSHOP/HUD BUG FIXES REPORT

- **Version:** `0.8.7` (`versionCode = 32`, `com.seaw.deadexpress`)
- **Engine & Renderer:** Godot `4.7.2.stable` (`gl_compatibility`, ARM64-v8a, locked `60 FPS`, 100% offline)
- **Target Displays Verified:** Samsung Galaxy Z Fold 6 Cover (`23:9` / `968x420`), Unfolded (`2160x1856`), and Standard HD (`1280x720`)
- **Signed APK Output:** `/storage/emulated/0/Download/Dead Express/BUILDS/DEAD_EXPRESS_v0.8.7.apk` (`166 MB`, APK Signature Scheme v2 + v3 verified)
- **Headless Test Suite:** `228 passed, 0 failures, 0 script errors, 0 resource leaks`

---

## 1. Pillar 1 — Global Stark Monochrome *This War of Mine* UI Theme (`ui/ui_theme.gd`, `ui/tactical_icon_widget.gd`)

Unified all modals, panels, cards, tabs, progress bars, and HUD chrome across the entire game into a strictly black-and-white charcoal-and-ink aesthetic with zero bright amber/orange/blue/green UI glow:

| Theme Token | Hex / Value | Purpose |
| :--- | :--- | :--- |
| `COLOR_MODAL_DIM` | `#000000CC` | Full-screen modal backdrop dim |
| `COLOR_PANEL_CHARCOAL` | `#070707F2` | Primary panel fill + tiled `96x96` procedural graphite/scratch grain overlay |
| `COLOR_SLOT_FILL` / `HOVER` / `DISABLED` | `#111111` / `#1A1A1A` / `#0B0B0B` | Inner item slots, blueprint cards, and supply tiles |
| `COLOR_BORDER_ASH` / `COLOR_BORDER_ACTIVE` | `1px #3E3E3E` / `2px #EAEAEA` | Weathered ash-grey borders and stark chalk-white selected/active frames |
| `COLOR_CTA_FILL` / `COLOR_CTA_TEXT` | `#E2E2E2` / `#0B0B0B` | Primary CTAs (`SỬ DỤNG`, `NẤU NGAY`, `CHẾ TẠO NGAY`, `ĐIỀU TRỊ`, `LƯU THÔNG TIN VÀO NHẬT KÝ >`, `TIẾN VÀO KHU PHỐ`) |
| `COLOR_SEC_BTN_FILL` / `BORDER` / `TEXT` | `#141414` / `1px #4A4A4A` / `#DCDCDC` | Secondary action buttons, tabs, and batch steppers |
| `COLOR_BAR_TRACK` / `BORDER` / `FILL` | `#0C0C0C` / `1px #3A3A3A` / `#D8D8D8` & `#8C8C8C` | Recessed monochrome progress tracks and primary/secondary fills |

---

## 2. Pillar 2 — 28 Auto-Sliced Monochrome Illustrated Item Icons (`data/item_icon_db.gd`, `res://assets/icons/items/`)

Auto-discovered `Icons_consumables_4x4.png` (`2048x2048`, `1:1` 4x4 grid) and `Icons_gear_4x3.png` (`2336x1752`, `4:3` 4x3 grid), stripped disconnected bottom-right corner sparkle watermarks (`empty_jug.png` & `batteries_matches.png`), applied dark edge defringing, trimmed tight item bounding boxes, and center-padded all 28 icons into `128x128` RGBA transparent PNGs:

- **4x4 Consumables Sheet (1..16):** `raw_food.png`, `cooked_meal.png`, `canned_food.png`, `clean_water.png`, `rainwater.png`, `firewood_fuel.png`, `raw_materials.png`, `mechanical_parts.png`, `bandage.png`, `antibiotics.png`, `first_aid_kit.png`, `antiseptic_alcohol.png`, `painkillers.png`, `herbal_tea.png`, `diesel_can.png`, `empty_jug.png`.
- **4x3 Gear & Components Sheet (1..12):** `crowbar.png`, `railway_wrench.png`, `flashlight.png`, `tool_kit.png`, `lockpick_set.png`, `field_backpack.png`, `pocket_watch.png`, `tactical_vest.png`, `electronics.png`, `radio_parts.png`, `ammo_9mm.png`, `batteries_matches.png`.
- **Centralized `ItemIconDB` (`data/item_icon_db.gd`):** Bound 100% of `ItemDB.ITEMS` across **Inventory, Kitchen, Workbench, Medical Cabinet, City Map Loadout, Scavenge Loot Transfer, Character Dossier, and Barter Trading**.

---

## 3. Pillar 3 — All 5 Tactile Monochrome Train Station UI Panels

1. **`KHO VẬT TƯ & HÀNH TRANG` (`ui/inventory_panel.gd`):**
   - Top bar with 5 category filter tabs (`[Tất cả]`, `[Thực phẩm]`, `[Y tế]`, `[Dụng cụ]`, `[Vật liệu]`) and `✕` close button.
   - 3-column responsive layout (`SCROLL_MODE_DISABLED` horizontal scrollbars): Left 3-column square icon card grid (`64px` icon + top-right `xQty` badge + `2px #EAEAEA` active border), Middle personal pack weight bar (`X.X / 24.0 kg` + `Trống: XX.X kg`) with quick `Cất` buttons, and Right `96px` item detail card with **`SỬ DỤNG`**, **`LẤY VÀO BA LÔ`**, and **`CẤT VÀO KHO`**.
2. **`BẾP NẤU ĂN & LƯƠNG THỰC` (`ui/kitchen_panel.gd`):**
   - Top 6-pill live stock summary bar with explicit Raw vs. Cooked visibility: `Đồ sống: X` | `Đồ chín: X` | `Đồ hộp: X` | `Nước mưa: X` | `Nước sạch: X` | `Nhiên liệu: X`.
   - Left 4 illustrated recipe cards (`Nấu bữa ăn nóng`, `Hầm súp dinh dưỡng`, `Đun sôi nước mưa`, `Sấy khô thịt`); Right `84px` dish illustration, visual ingredient flow (`have/need + ... → output`), effect summary, batch stepper `- [1] +`, cook duration, and **`NẤU NGAY`** CTA.
3. **`ĐÀI RADIO SÓNG NGẮN — DÒ KÊNH PHÁT THANH` (`ui/radio_panel.gd`):**
   - Left military tuner with `88 — 92 — 96 — 100 — 104 — 108 MHz` frequency scale & needle, fine-tune controls, live procedural `_draw()` white-on-black oscilloscope waveform + 8-segment vertical signal LED meter, and 4 quick-tune channel buttons (`88.5 MHz • Thời tiết`, `94.2 MHz • Tín hiệu & Thương nhân`, `101.8 MHz • Cảnh báo Khu phố`, `106.4 MHz • Nhạc cổ điển (+Tinh thần)`).
   - Right broadcast pane showing `● TÍN HIỆU RÕ (96%)` vs `◌ NHIỄU SÓNG`, dynamic timestamped Vietnamese/English broadcast transcripts synced with live Day/Weather/City Districts, **`DÒ KÊNH KHÁC`**, and **`LƯU THÔNG TIN VÀO NHẬT KÝ >`** (awarding `+6` crew morale on `106.4 MHz`).
4. **`BÀN SỬA CHỮA & CHẾ TẠO CƠ KHÍ` (`ui/workbench_panel.gd`):**
   - 4 category tabs (`[Dụng cụ & Vũ khí]`, `[Sửa chữa Tàu]`, `[Vật tư sinh tồn]`, `[Nâng cấp Trạm]`), Left 2-column blueprint card grid, and Right monochrome drafting-grid specification card with active mechanic perk badge (Tomasz `-30% thời gian`), ingredient tiles (`have / need`), and **`CHẾ TẠO NGAY`** CTA (supporting item fabrication, `+22%` Diesel engine overhaul, `+25%` power grid stabilization, `+15` storage rack expansion, and `-18%` threat bulkhead reinforcement).
5. **`TỦ THUỐC & TRẠM Y TẾ` (`ui/medical_panel.gd`):**
   - Left patient condition card with live desaturated monochrome portrait, body temperature, HP & Stamina bars, status pills, and one-tap `CÁC THÀNH VIÊN KHÁC` switcher.
   - Right `2x3` visual supply grid (`Băng gạc sạch`, `Kháng sinh`, `Hộp sơ cứu`, `Cồn sát trùng`, `Thuốc giảm đau`, `Trà thảo mộc`) with real icons, `[xQty]`, healing previews, and **`ĐIỀU TRỊ CHO <NAME> (Dùng <Item> x1) ▶`** CTA.

---

## 4. Pillar 4 — Live Playtest Bug Fixes

1. **Mechanical Workshop (`workshop` / `Xuong_co_khi`) Floor & Camera Framing (`systems/scavenge_level_builder.gd`, `systems/scavenge_camera.gd`):**
   - Seated the actual ground-level concrete slab foundation (`foundation_bot_ny = 0.8960`) flush at `Y = 0.0` (placing the subterranean vehicle inspection pit `ny = 0.896..0.952` underground at `-0.67m` behind Layer 4) and raised Ground Floor `ny_fl` from `0.900` to `0.856` (`floor_y = +0.51m`), keeping Tomasz flush on the painted concrete floor well above the pit.
   - Increased rooftop truss sky headroom (`>= 1.55m`) and night foreground rail visibility (`albedo 0.44..0.52`) so corrugated roof trusses and bottom-anchored Layer 4 railway tracks both frame cleanly on Cover (`23:9`) & Unfolded (`2160x1856`).
2. **Scavenge HUD Low-Percentage Backpack Weight Bar Glitch (`ui/scavenge_hud.gd`, `ui/ui_theme.gd`):**
   - Enabled `clip_contents = true` on `hp_bar`, `stamina_bar`, and `weight_bar`, reduced track corner radius to `1px`, and set fill corner radius to `0px` below `5%` fill (`0.4 / 24.0 kg = 1.67%`), eliminating the `6x6` `StyleBoxFlat` minimum-size rounded dot overflow beneath the track.
3. **Train Base HUD Duplicate Bottom-Left Controls (`scripts/main.gd`, `ui/train_minimap.gd`):**
   - Embedded the collapsible 8-carriage `train_minimap` drawer inside `floor_switcher_panel` and removed its redundant outer frame, toggle button, and duplicate `← Góc nhìn trước` button so strictly **one** unified collapsible `Sơ đồ tàu ▾` + `[Tất cả] [Tầng 2] [Tầng 1]` + `[← Góc nhìn trước]` block renders at bottom-left.

---

## 5. Automated Verification & APK Signature Summary

- **Headless Test Suite (`tests/test_dead_express.gd`):** `DEAD_EXPRESS_V087_TEST_RESULT: PASS (228 passed, 0 failures)`
- **Offline & Leak Integrity:** `0` network nodes, `0` leaked RIDs/orphan nodes on exit.
- **APK Verification (`aapt2` & `apksigner`):**
  - File: `/storage/emulated/0/Download/Dead Express/BUILDS/DEAD_EXPRESS_v0.8.7.apk` (`166 MB`)
  - Package: `com.seaw.deadexpress` | `versionCode='32'` | `versionName='0.8.7'` | `arm64-v8a`
  - Signature Schemes: `v2 = true`, `v3 = true`
