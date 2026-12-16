extends HBoxContainer

# Compact TWOM-Style Multi-Survivor Portrait Switcher Cards (DEAD EXPRESS V0.6.0).
# Displays each living crew member's mini portrait/initials, HP & Energy bars, and active task/away badge.
# Tapping a card switches the controlled survivor and smoothly focuses the camera.

signal survivor_card_tapped(profile_id: String)

var _party_mgr: Node
var _cards: Dictionary = {}  # pid -> Dictionary of widget refs


func _ready() -> void:
	name = "PartyPortraitStrip"
	add_theme_constant_override("separation", 6)
	alignment = BoxContainer.ALIGNMENT_END


func refresh_strip(party_mgr: Node) -> void:
	_party_mgr = party_mgr
	if _party_mgr == null:
		visible = false
		return
	var living: Array = _party_mgr.get_living_survivors()
	visible = (living.size() >= 1)

	# Rebuild cards when party membership changes
	var current_ids: Array[String] = []
	for s in living:
		current_ids.append(str(s.profile.id))
	var need_rebuild := (current_ids.size() != _cards.size())
	if not need_rebuild:
		for cid in current_ids:
			if not _cards.has(cid):
				need_rebuild = true
				break

	if need_rebuild:
		for c in get_children():
			remove_child(c)
			c.queue_free()
		_cards.clear()
		for s in living:
			_build_card_for(s)

	var sel_id := str(_party_mgr.selected_id)
	for s in living:
		var pid := str(s.profile.id)
		if not _cards.has(pid):
			continue
		var w: Dictionary = _cards[pid]
		var is_sel := (pid == sel_id)
		var st: StyleBoxFlat = w["style"]
		st.border_color = Color(0.96, 0.86, 0.58, 0.98) if is_sel else Color(0.46, 0.44, 0.40, 0.72)
		st.set_border_width_all(2 if is_sel else 1)
		st.bg_color = Color(0.14, 0.13, 0.115, 0.95) if is_sel else Color(0.065, 0.068, 0.075, 0.88)

		(w["hp_bar"] as ProgressBar).value = float(s.health)
		(w["en_bar"] as ProgressBar).value = float(s.energy)

		var task_txt := "●"
		if s.is_away():
			task_txt = "⛺"
		elif s.body_temp_c < 35.0:
			task_txt = "❄"
		elif s.is_busy():
			task_txt = "⚙"
		(w["task_lbl"] as Label).text = "%s %s" % [str(s.profile.short_name), task_txt]


func _build_card_for(surv: CharacterBody3D) -> void:
	var pid := str(surv.profile.id)
	var panel := PanelContainer.new()
	panel.name = "CrewCard_%s" % pid
	panel.custom_minimum_size = Vector2(96, 54)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			survivor_card_tapped.emit(pid)
	)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.065, 0.068, 0.075, 0.88)
	st.border_color = Color(0.46, 0.44, 0.40, 0.72)
	st.set_border_width_all(1)
	st.set_corner_radius_all(3)
	st.content_margin_left = 6
	st.content_margin_right = 6
	st.content_margin_top = 4
	st.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", st)
	add_child(panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(hb)

	var port := TextureRect.new()
	port.custom_minimum_size = Vector2(32, 36)
	port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	port.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(str(surv.profile.portrait_path)):
		port.texture = load(str(surv.profile.portrait_path)) as Texture2D
	hb.add_child(port)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(vb)

	var t_lbl := Label.new()
	t_lbl.text = str(surv.profile.short_name)
	t_lbl.add_theme_font_size_override("font_size", 10)
	t_lbl.add_theme_color_override("font_color", Color(0.94, 0.92, 0.86))
	t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(t_lbl)

	var hp_bar := _make_mini_bar(Color(0.78, 0.26, 0.22))
	vb.add_child(hp_bar)

	var en_bar := _make_mini_bar(Color(0.42, 0.68, 0.84))
	vb.add_child(en_bar)

	_cards[pid] = {
		"panel": panel,
		"style": st,
		"task_lbl": t_lbl,
		"hp_bar": hp_bar,
		"en_bar": en_bar,
	}


func _make_mini_bar(fill_col: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(46, 5)
	b.max_value = 100.0
	b.show_percentage = false
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.14, 0.14, 0.15, 0.92)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_col
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	return b
