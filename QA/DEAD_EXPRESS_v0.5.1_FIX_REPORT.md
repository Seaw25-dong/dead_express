# DEAD EXPRESS V0.5.1 — JOURNEY STABILITY UPDATE
## Final Engineering Fix & Verification Report

- **Project Directory**: `/storage/emulated/0/Download/Dead Express/`
- **QA Baseline Report Inspected**: `/storage/emulated/0/Download/dead-express-v0.5.0-qa-report.pdf` (all 6 pages, embedded screenshots, and defect logs reviewed; original PDF untouched)
- **Previous Version**: `0.5.0` (`versionCode 7`, preserved intact at `BUILDS/DEAD_EXPRESS_v0.5.0.apk`)
- **Target Version**: `0.5.1` (`versionCode 8`)
- **Engine**: Godot `4.7.2.stable.official.ed1daf0bf` (GL Compatibility renderer)
- **Backup Checkpoint**: `/root/.gemini/antigravity-cli/brain/163c7536-5774-4285-93be-9a4032ee1406/scratch/dead_express_v0.5.0_backup.tar.gz` (43 MB)
- **Validation Scope Distinction**:
  - **Automated Headless Build, Logic & Integration Validation**: Executed in full using Godot 4.7.2 headless (`tests/test_dead_express.gd`, **74/74 PASS, 0 FAIL, 0 script errors**) plus APK build, `apksigner`, `aapt2`, and ZIP inspection.
  - **Physical Android Device Runtime Validation**: **NOT PERFORMED** in this environment (`adb devices` reports 0 connected devices). Live physical multi-touch, on-device audio playback, live GPU frame rate / frame time, memory footprint, and Fold 6 physical display rendering remain **unverified on hardware** and are explicitly marked accordingly below.

---

## 1. Confirmed Defects Root-Cause Analysis & Fixes (`DE-01` – `DE-04`)

### DE-01 — Calendar and End Day Desynchronization (Critical — FIXED)

- **Confirmed Root Causes**:
  1. `scripts/main.gd` continued calling `day_night.advance()` in `_process()` while `night_prep_panel` and `morning_report_panel` were open. Waiting near `23:59` caused the live clock to cross midnight into `Day 2 00:01` behind the open End Day modal, and caused the clock to drift past `06:30` (to `~06:35`) while viewing the Morning Report.
  2. `ui/night_prep_panel.gd` cached a stale `_current_day: int` snapshot when opened instead of reading the authoritative `DayNightCycle`, so the planner still displayed `Day 01` even after the live clock had rolled over to `Day 02 00:01`.
  3. `systems/night_cycle_manager.gd` unconditionally calculated `new_day = day_night.current_day + 1`, so confirming overnight at `Day 2 00:01` skipped an entire calendar day and landed on `Day 3 06:30`.
  4. Duplicate confirmation protection only checked `_last_simulated_day`, which did not block rapid double-confirmation at `06:30` immediately upon waking.
- **Modified Files**:
  - `systems/day_night_cycle.gd`
  - `systems/night_cycle_manager.gd`
  - `ui/night_prep_panel.gd`
  - `scripts/main.gd`
  - `localization/translations_data.gd`
- **Implementation Changes**:
  - Established `DayNightCycle` as the single authoritative calendar source with `MORNING_HOUR := 6.5`, `get_absolute_hours()`, `is_after_midnight_pre_dawn()`, `get_overnight_target_day()`, `get_overnight_duration_hours()`, and `advance_to_next_morning()`.
  - **Documented Post-Midnight Sleep Rule**:
    - Sleeping before midnight (`current_hour >= 6.5`, e.g., Day 1 at `21:00`, `22:20`, `23:59`) targets **`current_day + 1` at `06:30`** (Day 2 morning).
    - Sleeping shortly after midnight before dawn (`current_hour < 6.5`, e.g., Day 2 at `00:00`, `00:01`, `03:30`) completes the current night and targets **`current_day` at `06:30`** (Day 2 morning — **never** skipping to Day 3).
  - Paused `day_night.advance()` in `scripts/main.gd` whenever `night_prep_panel`, `morning_report_panel`, or `radio_event_panel` is visible.
  - Updated `ui/night_prep_panel.gd` to read directly from `day_night`, display explicit calendar transitions (`Day X (HH:MM) → Day Y Morning (06:30)`), show a post-midnight notice (`NIGHT_AFTER_MIDNIGHT_NOTE`) when sleeping between `00:00` and `06:29`, and disable the confirm button on press to prevent re-entrant taps.
  - Added `_is_simulating` lock, `_last_completed_morning_day`, and `just_woke_this_morning` (`current_day == _last_completed_morning_day and current_hour < 7.0`) guards in `systems/night_cycle_manager.gd`, persisted across save/load.
- **Before vs. After**:
  - *Before*: Opening End Day near midnight on Day 1 let the clock drift to Day 2 `00:01` while the planner still said Day 1; confirming skipped to Day 3 and drifted to `~06:35`.
  - *After*: Opening End Day freezes the clock cleanly; cancelling leaves the date untouched; sleeping at Day 2 `00:01` explains that rest completes the current night and wakes cleanly at **Day 2 `06:30`**; Morning Report holds `06:30` until dismissed; repeated confirmation is blocked with zero duplicate drain.
- **Regression Test Results (Headless Automated)**:
  - **PASS** — Verified Day 1 `21:00`, `22:20`, `23:59`, Day 2 `00:00`, `00:01`, `03:30`, `06:30` target rules; planner pause at `3x` speed; planner cancel; post-midnight sleep -> Day 2 `06:30`; Morning Report hold at `06:30`; double-confirm block; post-overnight save/load; normal Day 2 `22:20` -> Day 3 `06:30` rollover.
- **Remaining Limitations**: Physical on-device overnight UI verification not executed (no attached Android device).

---

### DE-02 — Stale Survivor Status After Scavenging (High — FIXED)

- **Confirmed Root Cause**:
  - `scripts/main.gd` had two conflicting writers for `surv_action_lbl`:
    - `_refresh_survivor_action_ui()` cached `_last_action_lbl` (`"Đang nghỉ"` while idle) and skipped updating `surv_action_lbl.text` when the label hadn't changed.
    - `_refresh_contextual_journey_hud()` bypassed `_last_action_lbl` and wrote `surv_action_lbl.text = tr("HUD_SURVIVOR_AWAY")` (`"Đang đi tìm đồ bên ngoài"`) directly while the survivor was away.
    - When the survivor returned to `Idle`, `_refresh_survivor_action_ui()` compared `new_lbl` (`"Đang nghỉ"`) against `_last_action_lbl` (`"Đang nghỉ"`), concluded nothing changed, and early-returned — leaving `"Đang đi tìm đồ bên ngoài"` stuck permanently on the HUD card (even after reload) until an unrelated action (such as refueling) broke the cache.
- **Modified Files**:
  - `scripts/survivor_controller.gd`
  - `scripts/main.gd`
- **Implementation Changes**:
  - Introduced single authoritative `enum ActivityState { IDLE, MOVING, ONBOARD_ACTION, AWAY_SCAVENGING }`, `activity_state`, `away_expedition_id`, `activity_state_changed` signal, `set_away_on_expedition(away, exp_id)`, and `is_away()` on `SurvivorController`, serialized in `export_save_data()` / `import_save_data()`.
  - Updated `SurvivorController.get_current_action_label()` to return `tr("HUD_SURVIVOR_AWAY")` whenever `activity_state == ActivityState.AWAY_SCAVENGING`.
  - Removed the conflicting `surv_action_lbl.text` write from `_refresh_contextual_journey_hud()`. Made `_refresh_survivor_action_ui(force: bool = false)` the sole owner of `surv_action_lbl`, `surv_action_bar`, and `surv_cancel_btn`.
  - Connected `activity_state_changed` to force immediate HUD refresh, forced refresh on `_on_expedition_started`, `_on_expedition_completed`, `scavenging_panel.report_acknowledged`, and `_on_continue_or_load_requested()` (which reconciles `active_survivor.set_away_on_expedition(...)` directly against `ScavengingManager`).
- **Before vs. After**:
  - *Before*: Returning from Ashford or Oakhaven left `"Đang đi tìm đồ bên ngoài"` stuck on the survivor card and persisted across reload.
  - *After*: Returning from any expedition (`successful`, `partially_successful`, `aborted`, or `failed`) immediately updates the survivor card to `"Đang nghỉ"` (VI) / `"Idle"` (EN), restores model visibility, unlocks locomotive departure, and persists cleanly across save/load.
- **Regression Test Results (Headless Automated)**:
  - **PASS** — Verified Ashford expedition return, immediate HUD update without unrelated action, post-return save/load, immediate departure to Oakhaven, consecutive Oakhaven expedition return, aborted expedition return, and Elena parity.
- **Remaining Limitations**: None in logic; visual inspection on physical device not run.

---

### DE-03 — Incorrect Character Name Position in Overview (Medium — FIXED)

- **Confirmed Root Cause**:
  - `CameraRig.reset_camera()` and `CameraRig.view_entire_train()` (Overview) share the **exact same `camera.global_position`**, changing only the orthographic projection size (`camera.size`: `9.8 → 18.0`).
  - `_update_survivor_floating_elements()` in `scripts/main.gd` cached only `_last_float_head_wp` and `_last_float_cam_pos` — omitting `camera.size` and viewport size! When toggling Overview while Tomasz stood still near the locomotive engine, both cached Vector3 values matched, so `_update_survivor_floating_elements()` early-returned and left the name label frozen at the zoomed-in screen pixel position (**431.3 px** away from Tomasz's Overview projection, appearing over the driver cabin).
- **Modified Files**:
  - `scripts/survivor_controller.gd`
  - `scripts/main.gd`
- **Implementation Changes**:
  - Added dedicated `NameplateAnchor` (`Node3D` positioned above the character rig head at `(0, target_height_m + 0.14, 0)`) and `get_nameplate_world_pos()` on `SurvivorController` (multi-survivor ready).
  - Added `_last_float_cam_size` and `_last_float_vp_size` to the dirty-check in `_update_survivor_floating_elements()` and invalidated projection cache explicitly in `focus_selected_survivor()`, `view_entire_train()`, `reset_camera_position()`, and `_update_safe_area_and_layout()`.
  - Automatically hides the floating nameplate whenever `active_survivor.is_away()` or outside the camera frustum.
- **Before vs. After**:
  - *Before*: Switching to Overview left the nameplate frozen 431.3 px off-target over the driver cabin while Tomasz stood in the engine room.
  - *After*: Nameplate re-projects every time orthographic size, camera position, survivor position, or viewport resolution changes — measured **0.00 px** horizontal center error across Reset, Overview (shifted 431.3 px onto engine room), Focus Survivor, and Folded (`968×420`) / Unfolded (`2160×1856`) layouts.
- **Regression Test Results (Headless Automated)**:
  - **PASS** — Verified Reset (`err=0.00 px`), Overview (`err=0.00 px`, `431.3 px` correction), Focus Survivor (preserving zoom + `<= 2 px` error), away hide/return show, and folded/unfolded viewport resizes.
- **Remaining Limitations**: Live visual confirmation on physical Galaxy Z Fold 6 / S25 screens not performed.

---

### DE-04 — Incomplete Vietnamese Journal Localization (Medium — FIXED)

- **Confirmed Root Causes**:
  1. `scripts/main.gd` ("Receive Transmissions" radio action) recorded a hardcoded English string: `"Shortwave eastern rail relay detected (Day %02d)."` into `journal_system.record_discovery()`.
  2. `scripts/main.gd` (`_on_expedition_completed`) interpolated the raw English `outcome` enum (`"successful"`, `"partially_successful"`, `"aborted"`, `"failed"`) directly into the Vietnamese journal sentence (`"(successful)"`).
  3. `systems/narrative_event_engine.gd` resolved radio events using only the active locale, causing `_on_radio_choice_selected()` to save identical single-language text into both `text_vi` and `text_en`.
  4. `ui/radio_event_panel.gd` used hardcoded English stat tokens (`HP`, `Energy`, `Morale`, `Fuel`, `Engine`, `Elec`) in resolution summaries.
- **Modified Files**:
  - `systems/journal_system.gd`
  - `systems/narrative_event_engine.gd`
  - `ui/journal_panel.gd`
  - `ui/radio_event_panel.gd`
  - `scripts/main.gd`
  - `localization/translations_data.gd`
- **Implementation Changes**:
  - Added structured bilingual `discovery_records` (`record_discovery_localized(id, text_vi, text_en)` and `get_localized_discoveries()`) in `systems/journal_system.gd`, plus automatic migration helpers translating legacy V0.5.0 English discoveries (`"Shortwave eastern rail relay detected (Day XX)."` → `"Phát hiện tín hiệu chuyển tiếp vô tuyến đường sắt phía Đông (Ngày XX)."`) and legacy English outcome tokens (`(successful)` → `(Thành công)`, `(partially_successful)` → `(Thành công một phần)`, `(aborted)` → `(Đã rút về sớm)`, `(failed)` → `(Thất bại)`).
  - Updated `systems/narrative_event_engine.gd` `resolve_choice()` to emit both `*_vi` and `*_en` title, choice label, result text, and discovery strings so journey journal entries render accurately regardless of language switches.
  - Updated `ui/journal_panel.gd` to render `get_localized_discoveries()` dynamically and localized `ui/radio_event_panel.gd` stat labels (`Máu`, `Thể lực`, `Tinh thần`, `Dầu`, `Động cơ`, `Điện`).
  - Audited all `.gd` source files: **506** localization keys defined in `localization/translations_data.gd`, **305** static `tr()` keys referenced, **0 missing keys**.
- **Before vs. After**:
  - *Before*: Vietnamese journal displayed `"Shortwave eastern rail relay detected (Day 01)."` and `"(successful)"`.
  - *After*: Natural Vietnamese throughout (`"Phát hiện tín hiệu chuyển tiếp vô tuyến đường sắt phía Đông (Ngày 01)."`, `"(Thành công)"`); legacy V0.5.0 saves migrate cleanly; switching `VI → EN → VI` updates live journal content immediately.
- **Regression Test Results (Headless Automated)**:
  - **PASS** — Verified zero untranslated English story/outcome tokens in Vietnamese, clean `VI → EN → VI` round-trip, and legacy schema v3/v4 English discovery migration.
- **Remaining Limitations**: None in automated checks.

---

## 2. Additional Stability, UX & QA Systems Implemented

1. **Overnight Resource Accounting Audit (Section 4)**:
   - Confirmed exact 1:1 accounting before and after overnight simulation for food, water, fuel (0.0 L when engine OFF; exact calculated idling burn `22.4 L` matching Morning Report `22.4 L` when engine left ON), mechanical parts, and survivor stats. Blocked duplicate confirmations consume 0 extra resources.
2. **Paused Game vs. Stopped Train Clarity (Section 10)**:
   - Updated `_refresh_clock_ui()` in `scripts/main.gd` to display clear, distinct VI/EN statuses: `Tạm dừng thời gian`, `Tàu đang dừng`, `Động cơ đang chạy không tải`, `Tàu đang di chuyển`, `Tàu đang giảm tốc`, `Dừng khẩn cấp`, `Động cơ đã tắt`. Pausing simulation no longer implies engine shutdown, and stopping the train does not pause survival simulation.
3. **Engine Idling Warning & Audio Sync (Section 11)**:
   - Added restrained contextual `engine_idle_warn_btn` warning chip (`⚠ Động cơ chạy không tải (đang hao dầu)` / `⚠ Engine idling (burning fuel)`) whenever stationary with engine running; tapping opens `LocomotivePanel` directly to the engine shutdown control.
   - Wired `AmbientAudio.engine_running` to `locomotive_system.engine_started` so engine rumble halts when the engine is switched off.
4. **Nighttime & Rain Interaction Visibility (Section 12)**:
   - Added higher-contrast nighttime/rain station icon button styling (`_station_night_style`, `_apply_night_station_icon_contrast()`) and thicker radial progress ring + dark backing pill on `ui/circular_station_button.gd` without adding 3D lights or breaking the dark realistic palette.
5. **Performance Overlay & Stability Audit (Section 18)**:
   - Hidden by default (`show_perf_overlay = false`), accessible in Settings → Developer. Clearly labels `Engine Mem` (distinguished from OS RSS) and `Viewport`, along with FPS, frame time, draw calls, rendered objects, and renderer.
   - Added `_close_all_gameplay_modals()` on New Game / Load Game / QA Scenario transitions so no modal state can leak across sessions and inadvertently lock camera input.
6. **Debug-Only QA Scenario Launcher (Section 20)**:
   - Added `ui/qa_debug_panel.gd` (strictly gated behind `OS.is_debug_build()`, accessible via Settings → Developer) with 12 one-click test scenarios (`new_tomasz`, `new_elena`, `day1_2359`, `day2_0001`, `at_ashford`, `at_oakhaven`, `active_travel`, `active_scavenging`, `expedition_return`, `pending_radio`, `low_fuel`, `mech_failure`).
   - Added `GameState.qa_isolated_mode` routing all QA saves to `user://dead_express_qa_tmp.json` so normal player saves (`user://dead_express_save.json`) are never modified or overwritten.

---

## 3. Mandatory Validation Matrix (21 Scenarios)

| # | Scenario | Automated Headless Logic | Physical Android Runtime | Evidence / Notes |
|---|---|---|---|---|
| 1 | End Day before midnight (Day 1 `21:00`, `22:20`, `23:59`) | **PASS** | **NOT TESTED** | All 3 timestamps calculate target Day 2 `06:30`; planner pauses clock at `3x` speed; cancel leaves Day 1 intact. |
| 2 | End Day after midnight (Day 2 `00:00`, `00:01`) | **PASS** | **NOT TESTED** | Planner displays post-midnight notice; wakes at Day 2 `06:30` (never Day 3); repeated confirm blocked. |
| 3 | Correct morning report | **PASS** | **NOT TESTED** | Title displays authoritative Day 02; clock stays frozen at `06:30` while open; resource lines match actual state. |
| 4 | Correct overnight resource accounting | **PASS** | **NOT TESTED** | Verified `food 7→6`, `water 8→7`, `fuel 0.0 L` (engine OFF), `fuel 22.4 L == 22.4 L` (engine ON), energy restored, 0 extra drain on blocked double-confirm. |
| 5 | Successful Ashford expedition and return | **PASS** | **NOT TESTED** | Away state set, return restores model & inventory with 0 gear duplication, journal logged in VI. |
| 6 | Successful Oakhaven expedition and return | **PASS** | **NOT TESTED** | Immediate departure Ashford→Oakhaven succeeded; consecutive Oakhaven expedition & aborted expedition returned cleanly. |
| 7 | Immediate survivor HUD update (DE-02) | **PASS** | **NOT TESTED** | `surv_action_lbl.text` immediately changed from `'Đang đi tìm đồ bên ngoài'` to `'Đang nghỉ'` on return with zero unrelated actions. |
| 8 | Save/load after expedition return | **PASS** | **NOT TESTED** | Reloaded session preserved `is_away() == false` and HUD card `'Đang nghỉ'`. |
| 9 | Correct character name position in Overview (DE-03) | **PASS** | **NOT TESTED** | Reset `err=0.00 px`; Overview `err=0.00 px` (`431.3 px` shift onto engine room); Focus preserves zoom; Folded `968×420` & Unfolded `2160×1856` clean. |
| 10 | Fully localized journal entries (DE-04) | **PASS** | **NOT TESTED** | Zero English story/outcome tokens in VI; live `VI → EN → VI` roundtrip verified; legacy v0.4.3/v0.5.0 discovery migration verified; 506 keys, 0 missing. |
| 11 | Manual train stopping and resuming | **PASS** | **NOT TESTED** | Stopped partway along 44 km route (`34.6 km` left), decelerated to 0 while preserving route, resumed cleanly. |
| 12 | Player-triggered emergency braking | **PASS** | **NOT TESTED** | Entered `EmergencyStop`, applied mechanical wear penalty, halted to `0 km/h` while keeping route for repair/recovery. |
| 13 | Save/load during railway travel | **PASS** | **NOT TESTED** | Reloaded mid-route preserved exact speed (`40.0 km/h`), remaining distance (`34.6 km`), destination, and fuel. |
| 14 | Save/load during scavenging | **PASS** | **NOT TESTED** | Reloaded mid-expedition preserved away flag, elapsed `0.5h`, reserved `flashlight`, and zero duplication on return. |
| 15 | Save/load with pending radio decision | **PASS** | **NOT TESTED** | Reloaded with pending scavenging radio event preserved exact `event_id` and reopened `RadioEventPanel`. |
| 16 | Automatic staircase navigation | **PASS** | **NOT TESTED** | Validated 1F↔2F↔Locomotive cross-floor routing across all 17 interior stations. |
| 17 | All available interior interactions | **PASS** | **NOT TESTED** | All 17 standalone stations & actions (Bed, Sofa, Kitchen Cook/Boil, Dining Eat/Drink, Storage, Lockers, Radio, Workbench, Medical, Observe, Engine, Electrical, Fuel, Cabin, Headlights) completed and mutated persistent state. |
| 18 | Both starting survivors (Tomasz & Elena) | **PASS** | **NOT TESTED** | Independent Elena new game verified 16 kg capacity, Resource Manager bonus, Experienced Cook (1 Raw Provision/batch), Ashford scavenging HUD return (DE-02), post-midnight sleep (DE-01), and save/load. |
| 19 | Camera gesture regression | **PASS** (state machine) | **NOT TESTED** (physical touch) | Headless touch state machine verified 1-finger left/right/vertical pan preserving zoom (`9.80`), 2-finger spread zoom-in (`9.80→8.62`) & pinch zoom-out (`8.62→9.83`), UI touch isolation, and 0 ghost touches. Physical multi-touch screen NOT tested. |
| 20 | Settings persistence | **PASS** (persistence) | **NOT TESTED** (audio playback) | Verified language, camera distance/sensitivity/smoothing, graphics quality, brightness, and master/music/ambient/SFX volumes persist across settings reload. Physical audio output NOT tested. |
| 21 | Continuous gameplay across multiple days | **PASS** | **NOT TESTED** | Verified Day 1 → Day 2 (post-midnight) → Day 3 multi-day progression with travel, expeditions, overnight accounting, and save/load. |

---

## 4. Character Movement & Animation Asset Audit (Section 14)

- Inspected GLB binaries directly (`assets/characters/tomasz_kowalski.glb`, `assets/characters/elena_markovic.glb`):
  - Both models contain `1 mesh` and `1 rigged Skeleton3D skin` (`skins=1`), with `0` embedded GLB animation clips (`animations=[]`).
  - `systems/humanoid_animations.gd` attaches a real `AnimationPlayer` + `AnimationTree` (`AnimationNodeStateMachine`) driving **22 skeletal bone-track clips** directly on the character `Skeleton3D` (`idle`, `exhausted_idle`, `walk`, `run`, `injured_walk`, `walk_upstairs`, `walk_downstairs`, `stair_climb`, `turn`, `sit_down`, `seated_idle`, `sit`, `stand_up`, `lie_down`, `sleep`, `get_up`, `eat`, `drink`, `cook`, `repair`, `radio`, `interact`) — not rigid-body model transforms.
  - **Asset Limitation Noted**: Because the source GLB rigs have no authored mocap/FBX animation tracks embedded, skeletal motion is procedurally authored keyframe tracks in `humanoid_animations.gd`. Visual evaluation of foot contact, clipping, and animation polish requires physical device or graphical viewport inspection (not verifiable in headless mode).

---

## 5. Automated Regression Suite Results

- **Command**:
  ```bash
  GODOT_SILENCE_ROOT_WARNING=1 /tmp/void-godot-arm64/Godot_v4.7.2-stable_linux.arm64 \
    --headless --path "/storage/emulated/0/Download/Dead Express" \
    --script res://tests/test_dead_express.gd
  ```
- **Result**: **`DEAD_EXPRESS_V051_TEST_RESULT: PASS (74 passed, 0 failures)`**
- **Script Errors / Warnings**: `0` parse errors, `0` runtime script errors, `0` warnings, exit code `0`.
- **Offline Integrity**: Confirmed `0` network nodes (`HTTPRequest`, `MultiplayerSpawner`, `MultiplayerSynchronizer`) in scene tree.

---

## 6. Performance Measurements & Unverified Hardware Requirements

- **Available Performance Measurements**: **None on physical Android hardware** (`adb devices` returned 0 devices). No FPS, frame time, GPU draw call, or Galaxy Z Fold 6 / Galaxy S25 memory figures are claimed or fabricated.
- **Code-Level Efficiency Safeguards Verified**:
  - Static portrait textures used in character selection (no live 3D character previews).
  - Floating nameplate re-projection skips work when survivor world position, camera position, orthographic size, and viewport size are unchanged.
  - Route graph calculations execute on destination selection only, never per-frame.
  - Developer performance overlay remains hidden by default.
- **Unverified Requirements Requiring Physical Device Testing**:
  - Real-device FPS (target 60 FPS / min 30 FPS on Galaxy Z Fold 6), frame pacing, and OS memory profiling.
  - Real capacitive multi-touch pinch-to-zoom and single-finger pan ergonomics.
  - Physical audio output & volume slider audibility (including engine shutdown audio silence).
  - Live visual inspection of nighttime/rain icon readability, folded/unfolded Galaxy Z Fold 6 UI margins, and 3D skeletal animation polish.

---

## 7. Android APK Build & Signing Validation

- **APK Output Path**: `/storage/emulated/0/Download/Dead Express/BUILDS/DEAD_EXPRESS_v0.5.1.apk`
- **Previous Build Preserved**: `/storage/emulated/0/Download/Dead Express/BUILDS/DEAD_EXPRESS_v0.5.0.apk` (`98,952,374` bytes, untouched)
- **APK File Size**: `98,973,007` bytes (`94.39 MB`), `350` archive entries
- **Manifest / Badging (`aapt2 dump badging`)**:
  - Application Name: `DEAD EXPRESS`
  - Package Name: `com.seaw.deadexpress`
  - Version Name: `0.5.1`
  - Version Code: `8`
  - Native Libraries: `lib/arm64-v8a/libgodot_android.so`, `lib/arm64-v8a/libc++_shared.so` (ARM64-v8a)
  - SDK: `minSdk 24`, `targetSdk 36`
- **APK Contents Audit**:
  - Includes compiled `assets/ui/qa_debug_panel.gdc` (gated by `OS.is_debug_build()`).
  - `0` excluded/leaked paths (`BUILDS/`, `MODELS/`, `REFS/`, `QA/`, `tests/`, or PDF reports).
- **Signature Verification (`apksigner verify --verbose --print-certs`)**:
  - Status: **`Verifies`** (APK Signature Scheme v2: `true`, v3: `true`)
  - Keystore Preserved: `/root/.local/share/godot/keystores/dead_express_debug.keystore`
  - Signer DN: `CN=DEAD EXPRESS Debug, OU=Mobile, O=SEAW, L=Unknown, ST=Unknown, C=US`
  - Certificate SHA-256: `46506638fd4063551dfcdfeab5dd010c90a36cc86f38bd914d11f77c9db09641`
