extends Control
## Menu principal: campanha, escaramuça, continuar.

var _status: Label


func _ready() -> void:
	theme = UiTheme.build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.05)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(420, 0)
	center.add_child(box)
	var title := Label.new()
	title.text = "ASTRAL FRONT"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_color_override("font_color", UiTheme.ACCENT)
	box.add_child(title)
	var sub := Label.new()
	sub.text = "Artilharia orbital por turnos"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	box.add_child(Control.new())
	var camp_btn := UiTheme.big_button("Campanha · Fronteira de Kharon", 72)
	camp_btn.pressed.connect(func(): AppState.go_to_campaign())
	box.add_child(camp_btn)
	var new_btn := UiTheme.big_button("Escaramuça (vs IA)", 72)
	new_btn.pressed.connect(func(): AppState.go_to_archetype_select())
	box.add_child(new_btn)
	var cont_btn := UiTheme.big_button("Continuar", 72)
	cont_btn.disabled = not SaveService.has_save()
	cont_btn.pressed.connect(_on_continue)
	box.add_child(cont_btn)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	_status.text = AppState.last_message
	_status.add_theme_color_override("font_color", UiTheme.DANGER)
	box.add_child(_status)
	var ver := Label.new()
	ver.text = "v%s · regras %d · simulação %d" % [SimConstants.GAME_VERSION, SimConstants.GAME_RULES_VERSION, SimConstants.SIMULATION_VERSION]
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ver.add_theme_font_size_override("font_size", 14)
	ver.modulate = Color(1, 1, 1, 0.5)
	box.add_child(ver)


func _on_continue() -> void:
	if not AppState.continue_match():
		_status.text = AppState.last_message
