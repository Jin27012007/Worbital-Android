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
var _seed_label: Label
var _map_hint: Label
var _enemies: Stepper
var _planets: Stepper
var _humans: OptionButton
var _gov: LineEdit
var _gov2: LineEdit
var _gov2_row: Array[Control] = []
const MODES: Array[StringName] = [&"mode.duel.classic", &"mode.duel.points", &"mode.duel.control", &"mode.free_combat",
	&"mode.survival", &"mode.economic_domination", &"mode.incursion",
	&"mode.incursion_triple"]
const DIFFICULTIES: Array[StringName] = [&"ai.profile.trainee", &"ai.profile.standard", &"ai.profile.veteran"]


## Seletor numérico para o polegar: [−] valor [+] (substitui o SpinBox, pequeno demais no toque).
class Stepper extends HBoxContainer:
	signal value_changed(v: float)
	var min_value: float = 0.0:
		set(v):
			min_value = v
			_refresh()
	var max_value: float = 10.0
	var value: float = 0.0:
		set(v):
			var nv := clampf(v, min_value, max_value)
			var changed := nv != value
			value = nv
			_refresh()
			if changed:
				value_changed.emit(value)
	var _label: Label
	var _minus: Button
	var _plus: Button

	func _init(lo: float, hi: float, v: float) -> void:
		add_theme_constant_override("separation", 6)
		_minus = UiTheme.big_button("−", 52)
		_minus.custom_minimum_size.x = 56
		_minus.pressed.connect(func(): value = value - 1)
		add_child(_minus)
		_label = Label.new()
		_label.custom_minimum_size = Vector2(44, 0)
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.add_theme_font_size_override("font_size", 24)
		add_child(_label)
		_plus = UiTheme.big_button("+", 52)
		_plus.custom_minimum_size.x = 56
		_plus.pressed.connect(func(): value = value + 1)
		add_child(_plus)
		max_value = hi
		min_value = lo
		value = v
		_refresh()

	func _refresh() -> void:
		if _label == null:
			return
		if value < min_value:
			value = min_value
		_label.text = str(int(value))
		_minus.disabled = value <= min_value
		_plus.disabled = value >= max_value


func _ready() -> void:
	theme = UiTheme.build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var catalog := AppState.catalog
	_mission = AppState.pending_mission
	add_child(UiTheme.backdrop(11.0))
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)
	var title := UiTheme.title_label("Briefing · " + Loc.t(_mission.name_key) if _mission != null else "Prepare seu planeta", 34)
	root.add_child(title)
	var sub := UiTheme.caption_label("Escolha um arquétipo: cada especialização troca vantagens por custos. Nem todas começam armadas.")
	if _mission != null:
		var mode_def := catalog.mode(_mission.mode_id)
		sub.text = "%s\n%s\n%s · Modo: %s" % [Loc.t(_mission.context_key), Loc.t(_mission.briefing_key), Loc.t(_mission.restrictions_key), Loc.t(mode_def.name_key)]
	sub.add_theme_font_size_override("font_size", 16)
	root.add_child(sub)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	root.add_child(body)
	# Coluna 1: cartões dos arquétipos.
	# Com muitos arquétipos os cartões ficam mais baixos e a coluna rola.
	var cards_scroll := ScrollContainer.new()
	cards_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cards_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(cards_scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_scroll.add_child(grid)
	var allowed := catalog.archetype_ids() if _mission == null else AppState.get_campaign().allowed_archetypes(catalog, _mission)
	var card_h := 100.0 if allowed.size() <= 6 else 78.0
	cards_scroll.custom_minimum_size = Vector2(212 * 2 + 8, 0)
	for aid in allowed:
		var a := catalog.faction(aid)
		var b := Button.new()
		b.custom_minimum_size = Vector2(212, card_h)
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD
		b.add_theme_font_size_override("font_size", 15)
		b.text = "%s%s\n%s" % [Loc.t(a.name_key).to_upper(), "  · exp." if not a.prototype_core else "", _start_text(catalog, a)]
		for st in ["normal", "hover", "pressed", "hover_pressed"]:
			var on: bool = st == "pressed" or st == "hover_pressed"
			var sb := StyleBoxFlat.new()
			sb.bg_color = a.display_color.darkened(0.62) if on else Color(0.07, 0.1, 0.18, 0.92 if st == "normal" else 1.0)
			if st == "hover":
				sb.bg_color = Color(0.11, 0.15, 0.26)
			sb.border_color = a.display_color if on else a.display_color.darkened(0.35)
			sb.set_border_width_all(3 if on else 1)
			sb.border_width_left = 10
			sb.set_corner_radius_all(14)
			sb.corner_detail = 10
			sb.set_content_margin_all(12)
			sb.shadow_color = Color(a.display_color.r, a.display_color.g, a.display_color.b, 0.35) if on else Color(0, 0, 0, 0.3)
			sb.shadow_size = 10 if on else 4
			b.add_theme_stylebox_override(st, sb)
		b.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
		b.add_theme_color_override("font_pressed_color", Color.WHITE)
		b.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
		var captured := aid
		b.pressed.connect(func(): _select(captured))
		grid.add_child(b)
		_cards[aid] = b

	# Coluna 2: ficha do arquétipo.
	var detail_panel := PanelContainer.new()
	detail_panel.theme_type_variation = UiTheme.V_CARD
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
	_detail.add_theme_font_size_override("normal_font_size", 16)
	_detail.add_theme_font_size_override("bold_font_size", 16)
	_detail.add_theme_constant_override("line_separation", 3)
	scroll.add_child(_detail)

	# Coluna 3: configuração da partida.
	var cfg_panel := PanelContainer.new()
	cfg_panel.theme_type_variation = UiTheme.V_CARD
	cfg_panel.custom_minimum_size.x = 372
	body.add_child(cfg_panel)
	var cfg_scroll := ScrollContainer.new()
	cfg_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cfg_panel.add_child(cfg_scroll)
	var cfg := VBoxContainer.new()
	cfg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cfg_scroll.add_child(cfg)
	var cfg_title := UiTheme.title_label("Partida", 22)
	cfg.add_child(cfg_title)
	# Nome do governo (lembrado entre partidas), com sugestão sorteada.
	cfg.add_child(_lbl("Nome do seu governo"))
	var gov_row := HBoxContainer.new()
	gov_row.add_theme_constant_override("separation", 8)
	cfg.add_child(gov_row)
	_gov = _name_edit(AppState.government_name)
	gov_row.add_child(_gov)
	var dice := UiTheme.big_button("Sortear", 52)
	dice.custom_minimum_size.x = 96
	dice.add_theme_font_size_override("font_size", 16)
	dice.pressed.connect(func(): _gov.text = GovernmentNames.suggest(int(Time.get_ticks_usec())))
	gov_row.add_child(dice)

	var bottom := HBoxContainer.new()
	root.add_child(bottom)
	var back := UiTheme.styled_button("‹  Voltar", UiTheme.V_GHOST, 62)
	back.custom_minimum_size.x = 170
	back.pressed.connect(func(): AppState.go_to_campaign() if _mission != null else AppState.go_to_menu())
	bottom.add_child(back)
	if _mission != null:
		var info := UiTheme.caption_label("Adversário: %s\nIA: %s" % [Loc.t(catalog.faction(_mission.ai_archetype_id).name_key), Loc.t(catalog.ai_profile(_mission.ai_profile_id).name_key)])
		info.add_theme_font_size_override("font_size", 18)
		cfg.add_child(info)
	else:
		var form := GridContainer.new()
		form.columns = 2
		cfg.add_child(form)
		form.add_child(_lbl("Mapa"))
		_map = _option(0)
		for sid in AppState.SKIRMISH_SCENARIOS:
			_map.add_item(Loc.t(catalog.scenario(sid).name_key))
		_map.item_selected.connect(func(_i): _on_map_changed())
		form.add_child(_map)
		form.add_child(_lbl("Modo"))
		_mode = _option(0)
		for mid in MODES:
			_mode.add_item(Loc.t(catalog.mode(mid).name_key))
		form.add_child(_mode)
		form.add_child(_lbl("IA"))
		_difficulty = _option(0)
		for pid in DIFFICULTIES:
			_difficulty.add_item(Loc.t(catalog.ai_profile(pid).name_key))
		_difficulty.select(1)
		form.add_child(_difficulty)
		form.add_child(_lbl("Rivais"))
		_opponent = _option(0)
		_opponent.add_item("Aleatório")
		_opponent_ids.append(&"random")
		for aid in catalog.archetype_ids():
			_opponent.add_item(Loc.t(catalog.faction(aid).name_key))
			_opponent_ids.append(aid)
		form.add_child(_opponent)
		form.add_child(_lbl("Jogadores"))
		_humans = _option(0)
		_humans.add_item("1 (contra IA)")
		_humans.add_item("2 no aparelho")
		_humans.item_selected.connect(func(_i): _on_humans_changed())
		form.add_child(_humans)
		var g2l := _lbl("Governo 2")
		form.add_child(g2l)
		_gov2 = _name_edit(AppState.government_name_2 if not AppState.government_name_2.is_empty() else GovernmentNames.suggest(7))
		form.add_child(_gov2)
		_gov2_row = [g2l, _gov2]
		# Customização do sistema: quantidade de inimigos e de planetas (todos contra todos).
		form.add_child(_lbl("Inimigos"))
		_enemies = _spin(1, ScenarioDefinition.MAX_PARTICIPANTS - 1, 1)
		form.add_child(_enemies)
		form.add_child(_lbl("Planetas"))
		_planets = _spin(2, ScenarioDefinition.MAX_PLANETS, 2)
		form.add_child(_planets)
		_seed_label = _lbl("Seed")
		form.add_child(_seed_label)
		_seed = SpinBox.new()
		_seed.min_value = 1
		_seed.max_value = 999999
		_seed.value = 1 + int(Time.get_unix_time_from_system()) % 9999
		_seed.custom_minimum_size = Vector2(0, 52)
		_seed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_seed.get_line_edit().add_theme_font_size_override("font_size", 20)
		form.add_child(_seed)
		_enemies.value_changed.connect(func(_v): _on_custom_changed())
		_planets.value_changed.connect(func(_v): _on_custom_changed())
		_map_hint = UiTheme.caption_label("")
		_map_hint.add_theme_font_size_override("font_size", 14)
		cfg.add_child(_map_hint)
		var custom_hint := UiTheme.caption_label("Mais de um inimigo: todos contra todos. Planetas além dos participantes ficam neutros (obstáculos e gravidade).")
		custom_hint.add_theme_font_size_override("font_size", 13)
		custom_hint.modulate = Color(1, 1, 1, 0.8)
		cfg.add_child(custom_hint)
		# Modo escolhido no menu principal (Controle precisa de mapa com planetoide).
		var mi := MODES.find(AppState.pending_mode_id)
		if AppState.pending_mode_id == &"mode.duel.control":
			_map.select(AppState.SKIRMISH_SCENARIOS.find(&"scenario.duel.belt"))
		_on_map_changed()
		if mi >= 0:
			_mode.select(mi)
		_humans.select(1 if AppState.pending_humans >= 2 else 0)
		_on_humans_changed()
		var mode_name := Loc.t(catalog.mode(MODES[_mode.selected]).name_key)
		title.text = "Prepare seu planeta · %s" % (mode_name if AppState.pending_humans < 2 else "Jogo local")
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(spacer)
	_start_btn = UiTheme.styled_button("Iniciar partida  »", UiTheme.V_PRIMARY, 62)
	_start_btn.custom_minimum_size.x = 320
	_start_btn.add_theme_font_size_override("font_size", 24)
	_start_btn.pressed.connect(_on_start)
	bottom.add_child(_start_btn)

	var scenario := catalog.scenario(AppState.DEFAULT_SCENARIO)
	var default_id := scenario.planet_setups()[0].faction_archetype_id
	_select(default_id if _cards.has(default_id) else allowed[0])
	if _mission != null:
		_start_btn.text = "Iniciar missão  »"


func _name_edit(value: String) -> LineEdit:
	var e := LineEdit.new()
	e.text = value
	e.placeholder_text = GovernmentNames.DEFAULT_NAME
	e.max_length = GovernmentNames.MAX_LENGTH
	e.custom_minimum_size = Vector2(0, 52)
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.add_theme_font_size_override("font_size", 19)
	e.select_all_on_focus = true
	return e


func _on_humans_changed() -> void:
	for c in _gov2_row:
		c.visible = _humans.selected == 1


func _lbl(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	l.add_theme_font_size_override("font_size", 17)
	return l


func _spin(lo: int, hi: int, value: int) -> Stepper:
	return Stepper.new(lo, hi, value)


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
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.clip_text = true
	o.add_theme_font_size_override("font_size", 18)
	o.focus_mode = Control.FOCUS_NONE
	return o


func _on_map_changed() -> void:
	var sid := AppState.SKIRMISH_SCENARIOS[_map.selected]
	var custom := _is_custom()
	_map.disabled = custom
	_seed.visible = custom or sid == AppState.PROCEDURAL_SCENARIO
	_seed_label.visible = _seed.visible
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
	# O nome do 2º governo só muda quando há dois jogadores; vazio vira uma sugestão.
	var second := AppState.government_name_2
	if _gov2 != null and _humans.selected == 1:
		second = _gov2.text if not GovernmentNames.clean(_gov2.text).is_empty() else GovernmentNames.suggest(7)
	AppState.set_government_names(_gov.text, second)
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
