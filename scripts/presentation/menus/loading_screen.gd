extends Node
## Tela de carregamento entre a preparação e a partida. Executa a montagem da sessão
## (AppState.run_pending_launch), carrega a cena da partida e a instancia por baixo da
## tela (os planetas em voxel são esculpidos no _ready dela); só então troca a cena atual
## e some num fade. Fica numa CanvasLayer alta para cobrir também a HUD da partida.

const TIPS: PackedStringArray = [
	"A gravidade de cada planeta curva o disparo: mire um pouco à frente da órbita do alvo.",
	"Toque num setor do minimapa para escolher a arma daquele slot; depois MIRAR e toque duplo para disparar.",
	"Escudos absorvem o primeiro dano; armas de energia e EMP os derrubam mais rápido.",
	"Bombardeie a estrela até zerar a integridade: ela vira um buraco negro e puxa todos em espiral.",
	"Na Incursão, impactos cinéticos desviam o planeta errante; o repulsor triplica o empurrão.",
	"Com mais de um inimigo é todos contra todos: alianças na aba Placar mudam o jogo.",
	"Aos 20 minutos a estrela entra em fúria: tempestades solares desligam as defesas de todos.",
	"Estruturas ocupam os 8 setores do planeta. Crateras podem destruir o que está no setor atingido.",
	"Pesquisa e construção liberam armas novas ao longo da partida; ninguém começa com tudo.",
]
const STEP_MIN_S := 0.18

var _layer: CanvasLayer
var _root: Control
var _bar: ProgressBar
var _step: Label
var _tip: Label
var _shown: float = 0.0
var _target: float = 0.0
var _tip_t: float = 0.0
var _tip_i: int = 0


func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 100
	add_child(_layer)
	_root = Control.new()
	_root.theme = UiTheme.build()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.add_child(_root)
	var bg := ColorRect.new()
	bg.color = Color(0.01, 0.012, 0.03)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)
	_root.add_child(UiTheme.backdrop(7.0))
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 640
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)
	var title := UiTheme.title_label("ASTRAL FRONT", 54)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var cap := UiTheme.title_label(_caption(), 24)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(cap)
	var gap := Control.new()
	gap.custom_minimum_size.y = 20
	box.add_child(gap)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size.y = 18
	_bar.show_percentage = false
	_bar.max_value = 1.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = UiTheme.ACCENT
	fill.set_corner_radius_all(9)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.08, 0.11, 0.2, 0.95)
	back.set_corner_radius_all(9)
	back.border_color = Color(0.25, 0.4, 0.6)
	back.set_border_width_all(1)
	_bar.add_theme_stylebox_override("fill", fill)
	_bar.add_theme_stylebox_override("background", back)
	box.add_child(_bar)
	_step = UiTheme.caption_label("Preparando…")
	_step.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_step.add_theme_font_size_override("font_size", 17)
	box.add_child(_step)
	var gap2 := Control.new()
	gap2.custom_minimum_size.y = 26
	box.add_child(gap2)
	_tip_i = posmod(int(Time.get_ticks_msec() / 7), TIPS.size())
	_tip = UiTheme.caption_label("DICA · " + TIPS[_tip_i])
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD
	_tip.add_theme_font_size_override("font_size", 16)
	box.add_child(_tip)
	_run.call_deferred()


func _process(delta: float) -> void:
	_shown = move_toward(_shown, _target, delta * 1.6)
	if _bar != null:
		_bar.value = _shown
	_tip_t += delta
	if _tip_t > 4.5 and _tip != null:
		_tip_t = 0.0
		_tip_i = (_tip_i + 1) % TIPS.size()
		_tip.text = "DICA · " + TIPS[_tip_i]


func _caption() -> String:
	var info: Dictionary = AppState.loading_info
	var catalog := AppState.catalog
	match String(info.get("kind", "")):
		"mission":
			var m := catalog.mission(StringName(info.get("mission_id", "")))
			return "Missão · %s\n%s" % [Loc.t(m.name_key) if m != null else "", info.get("government", "")]
		"continue":
			return "Continuando a partida · rodada %d" % int(info.get("round", 1))
		_:
			var md := catalog.mode(StringName(info.get("mode_id", "")))
			var n := int(info.get("participants", 2))
			return "%s · %d participantes\n%s" % [Loc.t(md.name_key) if md != null else "Escaramuça", n, info.get("government", "")]


## Mostra a etapa e deixa a tela desenhar antes do trabalho pesado seguinte.
func _set_step(progress: float, text: String) -> void:
	_target = progress
	_step.text = text
	var until := Time.get_ticks_msec() + int(STEP_MIN_S * 1000.0)
	await get_tree().process_frame
	await get_tree().process_frame
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame


func _run() -> void:
	await _set_step(0.15, "Gerando o sistema estelar e as órbitas…")
	if not AppState.run_pending_launch():
		AppState.last_message = "Não foi possível montar a partida."
		AppState.go_to_menu()
		return
	await _set_step(0.4, "Carregando a cena da partida…")
	var packed := load(AppState.MATCH_SCENE) as PackedScene
	await _set_step(0.6, "Esculpindo planetas em voxel…")
	var match_scene := packed.instantiate()
	get_tree().root.add_child(match_scene)
	await _set_step(0.9, "Acendendo a estrela…")
	_target = 1.0
	_step.text = "Pronto!"
	await get_tree().create_timer(0.25).timeout
	get_tree().current_scene = match_scene
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.35)
	tw.tween_callback(queue_free)
