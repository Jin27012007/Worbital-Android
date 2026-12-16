extends Control
## Seleção do arquétipo planetário antes da partida (CONCEITO_BASE §7.6.3): mostra bônus,
## limitação, estrutura exclusiva, tecnologias características, estilo e contrajogo.
## Nenhuma doutrina é apresentada como superior.
## Também serve de briefing de missão (AppState.pending_mission) e de configuração da escaramuça
## (mapa, modo, dificuldade e seed da arena procedural).

var _selected: StringName = &""
var _cards: Dictionary = {}  # id -> Button
var _detail: RichTextLabel
var _opponent: OptionButton
var _opponent_ids: Array[StringName] = []
var _start_btn: Button
var _mission: MissionDefinition = null
var _map: OptionButton
var _mode: OptionButton
var _difficulty: OptionButton
var _seed: SpinBox
var _map_hint: Label
var _enemies: SpinBox
var _planets: SpinBox
var _humans: OptionButton
const MODES: Array[StringName] = [&"mode.duel.classic", &"mode.duel.points", &"mode.duel.control", &"mode.free_combat",
	&"mode.survival", &"mode.economic_domination"]
const DIFFICULTIES: Array[StringName] = [&"ai.profile.trainee", &"ai.profile.standard", &"ai.profile.veteran"]


func _ready() -> void:
	theme = UiTheme.build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var catalog := AppState.catalog
	_mission = AppState.pending_mission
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
	title.text = "Briefing · " + Loc.t(_mission.name_key) if _mission != null else "Escolha o arquétipo do seu planeta"
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", UiTheme.ACCENT)
	root.add_child(title)
	var sub := Label.new()
	sub.text = "Cada especialização troca vantagens por custos. Nem todas começam armadas: quem começa sem arma precisa construir uma."
	if _mission != null:
		var mode_def := catalog.mode(_mission.mode_id)
		sub.text = "%s\n%s\n%s · Modo: %s" % [Loc.t(_mission.context_key), Loc.t(_mission.briefing_key), Loc.t(_mission.restrictions_key), Loc.t(mode_def.name_key)]
		sub.modulate = Color(1, 1, 1, 0.9)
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
	var allowed := catalog.archetype_ids() if _mission == null else AppState.get_campaign().allowed_archetypes(catalog, _mission)
	for aid in allowed:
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
	back.pressed.connect(func(): AppState.go_to_campaign() if _mission != null else AppState.go_to_menu())
	bottom.add_child(back)
	if _mission != null:
		var info := Label.new()
		info.text = "  Adversário: %s · IA %s" % [Loc.t(catalog.faction(_mission.ai_archetype_id).name_key), Loc.t(catalog.ai_profile(_mission.ai_profile_id).name_key)]
		bottom.add_child(info)
	else:
		# Linha de configuração da escaramuça
		var opts := HBoxContainer.new()
		root.add_child(opts)
		root.move_child(opts, root.get_child_count() - 2)
		opts.add_child(_lbl("Mapa:"))
		_map = _option(260)
		for sid in AppState.SKIRMISH_SCENARIOS:
			_map.add_item(Loc.t(catalog.scenario(sid).name_key))
		_map.item_selected.connect(func(_i): _on_map_changed())
		opts.add_child(_map)
		_seed = SpinBox.new()
		_seed.min_value = 1
		_seed.max_value = 999999
		_seed.value = 1 + int(Time.get_unix_time_from_system()) % 9999
		_seed.prefix = "seed"
		_seed.custom_minimum_size = Vector2(150, 52)
		opts.add_child(_seed)
		opts.add_child(_lbl("Modo:"))
		_mode = _option(220)
		for mid in MODES:
			_mode.add_item(Loc.t(catalog.mode(mid).name_key))
		opts.add_child(_mode)
		opts.add_child(_lbl("IA:"))
		_difficulty = _option(150)
		for pid in DIFFICULTIES:
			_difficulty.add_item(Loc.t(catalog.ai_profile(pid).name_key))
		_difficulty.select(1)
		opts.add_child(_difficulty)
		# Customização do sistema: quantidade de inimigos e de planetas (todos contra todos).
		var custom := HBoxContainer.new()
		custom.add_theme_constant_override("separation", 10)
		root.add_child(custom)
		root.move_child(custom, root.get_child_count() - 2)
		custom.add_child(_lbl("Inimigos:"))
		_enemies = _spin(1, ScenarioDefinition.MAX_PARTICIPANTS - 1, 1)
		custom.add_child(_enemies)
		custom.add_child(_lbl("  Planetas no sistema:"))
		_planets = _spin(2, ScenarioDefinition.MAX_PLANETS, 2)
		custom.add_child(_planets)
		custom.add_child(_lbl("  Jogadores:"))
		_humans = _option(250)
		_humans.add_item("1 (contra IA)")
		_humans.add_item("2 no mesmo aparelho")
		custom.add_child(_humans)
		var custom_hint := Label.new()
		custom_hint.text = "  Mais de um inimigo: todos contra todos. Planetas além dos participantes ficam neutros (obstáculos e gravidade)."
		custom_hint.autowrap_mode = TextServer.AUTOWRAP_WORD
		custom_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_hint.add_theme_font_size_override("font_size", 14)
		custom_hint.modulate = Color(1, 1, 1, 0.65)
		custom.add_child(custom_hint)
		_enemies.value_changed.connect(func(_v): _on_custom_changed())
		_planets.value_changed.connect(func(_v): _on_custom_changed())
		_map_hint = Label.new()
		_map_hint.autowrap_mode = TextServer.AUTOWRAP_WORD
		_map_hint.add_theme_font_size_override("font_size", 14)
		_map_hint.modulate = Color(1, 1, 1, 0.65)
		root.add_child(_map_hint)
		root.move_child(_map_hint, root.get_child_count() - 2)
		_on_map_changed()
		var opp_label := Label.new()
		opp_label.text = "  Adversários (IA):"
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
	_select(default_id if _cards.has(default_id) else allowed[0])
	if _mission != null:
		_start_btn.text = "Iniciar missão »"


func _lbl(text: String) -> Label:
	var l := Label.new()
	l.text = text
	return l


func _spin(lo: int, hi: int, value: int) -> SpinBox:
	var sp := SpinBox.new()
	sp.min_value = lo
	sp.max_value = hi
	sp.step = 1
	sp.value = value
	sp.custom_minimum_size = Vector2(130, 52)
	return sp


func _is_custom() -> bool:
	return _enemies != null and (int(_enemies.value) != 1 or int(_planets.value) != 2)


## Planetas >= participantes; mapa customizado é sempre gerado pela seed.
func _on_custom_changed() -> void:
	var participants := int(_enemies.value) + 1
	_planets.min_value = participants
	if _planets.value < participants:
		_planets.value = participants
	_on_map_changed()


func _option(w: int) -> OptionButton:
	var o := OptionButton.new()
	o.custom_minimum_size = Vector2(w, 52)
	o.focus_mode = Control.FOCUS_NONE
	return o


func _on_map_changed() -> void:
	var sid := AppState.SKIRMISH_SCENARIOS[_map.selected]
	var custom := _is_custom()
	_map.disabled = custom
	_seed.visible = custom or sid == AppState.PROCEDURAL_SCENARIO
	_map_hint.text = Loc.t(AppState.catalog.scenario(sid).description_key)
	if custom:
		_map_hint.text = "Sistema customizado, gerado pela seed: %d participantes (você e %d IA) e %d planeta(s) neutro(s), com cinturão e planetoide." % [
			int(_enemies.value) + 1, int(_enemies.value), int(_planets.value) - int(_enemies.value) - 1]
	# Controle exige planetoide: o duelo clássico não tem corpos menores.
	_mode.set_item_disabled(2, not custom and (sid == &"scenario.duel.two_planets" or sid == &"scenario.duel.storm"))
	if _mode.is_item_disabled(_mode.selected):
		_mode.select(0)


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
	if _mission != null:
		AppState.start_mission(_mission, _selected)
		return
	var sid := AppState.SKIRMISH_SCENARIOS[_map.selected]
	var options := {"mode_id": String(MODES[_mode.selected]), "ai_profile_id": String(DIFFICULTIES[_difficulty.selected])}
	var root_seed := -1
	if _is_custom():
		sid = AppState.PROCEDURAL_SCENARIO
		options["participants"] = int(_enemies.value) + 1
		options["neutral_planets"] = int(_planets.value) - int(_enemies.value) - 1
	if _humans.selected == 1:
		options["humans"] = 2  # o segundo participante passa a ser uma pessoa (hotseat)
	if sid == AppState.PROCEDURAL_SCENARIO:
		root_seed = int(_seed.value)
		options["arena_seed"] = root_seed
	AppState.start_new_match(root_seed, _selected, _opponent_ids[_opponent.selected], sid, options)
