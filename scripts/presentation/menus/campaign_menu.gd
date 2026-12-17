extends Control
## Campanha roteirizada (CAMPANHA P0/P1): introdução, missões com pré-requisitos,
## consequências acumuladas e histórico. Selecionar uma missão abre o briefing.

var _reset_armed: bool = false


func _ready() -> void:
	theme = UiTheme.build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var catalog := AppState.catalog
	var cs := AppState.get_campaign()
	var cdef := catalog.campaign(cs.campaign_id)
	add_child(UiTheme.backdrop(7.0))
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)
	var root := VBoxContainer.new()
	margin.add_child(root)
	root.add_theme_constant_override("separation", 12)
	root.add_child(UiTheme.title_label("Campanha · " + Loc.t(cdef.name_key)))
	var intro := UiTheme.caption_label(Loc.t(cs.epilogue_key(catalog)) if cs.is_finished(catalog) else Loc.t(cdef.intro_key))
	intro.add_theme_font_size_override("font_size", 16)
	root.add_child(intro)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	root.add_child(body)
	var list_scroll := ScrollContainer.new()
	list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.size_flags_stretch_ratio = 1.6
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(list_scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.add_child(list)
	for mid in cdef.mission_ids:
		var m := catalog.mission(StringName(mid))
		var done: Dictionary = cs.completed.get(String(mid), {})
		var unlocked := cs.is_unlocked(m, catalog) and (cs.ending_mission(catalog) == null or cs.is_completed(m.definition_id))
		var status := ""
		var other := cs.choice_taken_instead(m, catalog)
		if cs.is_completed(m.definition_id):
			status = "✔ concluída na rodada %d · %d secundário(s)" % [int(done["round"]), int(done["secondary"])]
		elif other != null:
			status = "caminho não escolhido (você seguiu %s)" % Loc.t(other.name_key)
		elif cs.ending_mission(catalog) != null:
			status = "campanha encerrada"
		elif not String(m.branch_group).is_empty() and cs.is_unlocked(m, catalog):
			status = "ESCOLHA · disponível — vencer esta fecha a outra rota"
		elif not unlocked:
			var reqs: PackedStringArray = []
			for r in m.requires_mission_ids:
				reqs.append(Loc.t(catalog.mission(StringName(r)).name_key))
			status = "bloqueada · exige " + ", ".join(reqs)
		elif done.get("outcome", "") == "defeat":
			status = "disponível · última tentativa: derrota"
		else:
			status = "disponível"
		var b := UiTheme.big_button("%s\n%s · %s" % [Loc.t(m.name_key).to_upper(), Loc.t(m.description_key), status], 84)
		if unlocked and not cs.is_completed(m.definition_id) and other == null and cs.ending_mission(catalog) == null:
			b.theme_type_variation = UiTheme.V_PRIMARY
		b.add_theme_font_size_override("font_size", 16)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD
		b.disabled = not unlocked
		var captured := m
		b.pressed.connect(func(): AppState.open_mission_briefing(captured))
		list.add_child(b)

	var side := PanelContainer.new()
	side.theme_type_variation = UiTheme.V_CARD
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(side)
	var info := RichTextLabel.new()
	info.bbcode_enabled = true
	info.add_theme_font_size_override("normal_font_size", 16)
	info.add_theme_font_size_override("bold_font_size", 16)
	side.add_child(info)
	var l: PackedStringArray = []
	l.append("[b][color=#c9f]Consequências acumuladas[/color][/b]")
	l.append("Metal inicial: +%d (máx. %d)" % [cs.bonus_metal, cdef.max_bonus_metal])
	l.append("Cristal inicial: +%d (máx. %d)" % [cs.bonus_crystal, cdef.max_bonus_crystal])
	var techs: PackedStringArray = []
	for t in cs.bonus_techs:
		techs.append(Loc.def_name(catalog, StringName(t)))
	l.append("Tecnologias mantidas: " + (", ".join(techs) if techs.size() > 0 else "nenhuma"))
	l.append("[color=#889]O teto evita que uma vitória antiga decida sozinha a missão seguinte.[/color]")
	l.append("")
	l.append("[b][color=#c9f]Histórico[/color][/b]")
	if cs.history.is_empty():
		l.append("[color=#889]Nenhuma missão jogada.[/color]")
	for i in range(cs.history.size() - 1, maxi(-1, cs.history.size() - 9), -1):
		var h: Dictionary = cs.history[i]
		var m := catalog.mission(StringName(h["mission"]))
		l.append("%s — [color=%s]%s[/color] (rodada %d)" % [Loc.t(m.name_key), "#9f9" if h["outcome"] == "victory" else "#f98",
			"vitória" if h["outcome"] == "victory" else "derrota", int(h["round"])])
	if cs.is_finished(catalog):
		l.append("")
		var em := cs.ending_mission(catalog)
		l.append("[b][color=#9f9]Campanha concluída![/color][/b]" + (" Final: %s" % Loc.t(em.name_key) if em != null else ""))
	info.text = "\n".join(l)

	var bottom := HBoxContainer.new()
	root.add_child(bottom)
	var back := UiTheme.styled_button("‹  Voltar", UiTheme.V_GHOST, 62)
	back.custom_minimum_size.x = 180
	back.pressed.connect(func(): AppState.go_to_menu())
	bottom.add_child(back)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(spacer)
	var reset := UiTheme.styled_button("Reiniciar campanha", UiTheme.V_DANGER, 62)
	reset.custom_minimum_size.x = 260
	reset.pressed.connect(func():
		if not _reset_armed:
			_reset_armed = true
			reset.text = "Confirmar: apagar progresso?"
			return
		AppState.reset_campaign()
		AppState.go_to_campaign())
	bottom.add_child(reset)
