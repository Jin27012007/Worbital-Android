class_name UiTheme
extends RefCounted
## Tema para toque: fontes grandes e botões altos.

const ACCENT := Color(0.45, 0.8, 1.0)
const DANGER := Color(1.0, 0.45, 0.35)
const OK := Color(0.55, 0.95, 0.6)
const PANEL_BG := Color(0.05, 0.07, 0.13, 0.88)
## Cor por participante, a mesma no painel (nomes) e nos anéis da vista: você em verde e cada
## inimigo com um tom próprio, na ordem dos participantes.
const PLAYER_COLOR := Color(0.55, 0.95, 0.6)
const ENEMY_COLORS: Array[Color] = [Color(1.0, 0.55, 0.45), Color(1.0, 0.82, 0.35), Color(0.85, 0.55, 1.0), Color(0.45, 0.85, 1.0)]


static func build() -> Theme:
	var th := Theme.new()
	th.default_font_size = 20
	var panel := StyleBoxFlat.new()
	panel.bg_color = PANEL_BG
	panel.border_color = Color(0.25, 0.35, 0.6, 0.8)
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(10)
	panel.set_content_margin_all(10)
	th.set_stylebox("panel", "PanelContainer", panel)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(8)
		sb.set_content_margin_all(8)
		match state:
			"normal": sb.bg_color = Color(0.12, 0.18, 0.32)
			"hover": sb.bg_color = Color(0.16, 0.25, 0.45)
			"pressed": sb.bg_color = Color(0.25, 0.4, 0.7)
			"disabled": sb.bg_color = Color(0.1, 0.11, 0.15)
			"focus":
				sb.draw_center = false
				sb.border_color = ACCENT
				sb.set_border_width_all(2)
		th.set_stylebox(state, "Button", sb)
	th.set_color("font_disabled_color", "Button", Color(0.45, 0.48, 0.55))
	# Sliders para o polegar: trilho grosso e alça de 34 px.
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.16, 0.2, 0.32)
	track.set_corner_radius_all(5)
	track.content_margin_top = 5
	track.content_margin_bottom = 5
	th.set_stylebox("slider", "HSlider", track)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.3, 0.55, 0.85)
	fill.set_corner_radius_all(5)
	fill.content_margin_top = 5
	fill.content_margin_bottom = 5
	th.set_stylebox("grabber_area", "HSlider", fill)
	th.set_stylebox("grabber_area_highlight", "HSlider", fill)
	var knob := _circle_texture(34, Color(0.92, 0.96, 1.0), ACCENT)
	th.set_icon("grabber", "HSlider", knob)
	th.set_icon("grabber_highlight", "HSlider", knob)
	th.set_icon("grabber_disabled", "HSlider", _circle_texture(34, Color(0.4, 0.42, 0.5), Color(0.3, 0.3, 0.35)))
	# Barra de rolagem larga (arrastável com o dedo).
	var sc := StyleBoxFlat.new()
	sc.bg_color = Color(0.1, 0.12, 0.2, 0.6)
	sc.set_corner_radius_all(6)
	sc.content_margin_left = 7
	sc.content_margin_right = 7
	th.set_stylebox("scroll", "VScrollBar", sc)
	for st in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var g := StyleBoxFlat.new()
		g.bg_color = Color(0.35, 0.5, 0.8) if st == "grabber" else Color(0.5, 0.7, 1.0)
		g.set_corner_radius_all(6)
		g.content_margin_left = 7
		g.content_margin_right = 7
		th.set_stylebox(st, "VScrollBar", g)
	th.set_constant("separation", "VBoxContainer", 8)
	th.set_constant("separation", "HBoxContainer", 8)
	return th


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
