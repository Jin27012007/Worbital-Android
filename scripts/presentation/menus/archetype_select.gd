extends Control
## Seleção do arquétipo planetário antes da partida (CONCEITO_BASE §7.6.3): mostra bônus,
## limitação, estrutura exclusiva, tecnologias características, estilo e contrajogo.
## Nenhuma doutrina é apresentada como superior.

var _selected: StringName = &""
var _cards: Dictionary = {}  # id -> Button
var _detail: RichTextLabel
var _opponent: OptionButton
var _opponent_ids: Array[StringName] = []
var _start_btn: Button


func _ready() -> void:
	theme = UiTheme.build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var catalog := AppState.catalog
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.05)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	add_child(margin)
	var root := VBoxContainer.new()
	margin.add_child(root)
	var title := Label.new()
	title.text = "Escolha o arquétipo do seu planeta"
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", UiTheme.ACCENT)
	root.add_child(title)
	var sub := Label.new()
	sub.text = "Cada especialização troca vantagens por custos. Nem todas começam armadas: quem começa sem arma precisa construir uma."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD
	sub.add_theme_font_size_override("font_size", 16)
	sub.modulate = Color(1, 1, 1, 0.75)
	root.add_child(sub)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)
	for aid in catalog.archetype_ids():
		var a := catalog.faction(aid)
		var b := Button.new()
		b.custom_minimum_size = Vector2(250, 112)
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD
		b.add_theme_font_size_override("font_size", 16)
		b.text = "%s%s\n%s" % [Loc.t(a.name_key), "" if a.prototype_core else "  · experimental", _start_text(catalog, a)]
		for st in ["normal", "hover", "pressed"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.1, 0.13, 0.22) if st != "pressed" else a.display_color.darkened(0.6)
			sb.border_color = a.display_color
			sb.set_border_width_all(2 if st != "pressed" else 4)
			sb.border_width_left = 8
			sb.set_corner_radius_all(8)
			sb.set_content_margin_all(10)
			b.add_theme_stylebox_override(st, sb)
		var captured := aid
		b.pressed.connect(func(): _select(captured))
		grid.add_child(b)
		_cards[aid] = b

	var detail_panel := PanelContainer.new()
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(detail_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_panel.add_child(scroll)
	_detail = RichTextLabel.new()
	_detail.bbcode_enabled = true
	_detail.fit_content = true
	_detail.scroll_active = false
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_theme_font_size_override("normal_font_size", 17)
	_detail.add_theme_font_size_override("bold_font_size", 17)
	scroll.add_child(_detail)

	var bottom := HBoxContainer.new()
	root.add_child(bottom)
	var back := UiTheme.big_button("Voltar", 60)
	back.custom_minimum_size.x = 160
	back.pressed.connect(func(): AppState.go_to_menu())
	bottom.add_child(back)
	var opp_label := Label.new()
	opp_label.text = "  Adversário (IA):"
	bottom.add_child(opp_label)
	_opponent = OptionButton.new()
	_opponent.custom_minimum_size = Vector2(260, 60)
	_opponent.focus_mode = Control.FOCUS_NONE
	_opponent.add_item("Aleatório")
	_opponent_ids.append(&"random")
	for aid in catalog.archetype_ids():
		_opponent.add_item(Loc.t(catalog.faction(aid).name_key))
		_opponent_ids.append(aid)
	bottom.add_child(_opponent)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(spacer)
	_start_btn = UiTheme.big_button("Iniciar partida »", 60)
	_start_btn.custom_minimum_size.x = 280
	_start_btn.add_theme_font_size_override("font_size", 24)
	_start_btn.pressed.connect(_on_start)
	bottom.add_child(_start_btn)

	var scenario := catalog.scenario(AppState.DEFAULT_SCENARIO)
	var default_id := scenario.planet_setups()[0].faction_archetype_id
	_select(default_id if _cards.has(default_id) else catalog.archetype_ids()[0])


func _start_text(catalog: ContentCatalog, a: FactionArchetype) -> String:
	var names: PackedStringArray = []
	var armed := false
	for sid in a.starting_structure_ids:
		var s := catalog.structure(StringName(sid))
		names.append(Loc.t(s.name_key))
		armed = armed or s.is_weapon()
	return "Começa com: %s%s" % [", ".join(names), "" if armed else " · sem arma"]


func _select(aid: StringName) -> void:
	_selected = aid
	for id in _cards:
		(_cards[id] as Button).button_pressed = id == aid
	var catalog := AppState.catalog
	var a := catalog.faction(aid)
	var excl := catalog.structure(a.exclusive_structure_id)
	var excl_cost: PackedStringArray = ["%d Metal" % excl.metal_cost]
	if excl.crystal_cost > 0:
		excl_cost.append("%d Cristal" % excl.crystal_cost)
	var techs: PackedStringArray = []
	for tid in a.signature_technology_ids:
		var t := catalog.technology(StringName(tid))
		techs.append("%s (%s %s) — %s" % [Loc.t(t.name_key), Loc.t("branch." + String(t.branch)), "I".repeat(t.tier), Loc.t(t.description_key)])
	var lines: PackedStringArray = []
	lines.append("[font_size=28][b][color=#%s]%s[/color][/b][/font_size]%s" % [a.display_color.to_html(false), Loc.t(a.name_key),
		"" if a.prototype_core else "   [color=#889](experimental: equilíbrio ainda não validado)[/color]"])
	lines.append("")
	lines.append("[color=#9f9][b]Bônus[/b][/color]  " + Loc.t(a.bonus_key))
	lines.append("[color=#f98][b]Limitação[/b][/color]  " + Loc.t(a.limitation_key))
	lines.append("[b]Início[/b]  " + _start_text(catalog, a))
	lines.append("[color=#c9f][b]Estrutura exclusiva[/b][/color]  %s (%s) — %s" % [Loc.t(excl.name_key), ", ".join(excl_cost), Loc.t(excl.description_key)])
	lines.append("[b]Tecnologias características[/b]\n  • " + "\n  • ".join(techs))
	lines.append("[b]Estilo[/b]  " + Loc.t(a.playstyle_key))
	lines.append("[b]Como o adversário responde[/b]  " + Loc.t(a.counterplay_key))
	_detail.text = "\n".join(lines)


func _on_start() -> void:
	AppState.start_new_match(-1, _selected, _opponent_ids[_opponent.selected])
