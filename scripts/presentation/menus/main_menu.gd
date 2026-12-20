extends Control
## Menu principal organizado por modo de jogo: campanha e partida salva à esquerda; à direita,
## os modos da escaramuça agrupados (combate, desafios, local). Cada cartão abre a preparação
## da partida com o modo já escolhido.

## [rótulo do grupo, [[modo, resumo curto, cor]...]]. O modo "" com humans=2 é o jogo local.
const GROUPS := [
	["COMBATE", [
		[&"mode.duel.classic", "Destrua o núcleo inimigo.", Color(1.0, 0.55, 0.45)],
		[&"mode.duel.points", "Pontue com dano, economia e objetivos.", Color(1.0, 0.82, 0.35)],
		[&"mode.free_combat", "Disparos sem custo, sem limite de rodadas.", Color(1.0, 0.5, 0.8)],
		[&"mode.duel.control", "Domine o planetoide central.", Color(0.55, 1.0, 0.6)],
	]],
	["DESAFIOS", [
		[&"mode.incursion", "Um planeta errante em rota de colisão.", Color(0.85, 0.55, 1.0)],
		[&"mode.incursion_triple", "Três errantes de fendas diferentes.", Color(1.0, 0.45, 0.75)],
		[&"mode.survival", "Resista à coalizão de todas as IAs.", Color(0.45, 0.85, 1.0)],
		[&"mode.economic_domination", "Vença pela produção.", Color(0.75, 0.95, 0.35)],
	]],
	["LOCAL", [
		[&"", "Dois jogadores no mesmo aparelho.", Color(0.6, 0.65, 1.0)],
	]],
]

var _status: Label


func _ready() -> void:
	Sfx.music("ambient")
	theme = UiTheme.build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(UiTheme.backdrop(3.0))
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 30)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	margin.add_child(root)
	var title := UiTheme.title_label("ASTRAL FRONT", 64)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(title)
	var sub := UiTheme.caption_label("ARTILHARIA ORBITAL POR TURNOS")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 17)
	root.add_child(sub)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	root.add_child(body)

	# Coluna da esquerda: campanha e partida salva.
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 360
	left.add_theme_constant_override("separation", 16)
	body.add_child(left)
	var camp := _section(left, "CAMPANHA")
	var camp_txt := UiTheme.caption_label("Fronteira de Kharon: missões em sequência, com briefing, doutrinas liberadas aos poucos e recompensas que passam para a próxima.")
	camp_txt.add_theme_font_size_override("font_size", 15)
	camp.add_child(camp_txt)
	var camp_btn := UiTheme.styled_button("Jogar campanha  »", UiTheme.V_PRIMARY, 68)
	camp_btn.add_theme_font_size_override("font_size", 22)
	camp_btn.pressed.connect(func(): AppState.go_to_campaign())
	camp.add_child(camp_btn)
	var saved := _section(left, "PARTIDA SALVA")
	var cont_btn := UiTheme.big_button("Continuar partida", 64)
	cont_btn.add_theme_font_size_override("font_size", 20)
	cont_btn.disabled = not SaveService.has_save()
	if cont_btn.disabled:
		cont_btn.theme_type_variation = UiTheme.V_GHOST
		cont_btn.text = "Nenhuma partida salva"
	cont_btn.pressed.connect(_on_continue)
	saved.add_child(cont_btn)
	# Som: tudo / só efeitos / mudo (lembrado entre sessões).
	var snd := UiTheme.big_button(Sfx.mode_name(), 56)
	snd.add_theme_font_size_override("font_size", 17)
	snd.theme_type_variation = UiTheme.V_GHOST
	snd.pressed.connect(func(): Sfx.cycle_mode(); snd.text = Sfx.mode_name())
	# Som e qualidade gráfica lado a lado (alta / equilibrada / leve).
	var prefs := HBoxContainer.new()
	prefs.add_theme_constant_override("separation", 8)
	saved.add_child(prefs)
	snd.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prefs.add_child(snd)
	var gfx := UiTheme.big_button(Graphics.level_name(), 56)
	gfx.add_theme_font_size_override("font_size", 17)
	gfx.theme_type_variation = UiTheme.V_GHOST
	gfx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gfx.pressed.connect(func(): Graphics.cycle(); gfx.text = Graphics.level_name())
	prefs.add_child(gfx)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	_status.text = AppState.last_message
	_status.add_theme_color_override("font_color", UiTheme.DANGER)
	left.add_child(_status)

	# Coluna da direita: modos da escaramuça, por grupo.
	var modes := _section(body, "ESCARAMUÇA · MODOS DE JOGO")
	modes.get_parent().get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for g in GROUPS:
		var head := UiTheme.caption_label(g[0])
		head.add_theme_font_size_override("font_size", 13)
		head.add_theme_color_override("font_color", UiTheme.ACCENT)
		modes.add_child(head)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 10)
		modes.add_child(grid)
		for entry in g[1]:
			grid.add_child(_mode_card(entry[0], entry[1], entry[2]))

	var ver := UiTheme.caption_label("v%s · regras %d · simulação %d" % [SimConstants.GAME_VERSION, SimConstants.GAME_RULES_VERSION, SimConstants.SIMULATION_VERSION])
	ver.autowrap_mode = TextServer.AUTOWRAP_OFF
	ver.add_theme_font_size_override("font_size", 13)
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.position -= Vector2(16, 8)
	ver.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ver.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(ver)


## Cartão com título; devolve a caixa onde entra o conteúdo.
func _section(parent: Control, label: String) -> VBoxContainer:
	var card := PanelContainer.new()
	card.theme_type_variation = UiTheme.V_CARD
	parent.add_child(card)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	card.add_child(outer)
	var t := UiTheme.title_label(label, 20)
	outer.add_child(t)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	outer.add_child(box)
	return box


func _mode_card(mode_id: StringName, blurb: String, col: Color) -> Button:
	var name := "Jogo local (2 jogadores)" if mode_id == &"" else Loc.t(AppState.catalog.mode(mode_id).name_key)
	var b := Button.new()
	b.custom_minimum_size = Vector2(250, 70)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD
	b.text = "%s\n%s" % [name.to_upper(), blurb]
	b.add_theme_font_size_override("font_size", 15)
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.07, 0.1, 0.18, 0.92) if st == "normal" else (Color(0.11, 0.15, 0.26) if st == "hover" else col.darkened(0.6))
		sb.border_color = col.darkened(0.25) if st == "normal" else col
		sb.set_border_width_all(1 if st == "normal" else 2)
		sb.border_width_left = 8
		sb.set_corner_radius_all(12)
		sb.corner_detail = 8
		sb.set_content_margin_all(10)
		sb.content_margin_left = 16
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_color_override("font_color", UiTheme.TEXT)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.pressed.connect(func(): AppState.go_to_skirmish(mode_id if mode_id != &"" else &"mode.duel.classic", 2 if mode_id == &"" else 1))
	return b


func _on_continue() -> void:
	if not AppState.continue_match():
		_status.text = AppState.last_message
