extends Control

# Crisp Anti-Aliased Procedural Vector Icon Widget for DEAD EXPRESS V0.8.6 UI Overhaul.
# Draws clean survival icons at any resolution for:
# - 6 District Categories: gas_station, hospital, apartment, supermarket, police_station, workshop
# - Loadout & Starting Gear: flashlight, crowbar, railway_wrench, mechanical_tools, field_medkit,
#   canned_food, clean_water_bottle, backpack, lockpick, police_baton, watch, medical, ammo
# - Survivor Vital Stats: hp, hunger, thirst, stamina, morale, trait_star, weakness_warn

var symbol_id: String = "gear":
	set(v):
		symbol_id = v
		queue_redraw()

var icon_color: Color = Color(0.918, 0.918, 0.918, 1.0):
	set(v):
		var lum := clampf(v.r * 0.299 + v.g * 0.587 + v.b * 0.114, 0.45, 0.96)
		icon_color = Color(lum, lum, lum, v.a)
		queue_redraw()


func setup_icon(sym: String, col: Color, min_sz: Vector2 = Vector2(24, 24)) -> void:
	symbol_id = sym
	icon_color = col
	custom_minimum_size = min_sz
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func _draw() -> void:
	var sz := size
	if sz.x < 4.0 or sz.y < 4.0:
		sz = custom_minimum_size
	var cx := sz.x * 0.5
	var cy := sz.y * 0.5
	var r := minf(sz.x, sz.y) * 0.42
	var c := icon_color
	var c_dim := Color(c.r, c.g, c.b, c.a * 0.32)

	match symbol_id:
		"gas_station", "fuel", "diesel_jerrycan", "empty_jerrycan":
			# Fuel pump body + screen + side hose nozzle
			var bx := cx - r * 0.52
			var by := cy - r * 0.68
			var bw := r * 0.86
			var bh := r * 1.36
			draw_rect(Rect2(bx, by, bw, bh), c_dim, true)
			draw_rect(Rect2(bx, by, bw, bh), c, false, 1.8)
			draw_rect(Rect2(bx + bw * 0.18, by + bh * 0.15, bw * 0.64, bh * 0.26), c, true)
			draw_line(Vector2(bx - 2.0, by + bh), Vector2(bx + bw + 3.0, by + bh), c, 2.0)
			draw_polyline(PackedVector2Array([
				Vector2(bx + bw, cy - r * 0.1),
				Vector2(bx + bw + r * 0.34, cy + r * 0.25),
				Vector2(bx + bw + r * 0.18, cy + r * 0.52),
				Vector2(bx + bw + r * 0.34, cy - r * 0.38),
			]), c, 1.7, true)

		"hospital", "field_medkit", "meds", "medical", "hp", "painkillers", "surgical_alcohol":
			# Bold medical cross inside rounded badge
			draw_rect(Rect2(cx - r * 0.78, cy - r * 0.78, r * 1.56, r * 1.56), c_dim, true)
			draw_rect(Rect2(cx - r * 0.78, cy - r * 0.78, r * 1.56, r * 1.56), c, false, 1.6)
			var arm_w := r * 0.38
			var arm_l := r * 1.04
			draw_rect(Rect2(cx - arm_w * 0.5, cy - arm_l * 0.5, arm_w, arm_l), c, true)
			draw_rect(Rect2(cx - arm_l * 0.5, cy - arm_w * 0.5, arm_l, arm_w), c, true)

		"apartment", "apartments":
			# Multi-story tenement block with lit window grid
			var wx := cx - r * 0.64
			var wy := cy - r * 0.78
			var ww := r * 1.28
			var wh := r * 1.56
			draw_rect(Rect2(wx, wy, ww, wh), c_dim, true)
			draw_rect(Rect2(wx, wy, ww, wh), c, false, 1.8)
			for row_i in range(3):
				for col_i in range(2):
					var px := wx + ww * (0.20 + float(col_i) * 0.42)
					var py := wy + wh * (0.14 + float(row_i) * 0.25)
					draw_rect(Rect2(px, py, ww * 0.20, wh * 0.14), c, true)

		"supermarket":
			# Shopping cart + subtle crescent moon accent
			draw_polyline(PackedVector2Array([
				Vector2(cx - r * 0.82, cy - r * 0.52),
				Vector2(cx - r * 0.54, cy - r * 0.52),
				Vector2(cx - r * 0.34, cy + r * 0.24),
				Vector2(cx + r * 0.48, cy + r * 0.24),
				Vector2(cx + r * 0.66, cy - r * 0.28),
				Vector2(cx - r * 0.46, cy - r * 0.28),
			]), c, 1.8, true)
			draw_circle(Vector2(cx - r * 0.24, cy + r * 0.54), r * 0.16, c)
			draw_circle(Vector2(cx + r * 0.38, cy + r * 0.54), r * 0.16, c)
			draw_arc(Vector2(cx + r * 0.52, cy - r * 0.62), r * 0.24, 0.5, 4.3, 10, c, 1.7, true)

		"police_station", "police_checkpoint", "weapons", "police_baton", "tactical_vest":
			# Precinct shield badge + center star dot
			var pts := PackedVector2Array([
				Vector2(cx, cy - r * 0.84),
				Vector2(cx + r * 0.72, cy - r * 0.48),
				Vector2(cx + r * 0.58, cy + r * 0.26),
				Vector2(cx, cy + r * 0.86),
				Vector2(cx - r * 0.58, cy + r * 0.26),
				Vector2(cx - r * 0.72, cy - r * 0.48),
				Vector2(cx, cy - r * 0.84),
			])
			draw_colored_polygon(pts.slice(0, 6), c_dim)
			draw_polyline(pts, c, 1.8, true)
			draw_circle(Vector2(cx, cy - r * 0.04), r * 0.22, c)

		"workshop", "mechanic_yard", "parts", "railway_wrench", "mechanical_tools", "scrap":
			# Industrial cog + diagonal wrench shaft
			draw_arc(Vector2(cx, cy), r * 0.54, 0.0, TAU, 16, c, 2.0, true)
			for ti in range(6):
				var ang := float(ti) * TAU / 6.0
				var p0 := Vector2(cx, cy) + Vector2(cos(ang), sin(ang)) * (r * 0.52)
				var p1 := Vector2(cx, cy) + Vector2(cos(ang), sin(ang)) * (r * 0.82)
				draw_line(p0, p1, c, 2.3, true)
			draw_line(Vector2(cx - r * 0.55, cy + r * 0.55), Vector2(cx + r * 0.42, cy - r * 0.42), c, 2.2, true)

		"flashlight", "flashlight_battery":
			# Tactical torch + forward beam rays
			draw_rect(Rect2(cx - r * 0.72, cy - r * 0.22, r * 0.78, r * 0.44), c, true)
			draw_colored_polygon(PackedVector2Array([
				Vector2(cx + r * 0.08, cy - r * 0.30),
				Vector2(cx + r * 0.78, cy - r * 0.62),
				Vector2(cx + r * 0.78, cy + r * 0.62),
				Vector2(cx + r * 0.08, cy + r * 0.30),
			]), c_dim)
			draw_line(Vector2(cx + r * 0.12, cy - r * 0.26), Vector2(cx + r * 0.76, cy - r * 0.58), c, 1.6, true)
			draw_line(Vector2(cx + r * 0.12, cy + r * 0.26), Vector2(cx + r * 0.76, cy + r * 0.58), c, 1.6, true)

		"crowbar", "lockpick":
			# Curved pry bar hook + chisel tip
			draw_line(Vector2(cx - r * 0.62, cy + r * 0.64), Vector2(cx + r * 0.36, cy - r * 0.38), c, 2.6, true)
			draw_arc(Vector2(cx + r * 0.50, cy - r * 0.24), r * 0.24, -PI * 0.9, PI * 0.2, 10, c, 2.4, true)

		"backpack":
			# Field rucksack pack + flap buckle
			draw_rect(Rect2(cx - r * 0.58, cy - r * 0.48, r * 1.16, r * 1.18), c_dim, true)
			draw_rect(Rect2(cx - r * 0.58, cy - r * 0.48, r * 1.16, r * 1.18), c, false, 1.8)
			draw_arc(Vector2(cx, cy - r * 0.48), r * 0.28, PI, TAU, 8, c, 1.8, true)
			draw_rect(Rect2(cx - r * 0.16, cy - r * 0.06, r * 0.32, r * 0.26), c, true)

		"clean_water_bottle", "water", "thirst":
			# Water droplet silhouette
			var dpts := PackedVector2Array([
				Vector2(cx, cy - r * 0.80),
				Vector2(cx + r * 0.54, cy + r * 0.12),
				Vector2(cx + r * 0.40, cy + r * 0.62),
				Vector2(cx, cy + r * 0.80),
				Vector2(cx - r * 0.40, cy + r * 0.62),
				Vector2(cx - r * 0.54, cy + r * 0.12),
				Vector2(cx, cy - r * 0.80),
			])
			draw_colored_polygon(dpts.slice(0, 6), c_dim)
			draw_polyline(dpts, c, 1.8, true)

		"canned_food", "canned_ration", "food", "hunger":
			# Tin ration can with ridges
			draw_rect(Rect2(cx - r * 0.54, cy - r * 0.64, r * 1.08, r * 1.28), c_dim, true)
			draw_rect(Rect2(cx - r * 0.54, cy - r * 0.64, r * 1.08, r * 1.28), c, false, 1.8)
			draw_line(Vector2(cx - r * 0.54, cy - r * 0.22), Vector2(cx + r * 0.54, cy - r * 0.22), c, 1.4)
			draw_line(Vector2(cx - r * 0.54, cy + r * 0.22), Vector2(cx + r * 0.54, cy + r * 0.22), c, 1.4)

		"stamina", "elec", "electrical_components":
			# Lightning bolt
			var bpts := PackedVector2Array([
				Vector2(cx + r * 0.14, cy - r * 0.82),
				Vector2(cx - r * 0.48, cy + r * 0.06),
				Vector2(cx + r * 0.02, cy + r * 0.06),
				Vector2(cx - r * 0.16, cy + r * 0.82),
				Vector2(cx + r * 0.50, cy - r * 0.08),
				Vector2(cx + r * 0.02, cy - r * 0.08),
			])
			draw_colored_polygon(bpts, c)

		"morale", "trait_star":
			# Compass / resolve diamond star
			var spts := PackedVector2Array([
				Vector2(cx, cy - r * 0.84),
				Vector2(cx + r * 0.26, cy - r * 0.26),
				Vector2(cx + r * 0.84, cy),
				Vector2(cx + r * 0.26, cy + r * 0.26),
				Vector2(cx, cy + r * 0.84),
				Vector2(cx - r * 0.26, cy + r * 0.26),
				Vector2(cx - r * 0.84, cy),
				Vector2(cx - r * 0.26, cy - r * 0.26),
			])
			draw_colored_polygon(spts, c)

		"watch", "pocket_watch":
			# Vintage railway pocket watch
			draw_arc(Vector2(cx, cy + r * 0.08), r * 0.64, 0.0, TAU, 18, c, 1.9, true)
			draw_line(Vector2(cx, cy + r * 0.08), Vector2(cx, cy - r * 0.26), c, 1.8, true)
			draw_line(Vector2(cx, cy + r * 0.08), Vector2(cx + r * 0.30, cy + r * 0.18), c, 1.8, true)
			draw_rect(Rect2(cx - r * 0.16, cy - r * 0.78, r * 0.32, r * 0.18), c, true)

		"weakness_warn":
			# Warning triangle + exclamation
			var wpts := PackedVector2Array([
				Vector2(cx, cy - r * 0.78),
				Vector2(cx + r * 0.78, cy + r * 0.68),
				Vector2(cx - r * 0.78, cy + r * 0.68),
				Vector2(cx, cy - r * 0.78),
			])
			draw_colored_polygon(wpts.slice(0, 3), c_dim)
			draw_polyline(wpts, c, 1.9, true)
			draw_line(Vector2(cx, cy - r * 0.26), Vector2(cx, cy + r * 0.22), c, 2.2)
			draw_circle(Vector2(cx, cy + r * 0.46), 1.8, c)

		_:
			draw_rect(Rect2(cx - r * 0.56, cy - r * 0.56, r * 1.12, r * 1.12), c_dim, true)
			draw_rect(Rect2(cx - r * 0.56, cy - r * 0.56, r * 1.12, r * 1.12), c, false, 1.8)
