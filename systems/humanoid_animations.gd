extends RefCounted

# Organic TWOM-Style 15-Bone Humanoid Procedural Animation System (DEAD EXPRESS V0.5.3.2-ANIM).
# Strictly preserves compatibility with Tomasz Kowalski and Elena Markovic Skeleton3D rigs:
#   Bones (15): Root, Hips, Spine, Chest, Head,
#               UpperArmL, LowerArmL, UpperArmR, LowerArmR,
#               ThighL, ShinL, FootL, ThighR, ShinR, FootR.
#
# V0.5.3.2-ANIM Technical Upgrades:
# - Animation.INTERPOLATION_CUBIC with quaternion hemisphere continuity & seamless loop-wrap tangents.
# - 8-phase biomechanical gait cycles with double hip dip/peak, lateral weight shift, hip/spine/chest
#   counter-rotation, head gaze counter-stabilization, and natural forearm phase lag.
# - Distinct survival-state locomotion clips: walk, run, tired_walk (energy < 40%), sad_walk (morale < 40%),
#   injured_walk (health < 45% or critical fatigue with protective arm posture & asymmetric limp).
# - Refined walk_upstairs (high knee lift, forward lean) & walk_downstairs (backward brace, knee cushion).
# - Weight-shift turn pivot clip synced with reversal deceleration so feet never skate in place.
# - Root AnimationNodeBlendTree wrapping StateMachine -> AnimationNodeTimeScale -> output
#   ("parameters/TimeScale/scale") to eliminate foot sliding at all velocities & 1x/3x game speeds.
# - Direct StateMachine transitions (xfade 0.14-0.20s) between all locomotion, stairs, turns,
#   and sit/lie/work states to eliminate unwanted intermediate "idle" pops.

const STATES := [
	"idle", "idle_glance", "exhausted_idle", "sneak_idle",
	"walk", "run", "sneak_walk", "tired_walk", "sad_walk", "injured_walk", "turn",
	"walk_upstairs", "walk_downstairs", "stair_climb",
	"sit_down", "seated_idle", "sit", "stand_up",
	"lie_down", "sleep", "get_up",
	"eat", "drink", "cook", "repair", "radio", "interact",
	"storage_reach", "medical_treat", "refuel", "electrical_check", "loco_operate",
	"melee_swing", "melee_punch", "hit_recoil",
]

const LOCO_STATES := ["walk", "run", "sneak_walk", "tired_walk", "sad_walk", "injured_walk"]
const COMBAT_STATES := ["melee_swing", "melee_punch", "hit_recoil"]
const STAIR_STATES := ["walk_upstairs", "walk_downstairs", "stair_climb"]
const WORK_STATES := [
	"eat", "drink", "cook", "repair", "radio", "interact",
	"storage_reach", "medical_treat", "refuel", "electrical_check", "loco_operate",
]

const ARM_RELAX_Z := 0.34


static func attach_animation_system(rig_root: Node3D, skeleton: Skeleton3D, event_receiver: Node = null) -> Dictionary:
	var anim_player := AnimationPlayer.new()
	anim_player.name = "SurvivorAnimationPlayer"
	anim_player.speed_scale = 1.0  # TimeScale is driven strictly inside AnimationTree BlendTree!
	rig_root.add_child(anim_player)

	var skel_rel_path := String(rig_root.get_path_to(skeleton))
	var recv_path := String(rig_root.get_path_to(event_receiver)) if event_receiver != null else ".."
	var hips_idx := skeleton.find_bone("Hips")
	var hips_rest: Vector3 = skeleton.get_bone_rest(hips_idx).origin if hips_idx >= 0 else Vector3(0.0, 0.80, 0.0)
	var lib := AnimationLibrary.new()

	# 1. Organic Breathing Idles (cubic weight shifts + ribcage breathing + head stabilization)
	lib.add_animation("idle", _make_idle(skel_rel_path, hips_rest, false, false))
	lib.add_animation("idle_glance", _make_idle(skel_rel_path, hips_rest, false, true))
	lib.add_animation("exhausted_idle", _make_idle(skel_rel_path, hips_rest, true, false))
	lib.add_animation("sneak_idle", _make_sneak_idle(skel_rel_path, hips_rest))

	# 2. 8-Phase Biomechanical Locomotion Clips (Cubic, Counter-Motion, Survival States, Sneak, Stairs)
	lib.add_animation("walk", _make_locomotion(skel_rel_path, recv_path, hips_rest, {
		"dur": 0.92, "leg_amp": 0.44, "knee_amp": 0.62, "arm_amp": 0.34, "elbow_flex": -0.32,
		"forward_lean": 0.045, "hip_bob": 0.022, "lat_shift": 0.015, "hip_yaw": 0.085, "hip_roll": 0.030,
		"head_pitch": -0.02, "arm_droop": 0.0, "mode": "walk",
	}))
	lib.add_animation("sneak_walk", _make_locomotion(skel_rel_path, recv_path, hips_rest, {
		"dur": 1.08, "leg_amp": 0.36, "knee_amp": 0.74, "arm_amp": 0.14, "elbow_flex": -0.78,
		"forward_lean": 0.28, "hip_bob": 0.014, "lat_shift": 0.014, "hip_yaw": 0.060, "hip_roll": 0.025,
		"head_pitch": -0.18, "arm_droop": -0.34, "mode": "sneak",
	}))
	lib.add_animation("run", _make_locomotion(skel_rel_path, recv_path, hips_rest, {
		"dur": 0.56, "leg_amp": 0.72, "knee_amp": 0.96, "arm_amp": 0.66, "elbow_flex": -0.92,
		"forward_lean": 0.145, "hip_bob": 0.040, "lat_shift": 0.018, "hip_yaw": 0.125, "hip_roll": 0.042,
		"head_pitch": -0.09, "arm_droop": 0.0, "mode": "run",
	}))
	lib.add_animation("tired_walk", _make_locomotion(skel_rel_path, recv_path, hips_rest, {
		"dur": 1.14, "leg_amp": 0.34, "knee_amp": 0.44, "arm_amp": 0.16, "elbow_flex": -0.18,
		"forward_lean": 0.165, "hip_bob": 0.024, "lat_shift": 0.022, "hip_yaw": 0.062, "hip_roll": 0.040,
		"head_pitch": 0.22, "arm_droop": 0.14, "mode": "tired",
	}))
	lib.add_animation("sad_walk", _make_locomotion(skel_rel_path, recv_path, hips_rest, {
		"dur": 1.24, "leg_amp": 0.30, "knee_amp": 0.38, "arm_amp": 0.08, "elbow_flex": -0.22,
		"forward_lean": 0.215, "hip_bob": 0.016, "lat_shift": 0.018, "hip_yaw": 0.045, "hip_roll": 0.026,
		"head_pitch": 0.30, "arm_droop": 0.18, "mode": "sad",
	}))
	lib.add_animation("injured_walk", _make_locomotion(skel_rel_path, recv_path, hips_rest, {
		"dur": 1.26, "leg_amp": 0.32, "knee_amp": 0.42, "arm_amp": 0.20, "elbow_flex": -0.26,
		"forward_lean": 0.175, "hip_bob": 0.032, "lat_shift": 0.028, "hip_yaw": 0.075, "hip_roll": 0.065,
		"head_pitch": 0.18, "arm_droop": 0.10, "mode": "injured",
	}))
	lib.add_animation("walk_upstairs", _make_locomotion(skel_rel_path, recv_path, hips_rest, {
		"dur": 0.80, "leg_amp": 0.66, "knee_amp": 1.12, "arm_amp": 0.26, "elbow_flex": -0.52,
		"forward_lean": 0.225, "hip_bob": 0.030, "lat_shift": 0.020, "hip_yaw": 0.070, "hip_roll": 0.038,
		"head_pitch": -0.10, "arm_droop": 0.0, "mode": "upstairs",
	}))
	lib.add_animation("walk_downstairs", _make_locomotion(skel_rel_path, recv_path, hips_rest, {
		"dur": 0.78, "leg_amp": 0.38, "knee_amp": 0.72, "arm_amp": 0.20, "elbow_flex": -0.44,
		"forward_lean": -0.09, "hip_bob": 0.024, "lat_shift": 0.016, "hip_yaw": 0.055, "hip_roll": 0.028,
		"head_pitch": 0.24, "arm_droop": 0.0, "mode": "downstairs",
	}))
	lib.add_animation("stair_climb", _make_locomotion(skel_rel_path, recv_path, hips_rest, {
		"dur": 0.80, "leg_amp": 0.66, "knee_amp": 1.12, "arm_amp": 0.26, "elbow_flex": -0.52,
		"forward_lean": 0.225, "hip_bob": 0.030, "lat_shift": 0.020, "hip_yaw": 0.070, "hip_roll": 0.038,
		"head_pitch": -0.10, "arm_droop": 0.0, "mode": "upstairs",
	}))
	lib.add_animation("turn", _make_turn(skel_rel_path, hips_rest))

	# 3. Seated Lifecycle (Sofa / Dining)
	lib.add_animation("sit_down", _make_sit_transition(skel_rel_path, hips_rest, true))
	lib.add_animation("seated_idle", _make_seated_idle(skel_rel_path, hips_rest))
	lib.add_animation("sit", _make_seated_idle(skel_rel_path, hips_rest))
	lib.add_animation("stand_up", _make_sit_transition(skel_rel_path, hips_rest, false))

	# 4. Bed / Supine Lifecycle
	lib.add_animation("lie_down", _make_sleep_transition(skel_rel_path, hips_rest, true))
	lib.add_animation("sleep", _make_sleep(skel_rel_path, hips_rest))
	lib.add_animation("get_up", _make_sleep_transition(skel_rel_path, hips_rest, false))

	# 5. Physical Interaction Clips (cubic eased work rhythms per station)
	lib.add_animation("eat", _make_hand_work(skel_rel_path, hips_rest, 1.35, -0.82, -0.68, 0.12, true))
	lib.add_animation("drink", _make_hand_work(skel_rel_path, hips_rest, 1.50, -1.12, -0.82, 0.04, true))
	lib.add_animation("cook", _make_two_hand_work(skel_rel_path, hips_rest, 1.10, -0.68, -0.52, 0.14, 0.20))
	lib.add_animation("repair", _make_repair_work(skel_rel_path, hips_rest))
	lib.add_animation("radio", _make_radio_work(skel_rel_path, hips_rest))
	lib.add_animation("interact", _make_two_hand_work(skel_rel_path, hips_rest, 1.25, -0.60, -0.44, 0.10, 0.14))
	lib.add_animation("storage_reach", _make_storage_reach(skel_rel_path, hips_rest))
	lib.add_animation("medical_treat", _make_medical_treat(skel_rel_path, hips_rest))
	lib.add_animation("refuel", _make_refuel_work(skel_rel_path, hips_rest))
	lib.add_animation("electrical_check", _make_electrical_work(skel_rel_path, hips_rest))
	lib.add_animation("loco_operate", _make_loco_operate(skel_rel_path, hips_rest))

	# 5b. V0.8.3 Synchronized Melee Combat & Hit-Recoil Clips (~42% impact frame!)
	lib.add_animation("melee_swing", _make_melee_attack(skel_rel_path, hips_rest, true))
	lib.add_animation("melee_punch", _make_melee_attack(skel_rel_path, hips_rest, false))
	lib.add_animation("hit_recoil", _make_hit_recoil(skel_rel_path, hips_rest))

	anim_player.add_animation_library("", lib)

	# 6. Build StateMachine with Direct Transitions (ZERO unwanted intermediate "idle" pops!)
	var sm := AnimationNodeStateMachine.new()
	for st in STATES:
		var node := AnimationNodeAnimation.new()
		node.animation = st
		sm.add_node(st, node)

	var added_edges: Dictionary = {}

	# Idle hub (for graceful entry/exit from idle)
	for st in STATES:
		if st == "idle":
			continue
		_add_sm_transition(sm, added_edges, "idle", st, 0.16)
		_add_sm_transition(sm, added_edges, st, "idle", 0.18)

	# Idle variants <-> locomotion & sit/lie/work/combat
	for idv in ["idle_glance", "exhausted_idle", "sneak_idle"]:
		for loc in LOCO_STATES:
			_add_sm_transition(sm, added_edges, idv, loc, 0.14)
			_add_sm_transition(sm, added_edges, loc, idv, 0.16)
		_add_sm_transition(sm, added_edges, idv, "turn", 0.12)
		_add_sm_transition(sm, added_edges, idv, "sit_down", 0.18)
		_add_sm_transition(sm, added_edges, idv, "lie_down", 0.18)
		for wk in WORK_STATES:
			_add_sm_transition(sm, added_edges, idv, wk, 0.16)
		for cb in COMBAT_STATES:
			_add_sm_transition(sm, added_edges, idv, cb, 0.08)
			_add_sm_transition(sm, added_edges, cb, idv, 0.12)

	for cb_a in COMBAT_STATES:
		for loc_c in LOCO_STATES:
			_add_sm_transition(sm, added_edges, loc_c, cb_a, 0.08)
			_add_sm_transition(sm, added_edges, cb_a, loc_c, 0.12)
		for cb_b in COMBAT_STATES:
			if cb_a != cb_b:
				_add_sm_transition(sm, added_edges, cb_a, cb_b, 0.07)

	# Locomotion <-> Locomotion (walk / run / tired_walk / sad_walk / injured_walk)
	for a_loc in LOCO_STATES:
		for b_loc in LOCO_STATES:
			if a_loc != b_loc:
				_add_sm_transition(sm, added_edges, a_loc, b_loc, 0.16)
		# Locomotion <-> Turn pivot
		_add_sm_transition(sm, added_edges, a_loc, "turn", 0.12)
		_add_sm_transition(sm, added_edges, "turn", a_loc, 0.14)
		# Locomotion <-> Stairs (direct, no idle pop!)
		for st_s in STAIR_STATES:
			_add_sm_transition(sm, added_edges, a_loc, st_s, 0.15)
			_add_sm_transition(sm, added_edges, st_s, a_loc, 0.15)
		# Locomotion <-> Sit/Lie transitions & all Work states (direct, no idle pop!)
		_add_sm_transition(sm, added_edges, a_loc, "sit_down", 0.18)
		_add_sm_transition(sm, added_edges, a_loc, "lie_down", 0.18)
		_add_sm_transition(sm, added_edges, "stand_up", a_loc, 0.16)
		_add_sm_transition(sm, added_edges, "get_up", a_loc, 0.16)
		for wk in WORK_STATES:
			_add_sm_transition(sm, added_edges, a_loc, wk, 0.17)
			_add_sm_transition(sm, added_edges, wk, a_loc, 0.16)

	# Direct stair reversals (walk_upstairs <-> walk_downstairs) & turn <-> stairs
	_add_sm_transition(sm, added_edges, "walk_upstairs", "walk_downstairs", 0.15)
	_add_sm_transition(sm, added_edges, "walk_downstairs", "walk_upstairs", 0.15)
	_add_sm_transition(sm, added_edges, "turn", "walk_upstairs", 0.14)
	_add_sm_transition(sm, added_edges, "turn", "walk_downstairs", 0.14)
	_add_sm_transition(sm, added_edges, "walk_upstairs", "turn", 0.14)
	_add_sm_transition(sm, added_edges, "walk_downstairs", "turn", 0.14)

	# Sit / Sleep internal lifecycles + direct cancel exits
	_add_sm_transition(sm, added_edges, "sit_down", "seated_idle", 0.16)
	_add_sm_transition(sm, added_edges, "seated_idle", "stand_up", 0.16)
	_add_sm_transition(sm, added_edges, "sit", "stand_up", 0.16)
	_add_sm_transition(sm, added_edges, "lie_down", "sleep", 0.18)
	_add_sm_transition(sm, added_edges, "sleep", "get_up", 0.18)

	var start_tr := AnimationNodeStateMachineTransition.new()
	start_tr.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition("Start", "idle", start_tr)

	# 7. Wrap StateMachine inside Root AnimationNodeBlendTree with AnimationNodeTimeScale (fixes foot sliding!)
	var blend_tree := AnimationNodeBlendTree.new()
	blend_tree.add_node("StateMachine", sm, Vector2(0, 0))
	var time_scale := AnimationNodeTimeScale.new()
	blend_tree.add_node("TimeScale", time_scale, Vector2(260, 0))
	blend_tree.connect_node("TimeScale", 0, "StateMachine")
	blend_tree.connect_node("output", 0, "TimeScale")

	var anim_tree := AnimationTree.new()
	anim_tree.name = "SurvivorAnimationTree"
	rig_root.add_child(anim_tree)
	anim_tree.tree_root = blend_tree
	anim_tree.anim_player = anim_tree.get_path_to(anim_player)
	anim_tree.active = true
	anim_tree.set("parameters/TimeScale/scale", 1.0)

	return {
		"player": anim_player,
		"tree": anim_tree,
		"playback": anim_tree.get("parameters/StateMachine/playback"),
		"time_scale_param": "parameters/TimeScale/scale",
		"clip_names": lib.get_animation_list(),
	}


static func _add_sm_transition(sm: AnimationNodeStateMachine, added: Dictionary, from_st: String, to_st: String, xfade: float) -> void:
	var key := "%s->%s" % [from_st, to_st]
	if added.has(key) or from_st == to_st:
		return
	added[key] = true
	var tr_node := AnimationNodeStateMachineTransition.new()
	tr_node.xfade_time = xfade
	sm.add_transition(from_st, to_st, tr_node)


static func _add_rot_track(anim: Animation, skel_path: String, bone: String, keys: Array) -> void:
	var track := anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(track, NodePath("%s:%s" % [skel_path, bone]))
	anim.track_set_interpolation_type(track, Animation.INTERPOLATION_CUBIC)
	anim.track_set_interpolation_loop_wrap(track, anim.loop_mode != Animation.LOOP_NONE)
	var has_prev := false
	var prev_q := Quaternion.IDENTITY
	for pair in keys:
		var q := Quaternion.from_euler(pair[1]).normalized()
		if has_prev and prev_q.dot(q) < 0.0:
			q = -q
		anim.rotation_track_insert_key(track, float(pair[0]), q)
		prev_q = q
		has_prev = true


static func _add_pos_track(anim: Animation, skel_path: String, bone: String, keys: Array) -> void:
	var track := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(track, NodePath("%s:%s" % [skel_path, bone]))
	anim.track_set_interpolation_type(track, Animation.INTERPOLATION_CUBIC)
	anim.track_set_interpolation_loop_wrap(track, anim.loop_mode != Animation.LOOP_NONE)
	for pair in keys:
		anim.position_track_insert_key(track, float(pair[0]), pair[1])


static func _add_footstep_events(anim: Animation, recv_path: String, times_sides: Array) -> void:
	var track := anim.add_track(Animation.TYPE_METHOD)
	anim.track_set_path(track, NodePath(recv_path))
	for pair in times_sides:
		anim.track_insert_key(track, float(pair[0]), {"method": "_on_anim_footstep", "args": [str(pair[1])]})


static func _set_standing_legs(a: Animation, sp: String, dur: float, knee_soft: float = 0.0) -> void:
	var h := dur * 0.5
	_add_rot_track(a, sp, "ThighL", [[0.0, Vector3(-knee_soft, 0.0, 0.0)], [h, Vector3(-knee_soft * 1.15, 0.0, 0.0)], [dur, Vector3(-knee_soft, 0.0, 0.0)]])
	_add_rot_track(a, sp, "ShinL", [[0.0, Vector3(knee_soft * 1.9, 0.0, 0.0)], [h, Vector3(knee_soft * 2.1, 0.0, 0.0)], [dur, Vector3(knee_soft * 1.9, 0.0, 0.0)]])
	_add_rot_track(a, sp, "FootL", [[0.0, Vector3(-knee_soft * 0.85, 0.0, 0.0)], [h, Vector3(-knee_soft * 0.95, 0.0, 0.0)], [dur, Vector3(-knee_soft * 0.85, 0.0, 0.0)]])
	_add_rot_track(a, sp, "ThighR", [[0.0, Vector3(-knee_soft * 0.82, 0.0, 0.0)], [h, Vector3(-knee_soft * 0.96, 0.0, 0.0)], [dur, Vector3(-knee_soft * 0.82, 0.0, 0.0)]])
	_add_rot_track(a, sp, "ShinR", [[0.0, Vector3(knee_soft * 1.55, 0.0, 0.0)], [h, Vector3(knee_soft * 1.75, 0.0, 0.0)], [dur, Vector3(knee_soft * 1.55, 0.0, 0.0)]])
	_add_rot_track(a, sp, "FootR", [[0.0, Vector3(-knee_soft * 0.65, 0.0, 0.0)], [h, Vector3(-knee_soft * 0.75, 0.0, 0.0)], [dur, Vector3(-knee_soft * 0.65, 0.0, 0.0)]])


static func _make_idle(sp: String, hips_rest: Vector3, exhausted: bool, glance: bool) -> Animation:
	var a := Animation.new()
	a.length = 4.4 if glance else (3.8 if exhausted else 3.4)
	a.loop_mode = Animation.LOOP_LINEAR
	var q1 := a.length * 0.25
	var q2 := a.length * 0.50
	var q3 := a.length * 0.75
	var slump := 0.20 if exhausted else 0.032
	var head_drop := 0.19 if exhausted else 0.02
	var sway_x := 0.016 if not exhausted else 0.010
	var breath := 0.048 if exhausted else 0.028

	# Weight shift + subtle breathing drop on hips
	_add_pos_track(a, sp, "Hips", [
		[0.0, hips_rest + Vector3(-sway_x, 0.0, 0.0)],
		[q1, hips_rest + Vector3(0.0, 0.006, 0.0)],
		[q2, hips_rest + Vector3(sway_x, -0.012, 0.0)],
		[q3, hips_rest + Vector3(0.0, 0.005, 0.0)],
		[a.length, hips_rest + Vector3(-sway_x, 0.0, 0.0)],
	])
	_add_rot_track(a, sp, "Hips", [
		[0.0, Vector3(0.0, -0.035, 0.018)],
		[q2, Vector3(0.0, 0.035, -0.018)],
		[a.length, Vector3(0.0, -0.035, 0.018)],
	])
	# Organic ribcage breathing wave (Spine leads slightly, Chest expands)
	_add_rot_track(a, sp, "Spine", [
		[0.0, Vector3(slump, 0.02, -0.012)],
		[q1, Vector3(slump - breath * 0.45, 0.0, 0.0)],
		[q2, Vector3(slump + breath * 0.55, -0.02, 0.012)],
		[q3, Vector3(slump - breath * 0.40, 0.0, 0.0)],
		[a.length, Vector3(slump, 0.02, -0.012)],
	])
	_add_rot_track(a, sp, "Chest", [
		[0.0, Vector3(slump * 0.55, 0.015, 0.0)],
		[q1, Vector3(slump * 0.55 - breath, 0.04 if glance else 0.0, 0.0)],
		[q2, Vector3(slump * 0.55 + breath * 0.50, -0.015, 0.0)],
		[q3, Vector3(slump * 0.55 - breath * 0.90, -0.04 if glance else 0.0, 0.0)],
		[a.length, Vector3(slump * 0.55, 0.015, 0.0)],
	])
	# Head counter-stabilizes against breathing & gently surveys surroundings
	var hy := 0.28 if glance else 0.075
	_add_rot_track(a, sp, "Head", [
		[0.0, Vector3(head_drop, -hy * 0.7, 0.0)],
		[q1, Vector3(head_drop - breath * 0.45, hy * 0.90, 0.025)],
		[q2, Vector3(head_drop + breath * 0.35, hy, 0.0)],
		[q3, Vector3(head_drop - breath * 0.35, -hy * 0.65, -0.02)],
		[a.length, Vector3(head_drop, -hy * 0.7, 0.0)],
	])
	# Shoulders/arms subtly rise & fall with each breath
	var droop := 0.08 if exhausted else 0.0
	_add_rot_track(a, sp, "UpperArmL", [
		[0.0, Vector3(0.05 + droop, 0.0, -ARM_RELAX_Z)],
		[q1, Vector3(0.02 + droop, 0.0, -ARM_RELAX_Z - 0.028)],
		[q2, Vector3(0.09 + droop, 0.0, -ARM_RELAX_Z + 0.015)],
		[q3, Vector3(0.03 + droop, 0.0, -ARM_RELAX_Z - 0.025)],
		[a.length, Vector3(0.05 + droop, 0.0, -ARM_RELAX_Z)],
	])
	_add_rot_track(a, sp, "UpperArmR", [
		[0.0, Vector3(0.05 + droop, 0.0, ARM_RELAX_Z)],
		[q1, Vector3(0.02 + droop, 0.0, ARM_RELAX_Z + 0.028)],
		[q2, Vector3(0.09 + droop, 0.0, ARM_RELAX_Z - 0.015)],
		[q3, Vector3(0.03 + droop, 0.0, ARM_RELAX_Z + 0.025)],
		[a.length, Vector3(0.05 + droop, 0.0, ARM_RELAX_Z)],
	])
	_add_rot_track(a, sp, "LowerArmL", [
		[0.0, Vector3(-0.18, 0.0, 0.0)],
		[q1, Vector3(-0.14, 0.0, 0.0)],
		[q2, Vector3(-0.23, 0.0, 0.0)],
		[q3, Vector3(-0.15, 0.0, 0.0)],
		[a.length, Vector3(-0.18, 0.0, 0.0)],
	])
	_add_rot_track(a, sp, "LowerArmR", [
		[0.0, Vector3(-0.18, 0.0, 0.0)],
		[q1, Vector3(-0.14, 0.0, 0.0)],
		[q2, Vector3(-0.23, 0.0, 0.0)],
		[q3, Vector3(-0.15, 0.0, 0.0)],
		[a.length, Vector3(-0.18, 0.0, 0.0)],
	])
	_set_standing_legs(a, sp, a.length, 0.055 if exhausted else 0.025)
	return a


static func _make_locomotion(sp: String, recv_path: String, hips_rest: Vector3, cfg: Dictionary) -> Animation:
	# 8-phase cubic gait generator:
	#   t0 (0.000): L heel strike      | t4 (0.500): R heel strike
	#   t1 (0.125): L loading dip      | t5 (0.625): R loading dip
	#   t2 (0.250): L mid-stance peak  | t6 (0.750): R mid-stance peak
	#   t3 (0.375): L push / R reach   | t7 (0.875): R push / L reach
	var a := Animation.new()
	var dur: float = float(cfg["dur"])
	a.length = dur
	a.loop_mode = Animation.LOOP_LINEAR

	var t0 := 0.0
	var t1 := dur * 0.125
	var t2 := dur * 0.250
	var t3 := dur * 0.375
	var t4 := dur * 0.500
	var t5 := dur * 0.625
	var t6 := dur * 0.750
	var t7 := dur * 0.875
	var t8 := dur

	var leg_amp: float = float(cfg["leg_amp"])
	var knee_amp: float = float(cfg["knee_amp"])
	var arm_amp: float = float(cfg["arm_amp"])
	var elbow_flex: float = float(cfg["elbow_flex"])
	var fwd: float = float(cfg["forward_lean"])
	var bob: float = float(cfg["hip_bob"])
	var lat: float = float(cfg["lat_shift"])
	var hyaw: float = float(cfg["hip_yaw"])
	var hroll: float = float(cfg["hip_roll"])
	var hpitch: float = float(cfg["head_pitch"])
	var droop: float = float(cfg["arm_droop"])
	var mode: String = str(cfg["mode"])

	var is_injured := (mode == "injured")
	var is_upstairs := (mode == "upstairs")
	var is_downstairs := (mode == "downstairs")
	var is_run := (mode == "run")
	var is_sad := (mode == "sad")
	var is_tired := (mode == "tired")
	var is_sneak := (mode == "sneak")
	var r_mult := 0.54 if is_injured else 1.0
	var slump_drop := -0.095 if is_sneak else (-0.025 if (is_tired or is_sad) else (-0.032 if is_injured else 0.0))
	var inj_lat_bias := 0.024 if is_injured else 0.0

	# 1. HIPS: Two vertical loading dips per stride + lateral weight shift onto planted foot + pelvic yaw/roll
	_add_pos_track(a, sp, "Hips", [
		[t0, hips_rest + Vector3(lat * 0.35 + inj_lat_bias, slump_drop - bob * 0.35, 0.0)],
		[t1, hips_rest + Vector3(lat + inj_lat_bias, slump_drop - bob * 1.05, 0.0)],
		[t2, hips_rest + Vector3(lat * 0.85 + inj_lat_bias, slump_drop + bob * 0.90, 0.0)],
		[t3, hips_rest + Vector3(0.0 + inj_lat_bias * 0.5, slump_drop + bob * 0.20, 0.0)],
		[t4, hips_rest + Vector3(-lat * 0.35 + inj_lat_bias * 0.3, slump_drop - bob * (0.25 if is_injured else 0.35), 0.0)],
		[t5, hips_rest + Vector3(-lat * (0.45 if is_injured else 1.0) + inj_lat_bias, slump_drop - bob * (1.35 if is_injured else 1.05), 0.0)],
		[t6, hips_rest + Vector3(-lat * (0.40 if is_injured else 0.85) + inj_lat_bias, slump_drop + bob * (0.55 if is_injured else 0.90), 0.0)],
		[t7, hips_rest + Vector3(0.0 + inj_lat_bias * 0.5, slump_drop + bob * 0.20, 0.0)],
		[t8, hips_rest + Vector3(lat * 0.35 + inj_lat_bias, slump_drop - bob * 0.35, 0.0)],
	])
	var inj_roll_bias := 0.055 if is_injured else 0.0
	_add_rot_track(a, sp, "Hips", [
		[t0, Vector3(fwd * 0.35, hyaw, hroll * 0.4 + inj_roll_bias)],
		[t1, Vector3(fwd * 0.42, hyaw * 0.85, hroll + inj_roll_bias)],
		[t2, Vector3(fwd * 0.30, 0.0, hroll * 0.55 + inj_roll_bias)],
		[t3, Vector3(fwd * 0.35, -hyaw * 0.65, -hroll * 0.25 + inj_roll_bias)],
		[t4, Vector3(fwd * 0.35, -hyaw, -hroll * 0.4 + inj_roll_bias)],
		[t5, Vector3(fwd * 0.44, -hyaw * 0.85, -hroll * (1.3 if is_injured else 1.0) + inj_roll_bias)],
		[t6, Vector3(fwd * 0.30, 0.0, -hroll * 0.55 + inj_roll_bias)],
		[t7, Vector3(fwd * 0.35, hyaw * 0.65, hroll * 0.25 + inj_roll_bias)],
		[t8, Vector3(fwd * 0.35, hyaw, hroll * 0.4 + inj_roll_bias)],
	])

	# 2. SPINE & CHEST: Counter-rotate in yaw & roll against hips for organic upper-body inertia
	var sp_yaw := hyaw * 0.72
	var ch_yaw := hyaw * 1.05
	var spine_hunch := fwd * 0.92
	var chest_hunch := fwd * (0.90 if (is_sad or is_tired) else 0.55)
	var inj_lean_z := -0.09 if is_injured else 0.0
	_add_rot_track(a, sp, "Spine", [
		[t0, Vector3(spine_hunch, -sp_yaw, -hroll * 0.35 + inj_lean_z)],
		[t1, Vector3(spine_hunch + 0.025, -sp_yaw * 0.85, -hroll * 0.65 + inj_lean_z)],
		[t2, Vector3(spine_hunch - 0.015, 0.0, -hroll * 0.25 + inj_lean_z)],
		[t4, Vector3(spine_hunch, sp_yaw, hroll * 0.35 + inj_lean_z)],
		[t5, Vector3(spine_hunch + 0.030, sp_yaw * 0.85, hroll * 0.65 + inj_lean_z)],
		[t6, Vector3(spine_hunch - 0.015, 0.0, hroll * 0.25 + inj_lean_z)],
		[t8, Vector3(spine_hunch, -sp_yaw, -hroll * 0.35 + inj_lean_z)],
	])
	_add_rot_track(a, sp, "Chest", [
		[t0, Vector3(chest_hunch, -ch_yaw, -hroll * 0.25)],
		[t2, Vector3(chest_hunch - 0.02, 0.0, 0.0)],
		[t4, Vector3(chest_hunch, ch_yaw, hroll * 0.25)],
		[t6, Vector3(chest_hunch - 0.02, 0.0, 0.0)],
		[t8, Vector3(chest_hunch, -ch_yaw, -hroll * 0.25)],
	])

	# 3. HEAD: Counter-stabilize against chest yaw & vertical bob so gaze feels grounded
	var h_stab := ch_yaw * 0.68
	var sad_sway := 0.045 if is_sad else 0.0
	_add_rot_track(a, sp, "Head", [
		[t0, Vector3(hpitch + 0.015, h_stab + sad_sway, 0.015)],
		[t1, Vector3(hpitch + 0.032, h_stab * 0.75, 0.0)],
		[t2, Vector3(hpitch - 0.018, 0.0, -0.012)],
		[t4, Vector3(hpitch + 0.015, -h_stab - sad_sway, -0.015)],
		[t5, Vector3(hpitch + 0.032, -h_stab * 0.75, 0.0)],
		[t6, Vector3(hpitch - 0.018, 0.0, 0.012)],
		[t8, Vector3(hpitch + 0.015, h_stab + sad_sway, 0.015)],
	])

	# 4. LEGS (8-phase hip/knee/ankle cycle with planted stance cushion & crisp swing clearance)
	var lift_bias := -0.28 if is_upstairs else (-0.12 if is_sneak else (0.04 if is_downstairs else 0.0))
	var stance_knee := 0.44 if is_sneak else (0.38 if is_downstairs else (0.28 if is_upstairs else (0.24 if is_run else 0.17)))
	var impact_knee := 0.34 if is_sneak else (0.14 if not is_downstairs else 0.36)
	var back_ext := 0.42 if is_upstairs else (0.58 if is_downstairs else 0.84)

	# Left Leg (heel strike at t0, loading at t1, mid-stance at t2, toe-off at t4, swing peak at t6)
	_add_rot_track(a, sp, "ThighL", [
		[t0, Vector3(-leg_amp + lift_bias, 0.0, 0.0)],
		[t1, Vector3(-leg_amp * 0.58 + lift_bias * 0.75, 0.0, 0.0)],
		[t2, Vector3(lift_bias * 0.25, 0.0, 0.0)],
		[t3, Vector3(leg_amp * 0.52 * back_ext, 0.0, 0.0)],
		[t4, Vector3(leg_amp * back_ext, 0.0, 0.0)],
		[t5, Vector3(leg_amp * 0.32, 0.0, 0.0)],
		[t6, Vector3(-leg_amp * 0.46 + lift_bias * 1.15, 0.0, 0.0)],
		[t7, Vector3(-leg_amp * 0.94 + lift_bias * 1.05, 0.0, 0.0)],
		[t8, Vector3(-leg_amp + lift_bias, 0.0, 0.0)],
	])
	_add_rot_track(a, sp, "ShinL", [
		[t0, Vector3(impact_knee, 0.0, 0.0)],
		[t1, Vector3(stance_knee + 0.12, 0.0, 0.0)],
		[t2, Vector3(stance_knee, 0.0, 0.0)],
		[t3, Vector3(0.14 if not is_downstairs else 0.44, 0.0, 0.0)],
		[t4, Vector3(knee_amp * 0.44, 0.0, 0.0)],
		[t5, Vector3(knee_amp * 0.96, 0.0, 0.0)],
		[t6, Vector3(knee_amp, 0.0, 0.0)],
		[t7, Vector3(knee_amp * 0.42 if not is_upstairs else knee_amp * 0.68, 0.0, 0.0)],
		[t8, Vector3(impact_knee, 0.0, 0.0)],
	])
	_add_rot_track(a, sp, "FootL", [
		[t0, Vector3(-0.24 if not is_downstairs else 0.14, 0.0, 0.0)],
		[t1, Vector3(0.02, 0.0, 0.0)],
		[t2, Vector3(0.0, 0.0, 0.0)],
		[t3, Vector3(0.14, 0.0, 0.0)],
		[t4, Vector3(0.32 if not is_tired else 0.18, 0.0, 0.0)],
		[t5, Vector3(0.16, 0.0, 0.0)],
		[t6, Vector3(-0.14, 0.0, 0.0)],
		[t7, Vector3(-0.20 if not is_downstairs else 0.08, 0.0, 0.0)],
		[t8, Vector3(-0.24 if not is_downstairs else 0.14, 0.0, 0.0)],
	])

	# Right Leg (exact half-cycle offset, modulated by r_mult for injured limp)
	_add_rot_track(a, sp, "ThighR", [
		[t0, Vector3(leg_amp * back_ext * r_mult, 0.0, 0.0)],
		[t1, Vector3(leg_amp * 0.32 * r_mult, 0.0, 0.0)],
		[t2, Vector3((-leg_amp * 0.46 + lift_bias * 1.15) * r_mult, 0.0, 0.0)],
		[t3, Vector3((-leg_amp * 0.94 + lift_bias * 1.05) * r_mult, 0.0, 0.0)],
		[t4, Vector3((-leg_amp + lift_bias) * r_mult, 0.0, 0.0)],
		[t5, Vector3((-leg_amp * 0.58 + lift_bias * 0.75) * r_mult, 0.0, 0.0)],
		[t6, Vector3(lift_bias * 0.25 * r_mult, 0.0, 0.0)],
		[t7, Vector3(leg_amp * 0.52 * back_ext * r_mult, 0.0, 0.0)],
		[t8, Vector3(leg_amp * back_ext * r_mult, 0.0, 0.0)],
	])
	_add_rot_track(a, sp, "ShinR", [
		[t0, Vector3(knee_amp * 0.44 * r_mult, 0.0, 0.0)],
		[t1, Vector3(knee_amp * 0.96 * r_mult, 0.0, 0.0)],
		[t2, Vector3(knee_amp * r_mult, 0.0, 0.0)],
		[t3, Vector3((knee_amp * 0.42 if not is_upstairs else knee_amp * 0.68) * r_mult, 0.0, 0.0)],
		[t4, Vector3(impact_knee * r_mult, 0.0, 0.0)],
		[t5, Vector3((stance_knee + 0.12) * r_mult, 0.0, 0.0)],
		[t6, Vector3(stance_knee * r_mult, 0.0, 0.0)],
		[t7, Vector3((0.14 if not is_downstairs else 0.44) * r_mult, 0.0, 0.0)],
		[t8, Vector3(knee_amp * 0.44 * r_mult, 0.0, 0.0)],
	])
	_add_rot_track(a, sp, "FootR", [
		[t0, Vector3((0.32 if not is_tired else 0.18) * r_mult, 0.0, 0.0)],
		[t1, Vector3(0.16 * r_mult, 0.0, 0.0)],
		[t2, Vector3(-0.14 * r_mult, 0.0, 0.0)],
		[t3, Vector3((-0.20 if not is_downstairs else 0.08) * r_mult, 0.0, 0.0)],
		[t4, Vector3((-0.24 if not is_downstairs else 0.14) * r_mult, 0.0, 0.0)],
		[t5, Vector3(0.02 * r_mult, 0.0, 0.0)],
		[t6, Vector3(0.0, 0.0, 0.0)],
		[t7, Vector3(0.14 * r_mult, 0.0, 0.0)],
		[t8, Vector3((0.32 if not is_tired else 0.18) * r_mult, 0.0, 0.0)],
	])

	# 5. ARMS: Natural counter-swing with elbow lag (or protective rib-brace on injured_walk!)
	var stair_arm_bias := -0.32 if is_upstairs else (-0.18 if is_downstairs else 0.0)
	var arm_z_l := -(ARM_RELAX_Z - (0.07 if is_sad else 0.0))
	var arm_z_r := (ARM_RELAX_Z - (0.07 if is_sad else 0.0))

	_add_rot_track(a, sp, "UpperArmL", [
		[t0, Vector3(arm_amp + stair_arm_bias + droop, 0.0, arm_z_l)],
		[t2, Vector3(stair_arm_bias + droop, 0.0, arm_z_l)],
		[t4, Vector3(-arm_amp + stair_arm_bias + droop, 0.0, arm_z_l)],
		[t6, Vector3(stair_arm_bias + droop, 0.0, arm_z_l)],
		[t8, Vector3(arm_amp + stair_arm_bias + droop, 0.0, arm_z_l)],
	])
	# Forearm lags slightly behind upper-arm swing for loose organic feel
	_add_rot_track(a, sp, "LowerArmL", [
		[t0, Vector3(elbow_flex * 0.72, 0.0, 0.0)],
		[t2, Vector3(elbow_flex * 0.92, 0.0, 0.0)],
		[t4, Vector3(elbow_flex * 1.25, 0.0, 0.0)],
		[t6, Vector3(elbow_flex * 0.82, 0.0, 0.0)],
		[t8, Vector3(elbow_flex * 0.72, 0.0, 0.0)],
	])

	if is_injured:
		# Protective right-arm posture cradling injured ribs/torso while limping
		_add_rot_track(a, sp, "UpperArmR", [
			[t0, Vector3(-0.48, -0.32, 0.22)],
			[t4, Vector3(-0.56, -0.36, 0.20)],
			[t8, Vector3(-0.48, -0.32, 0.22)],
		])
		_add_rot_track(a, sp, "LowerArmR", [
			[t0, Vector3(-1.14, 0.0, 0.0)],
			[t4, Vector3(-1.24, 0.0, 0.0)],
			[t8, Vector3(-1.14, 0.0, 0.0)],
		])
	else:
		_add_rot_track(a, sp, "UpperArmR", [
			[t0, Vector3(-arm_amp + stair_arm_bias + droop, 0.0, arm_z_r)],
			[t2, Vector3(stair_arm_bias + droop, 0.0, arm_z_r)],
			[t4, Vector3(arm_amp + stair_arm_bias + droop, 0.0, arm_z_r)],
			[t6, Vector3(stair_arm_bias + droop, 0.0, arm_z_r)],
			[t8, Vector3(-arm_amp + stair_arm_bias + droop, 0.0, arm_z_r)],
		])
		_add_rot_track(a, sp, "LowerArmR", [
			[t0, Vector3(elbow_flex * 1.25, 0.0, 0.0)],
			[t2, Vector3(elbow_flex * 0.82, 0.0, 0.0)],
			[t4, Vector3(elbow_flex * 0.72, 0.0, 0.0)],
			[t6, Vector3(elbow_flex * 0.92, 0.0, 0.0)],
			[t8, Vector3(elbow_flex * 1.25, 0.0, 0.0)],
		])

	# Synchronized heel-strike footstep events aligned with loading impact
	_add_footstep_events(a, recv_path, [[t0 + dur * 0.04, "L"], [t4 + dur * 0.04, "R"]])
	return a


static func _make_turn(sp: String, hips_rest: Vector3) -> Animation:
	# Weight-shift 180-deg reversal pivot: hips dip onto pivot foot, torso/head lead, trailing foot steps through!
	var a := Animation.new()
	a.length = 0.34
	a.loop_mode = Animation.LOOP_NONE
	_add_pos_track(a, sp, "Hips", [
		[0.0, hips_rest],
		[0.10, hips_rest + Vector3(0.018, -0.032, 0.0)],
		[0.24, hips_rest + Vector3(-0.012, -0.016, 0.0)],
		[0.34, hips_rest],
	])
	_add_rot_track(a, sp, "Hips", [
		[0.0, Vector3(0.04, 0.0, 0.0)],
		[0.14, Vector3(0.08, 0.14, 0.035)],
		[0.34, Vector3(0.03, 0.0, 0.0)],
	])
	_add_rot_track(a, sp, "Spine", [
		[0.0, Vector3(0.05, 0.18, 0.0)],
		[0.16, Vector3(0.09, 0.30, 0.03)],
		[0.34, Vector3(0.03, 0.0, 0.0)],
	])
	_add_rot_track(a, sp, "Chest", [
		[0.0, Vector3(0.04, 0.22, 0.0)],
		[0.15, Vector3(0.06, 0.36, 0.02)],
		[0.34, Vector3(0.02, 0.0, 0.0)],
	])
	_add_rot_track(a, sp, "Head", [
		[0.0, Vector3(0.02, 0.34, 0.0)],
		[0.18, Vector3(0.04, 0.24, 0.0)],
		[0.34, Vector3(0.0, 0.0, 0.0)],
	])
	# Pivot leg cushions while trailing leg lifts & plants cleanly (no foot skating!)
	_add_rot_track(a, sp, "ThighL", [[0.0, Vector3(-0.08, 0.0, 0.0)], [0.14, Vector3(-0.20, 0.0, 0.0)], [0.34, Vector3(-0.05, 0.0, 0.0)]])
	_add_rot_track(a, sp, "ShinL", [[0.0, Vector3(0.16, 0.0, 0.0)], [0.14, Vector3(0.36, 0.0, 0.0)], [0.34, Vector3(0.10, 0.0, 0.0)]])
	_add_rot_track(a, sp, "FootL", [[0.0, Vector3(-0.06, 0.0, 0.0)], [0.14, Vector3(-0.14, 0.0, 0.0)], [0.34, Vector3(0.0, 0.0, 0.0)]])
	_add_rot_track(a, sp, "ThighR", [[0.0, Vector3(0.06, 0.0, 0.0)], [0.16, Vector3(-0.34, 0.0, 0.0)], [0.34, Vector3(-0.04, 0.0, 0.0)]])
	_add_rot_track(a, sp, "ShinR", [[0.0, Vector3(0.14, 0.0, 0.0)], [0.16, Vector3(0.62, 0.0, 0.0)], [0.34, Vector3(0.10, 0.0, 0.0)]])
	_add_rot_track(a, sp, "FootR", [[0.0, Vector3(0.10, 0.0, 0.0)], [0.16, Vector3(-0.16, 0.0, 0.0)], [0.34, Vector3(0.0, 0.0, 0.0)]])
	_add_rot_track(a, sp, "UpperArmL", [[0.0, Vector3(0.14, 0.0, -ARM_RELAX_Z)], [0.16, Vector3(-0.12, 0.0, -ARM_RELAX_Z - 0.06)], [0.34, Vector3(0.04, 0.0, -ARM_RELAX_Z)]])
	_add_rot_track(a, sp, "UpperArmR", [[0.0, Vector3(-0.14, 0.0, ARM_RELAX_Z)], [0.16, Vector3(0.14, 0.0, ARM_RELAX_Z + 0.06)], [0.34, Vector3(0.04, 0.0, ARM_RELAX_Z)]])
	_add_rot_track(a, sp, "LowerArmL", [[0.0, Vector3(-0.30, 0.0, 0.0)], [0.34, Vector3(-0.20, 0.0, 0.0)]])
	_add_rot_track(a, sp, "LowerArmR", [[0.0, Vector3(-0.30, 0.0, 0.0)], [0.34, Vector3(-0.20, 0.0, 0.0)]])
	return a


static func _make_sit_transition(sp: String, hips_rest: Vector3, sitting_down: bool) -> Animation:
	var a := Animation.new()
	a.length = 0.55
	a.loop_mode = Animation.LOOP_NONE
	var seated_hips := hips_rest + Vector3(0.0, -0.34, -0.06)
	var mid_hips := hips_rest.lerp(seated_hips, 0.48) + Vector3(0.0, -0.02, 0.02)
	var p0 := hips_rest if sitting_down else seated_hips
	var p2 := seated_hips if sitting_down else hips_rest
	var th0 := Vector3.ZERO if sitting_down else Vector3(-1.42, 0.0, 0.0)
	var th2 := Vector3(-1.42, 0.0, 0.0) if sitting_down else Vector3.ZERO
	var sh0 := Vector3.ZERO if sitting_down else Vector3(1.42, 0.0, 0.0)
	var sh2 := Vector3(1.42, 0.0, 0.0) if sitting_down else Vector3.ZERO

	_add_pos_track(a, sp, "Hips", [[0.0, p0], [0.27, mid_hips], [0.55, p2]])
	_add_rot_track(a, sp, "Hips", [[0.0, Vector3.ZERO if sitting_down else Vector3(0.06, 0.0, 0.0)], [0.55, Vector3(0.06, 0.0, 0.0) if sitting_down else Vector3.ZERO]])
	_add_rot_track(a, sp, "Spine", [[0.0, Vector3(0.14, 0.0, 0.0)], [0.28, Vector3(0.28, 0.0, 0.0)], [0.55, Vector3(0.08 if sitting_down else 0.03, 0.0, 0.0)]])
	_add_rot_track(a, sp, "Chest", [[0.0, Vector3(0.06, 0.0, 0.0)], [0.28, Vector3(0.14, 0.0, 0.0)], [0.55, Vector3(0.05 if sitting_down else 0.02, 0.0, 0.0)]])
	_add_rot_track(a, sp, "Head", [[0.0, Vector3(0.04, 0.0, 0.0)], [0.28, Vector3(-0.08, 0.0, 0.0)], [0.55, Vector3(0.05, 0.0, 0.0)]])
	_add_rot_track(a, sp, "ThighL", [[0.0, th0], [0.27, th0.lerp(th2, 0.55)], [0.55, th2]])
	_add_rot_track(a, sp, "ShinL", [[0.0, sh0], [0.27, sh0.lerp(sh2, 0.55)], [0.55, sh2]])
	_add_rot_track(a, sp, "FootL", [[0.0, Vector3.ZERO], [0.55, Vector3.ZERO]])
	_add_rot_track(a, sp, "ThighR", [[0.0, th0], [0.27, th0.lerp(th2, 0.55)], [0.55, th2]])
	_add_rot_track(a, sp, "ShinR", [[0.0, sh0], [0.27, sh0.lerp(sh2, 0.55)], [0.55, sh2]])
	_add_rot_track(a, sp, "FootR", [[0.0, Vector3.ZERO], [0.55, Vector3.ZERO]])
	_add_rot_track(a, sp, "UpperArmL", [[0.0, Vector3(-0.15, 0.0, -ARM_RELAX_Z)], [0.28, Vector3(-0.42, 0.0, -ARM_RELAX_Z)], [0.55, Vector3(-0.36 if sitting_down else 0.05, 0.0, -ARM_RELAX_Z)]])
	_add_rot_track(a, sp, "UpperArmR", [[0.0, Vector3(-0.15, 0.0, ARM_RELAX_Z)], [0.28, Vector3(-0.42, 0.0, ARM_RELAX_Z)], [0.55, Vector3(-0.36 if sitting_down else 0.05, 0.0, ARM_RELAX_Z)]])
	return a


static func _make_seated_idle(sp: String, hips_rest: Vector3) -> Animation:
	var a := Animation.new()
	a.length = 3.2
	a.loop_mode = Animation.LOOP_LINEAR
	var q1 := 0.8
	var q2 := 1.6
	var q3 := 2.4
	var seated_hips := hips_rest + Vector3(0.0, -0.34, -0.06)
	_add_pos_track(a, sp, "Hips", [[0.0, seated_hips], [q2, seated_hips + Vector3(0.0, -0.006, 0.0)], [3.2, seated_hips]])
	_add_rot_track(a, sp, "Hips", [[0.0, Vector3(0.06, 0.0, 0.0)], [3.2, Vector3(0.06, 0.0, 0.0)]])
	_add_rot_track(a, sp, "Spine", [[0.0, Vector3(0.08, 0.0, 0.0)], [q1, Vector3(0.06, 0.0, 0.0)], [q2, Vector3(0.13, 0.0, 0.0)], [q3, Vector3(0.07, 0.0, 0.0)], [3.2, Vector3(0.08, 0.0, 0.0)]])
	_add_rot_track(a, sp, "Chest", [[0.0, Vector3(0.04, 0.0, 0.0)], [q1, Vector3(0.01, 0.0, 0.0)], [q2, Vector3(0.07, 0.0, 0.0)], [q3, Vector3(0.02, 0.0, 0.0)], [3.2, Vector3(0.04, 0.0, 0.0)]])
	_add_rot_track(a, sp, "Head", [[0.0, Vector3(0.06, -0.10, 0.0)], [q1, Vector3(0.04, 0.0, 0.01)], [q2, Vector3(0.09, 0.10, 0.0)], [q3, Vector3(0.05, 0.0, -0.01)], [3.2, Vector3(0.06, -0.10, 0.0)]])
	_add_rot_track(a, sp, "ThighL", [[0.0, Vector3(-1.42, 0.0, 0.0)], [3.2, Vector3(-1.42, 0.0, 0.0)]])
	_add_rot_track(a, sp, "ShinL", [[0.0, Vector3(1.42, 0.0, 0.0)], [3.2, Vector3(1.42, 0.0, 0.0)]])
	_add_rot_track(a, sp, "FootL", [[0.0, Vector3.ZERO], [3.2, Vector3.ZERO]])
	_add_rot_track(a, sp, "ThighR", [[0.0, Vector3(-1.42, 0.0, 0.0)], [3.2, Vector3(-1.42, 0.0, 0.0)]])
	_add_rot_track(a, sp, "ShinR", [[0.0, Vector3(1.42, 0.0, 0.0)], [3.2, Vector3(1.42, 0.0, 0.0)]])
	_add_rot_track(a, sp, "FootR", [[0.0, Vector3.ZERO], [3.2, Vector3.ZERO]])
	_add_rot_track(a, sp, "UpperArmL", [[0.0, Vector3(-0.36, 0.0, -ARM_RELAX_Z)], [q2, Vector3(-0.32, 0.0, -ARM_RELAX_Z - 0.02)], [3.2, Vector3(-0.36, 0.0, -ARM_RELAX_Z)]])
	_add_rot_track(a, sp, "LowerArmL", [[0.0, Vector3(-0.52, 0.0, 0.0)], [3.2, Vector3(-0.52, 0.0, 0.0)]])
	_add_rot_track(a, sp, "UpperArmR", [[0.0, Vector3(-0.36, 0.0, ARM_RELAX_Z)], [q2, Vector3(-0.32, 0.0, ARM_RELAX_Z + 0.02)], [3.2, Vector3(-0.36, 0.0, ARM_RELAX_Z)]])
	_add_rot_track(a, sp, "LowerArmR", [[0.0, Vector3(-0.52, 0.0, 0.0)], [3.2, Vector3(-0.52, 0.0, 0.0)]])
	return a


static func _make_sleep_transition(sp: String, hips_rest: Vector3, lying_down: bool) -> Animation:
	var a := Animation.new()
	a.length = 0.65
	a.loop_mode = Animation.LOOP_NONE
	var supine_hips := Vector3(0.0, 0.14, 0.0)
	var p0 := hips_rest if lying_down else supine_hips
	var p1 := supine_hips if lying_down else hips_rest
	var p_mid := p0.lerp(p1, 0.5) + Vector3(0.0, 0.04, 0.0)
	var r0 := Vector3.ZERO if lying_down else Vector3(-PI * 0.5, 0.0, 0.0)
	var r1 := Vector3(-PI * 0.5, 0.0, 0.0) if lying_down else Vector3.ZERO

	_add_pos_track(a, sp, "Hips", [[0.0, p0], [0.32, p_mid], [0.65, p1]])
	_add_rot_track(a, sp, "Hips", [[0.0, r0], [0.32, r0.lerp(r1, 0.52)], [0.65, r1]])
	_add_rot_track(a, sp, "Spine", [[0.0, Vector3(0.10, 0.0, 0.0)], [0.32, Vector3(0.22, 0.0, 0.0)], [0.65, Vector3(0.03, 0.0, 0.0)]])
	_add_rot_track(a, sp, "ThighL", [[0.0, Vector3.ZERO], [0.65, Vector3(-0.14 if lying_down else 0.0, 0.0, 0.0)]])
	_add_rot_track(a, sp, "ShinL", [[0.0, Vector3.ZERO], [0.65, Vector3(0.22 if lying_down else 0.0, 0.0, 0.0)]])
	_add_rot_track(a, sp, "FootL", [[0.0, Vector3.ZERO], [0.65, Vector3(0.24 if lying_down else 0.0, 0.0, 0.0)]])
	_add_rot_track(a, sp, "FootR", [[0.0, Vector3.ZERO], [0.65, Vector3(0.22 if lying_down else 0.0, 0.0, 0.0)]])
	return a


static func _make_sleep(sp: String, _hips_rest: Vector3) -> Animation:
	var a := Animation.new()
	a.length = 3.6
	a.loop_mode = Animation.LOOP_LINEAR
	var supine_hips := Vector3(0.0, 0.14, 0.0)
	_add_pos_track(a, sp, "Hips", [[0.0, supine_hips], [3.6, supine_hips]])
	_add_rot_track(a, sp, "Hips", [[0.0, Vector3(-PI * 0.5, 0.0, 0.0)], [3.6, Vector3(-PI * 0.5, 0.0, 0.0)]])
	_add_rot_track(a, sp, "Spine", [[0.0, Vector3(0.02, 0.0, 0.0)], [1.8, Vector3(0.065, 0.0, 0.0)], [3.6, Vector3(0.02, 0.0, 0.0)]])
	_add_rot_track(a, sp, "Chest", [[0.0, Vector3(0.02, 0.0, 0.0)], [1.8, Vector3(0.10, 0.0, 0.0)], [3.6, Vector3(0.02, 0.0, 0.0)]])
	_add_rot_track(a, sp, "Head", [[0.0, Vector3(0.10, 0.18, 0.0)], [1.8, Vector3(0.08, 0.21, 0.0)], [3.6, Vector3(0.10, 0.18, 0.0)]])
	_add_rot_track(a, sp, "UpperArmL", [[0.0, Vector3(-0.18, 0.0, -ARM_RELAX_Z)], [3.6, Vector3(-0.18, 0.0, -ARM_RELAX_Z)]])
	_add_rot_track(a, sp, "UpperArmR", [[0.0, Vector3(-0.18, 0.0, ARM_RELAX_Z)], [3.6, Vector3(-0.18, 0.0, ARM_RELAX_Z)]])
	_add_rot_track(a, sp, "LowerArmL", [[0.0, Vector3(-0.35, 0.0, 0.0)], [3.6, Vector3(-0.35, 0.0, 0.0)]])
	_add_rot_track(a, sp, "LowerArmR", [[0.0, Vector3(-0.35, 0.0, 0.0)], [3.6, Vector3(-0.35, 0.0, 0.0)]])
	_add_rot_track(a, sp, "ThighL", [[0.0, Vector3(-0.14, 0.0, 0.0)], [3.6, Vector3(-0.14, 0.0, 0.0)]])
	_add_rot_track(a, sp, "ShinL", [[0.0, Vector3(0.22, 0.0, 0.0)], [3.6, Vector3(0.22, 0.0, 0.0)]])
	_add_rot_track(a, sp, "FootL", [[0.0, Vector3(0.24, 0.0, 0.0)], [3.6, Vector3(0.24, 0.0, 0.0)]])
	_add_rot_track(a, sp, "ThighR", [[0.0, Vector3(-0.08, 0.0, 0.0)], [3.6, Vector3(-0.08, 0.0, 0.0)]])
	_add_rot_track(a, sp, "ShinR", [[0.0, Vector3(0.14, 0.0, 0.0)], [3.6, Vector3(0.14, 0.0, 0.0)]])
	_add_rot_track(a, sp, "FootR", [[0.0, Vector3(0.22, 0.0, 0.0)], [3.6, Vector3(0.22, 0.0, 0.0)]])
	return a


static func _make_hand_work(sp: String, hips_rest: Vector3, dur: float, arm_pitch: float, elbow_pitch: float, lean: float, head_tilt_back: bool = false) -> Animation:
	var a := Animation.new()
	a.length = dur
	a.loop_mode = Animation.LOOP_LINEAR
	var h := dur * 0.5
	_add_pos_track(a, sp, "Hips", [[0.0, hips_rest], [h, hips_rest - Vector3(0.0, 0.008, 0.0)], [dur, hips_rest]])
	_add_rot_track(a, sp, "Hips", [[0.0, Vector3.ZERO], [dur, Vector3.ZERO]])
	_add_rot_track(a, sp, "Spine", [[0.0, Vector3(lean, 0.0, 0.0)], [h, Vector3(lean + 0.045, 0.0, 0.0)], [dur, Vector3(lean, 0.0, 0.0)]])
	_add_rot_track(a, sp, "Chest", [[0.0, Vector3(lean * 0.4, 0.0, 0.0)], [h, Vector3(lean * 0.4 + 0.025, 0.02, 0.0)], [dur, Vector3(lean * 0.4, 0.0, 0.0)]])
	_add_rot_track(a, sp, "Head", [[0.0, Vector3(0.12, 0.0, 0.0)], [h, Vector3(-0.10 if head_tilt_back else 0.08, 0.0, 0.0)], [dur, Vector3(0.12, 0.0, 0.0)]])
	_add_rot_track(a, sp, "UpperArmR", [[0.0, Vector3(arm_pitch, 0.0, ARM_RELAX_Z * 0.65)], [h, Vector3(arm_pitch - 0.24, 0.0, ARM_RELAX_Z * 0.55)], [dur, Vector3(arm_pitch, 0.0, ARM_RELAX_Z * 0.65)]])
	_add_rot_track(a, sp, "LowerArmR", [[0.0, Vector3(elbow_pitch, 0.0, 0.0)], [h, Vector3(elbow_pitch - 0.32, 0.0, 0.0)], [dur, Vector3(elbow_pitch, 0.0, 0.0)]])
	_add_rot_track(a, sp, "UpperArmL", [[0.0, Vector3(-0.26, 0.0, -ARM_RELAX_Z)], [dur, Vector3(-0.26, 0.0, -ARM_RELAX_Z)]])
	_add_rot_track(a, sp, "LowerArmL", [[0.0, Vector3(-0.36, 0.0, 0.0)], [dur, Vector3(-0.36, 0.0, 0.0)]])
	_set_standing_legs(a, sp, dur, 0.035)
	return a


static func _make_two_hand_work(sp: String, hips_rest: Vector3, dur: float, arm_pitch: float, elbow_pitch: float, lean: float, stroke: float) -> Animation:
	var a := Animation.new()
	a.length = dur
	a.loop_mode = Animation.LOOP_LINEAR
	var h := dur * 0.5
	_add_pos_track(a, sp, "Hips", [[0.0, hips_rest], [h, hips_rest - Vector3(0.0, 0.014, 0.0)], [dur, hips_rest]])
	_add_rot_track(a, sp, "Hips", [[0.0, Vector3.ZERO], [h, Vector3(0.02, 0.03, 0.0)], [dur, Vector3.ZERO]])
	_add_rot_track(a, sp, "Spine", [[0.0, Vector3(lean, -0.045, 0.0)], [h, Vector3(lean + 0.06, 0.045, 0.0)], [dur, Vector3(lean, -0.045, 0.0)]])
	_add_rot_track(a, sp, "Chest", [[0.0, Vector3(lean * 0.45, -0.05, 0.0)], [h, Vector3(lean * 0.45 + 0.03, 0.05, 0.0)], [dur, Vector3(lean * 0.45, -0.05, 0.0)]])
	_add_rot_track(a, sp, "Head", [[0.0, Vector3(0.20, -0.03, 0.0)], [h, Vector3(0.24, 0.03, 0.0)], [dur, Vector3(0.20, -0.03, 0.0)]])
	_add_rot_track(a, sp, "UpperArmL", [[0.0, Vector3(arm_pitch, 0.0, -ARM_RELAX_Z * 0.6)], [h, Vector3(arm_pitch - stroke, 0.0, -ARM_RELAX_Z * 0.55)], [dur, Vector3(arm_pitch, 0.0, -ARM_RELAX_Z * 0.6)]])
	_add_rot_track(a, sp, "LowerArmL", [[0.0, Vector3(elbow_pitch, 0.0, 0.0)], [h, Vector3(elbow_pitch - stroke, 0.0, 0.0)], [dur, Vector3(elbow_pitch, 0.0, 0.0)]])
	_add_rot_track(a, sp, "UpperArmR", [[0.0, Vector3(arm_pitch - stroke, 0.0, ARM_RELAX_Z * 0.6)], [h, Vector3(arm_pitch + stroke * 0.4, 0.0, ARM_RELAX_Z * 0.55)], [dur, Vector3(arm_pitch - stroke, 0.0, ARM_RELAX_Z * 0.6)]])
	_add_rot_track(a, sp, "LowerArmR", [[0.0, Vector3(elbow_pitch - stroke, 0.0, 0.0)], [h, Vector3(elbow_pitch, 0.0, 0.0)], [dur, Vector3(elbow_pitch - stroke, 0.0, 0.0)]])
	_set_standing_legs(a, sp, dur, 0.055)
	return a


static func _make_repair_work(sp: String, hips_rest: Vector3) -> Animation:
	var a := Animation.new()
	a.length = 0.92
	a.loop_mode = Animation.LOOP_LINEAR
	var h := 0.46
	var braced := hips_rest - Vector3(0.0, 0.08, 0.0)
	_add_pos_track(a, sp, "Hips", [[0.0, braced], [h, braced - Vector3(0.0, 0.028, 0.0)], [0.92, braced]])
	_add_rot_track(a, sp, "Hips", [[0.0, Vector3(0.10, -0.08, 0.0)], [h, Vector3(0.14, 0.08, 0.0)], [0.92, Vector3(0.10, -0.08, 0.0)]])
	_add_rot_track(a, sp, "Spine", [[0.0, Vector3(0.28, -0.08, 0.0)], [h, Vector3(0.35, 0.08, 0.0)], [0.92, Vector3(0.28, -0.08, 0.0)]])
	_add_rot_track(a, sp, "Chest", [[0.0, Vector3(0.12, -0.08, 0.0)], [h, Vector3(0.18, 0.08, 0.0)], [0.92, Vector3(0.12, -0.08, 0.0)]])
	_add_rot_track(a, sp, "Head", [[0.0, Vector3(0.16, 0.02, 0.0)], [h, Vector3(0.22, -0.02, 0.0)], [0.92, Vector3(0.16, 0.02, 0.0)]])
	_add_rot_track(a, sp, "UpperArmR", [[0.0, Vector3(-0.72, 0.0, ARM_RELAX_Z * 0.55)], [h, Vector3(-1.05, 0.0, ARM_RELAX_Z * 0.45)], [0.92, Vector3(-0.72, 0.0, ARM_RELAX_Z * 0.55)]])
	_add_rot_track(a, sp, "LowerArmR", [[0.0, Vector3(-0.52, 0.0, 0.0)], [h, Vector3(-0.92, 0.0, 0.0)], [0.92, Vector3(-0.52, 0.0, 0.0)]])
	_add_rot_track(a, sp, "UpperArmL", [[0.0, Vector3(-0.58, 0.0, -ARM_RELAX_Z * 0.65)], [h, Vector3(-0.68, 0.0, -ARM_RELAX_Z * 0.65)], [0.92, Vector3(-0.58, 0.0, -ARM_RELAX_Z * 0.65)]])
	_add_rot_track(a, sp, "LowerArmL", [[0.0, Vector3(-0.46, 0.0, 0.0)], [0.92, Vector3(-0.46, 0.0, 0.0)]])
	_set_standing_legs(a, sp, 0.92, 0.22)
	return a


static func _make_radio_work(sp: String, hips_rest: Vector3) -> Animation:
	var a := Animation.new()
	a.length = 1.60
	a.loop_mode = Animation.LOOP_LINEAR
	var h := 0.80
	_add_pos_track(a, sp, "Hips", [[0.0, hips_rest], [h, hips_rest - Vector3(0.0, 0.008, 0.0)], [1.60, hips_rest]])
	_add_rot_track(a, sp, "Hips", [[0.0, Vector3.ZERO], [1.60, Vector3.ZERO]])
	_add_rot_track(a, sp, "Spine", [[0.0, Vector3(0.10, 0.0, 0.0)], [h, Vector3(0.14, 0.0, 0.0)], [1.60, Vector3(0.10, 0.0, 0.0)]])
	_add_rot_track(a, sp, "Chest", [[0.0, Vector3(0.05, 0.0, 0.0)], [h, Vector3(0.08, 0.02, 0.0)], [1.60, Vector3(0.05, 0.0, 0.0)]])
	_add_rot_track(a, sp, "Head", [[0.0, Vector3(0.10, -0.06, -0.10)], [h, Vector3(0.06, 0.04, -0.14)], [1.60, Vector3(0.10, -0.06, -0.10)]])
	_add_rot_track(a, sp, "UpperArmR", [[0.0, Vector3(-0.76, 0.0, ARM_RELAX_Z * 0.55)], [h, Vector3(-0.88, 0.0, ARM_RELAX_Z * 0.50)], [1.60, Vector3(-0.76, 0.0, ARM_RELAX_Z * 0.55)]])
	_add_rot_track(a, sp, "LowerArmR", [[0.0, Vector3(-0.62, 0.0, 0.0)], [h, Vector3(-0.78, 0.0, 0.0)], [1.60, Vector3(-0.62, 0.0, 0.0)]])
	_add_rot_track(a, sp, "UpperArmL", [[0.0, Vector3(-0.98, 0.0, -ARM_RELAX_Z * 0.50)], [1.60, Vector3(-0.98, 0.0, -ARM_RELAX_Z * 0.50)]])
	_add_rot_track(a, sp, "LowerArmL", [[0.0, Vector3(-1.12, 0.0, 0.0)], [1.60, Vector3(-1.12, 0.0, 0.0)]])
	_set_standing_legs(a, sp, 1.60, 0.04)
	return a


static func _make_storage_reach(sp: String, hips_rest: Vector3) -> Animation:
	var a := Animation.new()
	a.length = 1.40
	a.loop_mode = Animation.LOOP_LINEAR
	var h := 0.70
	_add_pos_track(a, sp, "Hips", [[0.0, hips_rest], [h, hips_rest - Vector3(0.0, 0.032, 0.0)], [1.40, hips_rest]])
	_add_rot_track(a, sp, "Spine", [[0.0, Vector3(0.14, -0.06, 0.0)], [h, Vector3(0.22, 0.08, 0.0)], [1.40, Vector3(0.14, -0.06, 0.0)]])
	_add_rot_track(a, sp, "Chest", [[0.0, Vector3(0.06, -0.05, 0.0)], [h, Vector3(0.10, 0.06, 0.0)], [1.40, Vector3(0.06, -0.05, 0.0)]])
	_add_rot_track(a, sp, "Head", [[0.0, Vector3(0.10, -0.10, 0.0)], [h, Vector3(0.18, 0.10, 0.0)], [1.40, Vector3(0.10, -0.10, 0.0)]])
	_add_rot_track(a, sp, "UpperArmL", [[0.0, Vector3(-0.92, 0.0, -ARM_RELAX_Z * 0.6)], [h, Vector3(-0.48, 0.0, -ARM_RELAX_Z * 0.6)], [1.40, Vector3(-0.92, 0.0, -ARM_RELAX_Z * 0.6)]])
	_add_rot_track(a, sp, "LowerArmL", [[0.0, Vector3(-0.34, 0.0, 0.0)], [h, Vector3(-0.66, 0.0, 0.0)], [1.40, Vector3(-0.34, 0.0, 0.0)]])
	_add_rot_track(a, sp, "UpperArmR", [[0.0, Vector3(-0.48, 0.0, ARM_RELAX_Z * 0.6)], [h, Vector3(-0.96, 0.0, ARM_RELAX_Z * 0.6)], [1.40, Vector3(-0.48, 0.0, ARM_RELAX_Z * 0.6)]])
	_add_rot_track(a, sp, "LowerArmR", [[0.0, Vector3(-0.64, 0.0, 0.0)], [h, Vector3(-0.30, 0.0, 0.0)], [1.40, Vector3(-0.64, 0.0, 0.0)]])
	_set_standing_legs(a, sp, 1.40, 0.08)
	return a


static func _make_medical_treat(sp: String, hips_rest: Vector3) -> Animation:
	var a := Animation.new()
	a.length = 1.50
	a.loop_mode = Animation.LOOP_LINEAR
	var h := 0.75
	_add_pos_track(a, sp, "Hips", [[0.0, hips_rest], [h, hips_rest - Vector3(0.0, 0.010, 0.0)], [1.50, hips_rest]])
	_add_rot_track(a, sp, "Spine", [[0.0, Vector3(0.12, 0.0, 0.0)], [h, Vector3(0.16, 0.0, 0.0)], [1.50, Vector3(0.12, 0.0, 0.0)]])
	_add_rot_track(a, sp, "Chest", [[0.0, Vector3(0.06, 0.0, 0.0)], [h, Vector3(0.09, 0.02, 0.0)], [1.50, Vector3(0.06, 0.0, 0.0)]])
	_add_rot_track(a, sp, "Head", [[0.0, Vector3(0.32, -0.06, 0.0)], [h, Vector3(0.36, 0.04, 0.0)], [1.50, Vector3(0.32, -0.06, 0.0)]])
	_add_rot_track(a, sp, "UpperArmL", [[0.0, Vector3(-0.58, 0.22, -ARM_RELAX_Z * 0.5)], [1.50, Vector3(-0.58, 0.22, -ARM_RELAX_Z * 0.5)]])
	_add_rot_track(a, sp, "LowerArmL", [[0.0, Vector3(-0.88, 0.0, 0.0)], [1.50, Vector3(-0.88, 0.0, 0.0)]])
	_add_rot_track(a, sp, "UpperArmR", [[0.0, Vector3(-0.64, -0.20, ARM_RELAX_Z * 0.5)], [h, Vector3(-0.78, -0.32, ARM_RELAX_Z * 0.45)], [1.50, Vector3(-0.64, -0.20, ARM_RELAX_Z * 0.5)]])
	_add_rot_track(a, sp, "LowerArmR", [[0.0, Vector3(-0.72, 0.0, 0.0)], [h, Vector3(-1.02, 0.0, 0.0)], [1.50, Vector3(-0.72, 0.0, 0.0)]])
	_set_standing_legs(a, sp, 1.50, 0.05)
	return a


static func _make_refuel_work(sp: String, hips_rest: Vector3) -> Animation:
	var a := Animation.new()
	a.length = 1.65
	a.loop_mode = Animation.LOOP_LINEAR
	var h := 0.825
	var low := hips_rest - Vector3(0.0, 0.06, 0.0)
	_add_pos_track(a, sp, "Hips", [[0.0, low], [h, low - Vector3(0.0, 0.022, 0.0)], [1.65, low]])
	_add_rot_track(a, sp, "Spine", [[0.0, Vector3(0.22, 0.0, 0.0)], [h, Vector3(0.30, 0.0, 0.0)], [1.65, Vector3(0.22, 0.0, 0.0)]])
	_add_rot_track(a, sp, "Chest", [[0.0, Vector3(0.10, 0.0, 0.0)], [h, Vector3(0.15, 0.0, 0.0)], [1.65, Vector3(0.10, 0.0, 0.0)]])
	_add_rot_track(a, sp, "Head", [[0.0, Vector3(0.24, 0.0, 0.0)], [h, Vector3(0.28, 0.0, 0.0)], [1.65, Vector3(0.24, 0.0, 0.0)]])
	_add_rot_track(a, sp, "UpperArmL", [[0.0, Vector3(-0.62, 0.0, -ARM_RELAX_Z * 0.5)], [h, Vector3(-0.84, 0.0, -ARM_RELAX_Z * 0.45)], [1.65, Vector3(-0.62, 0.0, -ARM_RELAX_Z * 0.5)]])
	_add_rot_track(a, sp, "LowerArmL", [[0.0, Vector3(-0.56, 0.0, 0.0)], [h, Vector3(-0.74, 0.0, 0.0)], [1.65, Vector3(-0.56, 0.0, 0.0)]])
	_add_rot_track(a, sp, "UpperArmR", [[0.0, Vector3(-0.78, 0.0, ARM_RELAX_Z * 0.5)], [h, Vector3(-0.98, 0.0, ARM_RELAX_Z * 0.45)], [1.65, Vector3(-0.78, 0.0, ARM_RELAX_Z * 0.5)]])
	_add_rot_track(a, sp, "LowerArmR", [[0.0, Vector3(-0.48, 0.0, 0.0)], [h, Vector3(-0.64, 0.0, 0.0)], [1.65, Vector3(-0.48, 0.0, 0.0)]])
	_set_standing_legs(a, sp, 1.65, 0.16)
	return a


static func _make_electrical_work(sp: String, hips_rest: Vector3) -> Animation:
	var a := Animation.new()
	a.length = 1.35
	a.loop_mode = Animation.LOOP_LINEAR
	var h := 0.675
	_add_pos_track(a, sp, "Hips", [[0.0, hips_rest], [h, hips_rest - Vector3(0.0, 0.008, 0.0)], [1.35, hips_rest]])
	_add_rot_track(a, sp, "Spine", [[0.0, Vector3(0.06, 0.0, 0.0)], [h, Vector3(0.09, 0.03, 0.0)], [1.35, Vector3(0.06, 0.0, 0.0)]])
	_add_rot_track(a, sp, "Chest", [[0.0, Vector3(0.03, 0.0, 0.0)], [h, Vector3(0.05, 0.03, 0.0)], [1.35, Vector3(0.03, 0.0, 0.0)]])
	_add_rot_track(a, sp, "Head", [[0.0, Vector3(-0.04, -0.06, 0.0)], [h, Vector3(0.06, 0.08, 0.0)], [1.35, Vector3(-0.04, -0.06, 0.0)]])
	_add_rot_track(a, sp, "UpperArmR", [[0.0, Vector3(-0.94, 0.0, ARM_RELAX_Z * 0.55)], [h, Vector3(-1.12, 0.0, ARM_RELAX_Z * 0.50)], [1.35, Vector3(-0.94, 0.0, ARM_RELAX_Z * 0.55)]])
	_add_rot_track(a, sp, "LowerArmR", [[0.0, Vector3(-0.58, 0.0, 0.0)], [h, Vector3(-0.42, 0.0, 0.0)], [1.35, Vector3(-0.58, 0.0, 0.0)]])
	_add_rot_track(a, sp, "UpperArmL", [[0.0, Vector3(-0.48, 0.0, -ARM_RELAX_Z * 0.7)], [1.35, Vector3(-0.48, 0.0, -ARM_RELAX_Z * 0.7)]])
	_add_rot_track(a, sp, "LowerArmL", [[0.0, Vector3(-0.62, 0.0, 0.0)], [1.35, Vector3(-0.62, 0.0, 0.0)]])
	_set_standing_legs(a, sp, 1.35, 0.03)
	return a


static func _make_loco_operate(sp: String, hips_rest: Vector3) -> Animation:
	var a := Animation.new()
	a.length = 1.75
	a.loop_mode = Animation.LOOP_LINEAR
	var h := 0.875
	_add_pos_track(a, sp, "Hips", [[0.0, hips_rest], [h, hips_rest - Vector3(0.0, 0.010, 0.0)], [1.75, hips_rest]])
	_add_rot_track(a, sp, "Spine", [[0.0, Vector3(0.08, 0.0, 0.0)], [h, Vector3(0.14, 0.04, 0.0)], [1.75, Vector3(0.08, 0.0, 0.0)]])
	_add_rot_track(a, sp, "Chest", [[0.0, Vector3(0.04, 0.0, 0.0)], [h, Vector3(0.08, 0.04, 0.0)], [1.75, Vector3(0.04, 0.0, 0.0)]])
	_add_rot_track(a, sp, "Head", [[0.0, Vector3(-0.04, -0.05, 0.0)], [h, Vector3(0.06, 0.05, 0.0)], [1.75, Vector3(-0.04, -0.05, 0.0)]])
	_add_rot_track(a, sp, "UpperArmR", [[0.0, Vector3(-0.74, 0.0, ARM_RELAX_Z * 0.55)], [h, Vector3(-0.98, 0.0, ARM_RELAX_Z * 0.50)], [1.75, Vector3(-0.74, 0.0, ARM_RELAX_Z * 0.55)]])
	_add_rot_track(a, sp, "LowerArmR", [[0.0, Vector3(-0.42, 0.0, 0.0)], [h, Vector3(-0.22, 0.0, 0.0)], [1.75, Vector3(-0.42, 0.0, 0.0)]])
	_add_rot_track(a, sp, "UpperArmL", [[0.0, Vector3(-0.66, 0.0, -ARM_RELAX_Z * 0.60)], [h, Vector3(-0.56, 0.0, -ARM_RELAX_Z * 0.60)], [1.75, Vector3(-0.66, 0.0, -ARM_RELAX_Z * 0.60)]])
	_add_rot_track(a, sp, "LowerArmL", [[0.0, Vector3(-0.44, 0.0, 0.0)], [1.75, Vector3(-0.44, 0.0, 0.0)]])
	_set_standing_legs(a, sp, 1.75, 0.04)
	return a


static func _make_sneak_idle(sp: String, hips_rest: Vector3) -> Animation:
	var a := Animation.new()
	a.length = 2.60
	a.loop_mode = Animation.LOOP_LINEAR
	var h := 1.30
	var crouch := hips_rest - Vector3(0.0, 0.105, 0.0)
	_add_pos_track(a, sp, "Hips", [[0.0, crouch], [h, crouch - Vector3(0.0, 0.012, 0.0)], [2.60, crouch]])
	_add_rot_track(a, sp, "Hips", [[0.0, Vector3(0.08, -0.04, 0.0)], [h, Vector3(0.09, 0.04, 0.0)], [2.60, Vector3(0.08, -0.04, 0.0)]])
	_add_rot_track(a, sp, "Spine", [[0.0, Vector3(0.26, 0.02, 0.0)], [h, Vector3(0.29, -0.02, 0.0)], [2.60, Vector3(0.26, 0.02, 0.0)]])
	_add_rot_track(a, sp, "Chest", [[0.0, Vector3(0.14, 0.02, 0.0)], [h, Vector3(0.16, -0.02, 0.0)], [2.60, Vector3(0.14, 0.02, 0.0)]])
	_add_rot_track(a, sp, "Head", [[0.0, Vector3(-0.22, -0.06, 0.0)], [h, Vector3(-0.20, 0.06, 0.0)], [2.60, Vector3(-0.22, -0.06, 0.0)]])
	# Left arm holds flashlight low forward; right arm holds weapon ready at hip/ribs
	_add_rot_track(a, sp, "UpperArmL", [[0.0, Vector3(-0.56, 0.0, -ARM_RELAX_Z * 0.55)], [h, Vector3(-0.60, 0.0, -ARM_RELAX_Z * 0.55)], [2.60, Vector3(-0.56, 0.0, -ARM_RELAX_Z * 0.55)]])
	_add_rot_track(a, sp, "LowerArmL", [[0.0, Vector3(-0.78, 0.0, 0.0)], [2.60, Vector3(-0.78, 0.0, 0.0)]])
	_add_rot_track(a, sp, "UpperArmR", [[0.0, Vector3(-0.42, 0.0, ARM_RELAX_Z * 0.55)], [h, Vector3(-0.46, 0.0, ARM_RELAX_Z * 0.55)], [2.60, Vector3(-0.42, 0.0, ARM_RELAX_Z * 0.55)]])
	_add_rot_track(a, sp, "LowerArmR", [[0.0, Vector3(-0.84, 0.0, 0.0)], [2.60, Vector3(-0.84, 0.0, 0.0)]])
	_set_standing_legs(a, sp, 2.60, 0.24)
	return a


static func _make_melee_attack(sp: String, hips_rest: Vector3, armed: bool) -> Animation:
	var dur := 0.64 if armed else 0.54
	var a := Animation.new()
	a.length = dur
	a.loop_mode = Animation.LOOP_NONE
	var t_wind := dur * 0.26
	var t_hit := dur * 0.42   # Exact ~42% synchronized hit-frame!
	var t_follow := dur * 0.62

	_add_pos_track(a, sp, "Hips", [
		[0.0, hips_rest],
		[t_wind, hips_rest + Vector3(0.0, -0.04, -0.05)],
		[t_hit, hips_rest + Vector3(0.0, -0.07, 0.14)],
		[t_follow, hips_rest + Vector3(0.0, -0.05, 0.08)],
		[dur, hips_rest],
	])
	_add_rot_track(a, sp, "Hips", [
		[0.0, Vector3.ZERO],
		[t_wind, Vector3(-0.06, -0.26, 0.0)],
		[t_hit, Vector3(0.14, 0.24, 0.0)],
		[dur, Vector3.ZERO],
	])
	_add_rot_track(a, sp, "Spine", [
		[0.0, Vector3(0.08, 0.0, 0.0)],
		[t_wind, Vector3(-0.14, -0.24, 0.0)],
		[t_hit, Vector3(0.32, 0.22, 0.0)],
		[t_follow, Vector3(0.24, 0.12, 0.0)],
		[dur, Vector3(0.08, 0.0, 0.0)],
	])
	_add_rot_track(a, sp, "Chest", [
		[0.0, Vector3(0.04, 0.0, 0.0)],
		[t_wind, Vector3(-0.10, -0.22, 0.0)],
		[t_hit, Vector3(0.22, 0.26, 0.0)],
		[dur, Vector3(0.04, 0.0, 0.0)],
	])
	_add_rot_track(a, sp, "Head", [
		[0.0, Vector3(0.0, 0.0, 0.0)],
		[t_wind, Vector3(0.06, 0.18, 0.0)],
		[t_hit, Vector3(-0.16, -0.14, 0.0)],
		[dur, Vector3(0.0, 0.0, 0.0)],
	])
	if armed:
		# Heavy overhead/diagonal crowbar or railway wrench swing -> impact at 42%
		_add_rot_track(a, sp, "UpperArmR", [
			[0.0, Vector3(-0.45, 0.0, ARM_RELAX_Z * 0.6)],
			[t_wind, Vector3(-2.15, -0.28, ARM_RELAX_Z * 0.7)],
			[t_hit, Vector3(-0.42, 0.24, ARM_RELAX_Z * 0.35)],
			[t_follow, Vector3(-0.12, 0.30, ARM_RELAX_Z * 0.30)],
			[dur, Vector3(-0.45, 0.0, ARM_RELAX_Z * 0.6)],
		])
		_add_rot_track(a, sp, "LowerArmR", [
			[0.0, Vector3(-0.72, 0.0, 0.0)],
			[t_wind, Vector3(-1.05, 0.0, 0.0)],
			[t_hit, Vector3(-0.16, 0.0, 0.0)],
			[t_follow, Vector3(-0.26, 0.0, 0.0)],
			[dur, Vector3(-0.72, 0.0, 0.0)],
		])
	else:
		# Snappy right cross punch -> impact at 42%
		_add_rot_track(a, sp, "UpperArmR", [
			[0.0, Vector3(-0.55, 0.0, ARM_RELAX_Z * 0.5)],
			[t_wind, Vector3(0.28, -0.25, ARM_RELAX_Z * 0.6)],
			[t_hit, Vector3(-1.42, 0.18, ARM_RELAX_Z * 0.25)],
			[t_follow, Vector3(-1.18, 0.12, ARM_RELAX_Z * 0.30)],
			[dur, Vector3(-0.55, 0.0, ARM_RELAX_Z * 0.5)],
		])
		_add_rot_track(a, sp, "LowerArmR", [
			[0.0, Vector3(-1.10, 0.0, 0.0)],
			[t_wind, Vector3(-1.35, 0.0, 0.0)],
			[t_hit, Vector3(-0.10, 0.0, 0.0)],
			[dur, Vector3(-1.10, 0.0, 0.0)],
		])
	# Left guard / flashlight counterbalance arm
	_add_rot_track(a, sp, "UpperArmL", [
		[0.0, Vector3(-0.58, 0.0, -ARM_RELAX_Z * 0.55)],
		[t_wind, Vector3(-0.88, 0.15, -ARM_RELAX_Z * 0.50)],
		[t_hit, Vector3(-0.32, -0.20, -ARM_RELAX_Z * 0.65)],
		[dur, Vector3(-0.58, 0.0, -ARM_RELAX_Z * 0.55)],
	])
	_add_rot_track(a, sp, "LowerArmL", [
		[0.0, Vector3(-0.78, 0.0, 0.0)],
		[t_hit, Vector3(-0.92, 0.0, 0.0)],
		[dur, Vector3(-0.78, 0.0, 0.0)],
	])
	# Braced front-step lunge legs
	_add_rot_track(a, sp, "ThighL", [[0.0, Vector3(-0.10, 0.0, 0.0)], [t_hit, Vector3(-0.46, 0.0, 0.0)], [dur, Vector3(-0.10, 0.0, 0.0)]])
	_add_rot_track(a, sp, "ShinL", [[0.0, Vector3(0.18, 0.0, 0.0)], [t_hit, Vector3(0.52, 0.0, 0.0)], [dur, Vector3(0.18, 0.0, 0.0)]])
	_add_rot_track(a, sp, "FootL", [[0.0, Vector3(-0.08, 0.0, 0.0)], [t_hit, Vector3(-0.06, 0.0, 0.0)], [dur, Vector3(-0.08, 0.0, 0.0)]])
	_add_rot_track(a, sp, "ThighR", [[0.0, Vector3(0.08, 0.0, 0.0)], [t_hit, Vector3(0.38, 0.0, 0.0)], [dur, Vector3(0.08, 0.0, 0.0)]])
	_add_rot_track(a, sp, "ShinR", [[0.0, Vector3(0.16, 0.0, 0.0)], [t_hit, Vector3(0.22, 0.0, 0.0)], [dur, Vector3(0.16, 0.0, 0.0)]])
	_add_rot_track(a, sp, "FootR", [[0.0, Vector3(-0.10, 0.0, 0.0)], [t_hit, Vector3(0.18, 0.0, 0.0)], [dur, Vector3(-0.10, 0.0, 0.0)]])
	return a


static func _make_hit_recoil(sp: String, hips_rest: Vector3) -> Animation:
	var dur := 0.36
	var a := Animation.new()
	a.length = dur
	a.loop_mode = Animation.LOOP_NONE
	var t_pk := 0.11
	_add_pos_track(a, sp, "Hips", [
		[0.0, hips_rest],
		[t_pk, hips_rest + Vector3(0.0, -0.045, -0.08)],
		[dur, hips_rest],
	])
	_add_rot_track(a, sp, "Hips", [[0.0, Vector3.ZERO], [t_pk, Vector3(-0.12, 0.10, 0.04)], [dur, Vector3.ZERO]])
	_add_rot_track(a, sp, "Spine", [[0.0, Vector3(0.06, 0.0, 0.0)], [t_pk, Vector3(-0.28, 0.14, 0.08)], [dur, Vector3(0.06, 0.0, 0.0)]])
	_add_rot_track(a, sp, "Chest", [[0.0, Vector3(0.04, 0.0, 0.0)], [t_pk, Vector3(-0.22, 0.14, 0.06)], [dur, Vector3(0.04, 0.0, 0.0)]])
	_add_rot_track(a, sp, "Head", [[0.0, Vector3.ZERO], [t_pk, Vector3(-0.34, 0.18, -0.10)], [dur, Vector3.ZERO]])
	_add_rot_track(a, sp, "UpperArmL", [[0.0, Vector3(-0.35, 0.0, -ARM_RELAX_Z)], [t_pk, Vector3(-1.05, 0.25, -ARM_RELAX_Z * 0.5)], [dur, Vector3(-0.35, 0.0, -ARM_RELAX_Z)]])
	_add_rot_track(a, sp, "LowerArmL", [[0.0, Vector3(-0.45, 0.0, 0.0)], [t_pk, Vector3(-1.25, 0.0, 0.0)], [dur, Vector3(-0.45, 0.0, 0.0)]])
	_add_rot_track(a, sp, "UpperArmR", [[0.0, Vector3(-0.35, 0.0, ARM_RELAX_Z)], [t_pk, Vector3(-0.95, -0.22, ARM_RELAX_Z * 0.5)], [dur, Vector3(-0.35, 0.0, ARM_RELAX_Z)]])
	_add_rot_track(a, sp, "LowerArmR", [[0.0, Vector3(-0.45, 0.0, 0.0)], [t_pk, Vector3(-1.15, 0.0, 0.0)], [dur, Vector3(-0.45, 0.0, 0.0)]])
	_set_standing_legs(a, sp, dur, 0.18)
	return a
