extends Control
## HUD tático (apresentação). Emite intenções; o controlador converte em comandos.

signal fire_requested
signal repair_requested
signal build_requested(structure_id: StringName)
signal research_requested(technology_id: StringName)
signal pass_requested
signal menu_requested
signal skip_requested
signal aim_slider_changed(angle_rad: float, power: float)
signal new_match_requested

var top_label: Label
var res_label: RichTextLabel
var status_label: RichTextLabel
var preview_label: Label
var log_label: RichTextLabel
var angle_slider: HSlider
var power_slider: HSlider
var angle_value: Label
var power_value: Label
var fire_btn: Button
var repair_btn: Button
var pass_btn: Button
var skip_btn: Button
var build_buttons: Dictionary = {}  # StringName -> Button
var research_buttons: Dictionary = {}
var actions_box: VBoxContainer
var right_panel: PanelContainer
var bottom_panel: PanelContainer
var top_panel: PanelContainer
var result_panel: PanelContainer
var result_label: Label
var toast_label: Label
var _toast_time: float = 0.0
var _suppress_slider: bool = false


func build(catalog: ContentCatalog) -> void:
	theme = UiTheme.build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Barra superior
	top_panel = PanelContainer.new()
	top_panel.anchor_right = 1.0
	top_panel.offset_left = 6
	top_panel.offset_right = -6
	top_panel.offset_top = 4
	top_panel.offset_bottom = 58
	add_child(top_panel)
	var top := HBoxContainer.new()
	top_panel.add_child(top)
	top_label = Label.new()
	top_label.custom_minimum_size = Vector2(300, 0)
	top.add_child(top_label)
	res_label = RichTextLabel.new()
	res_label.bbcode_enabled = true
	res_label.fit_content = true
	res_label.scroll_active = false
	res_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	res_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	top.add_child(res_label)
	var menu_btn := UiTheme.big_button("Salvar e sair", 36)
	menu_btn.pressed.connect(func(): menu_requested.emit())
	top.add_child(menu_btn)

	# Painel direito: ações
	right_panel = PanelContainer.new()
	right_panel.anchor_left = 1.0
	right_panel.anchor_right = 1.0
	right_panel.anchor_top = 0.0
	right_panel.anchor_bottom = 1.0
	right_panel.offset_left = -330
	right_panel.offset_right = -6
	right_panel.offset_top = 62
	right_panel.offset_bottom = -6
	add_child(right_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_panel.add_child(scroll)
	actions_box = VBoxContainer.new()
	actions_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(actions_box)
	status_label = RichTextLabel.new()
	status_label.bbcode_enabled = true
	status_label.fit_content = true
	status_label.scroll_active = false
	status_label.add_theme_font_size_override("normal_font_size", 17)
	actions_box.add_child(status_label)
	fire_btn = UiTheme.big_button("DISPARAR", 70)
	fire_btn.add_theme_font_size_override("font_size", 24)
	fire_btn.pressed.connect(func(): fire_requested.emit())
	actions_box.add_child(fire_btn)
	repair_btn = UiTheme.big_button("Reparar núcleo")
	repair_btn.pressed.connect(func(): repair_requested.emit())
	actions_box.add_child(repair_btn)
	actions_box.add_child(_section("Construir"))
	for sid in catalog.ids_of(StructureDefinition):
		var b := UiTheme.big_button(Loc.def_name(catalog, sid), 50)
		b.add_theme_font_size_override("font_size", 16)
		var captured := sid
		b.pressed.connect(func(): build_requested.emit(captured))
		build_buttons[sid] = b
		actions_box.add_child(b)
	actions_box.add_child(_section("Pesquisar"))
	for tid in catalog.ids_of(TechnologyDefinition):
		var b := UiTheme.big_button(Loc.def_name(catalog, tid), 50)
		b.add_theme_font_size_override("font_size", 16)
		var captured := tid
		b.pressed.connect(func(): research_requested.emit(captured))
		research_buttons[tid] = b
		actions_box.add_child(b)
	pass_btn = UiTheme.big_button("Passar turno", 50)
	pass_btn.pressed.connect(func(): pass_requested.emit())
	actions_box.add_child(pass_btn)

	# Rodapé: mira + log
	bottom_panel = PanelContainer.new()
	bottom_panel.anchor_left = 0.0
	bottom_panel.anchor_right = 1.0
	bottom_panel.anchor_top = 1.0
	bottom_panel.anchor_bottom = 1.0
	bottom_panel.offset_left = 6
	bottom_panel.offset_right = -342
	bottom_panel.offset_top = -144
	bottom_panel.offset_bottom = -6
	add_child(bottom_panel)
	var bottom := HBoxContainer.new()
	bottom_panel.add_child(bottom)
	var aim_box := VBoxContainer.new()
	aim_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aim_box.size_flags_stretch_ratio = 1.3
	bottom.add_child(aim_box)
	var r1 := HBoxContainer.new()
	aim_box.add_child(r1)
	r1.add_child(_fixed_label("Ângulo", 90))
	angle_slider = _slider(-180, 180, 0.5)
	r1.add_child(angle_slider)
	angle_value = _fixed_label("0°", 70)
	r1.add_child(angle_value)
	var r2 := HBoxContainer.new()
	aim_box.add_child(r2)
	r2.add_child(_fixed_label("Potência", 90))
	power_slider = _slider(0, 100, 1)
	r2.add_child(power_slider)
	power_value = _fixed_label("60%", 70)
	r2.add_child(power_value)
	preview_label = Label.new()
	preview_label.add_theme_font_size_override("font_size", 16)
	preview_label.modulate = Color(0.75, 0.95, 1.0)
	aim_box.add_child(preview_label)
	angle_slider.value_changed.connect(_on_slider)
	power_slider.value_changed.connect(_on_slider)
	log_label = RichTextLabel.new()
	log_label.bbcode_enabled = true
	log_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_label.scroll_following = true
	log_label.add_theme_font_size_override("normal_font_size", 15)
	bottom.add_child(log_label)

	skip_btn = UiTheme.big_button("Pular animação ▶▶", 56)
	skip_btn.anchor_left = 0.5
	skip_btn.anchor_right = 0.5
	skip_btn.anchor_top = 1.0
	skip_btn.anchor_bottom = 1.0
	skip_btn.offset_left = -330
	skip_btn.offset_right = -60
	skip_btn.offset_top = -214
	skip_btn.offset_bottom = -156
	skip_btn.pressed.connect(func(): skip_requested.emit())
	skip_btn.visible = false
	add_child(skip_btn)

	toast_label = Label.new()
	toast_label.anchor_left = 0.0
	toast_label.anchor_right = 1.0
	toast_label.offset_top = 66
	toast_label.offset_bottom = 96
	toast_label.offset_right = -340
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_color_override("font_color", Color(1, 0.9, 0.6))
	toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toast_label)

	# Resultado
	result_panel = PanelContainer.new()
	result_panel.anchor_left = 0.5
	result_panel.anchor_right = 0.5
	result_panel.anchor_top = 0.5
	result_panel.anchor_bottom = 0.5
	result_panel.offset_left = -260
	result_panel.offset_right = 260
	result_panel.offset_top = -130
	result_panel.offset_bottom = 130
	result_panel.visible = false
	add_child(result_panel)
	var rb := VBoxContainer.new()
	result_panel.add_child(rb)
	result_label = Label.new()
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	result_label.add_theme_font_size_override("font_size", 28)
	rb.add_child(result_label)
	var again := UiTheme.big_button("Nova partida", 60)
	again.pressed.connect(func(): new_match_requested.emit())
	rb.add_child(again)
	var menu2 := UiTheme.big_button("Menu principal", 60)
	menu2.pressed.connect(func(): menu_requested.emit())
	rb.add_child(menu2)


func _section(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", UiTheme.ACCENT)
	l.add_theme_font_size_override("font_size", 16)
	return l


func _fixed_label(text: String, w: int) -> Label:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(w, 0)
	return l


func _slider(a: float, b: float, step: float) -> HSlider:
	var s := HSlider.new()
	s.min_value = a
	s.max_value = b
	s.step = step
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(0, 40)
	s.focus_mode = Control.FOCUS_NONE
	return s


func _on_slider(_v: float) -> void:
	angle_value.text = "%d°" % int(angle_slider.value)
	power_value.text = "%d%%" % int(power_slider.value)
	if _suppress_slider:
		return
	aim_slider_changed.emit(deg_to_rad(angle_slider.value), power_slider.value / 100.0)


func set_aim(angle_rad: float, power: float) -> void:
	_suppress_slider = true
	angle_slider.value = wrapf(rad_to_deg(angle_rad), -180.0, 180.0)
	power_slider.value = power * 100.0
	_suppress_slider = false
	_on_slider(0)


func blocks_point(p: Vector2) -> bool:
	for c in [top_panel, right_panel, bottom_panel, result_panel, skip_btn]:
		if (c as Control).visible and (c as Control).get_global_rect().has_point(p):
			return true
	return false


func toast(text: String) -> void:
	toast_label.text = text
	_toast_time = 2.5


func _process(delta: float) -> void:
	if _toast_time > 0.0:
		_toast_time -= delta
		toast_label.modulate.a = clampf(_toast_time, 0.0, 1.0)
