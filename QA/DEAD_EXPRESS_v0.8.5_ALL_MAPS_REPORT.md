# DEAD EXPRESS V0.8.5 — Complete Camera/Diorama/Combat Fixes + Full 6-Location Multi-Map Report

**Date:** 2026-12-16
**Version:** `0.8.5` (`versionCode = 30`)
**Package:** `com.seaw.deadexpress` (`ARM64-v8a`, `gl_compatibility`, 100% offline, locked 60 FPS target on Samsung Galaxy Z Fold 6)
**Exported Signed APK:** `/storage/emulated/0/Download/Dead Express/BUILDS/DEAD_EXPRESS_v0.8.5.apk` (`163 MB`)
**APK SHA-256:** `0be1c03be71460b7d9b174095a9001f463c4a9765736341ca91905ab1aaa8b91`
**Signer Certificate SHA-256:** `46506638fd4063551dfcdfeab5dd010c90a36cc86f38bd914d11f77c9db09641` (`v2 + v3` verified)
**Automated Test Suite (`tests/test_dead_express.gd`):** **PASS — `222 / 222` checks passed (`0` failures, `0` leaks)**

---

## 1. Pillar 1 — Wide Diorama Camera Framing, Strict Backdrop Pan Clamping & Full-Width Tiled Foreground Rail

- **Wide Diorama Framing (`systems/scavenge_camera.gd`, `scripts/camera_rig.gd`):**
  - Default scavenging orthographic camera size pulled back by **`+28.0%`** (`9.40m -> 12.03m` base, expanding cleanly for tall 4-story dioramas) with raised target `Y` (`building_rect.position.y + building_rect.size.y * 0.51`) so the stormy sky, building roof, left courtyard/vehicles, full cutaway building, and bottom railway tracks frame together cleanly.
  - Strict frustum clamping (`compute_strict_pan_clamp`) bounds `min_x`, `max_x`, `min_y`, and `max_y` directly inside the rendered Layer 1 Backdrop edges across **all** aspect ratios — verified on both Galaxy Z Fold 6 Cover (`23:9`) and Unfolded (`2160 × 1856`) displays with **zero** black void margins.
- **Full-Width Horizontally Tiled Foreground Rail (`systems/scavenge_level_builder.gd`):**
  - Shared foreground railway strip (`res://assets/scavenge_art/shared/scavenge_rail_fg.png`, cross-blended horizontally for seamless edge tiling) repeats as a multi-tile single-drawcall `ArrayMesh` across **`128%` of the full Layer 1 Backdrop width** at `Z = +1.45m` across all 6 locations so the track never cuts off when panning left or right.

---

## 2. Pillar 2 — Auto-Discovered & Integrated 6-Location Multi-Map Pipeline (`BACKGROUNDS/`)

All 6 location subfolders in `/storage/emulated/0/Download/Dead Express/BACKGROUNDS/` (with `BACLGROUNDS/` priority check) were auto-discovered via flexible keyword matching, classified via pixel brightness/alpha analysis, white/window-cutout stripped, corner watermark sparkle cleaned, Sobel normal-relief mapped (`building_normal.png`), imported into `res://assets/scavenge_art/<location_id>/`, and unlocked on the train expedition selection map (`starting_siding` + all 9 railway cities):

| Location ID | Display Name (VI / EN) | Source Folder (`BACKGROUNDS/`) | Discovered Backdrop File | Discovered Building File | Stories | Theme | Location-Authentic Loot Pool |
| :--- | :--- | :--- | :--- | :--- | :---: | :--- | :--- |
| `gas_station` | Trạm bơm dầu Bến phà Krasny / Krasny Ferry Fuel Pump | `Tram_xang` | `Gas_station_backdrop.png` (`3141×1280` -> `2304×939`) | `Gas_station_building.png` (`3061×1312` -> `2304×988`) | **2** | Overcast Day | `diesel_jerrycan`, `empty_jerrycan`, `canned_ration`, `mechanical_parts`, `crowbar` |
| `hospital` | Bệnh viện đa khoa Krasny / Krasny General Hospital | `Benh_vien` | `1797434874813.png` (`2720×1530` -> `2304×1296`) | `1797434885325.png` (`2720×1530` -> `2304×1296`) | **4** | Overcast Rain | `field_medkit`, `surgical_alcohol`, `painkillers`, `clean_water_bottle` |
| `apartment` | Khu chung cư đổ nát / Ruined Apartment Block | `Khu_chung_cu_do_nat` | `1797435201954.png` (`3061×1312` -> `2304×988`) | `1797435214876.png` (`3061×1312` -> `2304×988`) | **4** | Overcast Rain | `canned_ration`, `clean_water_bottle`, `scrap_materials`, `warm_coat`, `backpack` |
| `supermarket` | Siêu thị bỏ hoang / Abandoned Supermarket | `Sieu_thi_bo_hoang` | `1797435567746.png` (`3061×1312` -> `2304×988`) | `1797435551689.png` (`3061×1312` -> `2304×988`) | **2** | Dark Night | `canned_ration`, `raw_ingredients`, `clean_water_bottle`, `flashlight_battery`, `backpack` |
| `police_station` | Đồn cảnh sát quận / District Police Station | `Tram_canh_sat` | `1797435817607.png` (`3061×1312` -> `2304×988`) | `1797435837838.png` (`3061×1312` -> `2304×988`) | **3** | Overcast Rain | `pistol_ammo`, `police_baton`, `tactical_vest`, `lockpick`, `electrical_components`, `crowbar` |
| `workshop` | Xưởng cơ khí đường sắt / Railway Mechanical Workshop | `Xuong_co_khi` | `1797436219247.png` (`3061×1312` -> `2304×988`) | `1797436226734.png` (`3061×1312` -> `2304×988`) | **2** | Dark Night | `scrap_materials`, `mechanical_parts`, `railway_wrench`, `crowbar`, `diesel_jerrycan` |

- **Shared Foreground Rail:** `Tram_xang/Scavenge_rail_fg.png` (`3141×1280` -> `2304×939`, imported to `res://assets/scavenge_art/shared/scavenge_rail_fg.png`).
- **Scene Geometry Budget:** `902–904` triangles per built location (`<< 4,500` mobile budget).

---

## 3. Pillar 3 — Fog of War, Z-Order, Working Flashlight, Zero Through-Door Zombie Damage & Door Peek/Pry

- **Strict Interior Fog of War & Z-Order (`systems/scavenge_lighting.gd`, `systems/scavenge_ai_manager.gd`, `ui/scavenge_hud.gd`):**
  - Each room's Fog of War shroud quad is inset strictly inside its interior wall and floor/ceiling bounds (`wall_inset = 0.035m`, `slab_inset = 0.025m`, `Z = +0.88m`, `render_priority = 8`), rendering cleanly over unrevealed rooms and zombies.
  - Floor-projected sound ripples (`Z = +0.45m`, `no_depth_test = false`, `render_priority = 3 < 8`) are depth- and priority-occluded beneath unopened room Fog of War shrouds, and survivor floating labels clamp below ceiling / shift down whenever an unopened upper-floor room sits overhead.
- **Working Flashlight on Expedition Start & Low Horror Ambient:**
  - Every scavenging expedition starts with a working flashlight (`flashlight_available = true`, `[Bật đèn]` / `[Tắt đèn]` enabled immediately — never stuck on `"Không đèn"`), casting a crisp volumetric `SpotLight3D` cone + drifting dust beam, paired with flickering warm overhead bulbs and low unlit ambient (`0.068 <= 0.10` day, `0.022 <= 0.03` night).
- **Zero Through-Door / Cross-Floor / Invisible Zombie Damage & Multi-Variant Tripo Zombie Stats (`systems/scavenge_navigation.gd`, `systems/scavenge_ai_manager.gd`, `systems/zombie_unit.gd`):**
  - `ScavengeNavigation.are_positions_in_open_melee_contact` blocks zombie sighting, melee wind-ups, and `42%`-frame impacts across different floors or across any `"closed"`, `"locked"`, or `"rubble"` door (canceling active wind-ups immediately if a door is shut mid-swing).
  - Zombies in revealed rooms render visibly at `Z = +0.45m` (strictly in front of Layer 2 `Z = -0.55m`):

| Tripo Zombie Variant (`MODELS/`) | Imported GLB (`res://assets/characters/zombies/`) | Original Tris | Decimated Tris (`<= 3,500`) | Rigged `Skeleton3D` | Normalized Height vs. Survivor |
| :--- | :--- | :---: | :---: | :---: | :---: |
| `zombie character 3d model.glb` | `zombie_character.glb` (`720.4 KB`) | `99,812` | **`2,784`** | 15 bones | **`98.8%–99.0%`** (`±5%` target) |
| `zombie doctor 3d model.glb` | `zombie_doctor.glb` (`702.0 KB`) | `97,726` | **`2,770`** | 15 bones | **`98.8%–99.0%`** (`±5%` target) |
| `zombie man 3d model.glb` | `zombie_man.glb` (`689.6 KB`) | `98,608` | **`2,794`** | 15 bones | **`98.8%–99.0%`** (`±5%` target) |
| `zombie soldier 3d model.glb` | `zombie_soldier.glb` (`638.0 KB`) | `99,830` | **`2,790`** | 15 bones | **`98.8%–99.0%`** (`±5%` target) |

- **Visceral Combat Feedback & Interactive Doors (`ui/scavenge_hud.gd`, `systems/scavenge_session_controller.gd`):**
  - Taking zombie damage triggers an immediate **`0.22s` full-screen crimson blood vignette flash**, **`0.14` intensity micro camera shake**, painful `"hurt"` SFX, zombie lunge/claw animation, and survivor `hit_recoil`.
  - **Door Peeking (`Nhìn qua khe cửa`):** Reveals a narrow `2.5s` vision cone into the adjacent room (`DoorPeekVisionConePivot`) and highlights any lurking zombie inside with a faint pulsing red silhouette + `?` warning icon while keeping the door closed.
  - **Door Prying (`Cạy cửa (Xà beng)`):** Runs a `4.0s` radial progress bar with equipped Crowbar/Lockpick/Tools, unlocking the door and emitting a `5.5m` sound ripple on completion.
