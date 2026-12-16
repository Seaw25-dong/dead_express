# DEAD EXPRESS V0.5.3.2-ANIM — Procedural Locomotion & Animation Upgrade Report

**Build:** `DEAD_EXPRESS_v0.5.3.2_ANIM.apk` (`versionName="0.5.3.2-ANIM"`, `versionCode=18`, `com.seaw.deadexpress`, `arm64-v8a`)  
**Engine / Renderer:** Godot `4.7.2.stable` — `GL Compatibility` (target: Samsung Galaxy Z Fold 6)  
**Pre-Change Backup:** `dead_express_v0.5.3.2_pre_anim_backup.tar.gz` (`217 MB`, preserved in session scratch directory)

---

## 1. Scope Compliance

- **Preserved Unchanged:** Both rigged `.glb` survivor models (`tomasz_kowalski.glb`, `elena_markovic.glb`) and their 15-bone `SurvivorHumanoidSkin` skeleton, exterior environment, train models, UI, audio, and save format (`schema_version = 5`).
- **Modified Runtime Scripts Only:**
  - `systems/humanoid_animations.gd`
  - `scripts/survivor_controller.gd`
- **Build & Test Metadata:** `tests/test_dead_express.gd`, `export_presets.cfg`.

---

## 2. Summary of Animation & Locomotion Upgrades

### 2.1 Organic Cubic Overhaul & Survival Gaits (`systems/humanoid_animations.gd`)
- **Cubic Interpolation & Loop Continuity:** Upgraded all procedural rotation and position tracks from `INTERPOLATION_LINEAR` to `Animation.INTERPOLATION_CUBIC` with `track_set_interpolation_loop_wrap(track, true)` on looping clips and quaternion hemisphere continuity (`prev_q.dot(q) < 0 -> -q`) to prevent 360° flips or mechanical pendulum arcs.
- **8-Phase Biomechanical Gait Cycles:** Expanded locomotion clips to 8-phase gait cycles featuring:
  - **Hips:** Two loading-impact dips (`0.125`, `0.625`) and two mid-stance peaks (`0.25`, `0.75`) per stride, lateral stance weight shift, pelvic yaw, and pelvic roll.
  - **Spine & Chest:** Yaw/roll counter-rotation against hips during locomotion; multi-keyframe organic ribcage breathing waves across `idle`, `idle_glance`, `exhausted_idle`, and `seated_idle`.
  - **Head:** Counter-stabilized yaw and vertical bob compensation so gaze remains grounded.
  - **Arms:** Natural counter-swing with realistic forearm/elbow phase lag.
- **New TWOM Survival-State Locomotion Clips (`30` total clips):**
  - `tired_walk` (`energy < 40%`): Heavy slouch (`forward_lean = 0.165`), slower cadence (`1.14s`), drooping shoulders/arms, downward head tilt (`+0.22 rad`).
  - `sad_walk` (`morale < 40%`): Hunched chest (`forward_lean = 0.215`), head bowed (`+0.30 rad`), minimal arm swing (`0.08 rad`), heavy slow steps (`1.24s`).
  - `injured_walk` (`health < 45%` or `energy < 18%`): Asymmetric limp (`0.54×` right stride), lateral torso lurch, and protective right arm cradled across ribs/abdomen.

### 2.2 Foot-Slide Fix via `AnimationNodeBlendTree` + `AnimationNodeTimeScale`
- Wrapped `AnimationNodeStateMachine` inside a root `AnimationNodeBlendTree`:
  - `StateMachine` → `TimeScale` (`AnimationNodeTimeScale`) → `output`.
- Locked `anim_player.speed_scale = 1.0` permanently so `AnimationPlayer` never fights `AnimationTree`.
- `survivor_controller.gd` dynamically drives `parameters/TimeScale/scale` from `(_current_speed / ref_speed) * clampf(speed_scale, 1.0, 3.0)` across all gaits, stairs (`0.66×`), acceleration/deceleration ramps, and `1×`/`3×` simulation speeds, keeping heel-strike footstep method tracks locked to ground speed.

### 2.3 Smooth Furniture Entry/Exit & Depth-Facing (`scripts/survivor_controller.gd`)
- Replaced instantaneous `position = anchors["SleepPoint" | "SitPoint" | "ActionPoint"]` and `_return_exit_pos` teleports with smoothstep-eased interpolation (`_start_anchor_blend`, `0.24–0.30s`) running simultaneously with `sit_down`, `lie_down`, `stand_up`, `get_up`, and standing work loops.
- Removed instant `_facing_yaw = _target_yaw` snaps on sofa/bed entry; survivors smoothly rotate via `lerp_angle` toward `FacingDirection` (depth-facing into furniture/controls).
- Cancelling or issuing a new move command from a seated/sleeping anchor smoothly steps out through `_return_exit_pos` instead of snapping or clipping through furniture.

### 2.4 Direct State-Machine Transitions, Stairs & 180° Reversal Pivots
- Added direct `AnimationNodeStateMachineTransition` edges (`xfade_time = 0.12–0.18s`) between all 5 locomotion states (`walk`, `run`, `tired_walk`, `sad_walk`, `injured_walk`), `turn`, `walk_upstairs`, `walk_downstairs`, `sit_down`, `lie_down`, `stand_up`, `get_up`, and all 11 work states (`cook`, `repair`, `radio`, `loco_operate`, `interact`, `storage_reach`, `medical_treat`, `refuel`, `electrical_check`, `eat`, `drink`), plus direct `walk_upstairs <-> walk_downstairs` transitions to eliminate brief `"idle"` pops.
- Refined `walk_upstairs` (higher knee lift, `0.225 rad` forward lean, railing-balance arms) and `walk_downstairs` (`-0.09 rad` backward brace, deeper stance-knee cushioning, downward tread glance) calibrated to `0.66×` stair speed.
- Synchronized 180° reversals (`> 100°` yaw delta) with deceleration into a planted weight-shift `turn` pivot (`0.28s`, brisk `13.5` yaw rate) before re-accelerating forward.

---

## 3. Validation Results

| Check | Status | Evidence & Notes |
|---|---|---|
| Full automated regression & animation suite (`tests/test_dead_express.gd`) | **PASS** | `164 passed, 0 failures`, exit code `0`, zero errors/leaks. |
| Cubic interpolation overhaul & 30 clips (`tired_walk`, `sad_walk`, `injured_walk`, stairs, work) | **PASS** | Verified `30` clips attached to 15-bone rig and `Animation.INTERPOLATION_CUBIC` on all rotation/position tracks across core locomotion, idle, stair & turn clips. |
| `AnimationNodeBlendTree` + `AnimationNodeTimeScale` (`1x` vs `3x` speed) | **PASS** | Verified `TimeScale` scales `1.00 -> 3.00` between `1×` and `3×` speeds while `anim_player.speed_scale == 1.0`. |
| Direct StateMachine transitions (zero idle pops) | **PASS** | Verified direct transitions exist for `walk->cook`, `run->repair`, `tired_walk->sit_down`, `sad_walk->lie_down`, `walk_upstairs<->walk_downstairs`, `walk->walk_upstairs`, `cook->walk`, `loco_operate->run`. |
| Survival gaits & 180° reversal pivot | **PASS** | Verified `tired_walk` (`energy=32`), `sad_walk` (`morale=25`), `injured_walk` (`health=35`), and `turn` pivot trigger on 180° reversal. |
| Smooth furniture entry/exit (zero teleport snaps & smooth yaw rotation) | **PASS** | Verified sofa entry (`dd_resting`) does not teleport position or snap `_facing_yaw` on frame 0 and converges smoothly to `SitPoint` and `FacingDirection` within `0.48s`. |
| Stairs (`1F <-> 2F`), 7 gangways, 17 standalone stations, Save/Load continuity | **PASS** | All existing navigation, 7-gangway traversal (`max Y error = 0.0000m`), 9-stage sofa lifecycle, footsteps, and schema v5 Save/Load regression tests passed. |
| Signed APK export & payload hygiene | **PASS** | `DEAD_EXPRESS_v0.5.3.2_ANIM.apk` (`138,932,523 bytes` / `133 MB`, `versionCode=18`, `versionName=0.5.3.2-ANIM`, `arm64-v8a`), v2+v3 signed with preserved `SEAW` keystore (`SHA-256: 46506638...`), `0` leaked directories, all prior APKs preserved. |
| On-device visual feel & Galaxy Z Fold 6 live 60 FPS check (gait naturalness, foot planting, stair alignment, turn feel) | **NOT TESTED** | No physical Android device connected via ADB in headless environment; requires manual visual inspection on Galaxy Z Fold 6. |

---

## 4. Exported Artifact Summary

- **APK Path:** `/storage/emulated/0/Download/Dead Express/BUILDS/DEAD_EXPRESS_v0.5.3.2_ANIM.apk`
- **Size:** `138,932,523 bytes` (`~133 MB`)
- **Package / Version:** `com.seaw.deadexpress` / `versionName="0.5.3.2-ANIM"` / `versionCode="18"` / `arm64-v8a`
- **Signing Key:** Preserved `CN=DEAD EXPRESS Debug, O=SEAW` (v2 + v3 verified)
- **Prior APKs:** All previous APKs (`DEAD_EXPRESS_v0.5.3.2.apk`, `_P1`, `_P2`, `_P3`, and `v0.1.0`..`v0.5.3.1`) preserved intact in `BUILDS/`.
