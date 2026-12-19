class_name UiTheme
extends RefCounted
## Tema para toque: fontes grandes e botões altos.

const ACCENT := Color(0.45, 0.8, 1.0)
const DANGER := Color(1.0, 0.45, 0.35)
const OK := Color(0.55, 0.95, 0.6)
const PANEL_BG := Color(0.035, 0.05, 0.1, 0.84)
## Cor por participante, a mesma no painel (nomes) e nos anéis da vista: você em verde e cada
## inimigo com um tom próprio, na ordem dos participantes.
const PLAYER_COLOR := Color(0.55, 0.95, 0.6)
const ENEMY_COLORS: Array[Color] = [Color(1.0, 0.55, 0.45), Color(1.0, 0.82, 0.35), Color(0.85, 0.55, 1.0), Color(0.45, 0.85, 1.0), Color(0.55, 1.0, 0.6), Color(1.0, 0.5, 0.8), Color(0.75, 0.95, 0.35), Color(1.0, 0.68, 0.2), Color(0.6, 0.65, 1.0), Color(0.4, 1.0, 0.88)]


const TEXT := Color(0.9, 0.93, 1.0)
const TEXT_DIM := Color(0.62, 0.68, 0.8)
const PRIMARY := Color(0.12, 0.55, 0.85)
const BTN_BG := Color(0.1, 0.15, 0.28)
## Variações de tipo (Button.theme_type_variation): ação principal, perigo, discreto e aba.
const V_PRIMARY := &"PrimaryButton"
const V_DANGER := &"DangerButton"
const V_GHOST := &"GhostButton"
const V_TAB := &"TabButton"
const V_LIST := &"ListButton"
const V_TITLE := &"TitleLabel"
const V_CAPTION := &"CaptionLabel"
const V_CARD := &"CardPanel"


## Caixa de botão com profundidade: borda inferior escura (sombra), topo levemente claro
## e cantos bem arredondados; `sunk` desloca o volume para dentro (pressionado).
static func _btn_box(bg: Color, edge: Color, sunk: bool = false, radius: int = 14) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 10
	sb.border_color = edge
	sb.border_width_top = 3 if sunk else 1
	sb.border_width_bottom = 1 if sunk else 4
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8 + (2 if sunk else 0)
	sb.content_margin_bottom = 8 - (2 if sunk else 0)
	sb.anti_aliasing = true
	return sb


static func _button_set(th: Theme, type: StringName, base: Color, accent: Color) -> void:
	th.set_stylebox("normal", type, _btn_box(base, base.darkened(0.55)))
	var hover := _btn_box(base.lightened(0.14), accent)
	hover.border_width_bottom = 4
	hover.border_color = accent.darkened(0.2)
	th.set_stylebox("hover", type, hover)
	th.set_stylebox("pressed", type, _btn_box(base.darkened(0.25).lerp(accent, 0.25), accent, true))
	th.set_stylebox("hover_pressed", type, _btn_box(base.lerp(accent, 0.35), accent, true))
	var dis := _btn_box(Color(base.r, base.g, base.b, 0.35).darkened(0.3), Color(0, 0, 0, 0.25))
	th.set_stylebox("disabled", type, dis)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_corner_radius_all(14)
	focus.border_color = accent
	focus.set_border_width_all(2)
	th.set_stylebox("focus", type, focus)


static func build() -> Theme:
	var th := Theme.new()
	th.default_font_size = 20
	var title_font := FontVariation.new()
	title_font.base_font = ThemeDB.fallback_font
	title_font.variation_embolden = 0.9
	title_font.spacing_glyph = 2
	var bold_font := FontVariation.new()
	bold_font.base_font = ThemeDB.fallback_font
	bold_font.variation_embolden = 0.5
	th.set_color("font_color", "Label", TEXT)
	# Painéis em vidro escuro com sombra suave e borda luminosa fina.
	var panel := StyleBoxFlat.new()
	panel.bg_color = PANEL_BG
	panel.border_color = Color(0.35, 0.55, 0.95, 0.35)
	panel.set_border_width_all(1)
	panel.border_width_top = 2
	panel.set_corner_radius_all(16)
	panel.corner_detail = 10
	panel.set_content_margin_all(12)
	panel.shadow_color = Color(0, 0, 0, 0.45)
	panel.shadow_size = 10
	panel.shadow_offset = Vector2(0, 4)
	th.set_stylebox("panel", "PanelContainer", panel)
	var card := panel.duplicate() as StyleBoxFlat
	card.bg_color = Color(0.07, 0.1, 0.19, 0.92)
	card.set_content_margin_all(16)
	th.set_type_variation(V_CARD, "PanelContainer")
	th.set_stylebox("panel", V_CARD, card)
	# Botões
	_button_set(th, "Button", BTN_BG, ACCENT)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		th.set_color(c, "Button", TEXT)
	th.set_color("font_disabled_color", "Button", Color(0.45, 0.48, 0.55))
	th.set_type_variation(V_PRIMARY, "Button")
	_button_set(th, V_PRIMARY, PRIMARY, Color(0.55, 0.9, 1.0))
	th.set_font("font", V_PRIMARY, bold_font)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		th.set_color(c, V_PRIMARY, Color(1, 1, 1))
	th.set_type_variation(V_DANGER, "Button")
	_button_set(th, V_DANGER, Color(0.42, 0.12, 0.15), DANGER)
	th.set_color("font_color", V_DANGER, Color(1.0, 0.82, 0.78))
	th.set_type_variation(V_GHOST, "Button")
	_button_set(th, V_GHOST, Color(0.1, 0.14, 0.26, 0.55), ACCENT)
	th.set_color("font_color", V_GHOST, TEXT_DIM)
	th.set_type_variation(V_TAB, "Button")
	_button_set(th, V_TAB, Color(0.08, 0.11, 0.2), ACCENT)
	th.set_stylebox("pressed", V_TAB, _btn_box(Color(0.16, 0.36, 0.62), ACCENT, true))
	th.set_stylebox("hover_pressed", V_TAB, _btn_box(Color(0.2, 0.42, 0.7), ACCENT, true))
	th.set_color("font_color", V_TAB, TEXT_DIM)
	th.set_color("font_pressed_color", V_TAB, Color(1, 1, 1))
	th.set_color("font_hover_pressed_color", V_TAB, Color(1, 1, 1))
	# Itens de lista (construir, pesquisar, lançar, comércio, arsenal): cartão alinhado à esquerda
	# com faixa de destaque; o item selecionado (toggle) ganha a borda acesa.
	th.set_type_variation(V_LIST, "Button")
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var lb := StyleBoxFlat.new()
		lb.set_corner_radius_all(10)
		lb.corner_detail = 8
		lb.content_margin_left = 16
		lb.content_margin_right = 12
		lb.content_margin_top = 8
		lb.content_margin_bottom = 8
		lb.border_width_left = 4
		lb.anti_aliasing = true
		match st:
			"normal":
				lb.bg_color = Color(0.09, 0.13, 0.24, 0.95)
				lb.border_color = Color(0.3, 0.5, 0.85, 0.7)
			"hover":
				lb.bg_color = Color(0.13, 0.19, 0.34)
				lb.border_color = ACCENT
			"pressed", "hover_pressed":
				lb.bg_color = Color(0.12, 0.3, 0.52)
				lb.border_color = ACCENT
				lb.set_border_width_all(2)
				lb.border_width_left = 6
			"disabled":
				lb.bg_color = Color(0.06, 0.08, 0.14, 0.75)
				lb.border_color = Color(0.3, 0.32, 0.4, 0.5)
		th.set_stylebox(st, V_LIST, lb)
	th.set_color("font_disabled_color", V_LIST, Color(0.55, 0.6, 0.7))
	th.set_font_size("font_size", V_LIST, 15)
	# Listas suspensas e menus.
	_button_set(th, "OptionButton", BTN_BG, ACCENT)
	th.set_color("font_color", "OptionButton", TEXT)
	var popup := panel.duplicate() as StyleBoxFlat
	popup.bg_color = Color(0.06, 0.09, 0.17, 0.98)
	popup.set_content_margin_all(8)
	th.set_stylebox("panel", "PopupMenu", popup)
	var phover := StyleBoxFlat.new()
	phover.bg_color = Color(0.18, 0.32, 0.58)
	phover.set_corner_radius_all(8)
	th.set_stylebox("hover", "PopupMenu", phover)
	th.set_constant("v_separation", "PopupMenu", 14)
	th.set_font_size("font_size", "PopupMenu", 22)
	# Campos de texto/número.
	var le := StyleBoxFlat.new()
	le.bg_color = Color(0.04, 0.06, 0.12, 0.95)
	le.border_color = Color(0.3, 0.45, 0.8, 0.6)
	le.set_border_width_all(1)
	le.set_corner_radius_all(10)
	le.content_margin_left = 12
	le.content_margin_right = 12
	th.set_stylebox("normal", "LineEdit", le)
	var lef := le.duplicate() as StyleBoxFlat
	lef.border_color = ACCENT
	lef.set_border_width_all(2)
	th.set_stylebox("focus", "LineEdit", lef)
	# Títulos e legendas.
	th.set_type_variation(V_TITLE, "Label")
	th.set_font("font", V_TITLE, title_font)
	th.set_font_size("font_size", V_TITLE, 34)
	th.set_color("font_color", V_TITLE, ACCENT)
	th.set_color("font_shadow_color", V_TITLE, Color(0.1, 0.5, 1.0, 0.45))
	th.set_constant("shadow_offset_x", V_TITLE, 0)
	th.set_constant("shadow_offset_y", V_TITLE, 2)
	th.set_constant("shadow_outline_size", V_TITLE, 10)
	th.set_type_variation(V_CAPTION, "Label")
	th.set_font_size("font_size", V_CAPTION, 15)
	th.set_color("font_color", V_CAPTION, TEXT_DIM)
	th.set_color("default_color", "RichTextLabel", TEXT)
	# Sliders para o polegar: trilho grosso e alça de 34 px.
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.12, 0.16, 0.28)
	track.set_corner_radius_all(6)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	th.set_stylebox("slider", "HSlider", track)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.2, 0.6, 0.95)
	fill.set_corner_radius_all(6)
	fill.content_margin_top = 6
	fill.content_margin_bottom = 6
	th.set_stylebox("grabber_area", "HSlider", fill)
	th.set_stylebox("grabber_area_highlight", "HSlider", fill)
	var knob := _circle_texture(36, Color(0.95, 0.98, 1.0), ACCENT)
	th.set_icon("grabber", "HSlider", knob)
	th.set_icon("grabber_highlight", "HSlider", knob)
	th.set_icon("grabber_disabled", "HSlider", _circle_texture(36, Color(0.4, 0.42, 0.5), Color(0.3, 0.3, 0.35)))
	# Barra de rolagem larga (arrastável com o dedo).
	var sc := StyleBoxFlat.new()
	sc.bg_color = Color(0.1, 0.12, 0.2, 0.5)
	sc.set_corner_radius_all(6)
	sc.content_margin_left = 6
	sc.content_margin_right = 6
	th.set_stylebox("scroll", "VScrollBar", sc)
	for st in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var g := StyleBoxFlat.new()
		g.bg_color = Color(0.3, 0.45, 0.75) if st == "grabber" else Color(0.5, 0.72, 1.0)
		g.set_corner_radius_all(6)
		g.content_margin_left = 6
		g.content_margin_right = 6
		th.set_stylebox(st, "VScrollBar", g)
	th.set_constant("separation", "VBoxContainer", 10)
	th.set_constant("separation", "HBoxContainer", 10)
	th.set_constant("h_separation", "GridContainer", 10)
	th.set_constant("v_separation", "GridContainer", 10)
	return th


## Fundo animado das telas de menu: céu estrelado com nebulosas que derivam devagar.
static func backdrop(seed_value: float = 3.0) -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/menu_backdrop.gdshader")
	mat.set_shader_parameter("seed", seed_value)
	r.material = mat
	return r


## Botão com variação de estilo (primário, perigo, discreto, aba).
static func styled_button(text: String, variation: StringName, min_h: int = 58) -> Button:
	var b := big_button(text, min_h)
	b.theme_type_variation = variation
	return b


## Item de lista: primeira linha é o nome, a segunda o custo/efeito ou o motivo do bloqueio.
static func list_button(text: String, min_h: int = 58) -> Button:
	var b := big_button(text, min_h)
	b.theme_type_variation = V_LIST
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return b


static func title_label(text: String, size: int = 34) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = V_TITLE
	if size != 34:
		l.add_theme_font_size_override("font_size", size)
	return l


static func caption_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = V_CAPTION
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	return l


static func participant_color(state: MatchState, participant_id: StringName, human_id: StringName) -> Color:
	if participant_id == human_id:
		return PLAYER_COLOR
	var k := 0
	for p in state.participants:
		if p.entity_id == participant_id:
			return ENEMY_COLORS[k % ENEMY_COLORS.size()]
		if p.entity_id != human_id:
			k += 1
	return Color(0.8, 0.8, 0.8)


static func big_button(text: String, min_h: int = 58) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, min_h)
	b.focus_mode = Control.FOCUS_NONE
	return b


static func _circle_texture(d: int, fill: Color, border: Color) -> ImageTexture:
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	var c := (d - 1) * 0.5
	for y in d:
		for x in d:
			var r := Vector2(x - c, y - c).length()
			var a := clampf(c - r + 0.5, 0.0, 1.0)
			var col := fill if r < c - 3.0 else border
			img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
	return ImageTexture.create_from_image(img)
