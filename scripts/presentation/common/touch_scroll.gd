class_name TouchScroll
extends Control
## Rolagem vertical feita para o toque, no lugar do ScrollContainer.
##
## No ScrollContainer do Godot o botão sob o dedo bloqueia o arrasto (MOUSE_FILTER_STOP), então
## uma lista feita só de botões não rola no celular. Aqui o próprio TouchScroll recebe todo o
## toque: arrastar em qualquer ponto rola (com inércia); um toque curto, sem arrasto, aciona o
## controle sob o dedo (botão, lista de opções ou um controle com `touch_tap(local_pos)`).
## Campos de texto, sliders e caixas numéricas continuam recebendo o toque direto.
##
## Toque e mouse chegam em dobro (o Godot emula um a partir do outro): vale o primeiro que
## pressionar, e o par emulado é ignorado até ele soltar.

## Disparado depois de acionar um controle por toque (para som e testes).
signal tapped(target: Control)

const DRAG_START_PX: float = 12.0
## Atrito da inércia (por segundo) e velocidade máxima de arremesso (px/s).
const FRICTION: float = 4.5
const MAX_FLING: float = 5200.0
const WHEEL_STEP: float = 72.0
const BAR_W: float = 5.0
const BAR_GAP: float = 3.0
## Brilho do botão enquanto o dedo está sobre ele.
const PRESS_TINT := Color(1.3, 1.3, 1.35)

enum Src { NONE, MOUSE, TOUCH }

var content: Control = null
var scroll_y: float = 0.0
## Reserva à direita para o indicador de rolagem (o conteúdo não passa por baixo dele).
var reserve_bar: bool = true

var _src: int = Src.NONE
var _touch_index: int = -1
var _press_local := Vector2.ZERO
var _dragging: bool = false
var _drag_from_y: float = 0.0
var _last_y: float = 0.0
var _last_t: float = 0.0
var _velocity: float = 0.0
var _hot: Control = null
var _hot_modulate := Color.WHITE
var _bar_alpha: float = 0.0


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _enter_tree() -> void:
	if not get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.connect(_on_node_added)


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)


## Define o conteúdo rolável (qualquer Control; normalmente um VBox ou Grid).
func set_content(c: Control) -> void:
	if content != null:
		content.minimum_size_changed.disconnect(_layout)
		content.minimum_size_changed.disconnect(update_minimum_size)
		remove_child(content)
	content = c
	add_child(c)
	c.minimum_size_changed.connect(_layout)
	c.minimum_size_changed.connect(update_minimum_size)
	_mute_tree(c)
	update_minimum_size()
	_layout()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()


## Como o ScrollContainer sem rolagem horizontal: a largura mínima é a do conteúdo.
func _get_minimum_size() -> Vector2:
	if content == null:
		return Vector2.ZERO
	return Vector2(content.get_combined_minimum_size().x + ((BAR_W + BAR_GAP) if reserve_bar else 0.0), 0.0)


func content_height() -> float:
	return content.get_combined_minimum_size().y if content != null else 0.0


func max_scroll() -> float:
	return maxf(0.0, content_height() - size.y)


func scroll_to(y: float) -> void:
	scroll_y = clampf(y, 0.0, max_scroll())
	_velocity = 0.0
	_layout()


## Rola o mínimo para deixar `c` inteiro à vista.
func ensure_visible(c: Control) -> void:
	if content == null or not is_instance_valid(c) or not is_inside_tree() or not c.is_inside_tree():
		return
	if not content.is_ancestor_of(c):
		return
	var top := c.get_global_rect().position.y - content.get_global_rect().position.y
	if top < scroll_y:
		scroll_to(top)
	elif top + c.size.y > scroll_y + size.y:
		scroll_to(top + c.size.y - size.y)


func _layout() -> void:
	if content == null:
		return
	var w := size.x - ((BAR_W + BAR_GAP) if reserve_bar else 0.0)
	content.size = Vector2(maxf(w, 0.0), content_height())
	scroll_y = clampf(scroll_y, 0.0, max_scroll())
	content.position = Vector2(0.0, -roundf(scroll_y))
	queue_redraw()


func _process(delta: float) -> void:
	if not _dragging and absf(_velocity) > 1.0:
		var before := scroll_y
		scroll_y = clampf(scroll_y + _velocity * delta, 0.0, max_scroll())
		_velocity *= exp(-FRICTION * delta)
		if scroll_y == before or absf(_velocity) < 25.0:
			_velocity = 0.0
		_bar_alpha = 1.0
		_layout()
	elif _bar_alpha > 0.0 and not _dragging:
		_bar_alpha = maxf(0.0, _bar_alpha - delta * 1.6)
		queue_redraw()


func _draw() -> void:
	var total := content_height()
	if total <= size.y + 0.5:
		return
	var h := maxf(36.0, size.y * size.y / total)
	var y := (size.y - h) * (scroll_y / maxf(max_scroll(), 1.0))
	var a := 0.28 + 0.5 * _bar_alpha
	draw_rect(Rect2(size.x - BAR_W, 0.0, BAR_W, size.y), Color(1, 1, 1, 0.05))
	draw_rect(Rect2(size.x - BAR_W, y, BAR_W, h), Color(0.55, 0.8, 1.0, a))


# ---------------------------------------------------------------- Entrada

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			var step := WHEEL_STEP * maxf(mb.factor, 1.0)
			scroll_to(scroll_y + (-step if mb.button_index == MOUSE_BUTTON_WHEEL_UP else step))
			_bar_alpha = 1.0
			accept_event()
			return
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		_pointer(Src.MOUSE, 0, mb.pressed, mb.position)
		accept_event()
	elif event is InputEventMouseMotion:
		if _src == Src.MOUSE:
			_move((event as InputEventMouseMotion).position)
		accept_event()
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		_pointer(Src.TOUCH, st.index, st.pressed, st.position)
		accept_event()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if _src == Src.TOUCH and sd.index == _touch_index:
			_move(sd.position)
		accept_event()


func _pointer(src: int, index: int, pressed: bool, pos: Vector2) -> void:
	if pressed:
		if _src != Src.NONE and _src != src:
			return  # o par emulado do mesmo gesto
		if src == Src.TOUCH and _src == Src.TOUCH and index != _touch_index:
			return  # segundo dedo: ignora
		_src = src
		_touch_index = index
		_press_local = pos
		_dragging = false
		_drag_from_y = scroll_y
		_last_y = pos.y
		_last_t = _now()
		_velocity = 0.0
		_set_hot(_target_at(pos))
		return
	if src != _src or (src == Src.TOUCH and index != _touch_index):
		return
	_src = Src.NONE
	_touch_index = -1
	var target := _hot
	_set_hot(null)
	if _dragging:
		_dragging = false
		_velocity = clampf(_velocity, -MAX_FLING, MAX_FLING)
		return
	if target != null and target.is_visible_in_tree() and target.get_global_rect().has_point(get_global_rect().position + pos):
		_activate(target, pos)


func _move(pos: Vector2) -> void:
	if not _dragging and absf(pos.y - _press_local.y) > DRAG_START_PX:
		_dragging = true
		_set_hot(null)
		# Começa do ponto atual: sem salto ao vencer a zona morta.
		_press_local = pos
		_drag_from_y = scroll_y
	if not _dragging:
		return
	var t := _now()
	var dt := maxf(t - _last_t, 0.001)
	var v := -(pos.y - _last_y) / dt
	_velocity = lerpf(_velocity, v, 0.45)
	_last_y = pos.y
	_last_t = t
	scroll_y = clampf(_drag_from_y - (pos.y - _press_local.y), 0.0, max_scroll())
	_bar_alpha = 1.0
	_layout()


func _now() -> float:
	return float(Time.get_ticks_usec()) / 1_000_000.0


# ---------------------------------------------------------------- Alvos

## Controles que tratam o próprio toque: continuam recebendo os eventos direto.
static func _keeps_input(c: Control) -> bool:
	return c is LineEdit or c is TextEdit or c is Slider or c is SpinBox or c is ScrollBar or c is TouchScroll


func _on_node_added(n: Node) -> void:
	if content != null and n is Control and content.is_ancestor_of(n):
		_mute(n as Control)


func _mute_tree(n: Node) -> void:
	if n is Control:
		_mute(n as Control)
		if _keeps_input(n as Control):
			return
	for ch in n.get_children():
		_mute_tree(ch)


func _mute(c: Control) -> void:
	if not _keeps_input(c):
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE


static func _is_target(c: Control) -> bool:
	if c is BaseButton:
		return not (c as BaseButton).disabled
	return c.has_method("touch_tap")


## Controle acionável mais interno sob o ponto (coordenadas locais deste TouchScroll).
func _target_at(local: Vector2) -> Control:
	if content == null:
		return null
	return _find(content, get_global_rect().position + local)


func _find(n: Node, gp: Vector2) -> Control:
	var kids := n.get_children()
	for i in range(kids.size() - 1, -1, -1):
		var ch := kids[i] as Control
		if ch == null or not ch.visible:
			continue
		var hit := _find(ch, gp)
		if hit != null:
			return hit
	var c := n as Control
	if c != null and c != content and c.visible and _is_target(c) and c.get_global_rect().has_point(gp):
		return c
	return null


func _set_hot(c: Control) -> void:
	if _hot != null and is_instance_valid(_hot):
		_hot.modulate = _hot_modulate
	_hot = c
	if c != null and c is BaseButton:
		_hot_modulate = c.modulate
		c.modulate = Color(_hot_modulate.r * PRESS_TINT.r, _hot_modulate.g * PRESS_TINT.g, _hot_modulate.b * PRESS_TINT.b, _hot_modulate.a)


## Aciona um controle como se tivesse sido clicado.
func _activate(c: Control, local: Vector2) -> void:
	if c is OptionButton:
		(c as OptionButton).show_popup()
	elif c is BaseButton:
		var b := c as BaseButton
		if b.toggle_mode:
			if b.button_group == null or not b.button_pressed:
				b.button_pressed = not b.button_pressed
		b.pressed.emit()
	elif c.has_method("touch_tap"):
		c.call("touch_tap", (get_global_rect().position + local) - c.get_global_rect().position)
	tapped.emit(c)


## Para testes e ferramentas: simula um toque (ou arrasto) em coordenadas locais.
func simulate_tap(local: Vector2) -> void:
	_pointer(Src.TOUCH, 0, true, local)
	_pointer(Src.TOUCH, 0, false, local)


func simulate_drag(from_local: Vector2, to_local: Vector2, steps: int = 6) -> void:
	_pointer(Src.TOUCH, 0, true, from_local)
	for i in range(1, steps + 1):
		_move(from_local.lerp(to_local, float(i) / float(steps)))
	_pointer(Src.TOUCH, 0, false, to_local)
