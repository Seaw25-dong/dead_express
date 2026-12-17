# DEAD EXPRESS V0.8.6 — ALL-6-MAP 3-LAYER DIORAMA CALIBRATION, LIVE WORLD-SPACE ZOMBIE SCALE & UNIFIED 4-SCREEN SURVIVAL UI REPORT

- **Version:** `0.8.6` (`versionCode = 31`, `com.seaw.deadexpress`)
- **Engine & Renderer:** Godot `4.7.2.stable` (`gl_compatibility`, ARM64-v8a, locked `60 FPS`, 100% offline)
- **Target Displays Verified:** Samsung Galaxy Z Fold 6 Cover (`23:9` / `968x420`), Unfolded (`2160x1856`), and Standard HD (`1280x720`)
- **Signed APK Output:** `/storage/emulated/0/Download/Dead Express/BUILDS/DEAD_EXPRESS_v0.8.6.apk` (`165 MB`, APK Signature Scheme v2 + v3 verified)
- **Headless Test Suite:** `225 passed, 0 failures, 0 script errors, 0 resource leaks`

---

## 1. Pillar 1 — All-6-Map 3-Layer Diorama Calibration, Clean Alpha, Full Normal Maps & Story-Aware Camera

### Root Cause Resolved
In V0.8.5, `DioramaLayer1_Backdrop` (`Z = -5.80m`) was centered vertically on the building plate (`proj_cy`) with a taller height than `world_h`, extending `1.86m` below `DioramaLayer4_RailForeground` (`Z = +1.45m`) and exposing wet asphalt underneath a floating railway track. In addition, 4-story locations (`hospital`, `apartment`) used the same fixed orthographic height as 2-story maps, clipping upper roofs, and only 2 of 6 locations had normal maps.

### Universal Ground Baseline (`Y = 0.0`) & Bottom-Anchored Rail
- **Layer 2 (`building.png`, `Z = -0.55m`):** Every map's calibrated concrete foundation bottom (`foundation_bot_ny`) is seated strictly flush at `Y = 0.0` (`±0.000m`). All 6 cutouts received a 2px dark-defringe / anti-halo pass to eliminate light exterior fringes, and all 6 locations now bind dedicated `1152px`-wide Sobel normal-relief maps (`building_normal.png`).
- **Layer 4 (`shared/scavenge_rail_fg.png`, `Z = +1.45m`):** Tiled seamlessly across `>= 120%` of the full backdrop width + pan overscan, mapping the opaque rail/ballast band (`UV.y` `0.792..1.000`) directly beneath the ground-floor foundation (`Y_proj = -1.28m .. +0.10m`).
- **Layer 1 (`backdrop.png`, `Z = -5.80m`, `0.30x` parallax):** Seated onto the identical `Y = 0.0` ground horizon behind Layer 2 so parked vehicles, fences, and courtyards rest naturally behind the railway track. Corner watermark sparkles were stripped from all 6 backdrops and foreground rail textures.
- **Dynamic Story-Aware Camera (`systems/scavenge_camera.gd`, `scripts/camera_rig.gd`):**
  - Anchors bottom camera frustum clamp inside opaque rail ballast (`rail_bottom_clamp_y = -1.245m`) so zero gap or asphalt ever appears below the foreground rail.
  - Dynamically scales orthographic height by story count and backdrop aspect ratio (`2F`: `12.55m–12.98m`, `3F`: `~13.10m`, `4F` `hospital` `16:9` & `apartment` `21:9`: `13.92m–14.45m`), framing crumbling rooftops + `>= 1.10m` stormy sky headroom down to the railway track while clamping strictly inside Layer 1 Backdrop bounds on Cover (`23:9`) and Unfolded (`2160x1856`) viewports.
- **Seamless Interior-Clipped Fog of War (`systems/scavenge_lighting.gd`, `shaders/diorama_fog_shroud.gdshader`):** Shroud quads align directly to structural concrete floor-slab and partition-wall centerlines (`0.0mm` seam gap between unrevealed rooms).

### Per-Location Calibration & Asset Verification Table

| Location ID | Source Folder | Stories | Processed Backdrop | Processed Building | Normal Map (`building_normal.png`) | `roof_top_ny` | `foundation_bot_ny` | Seated Ground `Y` |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| `gas_station` | `Tram_xang` | 2F | `2304x939` | `2304x988` | `1152x494` (Bound) | `0.0779` | `0.9342` | `0.000 m` |
| `hospital` | `Benh_vien` | 4F | `2304x1296` | `2304x1296` | `1152x648` (Bound) | `0.0926` | `0.8796` | `0.000 m` |
| `apartment` | `Khu_chung_cu_do_nat` | 4F | `2304x988` | `2304x988` | `1152x494` (Bound) | `0.0668` | `0.9686` | `0.000 m` |
| `supermarket` | `Sieu_thi_bo_hoang` | 2F | `2304x988` | `2304x988` | `1152x494` (Bound) | `0.1296` | `0.9696` | `0.000 m` |
| `police_station` | `Tram_canh_sat` | 3F | `2304x988` | `2304x988` | `1152x494` (Bound) | `0.0962` | `0.8694` | `0.000 m` |
| `workshop` | `Xuong_co_khi` | 2F | `2304x988` | `2304x988` | `1152x494` (Bound) | `0.0698` | `0.9524` | `0.000 m` |

---

## 2. Pillar 2 — True Live World-Space Zombie Height Normalization

- Implemented `ZombieUnit.compute_world_visual_aabb(node: Node3D) -> AABB` and `SurvivorController.compute_world_visual_aabb(node: Node3D) -> AABB`, transforming all 8 local AABB corners of every visible character `MeshInstance3D` through its live `global_transform` **after** 15-bone `Skeleton3D` rigging, parent scaling, and standing idle pose (excluding UI bars, floor rings, contact shadows, and held props).
- Every spawned Tripo zombie uniformly normalizes to `0.98 * survivor_world_height` (`98.0%`), re-snaps its lowest world-space vertex (`min_y`) flush to `floor_y`, and locks its gameplay Z coordinate to `WALK_Z = 0.45m` (including while climbing diorama staircases).

### Measured Live World-Space Heights (`compute_world_visual_aabb`)

| Character / Variant | Source Asset | Triangle Count | Live Standing World Height | Ratio vs. Survivor | Floor Snap Error (`min_y - floor_y`) | Z-Plane Delta (`|z_zombie - z_surv|`) |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: |
| **Tomasz Kowalski** (Survivor) | Procedural Rigged Survivor | `<= 1,400` | **`1.355 m`** | `100.0%` (Reference) | `0.0000 m` | `0.0000 m` (`Z = 0.45 m`) |
| **`zombie_character`** | `res://assets/characters/zombies/zombie_character.glb` | `2,770` (`<= 3,500`) | **`1.328 m`** | **`98.0%`** | `0.0000 m` | `0.0000 m` (`Z = 0.45 m`) |
| **`zombie_doctor`** | `res://assets/characters/zombies/zombie_doctor.glb` | `2,784` (`<= 3,500`) | **`1.328 m`** | **`98.0%`** | `0.0000 m` | `0.0000 m` (`Z = 0.45 m`) |
| **`zombie_man`** | `res://assets/characters/zombies/zombie_man.glb` | `2,794` (`<= 3,500`) | **`1.328 m`** | **`98.0%`** | `0.0000 m` | `0.0000 m` (`Z = 0.45 m`) |
| **`zombie_soldier`** | `res://assets/characters/zombies/zombie_soldier.glb` | `2,776` (`<= 3,500`) | **`1.328 m`** | **`98.0%`** | `0.0000 m` | `0.0000 m` (`Z = 0.45 m`) |

---

## 3. Pillar 3 — Unified 4-Screen Tactile Survival UI Overhaul

- **Shared Industrial Steel & Weathered Paper Theme (`ui/ui_theme.gd`, `ui/tactical_icon_widget.gd`):**
  - Unified dark gunmetal `#14181CE6`, weathered 1px steel borders `#444C54`, warm amber highlights `#D99B38`, muted crimson warnings `#C93B3B`, weathered paper `#DDD2BE` with dark ink `#1A1917`, and +25%–35% larger mobile-readable Vietnamese/English typography.
- **Screen A — 2.5D Scavenging HUD (`ui/scavenge_hud.gd`):**
  - Borderless drop-shadow top-left header (`<Location> • <Room>`, `NGÀY <Day> • <HH:MM> • <Ban ngày/Ban đêm>`) above 3 slim progress bars (`6–7px` height, `#0D1114CC` backing): crimson **HP** (pulses red below `25%`), amber-gold **Thể lực** (`| °C`), and ochre-to-crimson **Ba lô** (`kg`).
  - World-space **Survivor Overhead Dual-Bar** (`5px` crimson HP + `1.5px` gap + `3.5px` amber-gold Stamina) paired with the survivor nameplate and clipped behind unopened Fog of War shrouds.
- **Screen B — Tactical City Map & Visual Loadout (`ui/city_map_panel.gd`):**
  - 58% / 42% tactical split featuring `res://assets/ui/city_tactical_map.png` (`1600x1200`, watermark-cleaned, with procedural railway fallback), 6 clickable Location Pin Cards with vector icons, clearance bars, color-coded danger badges (`Thấp` / `Vừa` / `Cao`), glowing warm-amber active border, pulsing pin ring, and horizontal connector line.
  - Right panel displays a live cropped `backdrop.png` preview thumbnail, `BA LÔ DÃ CHIẾN: <used> / <max> kg` amber weight bar, 2-column tactile gear card grid with touch-friendly `- [qty] +` controls, warm-amber `TIẾN VÀO KHU PHỐ (Khám phá 2.5D thời gian thực) ▶` CTA, and compact City Departure Gate strip.
- **Screen C — Survivor Dossier (`ui/character_select.gd`):**
  - Top bar with `HỒ SƠ NGƯỜI SỐNG SÓT`, `[4 NGƯỜI SỐNG SÓT]` badge, and 4 wide horizontal portrait tabs (`Tomasz`, `Elena`, `Viktor`, `Maja`).
  - Left weathered paper card (`#DDD2BE`) with tilted Polaroid portrait, metallic paperclip accent, 5 stat icon pills (`Máu`, `No`, `Nước`, `Thể lực`, `Tinh thần`), visual starting gear icon chips, quote strip, and character bio; right dark steel board with 2-column `KỸ NĂNG SINH TỒN` (`XX / 100`), olive-amber `KỸ NĂNG ĐẶC BIỆT` card, and crimson `ĐIỂM YẾU` card.
- **Screen D — Train Base HUD (`scripts/main.gd`, `systems/living_express_coordinator.gd`, `ui/train_minimap.gd`, `scripts/perf_overlay.gd`):**
  - `DEV PERF` overlay hidden by default (`show_perf_overlay = false`, toggleable in Settings).
  - Unified top-left gunmetal steel header (`NGÀY 1 • 06:38 • +12°C • Bãi Ray Krasny • Dọn 0/6` + status subtitle), compact `Đe dọa: XX%` & conditional `QUÁ TẢI ĐIỆN` pills, and `[Bản đồ khu phố]` `[Quản lý]` `[Mục tiêu]` quick buttons.
  - Unified top-right dark steel control strip (`[Nhân vật]`, `[Toàn cảnh]`, `| [||] [1x] [3x] |`, `[Cài đặt]`, `[Menu]`), bottom-left translucent `Sơ đồ tàu` floor switcher (`[Tất cả]` `[Tầng 2]` `[Tầng 1]` + `[← Góc nhìn trước]`), and bottom-right polished Survivor Card (square portrait + green online dot, name/role/status, horizontal crimson `Máu` & amber `Thể lực` bars with `%` readouts, and compact hunger/thirst/morale icon row).

---

## 4. Automated Verification & Signed APK Summary

- **Headless Test Suite (`tests/test_dead_express.gd`):** `DEAD_EXPRESS_V086_TEST_RESULT: PASS (225 passed, 0 failures)`
- **Offline & Leak Integrity:** `0` network nodes, `0` leaked RIDs/orphan nodes on exit.
- **APK Verification (`aapt2` & `apksigner`):**
  - File: `/storage/emulated/0/Download/Dead Express/BUILDS/DEAD_EXPRESS_v0.8.6.apk` (`165 MB`)
  - Package: `com.seaw.deadexpress` | `versionCode='31'` | `versionName='0.8.6'` | `arm64-v8a`
  - Signature Schemes: `v2 = true`, `v3 = true`
