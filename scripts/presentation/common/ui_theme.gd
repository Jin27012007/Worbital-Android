class_name UiTheme
extends RefCounted
## Tema para toque: fontes grandes e botões altos.

const ACCENT := Color(0.45, 0.8, 1.0)
const DANGER := Color(1.0, 0.45, 0.35)
const OK := Color(0.55, 0.95, 0.6)
const PANEL_BG := Color(0.05, 0.07, 0.13, 0.88)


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
	th.set_constant("separation", "VBoxContainer", 8)
	th.set_constant("separation", "HBoxContainer", 8)
	return th


static func big_button(text: String, min_h: int = 58) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, min_h)
	b.focus_mode = Control.FOCUS_NONE
	return b
