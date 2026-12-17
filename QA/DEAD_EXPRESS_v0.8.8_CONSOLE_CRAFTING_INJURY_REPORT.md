# DEAD EXPRESS V0.8.8 — Engineering & QA Verification Report

**Version:** `0.8.8` (`versionCode = 33`)  
**Engine & Renderer:** Godot `4.7.2.stable` (`gl_compatibility`, Mobile, 100% Offline, Locked 60 FPS)  
**Target Device:** Samsung Galaxy Z Fold 6 (Cover `23:9` & Unfolded `2160x1856`, `arm64-v8a`)  
**Signed APK:** `/storage/emulated/0/Download/Dead Express/BUILDS/DEAD_EXPRESS_v0.8.8.apk`  
**Automated Regression Suite:** `233 / 233 PASSED (0 failures, 0 resource leaks)`

---

## 1. Pillar 1 — Auto-Sliced Monochrome Station Icons & Cleaned Intro Art (`BACKGROUNDS/UI/`)
- **Station Icon Sprite Sheet (`Icons_stations_3x2.png`, `2496x1664`):**
  - Stripped residual light/white background pixels and corner watermark artifacts into crisp anti-aliased RGBA transparency and center-padded all 6 station illustrations to `160x160` PNGs inside `res://assets/icons/stations/`:
    1. `station_bed.png` — *Giường nghỉ*
    2. `station_workbench.png` — *Bàn chế tạo cơ khí*
    3. `station_garden.png` — *Thảm trồng rau*
    4. `station_water_filter.png` — *Máy lọc nước*
    5. `station_rain_collector.png` — *Bộ hứng nước mưa*
    6. `station_stove.png` — *Bếp lò cải tiến*
  - Wired into `data/item_icon_db.gd` (`get_station_icon`, `has_station_icon`, `make_station_icon_rect`) and `scripts/main.gd` (`_get_icon`).
- **Cinematic Intro Art (`Intro_train_bg.png`, `3061x1312` -> `2304x988`):**
  - Removed the bottom-right sparkle watermark and imported cleanly into `res://assets/ui/intro_train_bg.png`.

---

## 2. Pillar 2 — Physical Walk-to-Interact on the Train (`scripts/main.gd`, `ui/circular_station_button.gd`)
- Eliminated instant remote station modal popups across all onboard train stations (Storage, Kitchen, Shortwave Radio, Workbench, Medical Cabinet, Bed, Locomotive Cab, and all newly built Toa 1 / Toa 2 stations).
- Tapping any station when `distance > 0.88m` or on a different floor/carriage commands the selected survivor to walk, climb stairs, and cross carriage gangways to that station's `approach_point` while displaying a monochrome pulsing target ring (`pending_walk_target`) on the target station icon.
- **Arrival & Cancellation:** Reaching `approach_point` automatically halts movement and opens the station's monochrome UI modal; tapping another floor location, switching survivors, or redirecting movement mid-walk immediately cancels the pending modal open.

---

## 3. Pillar 3 — Complete Crafting & 6 Large Onboard Stations (`systems/train_stations.gd`, `ui/station_build_panel.gd`)
- Built the stark monochrome drafting modal **`CHẾ TẠO & LẮP ĐẶT TRẠM TRÊN TÀU`** (`ui/station_build_panel.gd`), accessible from both the top-left Train HUD `[Xây trạm]` button and the Mechanical Workbench `[XÂY TRẠM LỚN ▶]` button, with 4 tabs (`[Trạm lớn trên tàu]`, `[Dụng cụ & Vũ khí]`, `[Vật tư sinh tồn]`, `[Gia cố Toa]`).
- Implemented all **6 functional Large Onboard Stations** with physical walk-to-slot construction in Toa 1 (`living_double_decker`) & Toa 2 (`carriage_2`), interactive monochrome circular markers, and full `GameState` save/load persistence:
  1. **Giường nghỉ (`bed_extra`):** `6 Nguyên liệu thô + 2 Phụ tùng` (Toa 1 • Tầng 2) — Extra bunk slot; restores `+55%` Stamina and heals remaining HP (`+22 HP`) once wounds are bandaged.
  2. **Bàn chế tạo cơ khí (`workbench_tier2`):** `8 Nguyên liệu thô + 4 Phụ tùng + 2 Linh kiện điện` (Toa 2 • Tầng 1) — Unlocks Tier-2 tools/armor blueprints and grants `-25%` craft/build time.
  3. **Thảm trồng rau (`vegetable_garden`):** `6 Nguyên liệu thô + 4 Nước sạch + 2 Phụ tùng` (Toa 2 • Tầng 1) — Passively grows `+2 Đồ sống` (`raw_ingredients`) every `48` in-game hours when watered, with interactive harvest/water action.
  4. **Máy lọc nước (`water_filter`):** `5 Nguyên liệu thô + 3 Phụ tùng + 1 Can nhựa rỗng` (Toa 2 • Tầng 2) — Purifies `Nước mưa chưa đun` into `Nước sạch` with `0` firewood/fuel burned.
  5. **Bộ hứng nước mưa (`rain_collector`):** `6 Nguyên liệu thô + 2 Phụ tùng + 1 Can nhựa rỗng` (Toa 2 • Tầng 2) — Passively collects `+2..4 Nước mưa` into train storage during rainy/overcast intervals.
  6. **Bếp lò cải tiến (`improved_stove`):** `7 Nguyên liệu thô + 3 Phụ tùng + 2 Gỗ/Nhiên liệu` (Toa 1 • Tầng 1) — Cuts cooking firewood consumption by `-50%` (`ui/kitchen_panel.gd`) and adds `+4.0°C` cabin heating (`systems/train_utilities_manager.gd`).

---

## 4. Pillar 4 — Physical Lever & Gauge Locomotive Console (`ui/locomotive_console.gd`)
- Replaced the legacy text-only locomotive panel with **`BUỒNG LÁI ĐẦU MÁY DIESEL V-12`**:
  - **Left Column (`ĐỒNG HỒ ĐO & TRẠNG THÁI`):** 4 custom `_draw()` scratched-glass circular analog gauges with animated stark white needles (`TỐC ĐỘ 0–80 km/h`, `DẦU DIESEL X/400 L` + range, `ĐỘNG CƠ XX%`, `TẢI ĐIỆN kW/%` + cabin/exterior temperatures).
  - **Center Column (`ĐIỀU KHIỂN HÀNH TRÌNH`):** Draggable/clickable 5-detent vertical notched throttle lever (`CẦN GA`: `DỪNG`, `25`, `40`, `60`, `80 km/h`), pull-down emergency brake lever (`PHANH KHẨN CẤP`), round ignition push-button (`KHỞI ĐỘNG MÁY`), and 3 metal flip switches (`MÁY PHÁT PHỤ`, `TĨNH LẶNG`, 3-pos `SƯỞI KHOANG`).
  - **Right Column (`HÀNH TRÌNH & BẢO TRÌ`):** Monochrome route clipboard (`ĐÍCH ĐẾN`, `Khoảng cách`, `Nhiên liệu cần: XX L (Hiện có: XXX L ✓ / ⚠ Thiếu dầu)`), `CHỌN ĐÍCH ĐẾN`, live cockpit `TIẾP NHIÊN LIỆU (+50L)` & `SỬA ĐỘNG CƠ`, and validated **`KÉO GA KHỞI HÀNH ▶`** CTA (enforcing Engine ON, Destination locked, and Fuel sufficient).

---

## 5. Pillar 5 — Cinematic Monochrome New-Game Intro Dialogue (`ui/intro_dialogue.gd`)
- Full-screen *This War of Mine* narrative opener displaying `res://assets/ui/intro_train_bg.png` with slow Ken Burns zoom/pan, procedural slanting rain & dark vignette overlay, top-left chapter header (`CHƯƠNG I • NGÀY 01 / 100` • `BÃI RAY NGẬP NƯỚC KRASNY`), and a `34%` pitch-black narrative bar featuring framed monochrome survivor portrait, bold speaker title, instant-finish typewriter story text, slide indicator (`1 / 4 ● ○ ○ ○`), `[Bỏ qua]`, and `[TIẾP THEO ▶]` -> `[BẮT ĐẦU SINH TỒN ▶]`.

---

## 6. Pillar 6 — Train HUD Fuel-to-Next-City Bar & Strict No-Auto-Heal Injury System
- **Train Base HUD Fuel Strip (`scripts/main.gd`):** Added a monochrome jerrycan-icon Diesel progress strip directly under the top-left Date/Location header showing live `Dầu Diesel: <current> / <max>L • Tới <Next City>: cần <required_fuel>L (✓ / ⚠ Thiếu dầu)` alongside the `[Xây trạm]` shortcut button.
- **Strict No-Auto-Heal Zombie Injuries (`scripts/survivor_controller.gd`, `data/item_database.gd`, `ui/medical_panel.gd`, `systems/night_cycle_manager.gd`):**
  - Guaranteed **zero** passive HP regeneration over time.
  - Zombie attacks inflict explicit persistent wound states (`Vết thương nhẹ`, `Chảy máu` with slow bleed drain, and `Nhiễm trùng` causing fever `> 37.4°C` and progressive HP drain), surfaced via a stark monochrome wound status badge on the bottom-right Train HUD survivor card.
  - HP recovery occurs **exclusively** through:
    1. **Băng gạc sạch (`+25 HP`) / Hộp sơ cứu (`+60 HP`, `-30%` infection):** Stops bleeding and transitions the wound to `Đã băng bó` (`bandaged`).
    2. **Kháng sinh (`-100%` infection) / Cồn sát trùng (`-60%` infection):** Cures `Nhiễm trùng` and clears fever drain.
    3. **Nghỉ ngơi / Ngủ trên Giường:** Recovers Stamina always, and heals remaining HP **only** after wounds are bandaged (`wound_state == "bandaged"`), with no untreated bleeding, `infection <= 10%`, and `satiety > 10%`.
