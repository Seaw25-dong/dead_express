# DEAD EXPRESS V0.5.2 — IMMERSION & POLISH UPDATE
## Final Engineering Improvement & Verification Report

- **Project Directory**: `/storage/emulated/0/Download/Dead Express/`
- **QA Reports Inspected**:
  - `/storage/emulated/0/Download/final_report.pdf` (V0.5.1 Nunu.ai exploratory QA report — all 11 pages, OCR, annotated screenshots `A01`–`A04`, `52`, `58`, `91`, `102`, `110` reviewed; original PDF untouched)
  - `/storage/emulated/0/Download/dead-express-v0.5.0-qa-report.pdf` (V0.5.0 baseline report; untouched)
  - `QA/DEAD_EXPRESS_v0.5.1_FIX_REPORT.md`
- **Backup Checkpoint**: `/root/.gemini/antigravity-cli/brain/163c7536-5774-4285-93be-9a4032ee1406/scratch/dead_express_v0.5.1_backup.tar.gz` (41 MB)
- **Previous Builds Preserved**: `BUILDS/DEAD_EXPRESS_v0.5.0.apk` (`98,952,374` bytes) & `BUILDS/DEAD_EXPRESS_v0.5.1.apk` (`98,973,007` bytes) — untouched
- **Target Version**: `0.5.2` (`versionCode 9`, `com.seaw.deadexpress`, ARM64-v8a)
- **Engine**: Godot `4.7.2.stable.official.ed1daf0bf` (GL Compatibility renderer)
- **Validation Scope Distinction**:
  - **Automated Headless Logic, State & Integration Validation**: Executed via Godot 4.7.2 headless (`tests/test_dead_express.gd`, **96/96 PASS, 0 FAIL, 0 script errors**) plus static localization key audit (**561 keys defined / 0 missing**) and APK/signing verification.
  - **Physical Android Device Runtime Validation (Motion Footage, Audible Listening Pass, Multi-Touch, Live FPS)**: **NOT TESTED** in this environment (`adb devices` reports 0 attached devices). No subjective animation quality score, audible sound quality judgment, or new physical device FPS benchmark is fabricated or claimed.

---

## 1. Confirmed Defects Fixed (`DX-01`, `DX-02`) & Preserved Regressions (`DE-01` – `DE-04`)

### DX-01 — Untranslated `[Radio]` Journal Category Tag in Vietnamese (Minor · P2 — FIXED)
- **Root Cause**:
  1. `scripts/main.gd` hardcoded `"[Radio] %s → %s. %s"` directly into `text_vi` when logging radio decisions.
  2. `localization/translations_data.gd` defined `"JCAT_RADIO": ["Radio", "Radio"]` instead of `["Vô tuyến", "Radio"]`.
- **Implementation**:
  - Updated `localization/translations_data.gd`: `"JCAT_RADIO": ["Vô tuyến", "Radio"]`, `"JSRC_RADIO": ["Vô tuyến", "Radio"]`, `"JCAT_OVERNIGHT": ["Qua đêm", "Overnight"]`.
  - Updated `scripts/main.gd` to pass structured `meta = {"source": "radio"}` without hardcoded prefixes, and added explicit bilingual overnight journal rows (`overnight_day_XX`) recording exact rations & idling fuel.
  - Updated `systems/journal_system.gd` to render structured source tags in the active locale (`[Vô tuyến]` in VI / `[Radio]` in EN), automatically migrate legacy V0.5.0/V0.5.1 saves containing `[Radio]`, `(Radio)`, or English outcome tokens, and documented intentional technical radio codes/frequencies in `JournalSystem.SIGNAL_ALLOWLIST` (`WX-ALERT`, `CAB-ALERT`, `SOS`, `148.4–162.4 MHz`).
- **Verification (Headless)**: **PASS** — Verified zero `[Radio]`/`(Radio)` leakage in Vietnamese, clean live `VI → EN → VI` round-trip, and legacy save migration.

### DX-02 — Train HUD Obscures Upper-Deck World Targets & Labels (Minor · P1 — FIXED)
- **Root Cause**:
  - Seven permanent left-side management buttons plus an always-visible objective banner extended downward over the left half of the Living Car, intersecting upper-deck circular markers (`Radio`, `Sofa`), covering the carriage badge (`Toa sinh hoạt (2 tầng)`), and dimming the survivor nameplate near the upper landing.
- **Implementation**:
  - Rebuilt the top-left HUD into a compact distressed-paper summary bar + single toggle row (`Quản lý ▾` / `Mục tiêu`). All 7 management menu items now reside inside a collapsible `ManagementDrawer` that starts **collapsed** (`visible = false`), leaving the Living Car 100% unobstructed by default.
  - Implemented responsive HUD safe-area exclusion (`get_active_hud_exclusion_rects()` and `_push_rect_outside_hud()`) in `scripts/main.gd`: projected station markers and carriage badges actively avoid every visible HUD rectangle across default, focus, overview, open drawer, and landscape resizes.
  - Added a direct dark semi-opaque local backplate (`StyleBoxFlat` on `survivor_name_tag`) for crisp legibility at dusk/night without forcing nameplates above unrelated modals.
  - Elevated active timed-action world icons slightly (+0.42 m) and moved live action progress + cancel to an auto-hiding bottom-center `ContextualActionBar` so icons no longer obscure the character's upper body.
- **Verification (Headless)**: **PASS** — Verified drawer starts collapsed and **0** visible station markers intersect active HUD exclusion rectangles. Physical multi-device visual inspection remains **NOT TESTED**.

### Preserved V0.5.1 Fixes (`DE-01` – `DE-04`)
- **DE-01 (Calendar & Overnight Resource Accounting)**: **PASS** (headless) — Evening (`21:00`, `22:20`, `23:59`) and post-midnight (`00:00`, `00:01`, `03:30`) sleep targets verified; planner & Morning Report pause live clock; double-confirm guard blocks duplicate drain; exact idling fuel (`22.4 L`) and engine-off (`0.0 L`) accounting verified.
- **DE-02 (Stale Survivor Status After Scavenging)**: **PASS** (headless) — Immediate HUD update to `'Đang nghỉ'` on Ashford, Oakhaven, and aborted expedition returns, across reloads, for both Tomasz and Elena.
- **DE-03 (Overview Nameplate Alignment)**: **PASS** (headless) — `0.00 px` horizontal alignment error in Reset, Overview (`431.3 px` correction), Focus Survivor (zoom preserved), away hide, and folded (`968×420`) / unfolded (`2160×1856`) layouts.
- **DE-04 (Vietnamese Journal Localization)**: **PASS** (headless) — Extended by DX-01; **561** localization keys defined, **337** static `tr()` references audited, **0** missing.

---

## 2. Modified Files

| File | Summary of V0.5.2 Changes |
|---|---|
| `systems/humanoid_animations.gd` | Upgraded 15-bone skeletal library to **28 clips**; added `FootL`/`FootR` ankle roll, natural `idle_glance` variation, dedicated `storage_reach`, `medical_treat`, `refuel`, `electrical_check`, `loco_operate`, braced `repair`, dial-tuning `radio`, and real `TYPE_METHOD` heel-strike footstep callbacks (`_on_anim_footstep`). |
| `systems/train_navigation.gd` | Added 4-step diagonal staircase traverse waypoints (`stairs_metal` surface), explicit doorway/gangway threshold waypoints (`gangway_plate` surface), and per-region surface metadata (`wood_living`, `metal_loco`). |
| `scripts/survivor_controller.gd` | Implemented standardized **9-stage Physical Interaction Lifecycle** (`InteractionPhase`: `NONE`, `APPROACH`, `ALIGN`, `ENTER_POSE`, `ACTION_LOOP`, `EXIT_POSE`) with `stand_up`/`get_up` exit recovery, safe cancellation stopping action audio, event-driven `_on_anim_footstep` emission, stride-synced playback speed, idle glance variation, local night/locomotive contrast modulation (`set_night_readability_factor`), and clean save/load pose reset. |
| `shaders/survivor_outline.gdshader` | Added restrained `night_rim_boost` local grazing silhouette rim & subtle dark-coat readability lift (zero neon / zero global exposure lift). |
| `systems/ambient_audio.gd` | Replaced single-stream audio generator with full **8-bus AudioServer architecture** (`Master`, `Music`, `Ambience`, `CharacterFoley`, `InteractionSFX`, `Locomotive`, `Radio`, `UI`), voice pooling, pre-baked 16-bit PCM `AudioStreamWAV` bank (surface-aware footsteps, action foley, locomotive state transitions, radio cues, tactile UI clicks), and pitch-stable continuous engine/rail/weather/music streams. |
| `systems/journal_system.gd` | Added `SIGNAL_ALLOWLIST`, structured `meta["source"]` localized rendering (`[Vô tuyến]`/`[Radio]`), and legacy V0.5.1 `[Radio]` token migration. |
| `systems/inventory_system.gd` | Added `get_train_qty()` and `get_personal_qty()` helpers for exact pool-by-pool resource transaction receipts. |
| `ui/railway_map_panel.gd` | Multi-line wrapped node labels with dark backplates (preventing truncation), persistent Confirmed Route Summary card, and proximate `Go to Locomotive & Open Controls →` CTA (`go_to_locomotive_requested`) without auto-starting the train (**Q-01**). |
| `ui/locomotive_panel.gd` | Restructured into 4 clear sections (**Status**, **Driving**, **Maintenance & Refueling** with named item costs & stock counts, and isolated **Emergency Brake** with two-tap arm/confirm safety) + contextual disabled-reason explanations (**Q-02**). |
| `ui/inventory_panel.gd` | Aligned fixed-width quantity columns, clear Shared vs Personal separation, quick-use tag, and before→after Transaction Receipt banner highlighting the affected item row (**Q-03**). |
| `ui/scavenging_panel.gd` | Upgraded return report into structured Recovered Supplies & Destination Stock receipt showing exact `prev → now` stock counts plus returned vs consumed equipment (**Q-03**). |
| `ui/character_select.gd` | Promoted key gameplay traits, starting conditions, carrying capacity, and personal equipment immediately below portrait; placed longer biography in a dedicated `ScrollContainer`. |
| `ui/radio_event_panel.gd` | Added **280 ms touch-up input debounce guard** (`INPUT_DEBOUNCE_MS`) preventing accidental multi-submit across queued events, choice double-tap lock, and queued-event badge (**Q-04**). |
| `ui/qa_debug_panel.gd` | Expanded to **18 isolated debug-only QA scenarios** inside a scrollable grid (`OS.is_debug_build()` gated). |
| `scripts/main.gd` | Implemented HUD 2.0 layout, collapsible Management Drawer, live HUD exclusion-rect occlusion avoidance (DX-02), bottom-center Contextual Action Bar, compact notifications above survivor card, nameplate backplate, Map→Locomotive arrival handoff (Q-01), FIFO Modal Event Queue restoring prior views (Q-04), full multi-bus audio triggers, overnight journal logging (DX-01), and 18 QA scenario setups. |
| `localization/translations_data.gd` | Added 55 new V0.5.2 VI/EN keys and fixed `JCAT_RADIO` (**561 total keys, 0 missing**). |
| `tests/test_dead_express.gd` | Expanded automated headless regression suite from 74 to **96 assertions** covering DE-01..DE-04, DX-01..DX-02, Q-01..Q-05, animation architecture, 9-stage interaction lifecycle, 8-bus audio, save/load, and Elena parity. |
| `project.godot`, `export_presets.cfg`, `README.md` | Bumped to `0.5.2`, Android `versionCode=9`, export path `BUILDS/DEAD_EXPRESS_v0.5.2.apk`. |

---

## 3. Animation Asset Inventory, Before/After Behavior & Rig Limitations

### Rig Audit (Verified Directly from GLB Headers)
- `assets/characters/tomasz_kowalski.glb`: `1` mesh, `1` skin (`Skeleton3D`), **`0` embedded GLB animation clips**.
  - **15 bones**: `Root, Hips, Spine, Chest, Head, UpperArmL, LowerArmL, UpperArmR, LowerArmR, ThighL, ShinL, FootL, ThighR, ShinR, FootR`.
- `assets/characters/elena_markovic.glb`: `1` mesh, `1` skin (`Skeleton3D`), **`0` embedded GLB animation clips**.
  - **15 bones**: Identical hierarchy to Tomasz (`100%` rig-compatible across both survivors).
- Train GLBs (`double_decker_living_car.glb`, `locomotive.glb`, `railway_living_car.glb`): Static baked geometry (`skins=0, animations=[]`); furniture/cabinet doors are non-animated static meshes (no baked doors were artificially detached).

### Before vs. After Animation Behavior
- **Before (V0.5.1)**:
  - 22 procedural bone clips; `FootL`/`FootR` un-animated; footsteps driven by a fixed distance accumulator (`_step_sfx_accum >= 0.72`) instead of heel-strike animation events; generic `"interact"` pose reused for medicine, refueling, electrical inspection, storage, and locomotive controls; sitting/sleeping snapped directly back to `idle` without playing `stand_up`/`get_up` exit transitions; stairs used a single 2-point jump from `stair_bottom` to `stair_top`.
- **After (V0.5.2)**:
  - **28 skeletal clips** on `AnimationPlayer` + `AnimationNodeStateMachine` (`AnimationTree`) with `0.14–0.18s` crossfades:
    - *Idle*: `idle`, `idle_glance` (natural head scan & weight shift), `exhausted_idle`.
    - *Locomotion*: `walk`, `run`, `injured_walk`, `turn`, `walk_upstairs`, `walk_downstairs`, `stair_climb` — all featuring `FootL`/`FootR` dorsiflexion/plantarflexion ankle roll and exact `TYPE_METHOD` heel-strike events (`_on_anim_footstep("L"|"R")`), stride-synced `speed_scale`, and 4-step diagonal stair ramps.
    - *Physical Lifecycle*: `sit_down → seated_idle → stand_up` and `lie_down → sleep → get_up` via standardized `InteractionPhase` (`APPROACH → ALIGN → ENTER_POSE → ACTION_LOOP → EXIT_POSE → IDLE`) with clean cancellation & save/load pose reset.
    - *Task-Specific Clips*: `cook`, `eat`, `drink`, `radio` (dial-tuning + headset tilt), `repair` (braced wrench torque), `storage_reach`, `medical_treat` (forearm bandaging), `refuel` (two-handed canister pour), `electrical_check` (breaker toggling), `loco_operate` (throttle lever pull), `interact`.

### Missing Animation Clips & Rig Limitations
- **Skeleton bone count limitation**: Both GLBs use a **15-bone rig** without `Neck`, `Clavicle/Shoulder`, `Hand/Wrist`, `Finger`, or `Toe` bones. As a result, fine finger grasps (wrench handle, cup, dial knob, medical bandage) and shoulder shrug articulation cannot be skinned without re-rigging the source GLB meshes.
- **No external mocap/authored FBX/GLB clips**: No free pre-retargeted 15-bone animation packs exist in the workspace; all 28 clips are procedural keyframe skeletal animations in `systems/humanoid_animations.gd`.
- **Visual Motion Quality Verification**: **NOT TESTED** — continuous graphical video playback on Android/desktop GPU was not captured in this headless environment.

---

## 4. Audio Inventory, Source Licenses & Coverage by Action

### Audio Asset Inventory & Licensing
- **External Audio Files in Project**: `0` (`.wav`/`.ogg`/`.mp3` files on disk).
- **Source & License**: **100% original procedural 16-bit mono PCM audio** synthesized at runtime (`22,050 Hz`) inside `systems/ambient_audio.gd` (first-party project code, zero third-party license or attribution obligations, zero paid asset credits spent, 100% offline).

### Multi-Bus Mixer Mapping (8 `AudioServer` Buses)
| Internal Bus | Parent | Mapped Player Setting (`SettingsManager`) | Purpose |
|---|---|---|---|
| `Master` | — | `audio_master` | Global output level / mute |
| `Music` | `Master` | `audio_music` | Restrained D-minor atmospheric pad |
| `Ambience` | `Master` | `audio_environment` | Rain on steel roof, storm wind gusts, biome & night atmosphere |
| `Locomotive` | `Master` | `audio_environment` (72%) + `audio_sfx` (28%) | Diesel V-12 continuous rumble, rail-joint clacks, ignition/brake/fault/shutdown cues |
| `CharacterFoley` | `Master` | `audio_sfx` | Surface-aware heel-strike footsteps & carriage doorway clunk |
| `InteractionSFX` | `Master` | `audio_sfx` | Physical action foley (pooled & immediately cancellable) |
| `Radio` | `Master` | `audio_sfx` | Shortwave power-on, static, lock, incoming, warning, confirm, complete |
| `UI` | `Master` | `audio_sfx` (85%) | Soft tactile clicks, distressed paper open/close, consume, warnings (65 ms rate limit) |

### Sound Coverage by Action / System
- **Footsteps (animation-event synced)**: `foot_wood_living` (4 variations), `foot_metal_loco` (4), `foot_stairs_metal` (4), `foot_gangway_plate` (3) — strictly silent when stationary, paused, or away.
- **Physical Interactions**: `sleep` (`act_fabric`), `seated_idle` (`act_sofa`), `cook` (`act_cook`), `eat` (`act_eat`), `drink` (`act_drink`), `storage_reach` (`act_storage`), `medical_treat` (`act_medical`), `radio` (`rad_power_on` / `rad_static` / `rad_complete`), `repair` (`act_repair`), `refuel` (`act_refuel`), `electrical_check` (`act_electrical`), `loco_operate` (`act_loco_lever`), gangway door (`act_door`).
- **Locomotive States**: `loco_ignition`, `loco_startup`, continuous smooth idle/economy/normal/fast/max diesel rumble + speed-synced rail clacks (pitch-stable under `3x` speed, silent at `0 km/h`), `loco_brake`, `loco_emergency_brake`, `loco_fault`, `loco_shutdown`, `loco_arrival`, stationary engine-off silence.
- **Audible Quality Verification**: **NOT TESTED** — no speaker/audio capture pipeline exists in this headless Linux environment; subjective audio realism, mix balance, and loop smoothness require an audible on-device listening pass.

---

## 5. Acceptance Criteria & Automated Regression Results

- **Command**:
  ```bash
  GODOT_SILENCE_ROOT_WARNING=1 /tmp/void-godot-arm64/Godot_v4.7.2-stable_linux.arm64 \
    --headless --path "/storage/emulated/0/Download/Dead Express" \
    --script res://tests/test_dead_express.gd
  ```
- **Automated Headless Result**: **`DEAD_EXPRESS_V052_TEST_RESULT: PASS (96 passed, 0 failures)`** (`0` script errors, exit code `0`).

| Acceptance Criterion (Section 30) | Headless Automated Logic | Physical Android Runtime | Evidence |
|---|---|---|---|
| Natural & synchronized movement using compatible animations | **PASS** (state/rig/stride sync) | **NOT TESTED** (motion footage) | 28 clips verified on 15-bone rig; stride-synced `speed_scale`; `FootL`/`FootR` tracks added. |
| Correct staircase & inter-carriage navigation | **PASS** (routing/surface) | **NOT TESTED** (visual contact) | 4-step diagonal stair ramp (`stairs_metal`) + gangway (`gangway_plate`) verified. |
| Appropriate positioning for physical interactions | **PASS** (9-stage anchors) | **NOT TESTED** (visual contact) | Sofa `ENTER_POSE (sit_down) → ACTION_LOOP (seated_idle) → EXIT_POSE (stand_up)` & all 17 stations verified. |
| Safe action cancellation | **PASS** | **NOT TESTED** | Cancel resets pose, exits anchor, stops action audio, hides Contextual Action Bar, 0 duplicate drain. |
| Audio tied to actual actions & train state | **PASS** (bus/trigger routing) | **NOT TESTED** (audible listening) | 8 `AudioServer` buses verified; stationary footsteps strictly 0; heel-strike callback triggers surface foley. |
| No HUD obstruction of essential world targets (DX-02) | **PASS** (bounding-rect check) | **NOT TESTED** (on-device layout) | Drawer collapsed by default; `0` visible world markers intersect `get_active_hud_exclusion_rects()`. |
| Clear route-selection-to-departure flow (Q-01) | **PASS** | **NOT TESTED** | Confirmed Route box + proximate `Go to Locomotive` navigates survivor & opens controls on arrival without auto-start. |
| Readable driving & maintenance controls (Q-02) | **PASS** | **NOT TESTED** | 4 separated sections, named item costs/stock, isolated two-tap Emergency Brake safety verified. |
| Understandable resource transaction feedback (Q-03) | **PASS** | **NOT TESTED** | Before→after stock receipts verified in `InventoryPanel` & `ScavengingPanel` return report. |
| Correct event modal sequencing (Q-04) | **PASS** | **NOT TESTED** | 2-event FIFO queue + 280 ms touch-debounce guard verified; closing 1st deliberately opens 2nd. |
| Complete localization of journal categories (DX-01) | **PASS** | **NOT TESTED** | 0 `[Radio]`/`(Radio)` leakage in VI; `[Vô tuyến]` live VI↔EN roundtrip & migration verified; 561 keys / 0 missing. |
| Preserved overnight & expedition-return fixes (DE-01..DE-04) | **PASS** | **NOT TESTED** | All 74 V0.5.1 assertions preserved and passing alongside 22 new V0.5.2 assertions. |
| Stable save/load behavior (incl. v0.4.3/v0.5.1 migration) | **PASS** | **NOT TESTED** | Onboard, active travel, active scavenging, pending radio, post-return, overnight, and schema v3 migration verified. |
| Nighttime character readability (Q-05) | **PASS** (shader/light/backplate) | **NOT TESTED** (visual night capture) | Local `night_rim_boost >= 0.8` + nameplate `StyleBoxFlat` backplate verified in `test_night_ui`. |

---

## 6. Performance Observations & Blocked / Unverified Requirements

- **Last Known Real-Device Snapshot (from V0.5.1 Nunu.ai QA Report on Galaxy S23 Ultra, parked Vostok, rain, stationary)**: `51 FPS`, `19.44 ms`, `61.6 MB` engine memory (`87.0 MB` peak), `151` draw calls, `566` objects, `gl_compatibility` (`Adreno 740`), viewport `2316×1080`.
- **New V0.5.2 Device Measurements**: **NONE** (`adb devices` has 0 connected devices). No new Galaxy Z Fold 6 or S23 Ultra FPS/frame-time/memory measurements are claimed.
- **Performance Impact Safeguards Applied in V0.5.2**:
  - Pre-baked procedural `AudioStreamWAV` samples once at startup (small ~150 KB total RAM, zero per-hit heap allocations) with voice-pooled players (`17` pooled transient players + `3` lightweight generators).
  - HUD exclusion rectangles only recompute when camera moves, drawer/objectives toggle, or viewport resizes (preserving dirty-check caching).
  - Zero new 3D meshes, zero new dynamic shadow-casting lights, zero paid assets.
  - Developer performance overlay remains OFF by default.
- **Blocked / Unverified Requirements**:
  1. **Physical Android Runtime & Motion Capture (Q-06)**: Requires physical Android device + continuous video recording to judge gait smoothness, stair foot contact, prop contact, and visual polish.
  2. **Audible On-Device Listening Pass (Q-07)**: Requires real speaker/audio capture hardware to score procedural foley realism, train soundscape balance, loop cleanliness, and mixer sliders audibly.
  3. **Capacitive Multi-Touch Pinch/Pan Ergonomics & Folded/Unfolded Galaxy Z Fold 6 Profiling**: Requires physical Fold 6 hardware.

---

## 7. Separate Asset-Gap List (Optional Future Upgrade — No Paid Assets Generated)

While V0.5.2 ships fully functional procedural skeletal animations (28 clips) and procedural PCM audio (8 buses, 35+ synthesized sound variations), achieving commercial-grade AAA realism in future milestones would benefit from:

### Animation Asset Gaps
1. **Re-rigged Humanoid Skeleton (52+ bones)** for Tomasz & Elena adding `Neck`, `ShoulderL/R`, `HandL/R`, `Finger` chains, and `ToeL/R` bones (current GLBs are 15-bone rigs).
2. **Authored / Motion-Captured Skeletal Clips** (e.g., Mixamo CC0/royalty-free retargeted or custom Blender clips) for:
   - Natural weight-shifted idle & breathing cycles, walk/run/turn-in-place with root-motion speed curves.
   - Dedicated ascending/descending stair clips with handrail grip.
   - Embodied bed lie-down/sleep/get-up, sofa sit-down/rest/stand-up, cooking/stirring, eating/drinking with visible hand-held props, wrench repair, medical bandaging, and diesel jerrycan pouring.

### Audio Asset Gaps
1. **Recorded Foley Samples (CC0 / Licensed Freesound / Custom Studio)** to replace procedural PCM synthesis where hyper-realism is desired:
   - Multi-take boot footsteps on wood planks, riveted steel deck, hollow metal stairs, and iron gangway plates.
   - Authentic diesel V-12 locomotive startup/crank, layered RPM loops, air-brake release hiss, flange squeal, and heavy railway rail-joint loops.
   - Realistic rain-on-corrugated-steel loop, distant thunder/wind gusts, pan sizzle, liquid pouring, metallic wrench ratcheting, heavy breaker switches, and authentic shortwave radio squelch/Morse transmissions.
   - Composed somber acoustic guitar / cello / dark ambient survival music stems (inspired by *This War of Mine*).

---

## 8. Android APK Export & Signing Validation

- **APK Output Path**: `/storage/emulated/0/Download/Dead Express/BUILDS/DEAD_EXPRESS_v0.5.2.apk`
- **APK File Size**: `99,026,255` bytes (`94.44 MB`), `350` archive entries
- **Manifest / Badging (`aapt2 dump badging`)**:
  - Application Name: `DEAD EXPRESS`
  - Package Name: `com.seaw.deadexpress`
  - Version Name: `0.5.2`
  - Version Code: `9`
  - Native Libraries: `lib/arm64-v8a/libgodot_android.so`, `lib/arm64-v8a/libc++_shared.so` (ARM64-v8a)
  - SDK: `minSdk 24`, `targetSdk 36`
- **APK Contents Audit**: `0` excluded/leaked paths (`BUILDS/`, `MODELS/`, `REFS/`, `QA/`, `tests/`, or PDF reports).
- **Signature Verification (`apksigner verify --verbose --print-certs`)**:
  - Status: **`Verifies`** (APK Signature Scheme v2: `true`, v3: `true`)
  - Preserved Keystore: `/root/.local/share/godot/keystores/dead_express_debug.keystore`
  - Signer DN: `CN=DEAD EXPRESS Debug, OU=Mobile, O=SEAW, L=Unknown, ST=Unknown, C=US`
  - Certificate SHA-256: `46506638fd4063551dfcdfeab5dd010c90a36cc86f38bd914d11f77c9db09641`
