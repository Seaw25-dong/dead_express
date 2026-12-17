extends RefCounted

# V0.8.6 Dynamic Story-Aware 2.5D Diorama Scavenge Camera Framing & Strict Backdrop Frustum Clamp Calculator.
# - Dynamically adapts default orthographic zoom & camera target Y per location's story count (2F, 3F, 4F)
#   and backdrop aspect ratio (hospital 16:9 vs others ~21:9) so tall 4-story buildings (apartment, hospital)
#   frame the ENTIRE height from crumbling rooftop + stormy sky down to the bottom railway track without clipping.
# - Anchors the camera's bottom frustum edge flush to the bottom of the Layer 4 foreground railway strip so NO
#   exposed wet asphalt or floating gap ever appears beneath the railway track.
# - Enforces strict horizontal (`min_x`, `max_x`) and vertical (`min_y`, `max_y`) pan clamp bounds inside Layer 1
#   Backdrop across both Galaxy Z Fold 6 Cover (23:9) & Unfolded (2160x1856) displays.

const DEFAULT_PULLBACK_FACTOR := 1.28
const MIN_SCAVENGE_ORTHO_SIZE := 6.2
const MAX_SCAVENGE_ORTHO_SIZE := 19.5
const EDGE_SAFETY_MARGIN_M := 0.08
const CAMERA_TILT_COS_INV := 1.0034


static func compute_viewport_aspect(vp: Viewport) -> float:
	if vp != null:
		var vs := vp.get_visible_rect().size
		if vs.y > 1.0:
			return vs.x / vs.y
	return 16.0 / 9.0


static func compute_max_safe_ortho_size(backdrop_rect: Rect2, aspect: float) -> float:
	var safe_aspect := maxf(0.45, aspect)
	var max_by_h := maxf(MIN_SCAVENGE_ORTHO_SIZE, (backdrop_rect.size.y - EDGE_SAFETY_MARGIN_M * 2.0) / CAMERA_TILT_COS_INV)
	var max_by_w := maxf(MIN_SCAVENGE_ORTHO_SIZE, (backdrop_rect.size.x - EDGE_SAFETY_MARGIN_M * 2.0) / safe_aspect)
	return clampf(minf(max_by_h, max_by_w), MIN_SCAVENGE_ORTHO_SIZE, MAX_SCAVENGE_ORTHO_SIZE)


static func compute_initial_diorama_framing(
	backdrop_rect: Rect2,
	building_rect: Rect2,
	aspect: float,
	base_train_ortho_size: float = 9.4,
	initial_focus_x: float = 0.0,
	num_stories: int = 2,
	backdrop_native_aspect: float = 2.33
) -> Dictionary:
	var max_safe_ortho := compute_max_safe_ortho_size(backdrop_rect, aspect)
	var pulled_back := base_train_ortho_size * DEFAULT_PULLBACK_FACTOR

	# Story- & aspect-aware stormy sky headroom above building_rect.end.y (crumbling rooftop / corrugated trusses)
	var sky_headroom := 1.55
	if num_stories >= 4:
		sky_headroom = 1.48 if backdrop_native_aspect < 1.95 else 1.42
	elif num_stories == 3:
		sky_headroom = 1.45

	var rail_bottom_clamp_y := backdrop_rect.position.y + EDGE_SAFETY_MARGIN_M
	var desired_top_y := building_rect.end.y + sky_headroom
	var full_vertical_span := (desired_top_y - rail_bottom_clamp_y) * CAMERA_TILT_COS_INV

	var story_floor_min := maxf(pulled_back, 12.60)
	if num_stories >= 4:
		story_floor_min = maxf(pulled_back, 13.85)
	elif num_stories == 3:
		story_floor_min = maxf(pulled_back, 12.75)

	var target_ortho := clampf(maxf(story_floor_min, full_vertical_span), MIN_SCAVENGE_ORTHO_SIZE, max_safe_ortho)

	# Anchor initial target_y so bottom camera frustum aligns flush with bottom of foreground rail strip
	# while framing the entire 2F/3F/4F building + stormy sky above the rooftop!
	var clamped := compute_strict_pan_clamp(backdrop_rect, target_ortho, aspect)
	var eff_ortho := float(clamped["ortho_size"])
	var target_y := rail_bottom_clamp_y + (eff_ortho * CAMERA_TILT_COS_INV) * 0.5
	var pan_x := clampf(initial_focus_x, float(clamped["min_x"]), float(clamped["max_x"]))
	var pan_y := clampf(target_y, float(clamped["min_y"]), float(clamped["max_y"]))

	return {
		"ortho_size": eff_ortho,
		"max_ortho_size": max_safe_ortho,
		"pan_x": pan_x,
		"pan_y": pan_y,
		"min_x": float(clamped["min_x"]),
		"max_x": float(clamped["max_x"]),
		"min_y": float(clamped["min_y"]),
		"max_y": float(clamped["max_y"]),
		"rail_bottom_y": rail_bottom_clamp_y,
		"rooftop_top_y": building_rect.end.y,
		"framed_top_y": pan_y + (eff_ortho * CAMERA_TILT_COS_INV) * 0.5,
		"framed_bottom_y": pan_y - (eff_ortho * CAMERA_TILT_COS_INV) * 0.5,
	}


static func compute_strict_pan_clamp(
	backdrop_rect: Rect2,
	ortho_size: float,
	aspect: float
) -> Dictionary:
	var safe_aspect := maxf(0.45, aspect)
	var max_safe_ortho := compute_max_safe_ortho_size(backdrop_rect, safe_aspect)
	var eff_ortho := clampf(ortho_size, MIN_SCAVENGE_ORTHO_SIZE, max_safe_ortho)
	var half_w := (eff_ortho * safe_aspect) * 0.5
	var half_h := (eff_ortho * CAMERA_TILT_COS_INV) * 0.5

	var bd_left := backdrop_rect.position.x + EDGE_SAFETY_MARGIN_M
	var bd_right := backdrop_rect.end.x - EDGE_SAFETY_MARGIN_M
	var bd_bot := backdrop_rect.position.y + EDGE_SAFETY_MARGIN_M
	var bd_top := backdrop_rect.end.y - EDGE_SAFETY_MARGIN_M
	var bd_cx := (bd_left + bd_right) * 0.5
	var bd_cy := (bd_bot + bd_top) * 0.5

	var min_x := bd_left + half_w
	var max_x := bd_right - half_w
	if min_x > max_x:
		min_x = bd_cx
		max_x = bd_cx

	var min_y := bd_bot + half_h
	var max_y := bd_top - half_h
	if min_y > max_y:
		min_y = bd_cy
		max_y = bd_cy

	return {
		"ortho_size": eff_ortho,
		"half_vis_w": half_w,
		"half_vis_h": half_h,
		"min_x": min_x,
		"max_x": max_x,
		"min_y": min_y,
		"max_y": max_y,
		"backdrop_left": backdrop_rect.position.x,
		"backdrop_right": backdrop_rect.end.x,
		"backdrop_bottom": backdrop_rect.position.y,
		"backdrop_top": backdrop_rect.end.y,
	}
