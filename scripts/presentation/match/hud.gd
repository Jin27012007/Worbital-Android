extends Control
## HUD tático (apresentação). Emite intenções; o controlador converte em comandos.
##
## Tudo parte do planeta: o minimapa grande no canto inferior esquerdo é o menu. Tocar num
## setor abre, ao lado, o painel do setor: livre = o que dá para construir ali; ocupado = a
## estrutura (munição, reparar, reciclar). MIRAR e Passar ficam na doca à direita; Pesquisa,
## Frota, Placar e Planeta abrem uma janela por cima da vista. Uma moeda só: Energia.

signal fire_requested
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
signal handoff_confirmed
signal ui_tapped
## O controlador reconstrói os cartões de lançamento quando o destino muda.
signal fleet_target_changed_signal

const ALL_ARCHETYPES: StringName = &"*"
const PlanetMinimap := preload("res://scripts/presentation/match/planet_minimap.gd")
## Sem comércio: com uma moeda só não há o que trocar (mantido vazio por compatibilidade).
const TRADE_PRESETS: Array[Dictionary] = []

const TOP_H: int = 52
const PLANET_D: int = 276           # lado do painel do minimapa (canto inferior esquerdo)
const DOCK_W: int = 272             # largura da doca e do menu da direita
const DOCK_H: int = 214
const CTX_H: int = 292              # altura do painel do setor
const AIM_H: int = 172
const REPEAT_DELAY_S: float = 0.35
const REPEAT_EVERY_S: float = 0.05
const OVERLAYS: PackedStringArray = ["research", "fleet", "score", "planet", "menu"]
const OVERLAY_TITLES: Dictionary = {"research": "Pesquisa", "fleet": "Frota", "score": "Placar e diplomacia",
	"planet": "Planeta", "menu": "Menu"}


## Lista de cartões com ficha de detalhe ao lado: tocar escolhe, o botão confirma.
class Picker:
	var root: HBoxContainer
	var scroll: TouchScroll
	var list: VBoxContainer
	var detail: PanelContainer
	var hint: Label
	var title: Label
	var body: RichTextLabel
	var confirm: Button
	var card: ActionCard = null


# ---------------------------------------------------------------- Elementos usados pelo controlador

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
var build_buttons: Dictionary = {}  # StringName -> ActionCard
var research_buttons: Dictionary = {}
var launch_buttons: Dictionary = {}
var handoff_panel: PanelContainer
var handoff_label: Label
var minimap: PlanetMinimap
var slot_info: RichTextLabel
var structures_box: VBoxContainer
var events_label: RichTextLabel
var doctrine_label: RichTextLabel
var intel_label: RichTextLabel
var top_panel: PanelContainer
var result_panel: PanelContainer
var result_label: Label
var toast_label: Label
var ammo_box: GridContainer
var ammo_section: Label
var planet_sheet_label: RichTextLabel
var transit_label: RichTextLabel
var bodies_label: RichTextLabel
var target_option: OptionButton
var target_ids: Array[StringName] = []
var mode_label: RichTextLabel
var score_label: RichTextLabel
var objectives_label: RichTextLabel
var diplomacy_label: RichTextLabel
var truce_btn: Button
var war_btn: Button
var ally_option: OptionButton
var ally_ids: Array[StringName] = []
var ally_btn: Button
var break_ally_btn: Button
var proposal_panel: PanelContainer
var proposal_label: Label
var result_detail: RichTextLabel
var result_again_btn: Button
var result_campaign_btn: Button

# ---------------------------------------------------------------- Estrutura da tela

var aim_mode: bool = false
var planet_panel: PanelContainer
var planet_hint: Label
var context_panel: PanelContainer
var context_open: bool = false
var build_view: VBoxContainer
var sector_view: VBoxContainer
## Botões do setor ocupado (reparar, reciclar), preenchidos pelo controlador.
var sector_actions: HBoxContainer
var category_buttons: Dictionary = {}  # categoria -> Button
var category_lists: Dictionary = {}    # categoria -> VBoxContainer (cartões)
var build_category: StringName = &""
var build_picker: Picker
var research_picker: Picker
var fleet_picker: Picker
## Ficha do construir (compatibilidade com testes e ferramentas de captura).
var sheet_panel: PanelContainer
var sheet_confirm: Button
var dock_panel: PanelContainer
var side_menu: GridContainer
var side_buttons: Dictionary = {}      # nome da janela -> Button
var bottom_panel: PanelContainer
var overlay_dim: ColorRect
var overlay_panel: PanelContainer
var overlay_title: Label
var overlay_pages: Dictionary = {}     # nome -> Control
var current_overlay: String = ""
var sound_btn: Button
var result_dim: ColorRect
var _toast_time: float = 0.0
var _repeat_slider: HSlider = null
var _repeat_step: float = 0.0
var _repeat_wait: float = 0.0
var _suppress_slider: bool = false


func build(catalog: ContentCatalog, player_archetype_id: StringName) -> void:
	theme = UiTheme.build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_top()
	_build_planet_panel()
	_build_context(catalog, player_archetype_id)
	_build_dock()
	_build_aim_panel()
	_build_playback()
	_build_overlays(catalog)
	_build_floating()
	_build_modals()
	_update_layout()


# ---------------------------------------------------------------- Barra superior

func _build_top() -> void:
	top_panel = PanelContainer.new()
	top_panel.anchor_right = 1.0
	top_panel.offset_left = 6
	top_panel.offset_right = -6
	top_panel.offset_top = 4
	top_panel.offset_bottom = TOP_H
	add_child(top_panel)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	top_panel.add_child(top)
	# Energia em destaque: é a única moeda.
	res_label = RichTextLabel.new()
	res_label.bbcode_enabled = true
	res_label.fit_content = true
	res_label.scroll_active = false
	res_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	res_label.custom_minimum_size = Vector2(330, 0)
	res_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	res_label.add_theme_font_size_override("normal_font_size", 20)
	res_label.add_theme_font_size_override("bold_font_size", 22)
	top.add_child(res_label)
	top_label = Label.new()
	top_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_label.clip_text = true
	top_label.add_theme_font_size_override("font_size", 18)
	top.add_child(top_label)
	clock_label = Label.new()
	clock_label.add_theme_font_size_override("font_size", 18)
	top.add_child(clock_label)
	var view_btn := UiTheme.styled_button("Ver sistema", UiTheme.V_GHOST, 42)
	view_btn.add_theme_font_size_override("font_size", 16)
	view_btn.custom_minimum_size.x = 128
	view_btn.pressed.connect(func(): camera_reset_requested.emit())
	top.add_child(view_btn)
	var menu_btn := UiTheme.styled_button("Menu", UiTheme.V_GHOST, 42)
	menu_btn.add_theme_font_size_override("font_size", 16)
	menu_btn.custom_minimum_size.x = 96
	menu_btn.pressed.connect(func(): show_overlay("menu"))
	menu_btn.set_meta("sfx", "ui_open")
	top.add_child(menu_btn)
	# Situação dos planetas: discreta, abaixo da barra, sem bloquear o toque na vista.
	status_label = RichTextLabel.new()
	status_label.bbcode_enabled = true
	status_label.fit_content = true
	status_label.scroll_active = false
	status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_label.offset_left = 12
	status_label.offset_top = TOP_H + 6
	status_label.offset_right = 12 + 460
	status_label.offset_bottom = TOP_H + 120
	status_label.add_theme_font_size_override("normal_font_size", 14)
	status_label.add_theme_font_size_override("bold_font_size", 14)
	status_label.add_theme_constant_override("outline_size", 4)
	status_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	add_child(status_label)


# ---------------------------------------------------------------- Planeta (minimapa como menu)

func _build_planet_panel() -> void:
	planet_panel = PanelContainer.new()
	planet_panel.anchor_top = 1.0
	planet_panel.anchor_bottom = 1.0
	planet_panel.offset_left = 6
	planet_panel.offset_right = 6 + PLANET_D
	planet_panel.offset_top = -PLANET_D - 6
	planet_panel.offset_bottom = -6
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.05, 0.1, 0.78)
	sb.set_corner_radius_all(PLANET_D / 2)
	sb.corner_detail = 16
	sb.border_color = Color(UiTheme.ACCENT.r, UiTheme.ACCENT.g, UiTheme.ACCENT.b, 0.45)
	sb.set_border_width_all(2)
	sb.set_content_margin_all(4)
	planet_panel.add_theme_stylebox_override("panel", sb)
	add_child(planet_panel)
	minimap = PlanetMinimap.new()
	minimap.custom_minimum_size = Vector2(PLANET_D - 8, PLANET_D - 8)
	minimap.sector_selected.connect(_on_minimap_sector)
	planet_panel.add_child(minimap)
	planet_hint = Label.new()
	planet_hint.text = "Toque num setor"
	planet_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	planet_hint.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	planet_hint.size_flags_vertical = Control.SIZE_SHRINK_END
	planet_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	planet_hint.add_theme_font_size_override("font_size", 14)
	planet_hint.add_theme_color_override("font_color", Color(0.85, 0.92, 1.0, 0.85))
	planet_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	planet_hint.add_theme_constant_override("outline_size", 5)
	planet_panel.add_child(planet_hint)


func _on_minimap_sector(i: int) -> void:
	# Tocar de novo no setor aberto fecha o painel; outro setor troca o conteúdo.
	if context_open and i == minimap.selected:
		close_context()
	else:
		open_context()
	sector_selected.emit(i)


# ---------------------------------------------------------------- Painel do setor

func _build_context(catalog: ContentCatalog, player_archetype_id: StringName) -> void:
	context_panel = PanelContainer.new()
	context_panel.add_theme_stylebox_override("panel", _panel_style(UiTheme.ACCENT))
	add_child(context_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	context_panel.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	v.add_child(head)
	slot_info = _rich(16)
	slot_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(slot_info)
	var close := UiTheme.styled_button("X", UiTheme.V_GHOST, 46)
	close.custom_minimum_size.x = 52
	close.add_theme_font_size_override("font_size", 18)
	close.pressed.connect(close_context)
	close.set_meta("sfx", "ui_close")
	head.add_child(close)

	# Setor livre: categorias em fichas e os cartões da categoria, com a ficha ao lado.
	build_view = VBoxContainer.new()
	build_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	build_view.add_theme_constant_override("separation", 6)
	v.add_child(build_view)
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 6)
	build_view.add_child(chips)
	build_picker = _make_picker(build_view, 3, 232, "Construir")
	sheet_panel = build_picker.detail
	sheet_confirm = build_picker.confirm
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
		var chip := UiTheme.styled_button(Loc.t("category." + String(cat_id)), UiTheme.V_TAB, 44)
		chip.toggle_mode = true
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.add_theme_font_size_override("font_size", 15)
		chip.set_meta("sfx", "ui_tab")
		var cid: StringName = cat_id
		chip.pressed.connect(func(): show_build_category(cid))
		chips.add_child(chip)
		category_buttons[cat_id] = chip
		var grid := _card_grid(build_picker.list, 3)
		category_lists[cat_id] = grid
		for sid in ids:
			var b := _card(build_picker, Loc.def_name(catalog, sid), "Construir", UiTheme.ACCENT)
			var captured := sid
			b.set_meta("confirm", func(): build_requested.emit(captured))
			build_buttons[sid] = b
			grid.add_child(b)
	if not category_buttons.is_empty():
		show_build_category(category_buttons.keys()[0])

	# Setor ocupado: munição (armas) e ações da estrutura.
	sector_view = VBoxContainer.new()
	sector_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sector_view.add_theme_constant_override("separation", 8)
	v.add_child(sector_view)
	ammo_section = _section("Munição")
	ammo_section.visibility_changed.connect(_update_layout)
	sector_view.add_child(ammo_section)
	ammo_box = GridContainer.new()
	ammo_box.columns = 4
	ammo_box.add_theme_constant_override("h_separation", 6)
	ammo_box.add_theme_constant_override("v_separation", 6)
	sector_view.add_child(ammo_box)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sector_view.add_child(spacer)
	sector_actions = HBoxContainer.new()
	sector_actions.add_theme_constant_override("separation", 8)
	sector_view.add_child(sector_actions)
	sector_view.visible = false


## Mostra só os cartões de uma categoria de construção.
func show_build_category(cat_id: StringName) -> void:
	build_category = cat_id
	for c in category_lists:
		(category_lists[c] as Control).visible = c == cat_id
		(category_buttons[c] as Button).button_pressed = c == cat_id
	_select_card(build_picker, null)
	build_picker.scroll.scroll_to(0.0)


## O controlador diz se o setor selecionado está livre (construir) ou ocupado (estrutura).
func set_sector_mode(empty: bool) -> void:
	build_view.visible = empty
	sector_view.visible = not empty
	_update_layout()


func open_context() -> void:
	context_open = true
	planet_hint.visible = false
	_update_layout()


func close_context() -> void:
	context_open = false
	_select_card(build_picker, null)
	planet_hint.visible = true
	_update_layout()


# ---------------------------------------------------------------- Doca e menu da direita

func _build_dock() -> void:
	dock_panel = PanelContainer.new()
	dock_panel.anchor_left = 1.0
	dock_panel.anchor_right = 1.0
	dock_panel.anchor_top = 1.0
	dock_panel.anchor_bottom = 1.0
	dock_panel.offset_left = -DOCK_W - 6
	dock_panel.offset_right = -6
	dock_panel.offset_top = -DOCK_H - 6
	dock_panel.offset_bottom = -6
	add_child(dock_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	dock_panel.add_child(v)
	fire_btn = UiTheme.styled_button("MIRAR", UiTheme.V_PRIMARY, 76)
	fire_btn.add_theme_font_size_override("font_size", 18)
	fire_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fire_btn.pressed.connect(func(): aim_toggle_requested.emit())
	fire_btn.set_meta("sfx", "")  # a mira liga/desliga com som próprio
	v.add_child(fire_btn)
	pass_btn = UiTheme.big_button("Passar turno", 60)
	pass_btn.add_theme_font_size_override("font_size", 18)
	pass_btn.pressed.connect(func(): pass_requested.emit())
	v.add_child(pass_btn)
	repair_btn = UiTheme.big_button("Reparar núcleo", 54)
	repair_btn.add_theme_font_size_override("font_size", 14)
	repair_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	repair_btn.pressed.connect(func(): repair_requested.emit())
	v.add_child(repair_btn)
	# Janelas: um toque abre por cima da vista; outro toque (ou Fechar) volta.
	side_menu = GridContainer.new()
	side_menu.columns = 2
	side_menu.add_theme_constant_override("h_separation", 6)
	side_menu.add_theme_constant_override("v_separation", 6)
	side_menu.anchor_left = 1.0
	side_menu.anchor_right = 1.0
	side_menu.anchor_top = 1.0
	side_menu.anchor_bottom = 1.0
	side_menu.offset_left = -DOCK_W - 6
	side_menu.offset_right = -6
	side_menu.offset_bottom = -DOCK_H - 14
	side_menu.offset_top = -DOCK_H - 14 - 116
	side_menu.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(side_menu)
	for key in ["research", "fleet", "score", "planet"]:
		var b := UiTheme.styled_button(OVERLAY_TITLES[key] if key != "score" else "Placar", UiTheme.V_GHOST, 54)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 16)
		var k: String = key
		b.pressed.connect(func(): toggle_overlay(k))
		b.set_meta("sfx", "ui_open")
		side_menu.add_child(b)
		side_buttons[key] = b


# ---------------------------------------------------------------- Mira

func _build_aim_panel() -> void:
	bottom_panel = PanelContainer.new()
	bottom_panel.add_theme_stylebox_override("panel", _panel_style(Color(1.0, 0.75, 0.4)))
	add_child(bottom_panel)
	var aim_box := VBoxContainer.new()
	aim_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_panel.add_child(aim_box)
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
	bottom_panel.visible = false


# ---------------------------------------------------------------- Animação do turno de ataque

func _build_playback() -> void:
	skip_btn = UiTheme.styled_button("Pular animação  »", UiTheme.V_GHOST, 60)
	skip_btn.anchor_top = 1.0
	skip_btn.anchor_bottom = 1.0
	skip_btn.offset_left = 6 + PLANET_D + 10
	skip_btn.offset_right = skip_btn.offset_left + 260
	skip_btn.offset_top = -70
	skip_btn.offset_bottom = -10
	skip_btn.pressed.connect(func(): skip_requested.emit())
	skip_btn.visible = false
	add_child(skip_btn)
	speed_btn = UiTheme.styled_button("Câmera lenta", UiTheme.V_GHOST, 60)
	speed_btn.anchor_top = 1.0
	speed_btn.anchor_bottom = 1.0
	speed_btn.offset_left = skip_btn.offset_right + 10
	speed_btn.offset_right = speed_btn.offset_left + 240
	speed_btn.offset_top = -70
	speed_btn.offset_bottom = -10
	speed_btn.pressed.connect(func(): speed_toggle_requested.emit())
	speed_btn.visible = false
	add_child(speed_btn)


# ---------------------------------------------------------------- Janelas (Pesquisa, Frota, Placar, Planeta, Menu)

func _build_overlays(catalog: ContentCatalog) -> void:
	overlay_dim = ColorRect.new()
	overlay_dim.color = Color(0.0, 0.01, 0.04, 0.55)
	overlay_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay_dim.visible = false
	# Tocar fora da janela fecha.
	overlay_dim.gui_input.connect(func(e: InputEvent):
		if (e is InputEventMouseButton and (e as InputEventMouseButton).pressed) or (e is InputEventScreenTouch and (e as InputEventScreenTouch).pressed):
			close_overlay())
	add_child(overlay_dim)
	overlay_panel = PanelContainer.new()
	overlay_panel.anchor_left = 0.5
	overlay_panel.anchor_right = 0.5
	overlay_panel.anchor_bottom = 1.0
	overlay_panel.offset_left = -450
	overlay_panel.offset_right = 450
	overlay_panel.offset_top = TOP_H + 10
	overlay_panel.offset_bottom = -10
	overlay_panel.add_theme_stylebox_override("panel", _modal_style(UiTheme.ACCENT))
	overlay_panel.visible = false
	add_child(overlay_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	overlay_panel.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	overlay_title = UiTheme.title_label("", 24)
	overlay_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(overlay_title)
	var close := UiTheme.styled_button("Fechar", UiTheme.V_GHOST, 50)
	close.custom_minimum_size.x = 120
	close.add_theme_font_size_override("font_size", 16)
	close.pressed.connect(close_overlay)
	close.set_meta("sfx", "ui_close")
	head.add_child(close)
	var stack := Control.new()
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.clip_contents = true
	v.add_child(stack)

	# Pesquisa: projeto atual e as tecnologias (cartões + ficha).
	var research := VBoxContainer.new()
	research.add_theme_constant_override("separation", 8)
	var rrow := HBoxContainer.new()
	rrow.add_theme_constant_override("separation", 10)
	research.add_child(rrow)
	research_status_label = _rich(15)
	research_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rrow.add_child(research_status_label)
	research_pause_btn = UiTheme.big_button("Pausar pesquisa", 50)
	research_pause_btn.custom_minimum_size.x = 210
	research_pause_btn.add_theme_font_size_override("font_size", 15)
	research_pause_btn.pressed.connect(func(): research_pause_requested.emit())
	rrow.add_child(research_pause_btn)
	research_picker = _make_picker(research, 3, 270, "Pesquisar")
	for branch in TechnologyDefinition.BRANCHES:
		var ids: Array[StringName] = []
		for tid in catalog.ids_of(TechnologyDefinition):
			if catalog.technology(tid).branch == branch:
				ids.append(tid)
		if ids.is_empty():
			continue
		ids.sort_custom(func(a, b): return catalog.technology(a).tier < catalog.technology(b).tier)
		research_picker.list.add_child(_section(Loc.t("branch." + String(branch))))
		var grid := _card_grid(research_picker.list, 3)
		for tid in ids:
			var b := _card(research_picker, Loc.def_name(catalog, tid), "Pesquisar", Color(0.7, 0.55, 1.0))
			var captured := tid
			b.set_meta("confirm", func(): research_requested.emit(captured))
			research_buttons[tid] = b
			grid.add_child(b)
	_add_page(stack, "research", research)

	# Frota: destino, naves (cartões + ficha) e naves em trânsito.
	var fleet := VBoxContainer.new()
	fleet.add_theme_constant_override("separation", 8)
	var frow := HBoxContainer.new()
	frow.add_theme_constant_override("separation", 10)
	fleet.add_child(frow)
	var dl := Label.new()
	dl.text = "Destino"
	dl.add_theme_font_size_override("font_size", 16)
	frow.add_child(dl)
	target_option = OptionButton.new()
	target_option.custom_minimum_size = Vector2(0, 52)
	target_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	target_option.focus_mode = Control.FOCUS_NONE
	target_option.fit_to_longest_item = false
	target_option.clip_text = true
	target_option.add_theme_font_size_override("font_size", 16)
	target_option.item_selected.connect(func(_i): fleet_target_changed())
	frow.add_child(target_option)
	fleet_picker = _make_picker(fleet, 2, 270, "Lançar")
	var fgrid := _card_grid(fleet_picker.list, 2)
	for shid in catalog.ids_of(ShipDefinition):
		var b := _card(fleet_picker, Loc.def_name(catalog, shid), "Lançar", Color(0.5, 1.0, 0.6))
		var captured := shid
		b.set_meta("confirm", func(): _emit_launch(captured))
		launch_buttons[shid] = b
		fgrid.add_child(b)
	fleet_picker.list.add_child(_section("Em trânsito"))
	transit_label = _rich(14)
	fleet_picker.list.add_child(transit_label)
	_add_page(stack, "fleet", fleet)

	# Placar: modo, pontuação, objetivos, eventos, diplomacia e corpos do sistema.
	var score := _scroll_page(stack, "score")
	mode_label = _rich(15)
	score.add_child(mode_label)
	score.add_child(_section("Pontuação"))
	score_label = _rich(15)
	score.add_child(score_label)
	score.add_child(_section("Objetivos secundários"))
	objectives_label = _rich(15)
	score.add_child(objectives_label)
	score.add_child(_section("Eventos do sistema"))
	events_label = _rich(15)
	score.add_child(events_label)
	score.add_child(_section("Diplomacia"))
	diplomacy_label = _rich(15)
	score.add_child(diplomacy_label)
	var drow := HBoxContainer.new()
	drow.add_theme_constant_override("separation", 8)
	score.add_child(drow)
	truce_btn = UiTheme.big_button("Propor trégua", 56)
	truce_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	truce_btn.add_theme_font_size_override("font_size", 15)
	truce_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	truce_btn.pressed.connect(func(): diplomacy_requested.emit(GameCommand.DIPLO_PROPOSE, {"kind": "truce"}))
	drow.add_child(truce_btn)
	war_btn = UiTheme.styled_button("Romper trégua", UiTheme.V_DANGER, 56)
	war_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	war_btn.add_theme_font_size_override("font_size", 15)
	war_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	war_btn.pressed.connect(func(): diplomacy_requested.emit(GameCommand.DIPLO_DECLARE_WAR, {}))
	drow.add_child(war_btn)
	var arow := HBoxContainer.new()
	arow.add_theme_constant_override("separation", 8)
	score.add_child(arow)
	ally_option = OptionButton.new()
	ally_option.custom_minimum_size = Vector2(0, 54)
	ally_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ally_option.focus_mode = Control.FOCUS_NONE
	ally_option.clip_text = true
	ally_option.add_theme_font_size_override("font_size", 15)
	ally_option.item_selected.connect(func(_i): fleet_target_changed())
	arow.add_child(ally_option)
	ally_btn = UiTheme.big_button("Propor aliança", 54)
	ally_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ally_btn.add_theme_font_size_override("font_size", 15)
	ally_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ally_btn.pressed.connect(func(): diplomacy_requested.emit(GameCommand.DIPLO_PROPOSE,
		{"kind": "alliance", "to_participant_id": String(selected_ally())}))
	arow.add_child(ally_btn)
	break_ally_btn = UiTheme.styled_button("Romper aliança", UiTheme.V_DANGER, 54)
	break_ally_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	break_ally_btn.add_theme_font_size_override("font_size", 15)
	break_ally_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	break_ally_btn.pressed.connect(func(): diplomacy_requested.emit(GameCommand.DIPLO_DECLARE_WAR,
		{"to_participant_id": String(selected_ally())}))
	arow.add_child(break_ally_btn)
	score.add_child(_section("Corpos do sistema"))
	bodies_label = _rich(15)
	score.add_child(bodies_label)

	# Planeta: ficha física, doutrina, todas as estruturas e o adversário.
	var planet := _scroll_page(stack, "planet")
	planet.add_child(_section("Ficha planetária"))
	planet_sheet_label = _rich(15)
	planet.add_child(planet_sheet_label)
	planet.add_child(_section("Doutrina"))
	doctrine_label = _rich(15)
	planet.add_child(doctrine_label)
	planet.add_child(_section("Estruturas instaladas"))
	structures_box = VBoxContainer.new()
	structures_box.add_theme_constant_override("separation", 4)
	planet.add_child(structures_box)
	planet.add_child(_section("Adversário"))
	intel_label = _rich(15)
	planet.add_child(intel_label)

	# Menu: continuar, som, salvar e sair, render-se.
	var menu := VBoxContainer.new()
	menu.add_theme_constant_override("separation", 12)
	var cont := UiTheme.styled_button("Continuar", UiTheme.V_PRIMARY, 64)
	cont.pressed.connect(close_overlay)
	menu.add_child(cont)
	sound_btn = UiTheme.big_button(Sfx.mode_name(), 60)
	sound_btn.pressed.connect(func(): Sfx.cycle_mode(); sound_btn.text = Sfx.mode_name())
	menu.add_child(sound_btn)
	var gfx := UiTheme.big_button(Graphics.level_name(), 60)
	gfx.pressed.connect(func(): Graphics.cycle(); gfx.text = Graphics.level_name())
	menu.add_child(gfx)
	var save := UiTheme.big_button("Salvar e sair", 60)
	save.pressed.connect(func(): close_overlay(); menu_requested.emit())
	menu.add_child(save)
	surrender_btn = UiTheme.styled_button("Render-se", UiTheme.V_DANGER, 60)
	surrender_btn.pressed.connect(func(): close_overlay(); surrender_requested.emit())
	menu.add_child(surrender_btn)
	var mc := CenterContainer.new()
	var mw := VBoxContainer.new()
	mw.custom_minimum_size.x = 420
	mc.add_child(mw)
	mw.add_child(menu)
	_add_page(stack, "menu", mc)


func _add_page(stack: Control, key: String, page: Control) -> void:
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.visible = false
	stack.add_child(page)
	overlay_pages[key] = page


func _scroll_page(stack: Control, key: String) -> VBoxContainer:
	var sc := TouchScroll.new()
	sc.tapped.connect(func(_c): ui_tapped.emit())
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.set_content(box)
	_add_page(stack, key, sc)
	return box


func show_overlay(key: String) -> void:
	if not overlay_pages.has(key):
		return
	current_overlay = key
	overlay_title.text = OVERLAY_TITLES.get(key, key)
	for k in overlay_pages:
		(overlay_pages[k] as Control).visible = k == key
	for k in side_buttons:
		(side_buttons[k] as Button).modulate = Color(1, 1, 1) if k != key else Color(0.75, 0.95, 1.2)
	var page: Control = overlay_pages[key]
	if page is TouchScroll:
		(page as TouchScroll).scroll_to(0.0)
	_select_card(research_picker, null)
	_select_card(fleet_picker, null)
	if key == "menu" and sound_btn != null:
		sound_btn.text = Sfx.mode_name()
	# O menu é uma janela pequena; as demais ocupam a altura toda.
	var small := key == "menu"
	overlay_panel.offset_left = -270 if small else -450
	overlay_panel.offset_right = 270 if small else 450
	overlay_panel.offset_top = 130 if small else TOP_H + 10
	overlay_panel.offset_bottom = -130 if small else -10
	overlay_panel.visible = true
	overlay_dim.visible = true


func toggle_overlay(key: String) -> void:
	if overlay_panel.visible and current_overlay == key:
		close_overlay()
	else:
		show_overlay(key)


func close_overlay() -> void:
	current_overlay = ""
	overlay_panel.visible = false
	overlay_dim.visible = false
	for k in side_buttons:
		(side_buttons[k] as Button).modulate = Color(1, 1, 1)


## Compatibilidade (ferramentas de captura): 0 fecha tudo, 1 construir, 2 pesquisa, 3 planeta,
## 4 frota, 5 placar.
func show_tab(idx: int) -> void:
	match idx:
		0:
			close_overlay()
		1:
			close_overlay()
			open_context()
		2: show_overlay("research")
		3: show_overlay("planet")
		4: show_overlay("fleet")
		5: show_overlay("score")


## Compatibilidade: a antiga gaveta virou o painel do setor.
func set_drawer_open(open: bool) -> void:
	if open:
		open_context()
	else:
		close_context()


# ---------------------------------------------------------------- Textos flutuantes e modais

func _build_floating() -> void:
	log_label = RichTextLabel.new()  # o registro continua sendo preenchido, mas não aparece
	log_label.bbcode_enabled = true
	log_label.visible = false
	add_child(log_label)
	thinking_label = Label.new()
	thinking_label.anchor_left = 0.0
	thinking_label.anchor_right = 1.0
	thinking_label.offset_top = TOP_H + 10
	thinking_label.offset_bottom = TOP_H + 42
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
	toast_label.offset_top = TOP_H + 44
	toast_label.offset_bottom = TOP_H + 76
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_font_size_override("font_size", 18)
	toast_label.add_theme_color_override("font_color", Color(1, 0.9, 0.6))
	toast_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	toast_label.add_theme_constant_override("outline_size", 6)
	toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toast_label)


func _build_modals() -> void:
	# Proposta diplomática recebida (ação livre: aceitar ou recusar sem gastar o turno)
	proposal_panel = PanelContainer.new()
	proposal_panel.anchor_left = 0.5
	proposal_panel.anchor_right = 0.5
	proposal_panel.offset_left = -300
	proposal_panel.offset_right = 300
	proposal_panel.offset_top = 150
	proposal_panel.visible = false
	proposal_panel.add_theme_stylebox_override("panel", _modal_style(Color(0.45, 0.85, 1.0)))
	add_child(proposal_panel)
	var pb := VBoxContainer.new()
	pb.add_theme_constant_override("separation", 12)
	proposal_panel.add_child(pb)
	pb.add_child(UiTheme.title_label("Proposta diplomática", 20))
	proposal_label = Label.new()
	proposal_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	proposal_label.add_theme_font_size_override("font_size", 16)
	pb.add_child(proposal_label)
	var prow := HBoxContainer.new()
	pb.add_child(prow)
	var acc := UiTheme.styled_button("Aceitar trégua", UiTheme.V_PRIMARY, 56)
	proposal_accept_btn = acc
	acc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	acc.pressed.connect(func(): diplomacy_requested.emit(GameCommand.DIPLO_RESPOND, {"accept": true}))
	prow.add_child(acc)
	var rej := UiTheme.styled_button("Recusar", UiTheme.V_GHOST, 56)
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
	result_dim = ColorRect.new()
	result_dim.color = Color(0.0, 0.01, 0.03, 0.62)
	result_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	result_dim.visible = false
	add_child(result_dim)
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
	var rrow := HBoxContainer.new()
	rrow.add_theme_constant_override("separation", 12)
	rb.add_child(rrow)
	result_campaign_btn = UiTheme.styled_button("Voltar à campanha", UiTheme.V_PRIMARY, 60)
	result_campaign_btn.pressed.connect(func(): campaign_requested.emit())
	result_campaign_btn.visible = false
	result_campaign_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result_campaign_btn.size_flags_stretch_ratio = 1.4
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


# ---------------------------------------------------------------- Disposição

## Painel do setor e mira ocupam a faixa entre o planeta e a doca; durante a animação do
## ataque, a faixa fica com os botões de pular e de velocidade.
func _update_layout() -> void:
	if context_panel == null or bottom_panel == null:
		return
	var playback := skip_btn != null and skip_btn.visible
	for p in [context_panel, bottom_panel]:
		var c := p as Control
		c.anchor_left = 0.0
		c.anchor_right = 1.0
		c.anchor_top = 1.0
		c.anchor_bottom = 1.0
		c.offset_left = 6 + PLANET_D + 10
		c.offset_right = -DOCK_W - 6 - 10
		c.offset_bottom = -6
	# Setor ocupado precisa de menos altura que a lista de construção.
	var h := CTX_H
	if sector_view != null and sector_view.visible:
		h = 210 if ammo_section.visible else 150
	context_panel.offset_top = -h - 6
	bottom_panel.offset_top = -AIM_H - 6
	context_panel.visible = context_open and not aim_mode and not playback
	bottom_panel.visible = aim_mode and not playback


## A mira esconde o painel do setor (a vista fica livre) e mostra os controles finos.
func set_aim_mode(on: bool) -> void:
	aim_mode = on
	if on:
		close_overlay()
	_update_layout()


# ---------------------------------------------------------------- Cartões e ficha

func _make_picker(parent: Control, columns: int, detail_w: int, verb: String) -> Picker:
	var pk := Picker.new()
	pk.root = HBoxContainer.new()
	pk.root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pk.root.add_theme_constant_override("separation", 10)
	parent.add_child(pk.root)
	pk.scroll = TouchScroll.new()
	pk.scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pk.scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pk.scroll.tapped.connect(func(_c): ui_tapped.emit())
	pk.root.add_child(pk.scroll)
	pk.list = VBoxContainer.new()
	pk.list.add_theme_constant_override("separation", 6)
	pk.list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pk.scroll.set_content(pk.list)
	var side := Control.new()
	side.custom_minimum_size = Vector2(detail_w, 0)
	side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pk.root.add_child(side)
	pk.hint = Label.new()
	pk.hint.text = "Toque num cartão para ver\no custo e confirmar."
	pk.hint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pk.hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pk.hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pk.hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pk.hint.add_theme_font_size_override("font_size", 15)
	pk.hint.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	side.add_child(pk.hint)
	pk.detail = PanelContainer.new()
	pk.detail.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.1, 0.19, 0.98)
	sb.border_color = UiTheme.ACCENT
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(12)
	pk.detail.add_theme_stylebox_override("panel", sb)
	pk.detail.visible = false
	side.add_child(pk.detail)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pk.detail.add_child(v)
	pk.title = Label.new()
	pk.title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pk.title.add_theme_font_size_override("font_size", 17)
	pk.title.add_theme_color_override("font_color", UiTheme.ACCENT)
	v.add_child(pk.title)
	var body_scroll := TouchScroll.new()
	body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body_scroll)
	pk.body = _rich(14)
	pk.body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_scroll.set_content(pk.body)
	pk.confirm = UiTheme.styled_button(verb, UiTheme.V_PRIMARY, 58)
	pk.confirm.add_theme_font_size_override("font_size", 17)
	pk.confirm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pk.confirm.pressed.connect(func(): _confirm_picker(pk))
	pk.confirm.set_meta("sfx", "")  # o resultado da ação tem som próprio
	v.add_child(pk.confirm)
	return pk


func _card_grid(parent: Control, columns: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(g)
	return g


func _card(pk: Picker, title: String, verb: String, accent: Color) -> ActionCard:
	var c := ActionCard.new()
	c.theme_type_variation = UiTheme.V_LIST
	c.verb = verb
	c.accent = accent
	c.custom_minimum_size = Vector2(0, 70)
	c.set_info(title, "", "", "")
	c.set_meta("picker", pk)
	c.pressed.connect(func(): open_sheet(c))
	c.set_meta("sfx", "ui_open")
	c.changed.connect(func(): if pk.card == c: _render_picker(pk))
	return c


## Escolhe o cartão (ou desmarca, se for o mesmo): a ficha ao lado mostra custo e confirmar.
func open_sheet(card: ActionCard) -> void:
	var pk: Picker = card.get_meta("picker")
	_select_card(pk, null if pk.card == card else card)


func close_sheet() -> void:
	_select_card(build_picker, null)


func _select_card(pk: Picker, card: ActionCard) -> void:
	if pk == null:
		return
	if pk.card != null and is_instance_valid(pk.card):
		pk.card.modulate.v = 1.0
		pk.card.remove_theme_stylebox_override("normal")
	pk.card = card
	if card != null:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.14, 0.24, 0.42)
		sb.border_color = card.accent
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(12)
		sb.set_content_margin_all(10)
		card.add_theme_stylebox_override("normal", sb)
	_render_picker(pk)


func _render_picker(pk: Picker) -> void:
	var c := pk.card
	if c == null or not is_instance_valid(c):
		pk.card = null
		pk.detail.visible = false
		pk.hint.visible = true
		return
	pk.detail.visible = true
	pk.hint.visible = false
	pk.title.text = c.title
	var lines: PackedStringArray = []
	if not c.summary.is_empty():
		lines.append("[b]%s[/b]" % c.summary)
	if not c.reason.is_empty() and not c.done:
		lines.append("[color=#ff9a80]%s[/color]" % c.reason)
	if not c.detail.is_empty():
		lines.append(c.detail)
	pk.body.text = "\n".join(lines)
	pk.confirm.visible = not c.done
	pk.confirm.disabled = not c.enabled()
	pk.confirm.text = c.verb if c.enabled() else "%s · indisponível" % c.verb


func _confirm_picker(pk: Picker) -> void:
	var c := pk.card
	if c == null or not c.enabled():
		return
	_select_card(pk, null)
	var cb: Variant = c.get_meta("confirm", null)
	if cb is Callable:
		(cb as Callable).call()


# ---------------------------------------------------------------- Frota e alianças

func selected_target() -> StringName:
	if target_option.selected < 0 or target_option.selected >= target_ids.size():
		return &""
	return target_ids[target_option.selected]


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


# ---------------------------------------------------------------- Peças de interface

func _panel_style(edge: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.035, 0.05, 0.1, 0.92)
	sb.border_color = Color(edge.r, edge.g, edge.b, 0.55)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(16)
	sb.corner_detail = 8
	sb.set_content_margin_all(10)
	return sb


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
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = Color(UiTheme.ACCENT.r, UiTheme.ACCENT.g, UiTheme.ACCENT.b, 0.3)
	sb.border_width_bottom = 1
	sb.content_margin_top = 8
	sb.content_margin_bottom = 4
	l.add_theme_stylebox_override("normal", sb)
	return l


## Janela modal: vidro escuro, borda acesa e halo da cor do assunto.
func _modal_style(edge: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.06, 0.12, 0.97)
	sb.border_color = edge
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(18)
	sb.corner_detail = 10
	sb.set_content_margin_all(18)
	sb.shadow_color = Color(edge.r, edge.g, edge.b, 0.25)
	sb.shadow_size = 20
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
	if handoff_panel.visible or overlay_panel.visible or result_panel.visible:
		return true
	for c in [top_panel, planet_panel, context_panel, dock_panel, side_menu, bottom_panel, skip_btn, speed_btn, proposal_panel]:
		if (c as Control).visible and (c as Control).get_global_rect().has_point(p):
			return true
	return false


func toast(text: String) -> void:
	if text.begins_with("Ação recusada"):
		Sfx.play("ui_error", -4.0)
	toast_label.text = text
	_toast_time = 2.5


var _last_playback: bool = false


func _process(delta: float) -> void:
	if skip_btn.visible != _last_playback:
		_last_playback = skip_btn.visible
		_update_layout()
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
	clock_label.text = "%02d:%02d" % [secs / 60, secs % 60]
	clock_label.add_theme_color_override("font_color", Color(1.0, 0.6, 0.25) if secs <= 120 else Color(0.85, 0.9, 1.0))
