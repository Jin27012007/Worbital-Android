extends TestCase
## Painel por toque (TouchScroll): eventos de toque reais passam pela Viewport, como no Android.
## Toque curto aciona o botão; arrastar sobre os botões rola sem acionar; o par emulado
## (mouse a partir do toque) não aciona de novo.

var _hits: Dictionary = {}


func _root() -> Window:
	return tree.root


func _make(n: int = 10) -> TouchScroll:
	_hits.clear()
	var ts := TouchScroll.new()
	ts.position = Vector2(40, 40)
	ts.size = Vector2(300, 200)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	for i in n:
		var b := Button.new()
		b.text = "item %d" % i
		b.custom_minimum_size = Vector2(0, 60)
		var k := i
		b.pressed.connect(func(): _hits[k] = int(_hits.get(k, 0)) + 1)
		box.add_child(b)
	ts.set_content(box)
	_root().add_child(ts)
	box.notification(Container.NOTIFICATION_SORT_CHILDREN)
	ts.size = Vector2(300, 200)
	ts.scroll_to(0.0)
	return ts


func _touch(pos: Vector2, pressed: bool, device: int = 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = pos
	e.pressed = pressed
	e.device = device
	_root().push_input(e, true)


func _drag(pos: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = 0
	e.position = pos
	e.relative = rel
	_root().push_input(e, true)


func _mouse(pos: Vector2, pressed: bool, device: int = 0) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = pos
	e.global_position = pos
	e.pressed = pressed
	e.device = device
	_root().push_input(e, true)


func test_tap_activates_button_under_finger_once() -> void:
	var ts := _make()
	# Toque real + mouse emulado do mesmo gesto (como o Android entrega).
	_touch(Vector2(140, 70), true)
	_mouse(Vector2(140, 70), true, InputEvent.DEVICE_ID_EMULATION)
	_touch(Vector2(141, 71), false)
	_mouse(Vector2(141, 71), false, InputEvent.DEVICE_ID_EMULATION)
	check_eq(int(_hits.get(0, 0)), 1, "item 0 acionado uma vez")
	check_eq(_hits.size(), 1, "só o item tocado %s" % str(_hits))
	# Segundo item (y local 60..120).
	_touch(Vector2(140, 130), true)
	_touch(Vector2(140, 130), false)
	check_eq(int(_hits.get(1, 0)), 1, "item 1 acionado")
	ts.free()


func test_drag_over_buttons_scrolls_without_activating() -> void:
	var ts := _make()
	_touch(Vector2(140, 220), true)
	var y := 220.0
	for i in 10:
		_drag(Vector2(140, y - 14.0), Vector2(0, -14))
		y -= 14.0
	_touch(Vector2(140, y), false)
	check(ts.scroll_y > 100.0, "rolou com o dedo sobre os botões (%.0f)" % ts.scroll_y)
	check(_hits.is_empty(), "arrasto não aciona botão")
	# Depois de rolar, o toque aciona o item que está sob o dedo agora.
	var before := ts.scroll_y
	ts._velocity = 0.0
	_touch(Vector2(140, 70), true)
	_touch(Vector2(140, 70), false)
	var expected := int((30.0 + before) / 60.0)
	check_eq(int(_hits.get(expected, 0)), 1, "toque após rolar aciona o item %d" % expected)
	ts.free()


func test_small_jitter_still_counts_as_tap() -> void:
	var ts := _make()
	_touch(Vector2(140, 70), true)
	_drag(Vector2(143, 75), Vector2(3, 5))
	_drag(Vector2(139, 66), Vector2(-4, -9))
	_touch(Vector2(139, 66), false)
	check_eq(int(_hits.get(0, 0)), 1, "tremida do dedo ainda é toque")
	check_eq(ts.scroll_y, 0.0, "sem rolagem")
	ts.free()


func test_real_mouse_click_and_disabled_button() -> void:
	var ts := _make()
	_mouse(Vector2(140, 70), true)
	_touch(Vector2(140, 70), true, InputEvent.DEVICE_ID_EMULATION)
	_mouse(Vector2(140, 70), false)
	_touch(Vector2(140, 70), false, InputEvent.DEVICE_ID_EMULATION)
	check_eq(int(_hits.get(0, 0)), 1, "clique de mouse aciona uma vez")
	((ts.content.get_child(1)) as Button).disabled = true
	_touch(Vector2(140, 130), true)
	_touch(Vector2(140, 130), false)
	check(not _hits.has(1), "botão desabilitado não aciona")
	ts.free()


func test_scroll_clamped_and_wheel() -> void:
	var ts := _make()
	ts.scroll_to(99999.0)
	check_eq(ts.scroll_y, 600.0 - 200.0, "limite inferior")
	ts.scroll_to(-50.0)
	check_eq(ts.scroll_y, 0.0, "limite superior")
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_WHEEL_DOWN
	e.pressed = true
	e.position = Vector2(140, 100)
	e.factor = 1.0
	_root().push_input(e, true)
	check(ts.scroll_y > 0.0, "roda do mouse rola")
	ts.free()


func test_hud_cards_open_sheet_and_confirm_builds() -> void:
	var hud_script := load("res://scripts/presentation/match/hud.gd")
	var hud: Control = hud_script.new()
	_root().add_child(hud)
	hud.call("build", catalog, &"faction.archetype.industrial")
	var got: Array = []
	hud.connect("build_requested", func(sid): got.append(sid))
	var cards: Dictionary = hud.get("build_buttons")
	var card: ActionCard = cards[&"structure.basic_mine"]
	card.set_info("Mina", "36 Energia", "Gera Energia", "")
	card.pressed.emit()
	check((hud.get("sheet_panel") as Control).visible, "toque no cartão abre a ficha")
	check(got.is_empty(), "abrir a ficha não constrói")
	var blocked: ActionCard = cards[&"structure.refinery"]
	blocked.set_info("Refinaria", "", "", "exige: Mina")
	blocked.pressed.emit()
	check((hud.get("sheet_confirm") as Button).disabled, "bloqueado: confirmar desabilitado")
	card.pressed.emit()
	(hud.get("sheet_confirm") as Button).pressed.emit()
	check_eq(got, [&"structure.basic_mine"], "confirmar constrói")
	check(not (hud.get("sheet_panel") as Control).visible, "ficha fecha após confirmar")
	# O minimapa é o menu: tocar num setor abre o painel; tocar de novo fecha.
	var mm: Control = hud.get("minimap")
	mm.set("sectors", [{"kind": "empty"}, {"kind": "empty"}, {"kind": "ok"}, {"kind": "empty"}])
	mm.emit_signal("sector_selected", 1)
	check(bool(hud.get("context_open")), "tocar no setor abre o painel do setor")
	check((hud.get("context_panel") as Control).visible, "painel do setor visível")
	hud.call("set_aim_mode", true)
	check(not (hud.get("context_panel") as Control).visible, "mirar esconde o painel do setor")
	check((hud.get("bottom_panel") as Control).visible, "mirar mostra o ajuste fino")
	hud.call("set_aim_mode", false)
	check((hud.get("context_panel") as Control).visible, "sair da mira devolve o painel")
	mm.set("selected", 1)
	mm.emit_signal("sector_selected", 1)
	check(not bool(hud.get("context_open")), "tocar de novo no mesmo setor fecha")
	# Janelas por cima da vista: Pesquisa abre e bloqueia o toque na vista.
	hud.call("toggle_overlay", "research")
	check((hud.get("overlay_panel") as Control).visible, "Pesquisa abre a janela")
	check(bool(hud.call("blocks_point", Vector2(640, 360))), "janela aberta bloqueia a vista")
	hud.call("toggle_overlay", "research")
	check(not (hud.get("overlay_panel") as Control).visible, "segundo toque fecha")
	hud.free()
