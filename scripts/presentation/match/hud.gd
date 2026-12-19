extends Control
## HUD tático (apresentação). Emite intenções; o controlador converte em comandos.

signal fire_requested
## Botão MIRAR: liga/desliga o modo de mira (o disparo é um toque duplo na vista).
signal aim_toggle_requested
signal sector_selected(index: int)
signal repair_requested
signal build_requested(structure_id: StringName)
signal research_requested(technology_id: StringName)
signal recycle_requested(structure_id: StringName)
signal weapon_selected(weapon_id: StringName)
signal surrender_requested
signal camera_reset_requested
signal pass_requested
signal menu_requested
signal skip_requested
signal aim_slider_changed(angle_rad: float, power: float)
signal new_match_requested
signal ammo_selected(ammo_id: StringName)
signal launch_requested(ship_definition_id: StringName, target_body_id: StringName)
signal structure_repair_requested(structure_id: StringName)
signal diplomacy_requested(command_type: StringName, payload: Dictionary)
signal campaign_requested
signal speed_toggle_requested
signal research_pause_requested

var top_label: Label
var clock_label: Label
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
var speed_btn: Button
var thinking_label: Label
var research_pause_btn: Button
var research_status_label: RichTextLabel
var trade_buttons: Array[Button] = []
var proposal_accept_btn: Button
var surrender_btn: Button
var build_buttons: Dictionary = {}  # StringName -> Button
var research_buttons: Dictionary = {}
## Hotseat: cria as exclusivas de todos os arquétipos (o controlador mostra só as do jogador da vez).
const ALL_ARCHETYPES: StringName = &"*"
var handoff_panel: PanelContainer
var handoff_label: Label
signal handoff_confirmed
## Ofertas prontas de comércio (DIPLOMACIA P1): o destinatário aceita ou recusa.
const TRADE_PRESETS: Array[Dictionary] = [
	{"kind": "trade", "give_resource": "resource.metal", "give_amount": 40, "get_resource": "resource.crystal", "get_amount": 10},
	{"kind": "trade", "give_resource": "resource.energy", "give_amount": 30, "get_resource": "resource.metal", "get_amount": 30},
	{"kind": "trade", "give_resource": "resource.crystal", "give_amount": 8, "get_resource": "resource.metal", "get_amount": 30},
	{"kind": "trade", "give_resource": "resource.metal", "give_amount": 30, "get_resource": "resource.science_data", "get_amount": 12},
]
const PlanetMinimap := preload("res://scripts/presentation/match/planet_minimap.gd")
var minimap: PlanetMinimap
var slot_info: RichTextLabel
## Modo de mira ligado: mostra o painel de ângulo/potência.
var aim_mode: bool = false
var structures_box: VBoxContainer
var events_label: RichTextLabel
var doctrine_label: RichTextLabel
var intel_label: RichTextLabel
var tab_buttons: Array[Button] = []
var pages: Array[Control] = []
var actions_box: VBoxContainer
var right_panel: PanelContainer
var bottom_panel: PanelContainer
var top_panel: PanelContainer
var result_panel: PanelContainer
var result_label: Label
var toast_label: Label
var ammo_box: GridContainer
var ammo_section: Label
var planet_sheet_label: RichTextLabel
var fleet_box: VBoxContainer
var transit_label: RichTextLabel
var bodies_label: RichTextLabel
var target_option: OptionButton
var target_ids: Array[StringName] = []
var launch_buttons: Dictionary = {}  # ship def id -> Button
var mode_label: RichTextLabel
var score_label: RichTextLabel
var objectives_label: RichTextLabel
var diplomacy_label: RichTextLabel
var truce_btn: Button
var war_btn: Button
## Alianças (3+ participantes): com quem, propor e romper.
var ally_option: OptionButton
var ally_ids: Array[StringName] = []
var ally_btn: Button
var break_ally_btn: Button
var proposal_panel: PanelContainer
var proposal_label: Label
var result_detail: RichTextLabel
var result_again_btn: Button
var result_campaign_btn: Button
var _toast_time: float = 0.0
## Botões − / + da mira: segurar repete o passo (toque fino sem precisar acertar a alça do slider).
var _repeat_slider: HSlider = null
var _repeat_step: float = 0.0
var _repeat_wait: float = 0.0
const RIGHT_W: int = 392
## Altura da doca fixa (MIRAR + reparar/passar).
const DOCK_H: int = 150
const SHEET_W: int = 340
const TAB_TITLES: PackedStringArray = ["Ações", "Construir", "Pesquisa", "Planeta", "Frota", "Placar"]
var dock_panel: PanelContainer
var page_scroll: TouchScroll
var drawer_btn: Button
var drawer_open: bool = true
## Gaveta recolhida automaticamente pela mira (reabre ao sair dela).
var _drawer_auto_closed: bool = false
## Ficha do cartão tocado: título, texto, confirmar e fechar.
var sheet_panel: PanelContainer
var sheet_title: Label
var sheet_body: RichTextLabel
var sheet_confirm: Button
var sheet_card: ActionCard = null
## Qualquer toque no painel (o som de interface usa).
signal ui_tapped
const AIM_W: int = 640              # largura do painel de mira (canto inferior esquerdo)
const LOG_W: int = 400
var log_panel: PanelContainer
var result_dim: ColorRect
const REPEAT_DELAY_S: float = 0.35
const REPEAT_EVERY_S: float = 0.05
var _suppress_slider: bool = false


func build(catalog: ContentCatalog, player_archetype_id: StringName) -> void:
	theme = UiTheme.build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Barra superior
	top_panel = PanelContainer.new()
	top_panel.anchor_right = 1.0
	top_panel.offset_left = 6
	top_panel.offset_right = -6
	top_panel.offset_top = 4
	top_panel.offset_bottom = 54
	add_child(top_panel)
	var top := HBoxContainer.new()
	top_panel.add_child(top)
	top_label = Label.new()
	top_label.custom_minimum_size = Vector2(200, 0)
	top_label.add_theme_font_size_override("font_size", 18)
	top.add_child(top_label)
	clock_label = Label.new()
	clock_label.custom_minimum_size = Vector2(0, 0)
	clock_label.add_theme_font_size_override("font_size", 18)
	clock_label.tooltip_text = "Relógio da partida: ao zerar, a estrela entra em fúria solar"
	top.add_child(clock_label)
	res_label = RichTextLabel.new()
	res_label.bbcode_enabled = true
	res_label.fit_content = true
	res_label.scroll_active = false
	res_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	res_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	res_label.add_theme_font_size_override("normal_font_size", 17)
	res_label.add_theme_font_size_override("bold_font_size", 17)
	res_label.clip_contents = true
	top.add_child(res_label)
	var view_btn := UiTheme.styled_button("Ver sistema", UiTheme.V_GHOST, 40)
	view_btn.add_theme_font_size_override("font_size", 17)
	view_btn.custom_minimum_size.x = 124
	view_btn.pressed.connect(func(): camera_reset_requested.emit())
	top.add_child(view_btn)
	var menu_btn := UiTheme.styled_button("Salvar e sair", UiTheme.V_GHOST, 40)
	menu_btn.add_theme_font_size_override("font_size", 17)
	menu_btn.custom_minimum_size.x = 124
	menu_btn.pressed.connect(func(): menu_requested.emit())
	top.add_child(menu_btn)

	# Painel direito, feito para o polegar: uma gaveta (estado, abas e conteúdo rolável por
	# toque) e, embaixo, a doca fixa com MIRAR, reparar e passar. A gaveta recolhe para liberar
	# a vista; ao mirar ela recolhe sozinha.
	dock_panel = PanelContainer.new()
	dock_panel.anchor_left = 1.0
	dock_panel.anchor_right = 1.0
	dock_panel.anchor_top = 1.0
	dock_panel.anchor_bottom = 1.0
	dock_panel.offset_left = -RIGHT_W - 6
	dock_panel.offset_right = -6
	dock_panel.offset_top = -DOCK_H - 6
	dock_panel.offset_bottom = -6
	add_child(dock_panel)
	right_panel = PanelContainer.new()
	right_panel.anchor_left = 1.0
	right_panel.anchor_right = 1.0
	right_panel.anchor_top = 0.0
	right_panel.anchor_bottom = 1.0
	right_panel.offset_left = -RIGHT_W - 6
	right_panel.offset_right = -6
	right_panel.offset_top = 58
	right_panel.offset_bottom = -DOCK_H - 12
	add_child(right_panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	right_panel.add_child(outer)
	status_label = RichTextLabel.new()
	status_label.bbcode_enabled = true
	status_label.fit_content = true
	status_label.scroll_active = false
	status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_label.add_theme_font_size_override("normal_font_size", 14)
	status_label.add_theme_font_size_override("bold_font_size", 14)
	status_label.add_theme_constant_override("line_separation", 1)
	outer.add_child(status_label)
	var tabs := GridContainer.new()
	tabs.columns = 3
	tabs.add_theme_constant_override("h_separation", 6)
	tabs.add_theme_constant_override("v_separation", 6)
	outer.add_child(tabs)
	page_scroll = TouchScroll.new()
	page_scroll.tapped.connect(func(_c): ui_tapped.emit())
	outer.add_child(page_scroll)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 6)
	page_scroll.set_content(stack)
	for title in TAB_TITLES:
		var tb := UiTheme.styled_button(title, UiTheme.V_TAB, 50)
		tb.add_theme_font_size_override("font_size", 16)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.toggle_mode = true
		var idx := tab_buttons.size()
		tb.pressed.connect(func(): show_tab(idx))
		tb.set_meta("sfx", "ui_tab")
		tabs.add_child(tb)
		tab_buttons.append(tb)
		var page := VBoxContainer.new()
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.add_theme_constant_override("separation", 6)
		stack.add_child(page)
		pages.append(page)
	actions_box = pages[0]
	_build_sheet(self)

	# Doca: MIRAR em destaque e, abaixo, reparar e passar o turno.
	var footer := VBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	dock_panel.add_child(footer)
	fire_btn = UiTheme.styled_button("MIRAR", UiTheme.V_PRIMARY, 68)
	fire_btn.add_theme_font_size_override("font_size", 19)
	fire_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fire_btn.pressed.connect(func(): aim_toggle_requested.emit())
	fire_btn.set_meta("sfx", "")  # mira liga/desliga com som próprio
	footer.add_child(fire_btn)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	footer.add_child(row)
	repair_btn = UiTheme.big_button("Reparar núcleo", 58)
	repair_btn.add_theme_font_size_override("font_size", 15)
	repair_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	repair_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	repair_btn.pressed.connect(func(): repair_requested.emit())
	row.add_child(repair_btn)
	pass_btn = UiTheme.big_button("Passar turno", 58)
	pass_btn.add_theme_font_size_override("font_size", 17)
	pass_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pass_btn.pressed.connect(func(): pass_requested.emit())
	row.add_child(pass_btn)
	# Alça da gaveta: recolhe/abre o painel (fica na borda esquerda dele).
	drawer_btn = UiTheme.styled_button("»", UiTheme.V_GHOST, 64)
	drawer_btn.add_theme_font_size_override("font_size", 26)
	drawer_btn.anchor_left = 1.0
	drawer_btn.anchor_right = 1.0
	drawer_btn.offset_top = 64
	drawer_btn.offset_bottom = 64 + 64
	drawer_btn.pressed.connect(func(): set_drawer_open(not drawer_open))
	drawer_btn.set_meta("sfx", "ui_tab")
	add_child(drawer_btn)
	_place_drawer_btn()
	# Minimapa do planeta em pizza: um setor por slot; o setor tocado escolhe a arma do disparo.
	actions_box.add_child(_section("Setores do planeta"))
	minimap = PlanetMinimap.new()
	minimap.custom_minimum_size = Vector2(0, 232)
	minimap.sector_selected.connect(func(i): sector_selected.emit(i))
	actions_box.add_child(minimap)
	slot_info = _rich(15)
	actions_box.add_child(slot_info)
	ammo_section = _section("Munição")
	actions_box.add_child(ammo_section)
	ammo_box = GridContainer.new()
	ammo_box.columns = 3
	ammo_box.add_theme_constant_override("h_separation", 4)
	ammo_box.add_theme_constant_override("v_separation", 4)
	actions_box.add_child(ammo_box)
	actions_box.add_child(_section("Eventos do sistema"))
	events_label = _rich(14)
	actions_box.add_child(events_label)
	surrender_btn = UiTheme.styled_button("Render-se", UiTheme.V_DANGER, 54)
	surrender_btn.add_theme_font_size_override("font_size", 16)
	surrender_btn.pressed.connect(func(): surrender_requested.emit())
	actions_box.add_child(surrender_btn)

	# Construir: agrupado por categoria; exclusivas de outros arquétipos não aparecem.
	for cat_id in StructureDefinition.CATEGORIES:
		var ids: Array[StringName] = []
		for sid in catalog.ids_of(StructureDefinition):
			var sdef := catalog.structure(sid)
			if sdef.category != cat_id or not sdef.buildable:
				continue
			if not String(sdef.exclusive_archetype_id).is_empty() and sdef.exclusive_archetype_id != player_archetype_id \
					and player_archetype_id != ALL_ARCHETYPES:
				continue
			ids.append(sid)
		if ids.is_empty():
			continue
		pages[1].add_child(_section(Loc.t("category." + String(cat_id))))
		var grid := _card_grid(pages[1])
		for sid in ids:
			var b := _card(Loc.def_name(catalog, sid), "Construir", UiTheme.ACCENT)
			var captured := sid
			b.set_meta("confirm", func(): build_requested.emit(captured))
			build_buttons[sid] = b
			grid.add_child(b)

	# Pesquisa: projeto atual (pausável), depois por ramo e nível
	research_status_label = _rich(14)
	pages[2].add_child(research_status_label)
	research_pause_btn = UiTheme.big_button("Pausar pesquisa", 54)
	research_pause_btn.add_theme_font_size_override("font_size", 16)
	research_pause_btn.pressed.connect(func(): research_pause_requested.emit())
	pages[2].add_child(research_pause_btn)
	for branch in TechnologyDefinition.BRANCHES:
		var ids: Array[StringName] = []
		for tid in catalog.ids_of(TechnologyDefinition):
			if catalog.technology(tid).branch == branch:
				ids.append(tid)
		if ids.is_empty():
			continue
		ids.sort_custom(func(a, b): return catalog.technology(a).tier < catalog.technology(b).tier)
		pages[2].add_child(_section(Loc.t("branch." + String(branch))))
		var grid := _card_grid(pages[2])
		for tid in ids:
			var b := _card(Loc.def_name(catalog, tid), "Pesquisar", Color(0.7, 0.55, 1.0))
			var captured := tid
			b.set_meta("confirm", func(): research_requested.emit(captured))
			research_buttons[tid] = b
			grid.add_child(b)

	# Planeta: doutrina, estruturas instaladas (reciclar) e informação do adversário
	pages[3].add_child(_section("Ficha planetária"))
	planet_sheet_label = _rich(14)
	pages[3].add_child(planet_sheet_label)
	pages[3].add_child(_section("Doutrina"))
	doctrine_label = _rich(14)
	pages[3].add_child(doctrine_label)
	pages[3].add_child(_section("Estruturas instaladas"))
	structures_box = VBoxContainer.new()
	pages[3].add_child(structures_box)
	pages[3].add_child(_section("Adversário"))
	intel_label = _rich(14)
	pages[3].add_child(intel_label)

	# Frota: lançar sondas/extratores, naves em trânsito e corpos disputáveis
	pages[4].add_child(_section("Destino"))
	target_option = OptionButton.new()
	target_option.custom_minimum_size = Vector2(0, 54)
	target_option.focus_mode = Control.FOCUS_NONE
	target_option.fit_to_longest_item = false
	target_option.clip_text = true
	target_option.add_theme_font_size_override("font_size", 17)
	target_option.item_selected.connect(func(_i): fleet_target_changed())
	pages[4].add_child(target_option)
	fleet_box = VBoxContainer.new()
	pages[4].add_child(fleet_box)
	var fgrid := _card_grid(fleet_box)
	for shid in catalog.ids_of(ShipDefinition):
		var b := _card(Loc.def_name(catalog, shid), "Lançar", Color(0.5, 1.0, 0.6))
		var captured := shid
		b.set_meta("confirm", func(): _emit_launch(captured))
		launch_buttons[shid] = b
		fgrid.add_child(b)
	pages[4].add_child(_section("Em trânsito"))
	transit_label = _rich(14)
	pages[4].add_child(transit_label)
	pages[4].add_child(_section("Corpos do sistema"))
	bodies_label = _rich(14)
	pages[4].add_child(bodies_label)

	# Placar: modo, pontuação pública, objetivos e diplomacia
	mode_label = _rich(14)
	pages[5].add_child(mode_label)
	pages[5].add_child(_section("Pontuação"))
	score_label = _rich(14)
	pages[5].add_child(score_label)
	pages[5].add_child(_section("Objetivos secundários"))
	objectives_label = _rich(14)
	pages[5].add_child(objectives_label)
	pages[5].add_child(_section("Diplomacia"))
	diplomacy_label = _rich(14)
	pages[5].add_child(diplomacy_label)
	truce_btn = UiTheme.big_button("Propor trégua", 58)
	truce_btn.add_theme_font_size_override("font_size", 16)
	truce_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	truce_btn.pressed.connect(func(): diplomacy_requested.emit(GameCommand.DIPLO_PROPOSE, {"kind": "truce"}))
	pages[5].add_child(truce_btn)
	war_btn = UiTheme.styled_button("Romper trégua (declarar guerra)", UiTheme.V_DANGER, 58)
	war_btn.add_theme_font_size_override("font_size", 16)
	war_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	war_btn.pressed.connect(func(): diplomacy_requested.emit(GameCommand.DIPLO_DECLARE_WAR, {}))
	pages[5].add_child(war_btn)
	ally_option = OptionButton.new()
	ally_option.custom_minimum_size = Vector2(0, 54)
	ally_option.focus_mode = Control.FOCUS_NONE
	ally_option.clip_text = true
	ally_option.add_theme_font_size_override("font_size", 16)
	ally_option.item_selected.connect(func(_i): fleet_target_changed())
	pages[5].add_child(ally_option)
	ally_btn = UiTheme.big_button("Propor aliança", 56)
	ally_btn.add_theme_font_size_override("font_size", 16)
	ally_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ally_btn.pressed.connect(func(): diplomacy_requested.emit(GameCommand.DIPLO_PROPOSE,
		{"kind": "alliance", "to_participant_id": String(selected_ally())}))
	pages[5].add_child(ally_btn)
	break_ally_btn = UiTheme.styled_button("Romper aliança", UiTheme.V_DANGER, 56)
	break_ally_btn.add_theme_font_size_override("font_size", 16)
	break_ally_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	break_ally_btn.pressed.connect(func(): diplomacy_requested.emit(GameCommand.DIPLO_DECLARE_WAR,
		{"to_participant_id": String(selected_ally())}))
	pages[5].add_child(break_ally_btn)
	pages[5].add_child(_section("Comércio (não gasta o turno)"))
	for preset in TRADE_PRESETS:
		var tb := UiTheme.list_button("", 54)
		var payload: Dictionary = preset.duplicate()
		tb.pressed.connect(func(): diplomacy_requested.emit(GameCommand.DIPLO_PROPOSE, payload.duplicate()))
		trade_buttons.append(tb)
		pages[5].add_child(tb)
	show_tab(0)

	# Rodapé: mira + log
	bottom_panel = PanelContainer.new()
	bottom_panel.anchor_left = 0.0
	bottom_panel.anchor_right = 1.0
	bottom_panel.anchor_top = 1.0
	bottom_panel.anchor_bottom = 1.0
	bottom_panel.offset_left = 6
	bottom_panel.anchor_right = 0.0
	bottom_panel.offset_right = AIM_W
	bottom_panel.offset_top = -172
	bottom_panel.offset_bottom = -6
	add_child(bottom_panel)
	var bottom := HBoxContainer.new()
	bottom_panel.add_child(bottom)
	var aim_box := VBoxContainer.new()
	aim_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(aim_box)
	var r1 := HBoxContainer.new()
	aim_box.add_child(r1)
	r1.add_child(_fixed_label("Ângulo", 84))
	angle_slider = _slider(-180, 180, 0.5)
	r1.add_child(_step_button("−", angle_slider, -1.0))
	r1.add_child(angle_slider)
	r1.add_child(_step_button("+", angle_slider, 1.0))
	angle_value = _fixed_label("0°", 62)
	r1.add_child(angle_value)
	var r2 := HBoxContainer.new()
	aim_box.add_child(r2)
	r2.add_child(_fixed_label("Potência", 84))
	power_slider = _slider(0, 100, 1)
	r2.add_child(_step_button("−", power_slider, -1.0))
	r2.add_child(power_slider)
	r2.add_child(_step_button("+", power_slider, 1.0))
	power_value = _fixed_label("60%", 62)
	r2.add_child(power_value)
	preview_label = Label.new()
	preview_label.add_theme_font_size_override("font_size", 14)
	preview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	preview_label.max_lines_visible = 2
	preview_label.custom_minimum_size.y = 34
	preview_label.modulate = Color(0.75, 0.95, 1.0)
	aim_box.add_child(preview_label)
	angle_slider.value_changed.connect(_on_slider)
	power_slider.value_changed.connect(_on_slider)
	# Registro: painel discreto no canto superior esquerdo, sem bloquear o toque na vista.
	log_panel = PanelContainer.new()
	log_panel.offset_left = 6
	log_panel.offset_top = 62
	log_panel.offset_right = 6 + LOG_W
	log_panel.offset_bottom = 62 + 118
	log_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lsb := StyleBoxFlat.new()
	lsb.bg_color = Color(0.02, 0.03, 0.07, 0.55)
	lsb.set_corner_radius_all(12)
	lsb.set_content_margin_all(10)
	log_panel.add_theme_stylebox_override("panel", lsb)
	add_child(log_panel)
	# Sem textos expositivos sobre a vista: o registro continua sendo preenchido, mas fica oculto
	# (eventos, placar e objetivos estão nas abas do painel).
	log_panel.visible = false
	log_label = RichTextLabel.new()
	log_label.bbcode_enabled = true
	log_label.scroll_following = true
	log_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_label.add_theme_font_size_override("normal_font_size", 13)
	log_label.add_theme_font_size_override("bold_font_size", 13)
	log_label.add_theme_color_override("default_color", Color(0.85, 0.9, 1.0, 0.9))
	log_panel.add_child(log_label)
	# Sem barra de rolagem visível: o registro sempre mostra as últimas linhas.
	log_label.get_v_scroll_bar().modulate = Color(1, 1, 1, 0)

	skip_btn = UiTheme.styled_button("Pular animação  »", UiTheme.V_GHOST, 56)
	# Durante o ataque, a mira some e os controles da animação ocupam o mesmo lugar.
	skip_btn.anchor_top = 1.0
	skip_btn.anchor_bottom = 1.0
	skip_btn.offset_left = 6
	skip_btn.offset_right = 6 + 280
	skip_btn.offset_top = -72
	skip_btn.offset_bottom = -10
	skip_btn.pressed.connect(func(): skip_requested.emit())
	skip_btn.visible = false
	add_child(skip_btn)
	# Velocidade do turno de ataque: câmera lenta por padrão (projéteis em câmera lenta também).
	speed_btn = UiTheme.styled_button("Câmera lenta", UiTheme.V_GHOST, 56)
	speed_btn.anchor_top = 1.0
	speed_btn.anchor_bottom = 1.0
	speed_btn.offset_left = 6 + 292
	speed_btn.offset_right = 6 + 292 + 250
	speed_btn.offset_top = -72
	speed_btn.offset_bottom = -10
	speed_btn.pressed.connect(func(): speed_toggle_requested.emit())
	speed_btn.visible = false
	add_child(speed_btn)
	thinking_label = Label.new()
	thinking_label.anchor_left = 0.0
	thinking_label.anchor_right = 1.0
	thinking_label.offset_left = 6 + LOG_W + 10
	thinking_label.offset_right = -RIGHT_W - 12
	thinking_label.offset_top = 64
	thinking_label.offset_bottom = 96
	thinking_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	thinking_label.add_theme_font_size_override("font_size", 20)
	thinking_label.add_theme_color_override("font_color", Color(1.0, 0.75, 0.55))
	thinking_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	thinking_label.add_theme_constant_override("outline_size", 6)
	thinking_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thinking_label.visible = false
	add_child(thinking_label)

	toast_label = Label.new()
	toast_label.anchor_left = 0.0
	toast_label.anchor_right = 1.0
	toast_label.offset_top = 62
	toast_label.offset_bottom = 92
	toast_label.offset_right = -RIGHT_W - 10
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_color_override("font_color", Color(1, 0.9, 0.6))
	toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toast_label)

	# Proposta diplomática recebida (ação livre: aceitar ou recusar sem gastar o turno)
	proposal_panel = PanelContainer.new()
	proposal_panel.anchor_left = 0.5
	proposal_panel.anchor_right = 0.5
	proposal_panel.offset_left = -280 - RIGHT_W * 0.5
	proposal_panel.offset_right = 280 - RIGHT_W * 0.5
	proposal_panel.offset_top = 196
	proposal_panel.visible = false
	proposal_panel.add_theme_stylebox_override("panel", _modal_style(Color(0.45, 0.85, 1.0)))
	add_child(proposal_panel)
	var pb := VBoxContainer.new()
	pb.add_theme_constant_override("separation", 12)
	proposal_panel.add_child(pb)
	var ptitle := UiTheme.title_label("Proposta diplomática", 20)
	pb.add_child(ptitle)
	proposal_label = Label.new()
	proposal_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	proposal_label.add_theme_font_size_override("font_size", 16)
	pb.add_child(proposal_label)
	var prow := HBoxContainer.new()
	pb.add_child(prow)
	var acc := UiTheme.styled_button("Aceitar trégua", UiTheme.V_PRIMARY, 54)
	proposal_accept_btn = acc
	acc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	acc.pressed.connect(func(): diplomacy_requested.emit(GameCommand.DIPLO_RESPOND, {"accept": true}))
	prow.add_child(acc)
	var rej := UiTheme.styled_button("Recusar", UiTheme.V_GHOST, 54)
	rej.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rej.pressed.connect(func(): diplomacy_requested.emit(GameCommand.DIPLO_RESPOND, {"accept": false}))
	prow.add_child(rej)

	# Hotseat: tela de troca de jogador (esconde a mesa até a próxima pessoa confirmar).
	handoff_panel = PanelContainer.new()
	handoff_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var hs := StyleBoxFlat.new()
	hs.bg_color = Color(0.03, 0.04, 0.08, 0.97)
	handoff_panel.add_theme_stylebox_override("panel", hs)
	handoff_panel.visible = false
	add_child(handoff_panel)
	handoff_panel.add_child(UiTheme.backdrop(5.0))
	var hc := CenterContainer.new()
	handoff_panel.add_child(hc)
	var hb := VBoxContainer.new()
	hb.add_theme_constant_override("separation", 24)
	hc.add_child(hb)
	handoff_label = UiTheme.title_label("")
	handoff_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	handoff_label.add_theme_font_size_override("font_size", 32)
	hb.add_child(handoff_label)
	var hgo := UiTheme.styled_button("Estou pronto  »", UiTheme.V_PRIMARY, 80)
	hgo.add_theme_font_size_override("font_size", 26)
	hgo.pressed.connect(func(): handoff_panel.visible = false; handoff_confirmed.emit())
	hb.add_child(hgo)

	# Resultado
	result_panel = PanelContainer.new()
	result_panel.anchor_left = 0.5
	result_panel.anchor_right = 0.5
	result_panel.anchor_top = 0.5
	result_panel.anchor_bottom = 0.5
	result_panel.offset_left = -330
	result_panel.offset_right = 330
	result_panel.offset_top = -210
	result_panel.offset_bottom = 210
	result_panel.visible = false
	result_panel.add_theme_stylebox_override("panel", _modal_style(UiTheme.ACCENT))
	# Fundo escurecido atrás do resultado (janela modal).
	result_dim = ColorRect.new()
	result_dim.color = Color(0.0, 0.01, 0.03, 0.62)
	result_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	result_dim.visible = false
	add_child(result_dim)
	add_child(result_panel)
	result_panel.visibility_changed.connect(func(): result_dim.visible = result_panel.visible)
	var rb := VBoxContainer.new()
	rb.add_theme_constant_override("separation", 10)
	result_panel.add_child(rb)
	result_label = Label.new()
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	result_label.theme_type_variation = UiTheme.V_TITLE
	result_label.add_theme_font_size_override("font_size", 30)
	rb.add_child(result_label)
	var rscroll := TouchScroll.new()
	rscroll.custom_minimum_size = Vector2(0, 200)
	rb.add_child(rscroll)
	result_detail = _rich(15)
	result_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rscroll.set_content(result_detail)
	result_campaign_btn = UiTheme.styled_button("Voltar à campanha", UiTheme.V_PRIMARY, 60)
	result_campaign_btn.pressed.connect(func(): campaign_requested.emit())
	result_campaign_btn.visible = false
	result_campaign_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result_campaign_btn.size_flags_stretch_ratio = 1.4
	var rrow := HBoxContainer.new()
	rrow.add_theme_constant_override("separation", 12)
	rb.add_child(rrow)
	rrow.add_child(result_campaign_btn)
	var menu2 := UiTheme.styled_button("Menu principal", UiTheme.V_GHOST, 62)
	menu2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu2.pressed.connect(func(): menu_requested.emit())
	rrow.add_child(menu2)
	result_again_btn = UiTheme.styled_button("Nova partida  »", UiTheme.V_PRIMARY, 62)
	result_again_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result_again_btn.size_flags_stretch_ratio = 1.4
	result_again_btn.pressed.connect(func(): new_match_requested.emit())
	rrow.add_child(result_again_btn)


func selected_target() -> StringName:
	if target_option.selected < 0 or target_option.selected >= target_ids.size():
		return &""
	return target_ids[target_option.selected]


## O controlador reconstrói os rótulos dos botões de lançamento quando o destino muda.
signal fleet_target_changed_signal


func fleet_target_changed() -> void:
	fleet_target_changed_signal.emit()


func _emit_launch(shid: StringName) -> void:
	launch_requested.emit(shid, selected_target())


func selected_ally() -> StringName:
	if ally_option.selected < 0 or ally_option.selected >= ally_ids.size():
		return &""
	return ally_ids[ally_option.selected]


func set_ally_choices(ids: Array[StringName], labels: PackedStringArray) -> void:
	var keep := selected_ally()
	if ids == ally_ids:
		for i in labels.size():
			ally_option.set_item_text(i, labels[i])
		return
	ally_ids = ids.duplicate()
	ally_option.clear()
	for l in labels:
		ally_option.add_item(l)
	var idx := ally_ids.find(keep)
	ally_option.select(idx if idx >= 0 else (0 if ally_ids.size() > 0 else -1))


func set_targets(ids: Array[StringName], labels: PackedStringArray) -> void:
	var keep := selected_target()
	if ids == target_ids:
		for i in labels.size():
			target_option.set_item_text(i, labels[i])
		return
	target_ids = ids.duplicate()
	target_option.clear()
	for l in labels:
		target_option.add_item(l)
	var idx := target_ids.find(keep)
	target_option.select(idx if idx >= 0 else (0 if target_ids.size() > 0 else -1))


func show_tab(idx: int) -> void:
	for i in pages.size():
		pages[i].visible = i == idx
		tab_buttons[i].button_pressed = i == idx
	current_tab = idx
	close_sheet()
	if page_scroll != null:
		page_scroll.scroll_to(0.0)
	if not drawer_open:
		set_drawer_open(true)


var current_tab: int = 0


# ---------------------------------------------------------------- Cartões e ficha

func _card_grid(parent: Control) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(g)
	return g


func _card(title: String, verb: String, accent: Color) -> ActionCard:
	var c := ActionCard.new()
	c.theme_type_variation = UiTheme.V_LIST
	c.verb = verb
	c.accent = accent
	c.set_info(title, "", "", "")
	c.pressed.connect(func(): open_sheet(c))
	c.set_meta("sfx", "ui_open")
	c.changed.connect(func(): if sheet_card == c: _render_sheet())
	return c


func _build_sheet(parent: Control) -> void:
	sheet_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.09, 0.17, 0.98)
	sb.border_color = UiTheme.ACCENT
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(16)
	sb.set_content_margin_all(14)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 16
	sheet_panel.add_theme_stylebox_override("panel", sb)
	sheet_panel.visible = false
	# Ao lado da gaveta, sobre a vista: a lista de cartões continua inteira à vista.
	sheet_panel.anchor_left = 1.0
	sheet_panel.anchor_right = 1.0
	sheet_panel.anchor_top = 1.0
	sheet_panel.anchor_bottom = 1.0
	sheet_panel.offset_right = -RIGHT_W - 12
	sheet_panel.offset_left = -RIGHT_W - 12 - SHEET_W
	sheet_panel.offset_bottom = -6
	sheet_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	parent.add_child(sheet_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	sheet_panel.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	sheet_title = Label.new()
	sheet_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sheet_title.add_theme_font_size_override("font_size", 18)
	sheet_title.add_theme_color_override("font_color", UiTheme.ACCENT)
	head.add_child(sheet_title)
	var close := UiTheme.styled_button("Fechar", UiTheme.V_GHOST, 48)
	close.custom_minimum_size.x = 96
	close.add_theme_font_size_override("font_size", 15)
	close.pressed.connect(close_sheet)
	close.set_meta("sfx", "ui_close")
	head.add_child(close)
	sheet_body = _rich(14)
	sheet_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sheet_body)
	sheet_confirm = UiTheme.styled_button("Confirmar", UiTheme.V_PRIMARY, 60)
	sheet_confirm.add_theme_font_size_override("font_size", 18)
	sheet_confirm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sheet_confirm.pressed.connect(_confirm_sheet)
	sheet_confirm.set_meta("sfx", "")  # o resultado da ação tem som próprio
	v.add_child(sheet_confirm)


## Abre a ficha do cartão (ou fecha, se for o mesmo cartão já aberto).
func open_sheet(card: ActionCard) -> void:
	if sheet_card == card and sheet_panel.visible:
		close_sheet()
		return
	sheet_card = card
	sheet_panel.visible = true
	_render_sheet()
	# O cartão continua à vista acima da ficha.
	page_scroll.ensure_visible.call_deferred(card)


func close_sheet() -> void:
	if sheet_panel == null:
		return
	sheet_panel.visible = false
	sheet_card = null


func _render_sheet() -> void:
	var c := sheet_card
	if c == null or not is_instance_valid(c):
		close_sheet()
		return
	sheet_title.text = c.title
	var lines: PackedStringArray = []
	if not c.summary.is_empty():
		lines.append("[b]%s[/b]" % c.summary)
	if not c.detail.is_empty():
		lines.append(c.detail)
	if not c.reason.is_empty() and not c.done:
		lines.append("[color=#ff9a80]%s[/color]" % c.reason)
	sheet_body.text = "\n".join(lines)
	sheet_confirm.visible = not c.done
	sheet_confirm.disabled = not c.enabled()
	sheet_confirm.text = c.verb if c.enabled() else "%s · indisponível" % c.verb


func _confirm_sheet() -> void:
	var c := sheet_card
	if c == null or not c.enabled():
		return
	close_sheet()
	var cb: Variant = c.get_meta("confirm", null)
	if cb is Callable:
		(cb as Callable).call()


# ---------------------------------------------------------------- Gaveta

func set_drawer_open(open: bool) -> void:
	drawer_open = open
	if not open:
		close_sheet()
	_drawer_auto_closed = false
	right_panel.visible = open
	_place_drawer_btn()


## A mira recolhe a gaveta (a vista fica livre) e a devolve ao sair, se foi ela quem recolheu.
func set_aim_mode(on: bool) -> void:
	aim_mode = on
	if on and drawer_open:
		set_drawer_open(false)
		_drawer_auto_closed = true
	elif not on and _drawer_auto_closed:
		set_drawer_open(true)


func _place_drawer_btn() -> void:
	if drawer_btn == null:
		return
	drawer_btn.text = "»" if drawer_open else "«"
	var right := -RIGHT_W - 12 if drawer_open else -6
	drawer_btn.offset_right = right
	drawer_btn.offset_left = right - 58


func _rich(size: int) -> RichTextLabel:
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.scroll_active = false
	l.add_theme_font_size_override("normal_font_size", size)
	l.add_theme_font_size_override("bold_font_size", size)
	return l


func _section(text: String) -> Label:
	var l := Label.new()
	l.text = text.to_upper()
	l.add_theme_color_override("font_color", UiTheme.ACCENT)
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_constant_override("line_spacing", 0)
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = Color(UiTheme.ACCENT.r, UiTheme.ACCENT.g, UiTheme.ACCENT.b, 0.3)
	sb.border_width_bottom = 1
	sb.content_margin_top = 10
	sb.content_margin_bottom = 4
	l.add_theme_stylebox_override("normal", sb)
	return l


func _line_style() -> StyleBoxLine:
	var l := StyleBoxLine.new()
	l.color = Color(UiTheme.ACCENT.r, UiTheme.ACCENT.g, UiTheme.ACCENT.b, 0.25)
	l.thickness = 1
	return l


## Janela modal: vidro escuro, borda acesa e halo da cor do assunto.
func _modal_style(edge: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.06, 0.12, 0.97)
	sb.border_color = edge
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(18)
	sb.corner_detail = 10
	sb.set_content_margin_all(20)
	sb.shadow_color = Color(edge.r, edge.g, edge.b, 0.25)
	sb.shadow_size = 24
	return sb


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
	s.custom_minimum_size = Vector2(0, 50)
	s.focus_mode = Control.FOCUS_NONE
	return s


func _step_button(text: String, slider: HSlider, step: float) -> Button:
	var b := UiTheme.big_button(text, 50)
	b.custom_minimum_size.x = 50
	b.add_theme_font_size_override("font_size", 24)
	b.button_down.connect(func():
		slider.value += step
		_repeat_slider = slider
		_repeat_step = step
		_repeat_wait = REPEAT_DELAY_S)
	b.button_up.connect(func(): _repeat_slider = null)
	return b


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
	if handoff_panel.visible:
		return true
	for c in [top_panel, right_panel, dock_panel, drawer_btn, sheet_panel, bottom_panel, result_panel, skip_btn, speed_btn, proposal_panel]:
		if (c as Control).visible and (c as Control).get_global_rect().has_point(p):
			return true
	return false


func toast(text: String) -> void:
	if text.begins_with("Ação recusada"):
		Sfx.play("ui_error", -4.0)
	toast_label.text = text
	_toast_time = 2.5


func _process(delta: float) -> void:
	bottom_panel.visible = not skip_btn.visible and aim_mode
	if _repeat_slider != null:
		_repeat_wait -= delta
		while _repeat_wait <= 0.0:
			_repeat_slider.value += _repeat_step
			_repeat_wait += REPEAT_EVERY_S
	if _toast_time > 0.0:
		_toast_time -= delta
		toast_label.modulate.a = clampf(_toast_time, 0.0, 1.0)


## Relógio da partida no topo: contagem regressiva; nos 2 minutos finais em laranja; zerado, fúria solar.
func set_clock(remaining_ms: int, fury: bool, blink: bool) -> void:
	if fury:
		clock_label.text = "FÚRIA SOLAR"
		clock_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.2) if blink else Color(1.0, 0.75, 0.3))
		return
	if remaining_ms < 0:
		clock_label.text = ""
		return
	@warning_ignore("integer_division")
	var secs := (remaining_ms + 999) / 1000
	@warning_ignore("integer_division")
	clock_label.text = "Tempo %02d:%02d" % [secs / 60, secs % 60]
	clock_label.add_theme_color_override("font_color", Color(1.0, 0.6, 0.25) if secs <= 120 else Color(0.85, 0.9, 1.0))
