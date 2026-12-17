extends Control
## Menu principal: campanha, escaramuça, continuar.

var _status: Label


func _ready() -> void:
	theme = UiTheme.build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(UiTheme.backdrop(3.0))
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(500, 0)
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)
	var title := UiTheme.title_label("ASTRAL FRONT", 76)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var sub := UiTheme.caption_label("ARTILHARIA ORBITAL POR TURNOS")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 18)
	box.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size.y = 18
	box.add_child(gap)
	var card := PanelContainer.new()
	card.theme_type_variation = UiTheme.V_CARD
	box.add_child(card)
	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 14)
	card.add_child(buttons)
	var camp_btn := UiTheme.styled_button("Campanha · Fronteira de Kharon", UiTheme.V_PRIMARY, 76)
	camp_btn.add_theme_font_size_override("font_size", 24)
	camp_btn.pressed.connect(func(): AppState.go_to_campaign())
	buttons.add_child(camp_btn)
	var new_btn := UiTheme.big_button("Escaramuça (vs IA)", 70)
	new_btn.add_theme_font_size_override("font_size", 22)
	new_btn.pressed.connect(func(): AppState.go_to_archetype_select())
	buttons.add_child(new_btn)
	var cont_btn := UiTheme.big_button("Continuar partida salva", 70)
	cont_btn.add_theme_font_size_override("font_size", 22)
	cont_btn.disabled = not SaveService.has_save()
	if cont_btn.disabled:
		cont_btn.theme_type_variation = UiTheme.V_GHOST
	cont_btn.pressed.connect(_on_continue)
	buttons.add_child(cont_btn)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.text = AppState.last_message
	_status.add_theme_color_override("font_color", UiTheme.DANGER)
	box.add_child(_status)
	var ver := UiTheme.caption_label("v%s · regras %d · simulação %d" % [SimConstants.GAME_VERSION, SimConstants.GAME_RULES_VERSION, SimConstants.SIMULATION_VERSION])
	ver.autowrap_mode = TextServer.AUTOWRAP_OFF
	ver.add_theme_font_size_override("font_size", 13)
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.position -= Vector2(16, 12)
	ver.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ver.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(ver)


func _on_continue() -> void:
	if not AppState.continue_match():
		_status.text = AppState.last_message
