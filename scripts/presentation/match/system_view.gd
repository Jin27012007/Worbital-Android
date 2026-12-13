extends Node2D
## Vista do sistema estelar (apresentação). Desenha o estado e interpola o playback;
## nunca altera o estado autoritativo. 1 UW = 1 unidade de mundo do Node2D.

signal aim_changed(angle_rad: float, power: float)

const AIM_MAX_DRAG_PX: float = 220.0
const TRAIL_LEN: int = 40

var session: MatchSession
var hud_blocker: Callable  # func(screen_pos) -> bool
var aim_enabled: bool = false
var aim_angle: float = 0.0
var aim_power: float = 0.6
var preview: TrajectoryResult = null
var aim_planet_id: StringName = &""

var _camera: Camera2D
var _font: Font
var _stars_bg: PackedVector2Array = PackedVector2Array()
var _stars_bright: PackedFloat32Array = PackedFloat32Array()
var _touches: Dictionary = {}  # índice -> posição de tela
var _aiming_touch: int = -1
var _pinch_start_dist: float = 0.0
var _pinch_start_zoom: float = 1.0

# Estado visual (posições exibidas)
var _body_pos: Dictionary = {}  # id -> Vector2
var _proj_pos: Dictionary = {}  # id -> Vector2
var _trails: Dictionary = {}  # id -> PackedVector2Array
var _flashes: Array[Dictionary] = []  # {"pos", "age", "damage"}
var _time: float = 0.0


func _ready() -> void:
	_camera = Camera2D.new()
	add_child(_camera)
	_camera.make_current()
	_font = ThemeDB.fallback_font
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345  # apenas decoração
	for i in 260:
		_stars_bg.append(Vector2(rng.randf_range(-2200, 2200), rng.randf_range(-1500, 1500)))
		_stars_bright.append(rng.randf_range(0.2, 1.0))
	get_viewport().size_changed.connect(fit_camera)
	fit_camera()


func set_session(s: MatchSession) -> void:
	session = s
	sync_from_state()


func fit_camera() -> void:
	if _camera == null:
		return
	var vp := get_viewport_rect().size
	var extent := 640.0
	if session != null:
		for o in session.state.orbits:
			extent = maxf(extent, o.semi_major_axis_uw + 60.0)
	# Reserva espaço para o painel lateral (340 px), barra superior (60) e rodapé (150).
	var usable := Vector2(vp.x - 340.0, vp.y - 210.0)
	var z := minf(usable.x, usable.y) / (extent * 2.0)
	_camera.zoom = Vector2(z, z)
	var usable_center := Vector2(usable.x * 0.5, 60.0 + usable.y * 0.5)
	_camera.position = (vp * 0.5 - usable_center) / z


func sync_from_state() -> void:
	if session == null:
		return
	var s := session.state
	_body_pos.clear()
	for p in s.planets:
		_body_pos[p.entity_id] = s.planet_position(p.entity_id, s.simulation_tick)
	var live := {}
	for pr in s.projectiles:
		_proj_pos[pr.entity_id] = pr.position_uw
		live[pr.entity_id] = true
	for id in _proj_pos.keys():
		if not live.has(id):
			_proj_pos.erase(id)
			_trails.erase(id)
	queue_redraw()


## Aplica um frame interpolado do playback.
func show_frame(a: Dictionary, b: Dictionary, t: float) -> void:
	var ba: Dictionary = a["bodies"]
	var bb: Dictionary = b["bodies"]
	for id in ba:
		_body_pos[id] = (ba[id] as Vector2).lerp(bb.get(id, ba[id]), t)
	var pa: Dictionary = a["projectiles"]
	var pb: Dictionary = b["projectiles"]
	var seen := {}
	for id in pa:
		var pos: Vector2 = pa[id]
		if pb.has(id):
			pos = pos.lerp(pb[id], t)
		_proj_pos[id] = pos
		seen[id] = true
		var trail: PackedVector2Array = _trails.get(id, PackedVector2Array())
		if trail.is_empty() or trail[-1].distance_to(pos) > 3.0:
			trail.append(pos)
			if trail.size() > TRAIL_LEN:
				trail.remove_at(0)
		_trails[id] = trail
	for id in _proj_pos.keys():
		if not seen.has(id):
			_proj_pos.erase(id)
			_trails.erase(id)
	queue_redraw()


func add_flash(pos: Vector2, damage: int) -> void:
	_flashes.append({"pos": pos, "age": 0.0, "damage": damage})


func _process(delta: float) -> void:
	_time += delta
	for f in _flashes:
		f["age"] = float(f["age"]) + delta
	_flashes = _flashes.filter(func(f): return float(f["age"]) < 1.2)
	queue_redraw()


# ---------------------------------------------------------------- Entrada

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.pressed:
			if hud_blocker.is_valid() and hud_blocker.call(e.position):
				return
			_touches[e.index] = e.position
			if _touches.size() == 1 and aim_enabled and _near_aim_planet(e.position):
				_aiming_touch = e.index
				_update_aim_from_screen(e.position)
			elif _touches.size() == 2:
				_aiming_touch = -1
				var pts := _touches.values()
				_pinch_start_dist = (pts[0] as Vector2).distance_to(pts[1])
				_pinch_start_zoom = _camera.zoom.x
		else:
			_touches.erase(e.index)
			if e.index == _aiming_touch:
				_aiming_touch = -1
	elif event is InputEventScreenDrag:
		var e := event as InputEventScreenDrag
		if not _touches.has(e.index):
			return
		_touches[e.index] = e.position
		if e.index == _aiming_touch:
			_update_aim_from_screen(e.position)
		elif _touches.size() == 2 and _pinch_start_dist > 0.0:
			var pts := _touches.values()
			var d := (pts[0] as Vector2).distance_to(pts[1])
			_set_zoom(_pinch_start_zoom * d / _pinch_start_dist)
		elif _touches.size() == 1:
			_camera.position -= e.relative / _camera.zoom.x
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_set_zoom(_camera.zoom.x * 1.1)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_zoom(_camera.zoom.x / 1.1)
	elif event is InputEventMagnifyGesture:
		_set_zoom(_camera.zoom.x * (event as InputEventMagnifyGesture).factor)


func _set_zoom(z: float) -> void:
	z = clampf(z, 0.15, 3.0)
	_camera.zoom = Vector2(z, z)


func _screen_to_world(p: Vector2) -> Vector2:
	return get_canvas_transform().affine_inverse() * p


func _near_aim_planet(screen_pos: Vector2) -> bool:
	if not _body_pos.has(aim_planet_id):
		return false
	var screen_planet: Vector2 = get_canvas_transform() * (_body_pos[aim_planet_id] as Vector2)
	return screen_planet.distance_to(screen_pos) < 130.0


func _update_aim_from_screen(screen_pos: Vector2) -> void:
	var screen_planet: Vector2 = get_canvas_transform() * (_body_pos[aim_planet_id] as Vector2)
	var d := screen_pos - screen_planet
	if d.length() < 8.0:
		return
	aim_angle = d.angle()
	aim_power = clampf(d.length() / AIM_MAX_DRAG_PX, 0.0, 1.0)
	aim_changed.emit(aim_angle, aim_power)


# ---------------------------------------------------------------- Desenho

func _px(v: float) -> float:
	return v / maxf(_camera.zoom.x, 0.0001)


func _draw() -> void:
	if session == null:
		return
	var s := session.state
	var catalog := session.catalog
	# Fundo
	for i in _stars_bg.size():
		var b := _stars_bright[i] * (0.75 + 0.25 * sin(_time * 1.3 + i))
		draw_circle(_stars_bg[i], _px(1.2 + b), Color(0.8, 0.85, 1.0, b * 0.7))
	# Órbitas
	for o in s.orbits:
		draw_arc(s.star.position_uw, o.semi_major_axis_uw, 0.0, TAU, 160, Color(0.35, 0.45, 0.75, 0.35), _px(1.5), true)
	# Região válida
	draw_arc(Vector2.ZERO, session.scenario.region_radius_uw, 0.0, TAU, 200, Color(0.6, 0.2, 0.2, 0.18), _px(1.0), true)
	# Estrela
	var sdef := catalog.star(s.star.definition_id)
	for k in 6:
		var rr := s.star.radius_uw * (1.0 + 0.35 * float(6 - k))
		var gc := sdef.glow_color
		gc.a *= 0.18 * float(k + 1) / 6.0
		draw_circle(s.star.position_uw, rr, gc)
	draw_circle(s.star.position_uw, s.star.radius_uw, sdef.core_color)
	draw_circle(s.star.position_uw, s.star.radius_uw * 0.7, sdef.core_color.lightened(0.3))
	# Prévia de mira
	if preview != null and aim_enabled:
		_draw_preview()
	# Projéteis
	for id in _trails:
		var trail: PackedVector2Array = _trails[id]
		if trail.size() >= 2:
			draw_polyline(trail, Color(1.0, 0.85, 0.5, 0.5), _px(2.0), true)
	for id in _proj_pos:
		draw_circle(_proj_pos[id], _px(5.0), Color(1.0, 0.95, 0.75))
		draw_circle(_proj_pos[id], _px(9.0), Color(1.0, 0.7, 0.3, 0.3))
	# Planetas
	for p in s.planets:
		_draw_planet(p)
	# Impactos
	for f in _flashes:
		var age := float(f["age"])
		var k := age / 1.2
		draw_circle(f["pos"], _px(10.0 + 50.0 * k), Color(1.0, 0.6, 0.25, 0.7 * (1.0 - k)))
		if int(f["damage"]) > 0:
			draw_string(_font, (f["pos"] as Vector2) + Vector2(0, -_px(30.0 + 30.0 * k)), "-%d" % f["damage"],
				HORIZONTAL_ALIGNMENT_CENTER, -1, int(_px(26.0)), Color(1, 0.5, 0.4, 1.0 - k))


func _draw_planet(p: PlanetState) -> void:
	var pos: Vector2 = _body_pos.get(p.entity_id, Vector2.ZERO)
	var def := session.catalog.planet(p.definition_id)
	var r := p.radius_uw
	draw_circle(pos, r, def.base_color)
	draw_circle(pos + Vector2(-r * 0.25, -r * 0.2), r * 0.55, def.base_color.lightened(0.18))
	draw_circle(pos + Vector2(r * 0.3, r * 0.25), r * 0.28, def.accent_color.darkened(0.1))
	# Sombra no lado oposto à estrela
	var away := (pos - session.state.star.position_uw).normalized()
	draw_arc(pos, r * 0.82, away.angle() - 1.2, away.angle() + 1.2, 24, Color(0, 0, 0, 0.35), r * 0.36, true)
	# Escudo
	if p.combat.shield_max > 0 and p.combat.shield > 0:
		var frac := float(p.combat.shield) / float(p.combat.shield_max)
		draw_arc(pos, r + _px(7.0), 0.0, TAU, 48, Color(0.4, 0.85, 1.0, 0.25 + 0.5 * frac), _px(3.0), true)
	if p.entity_id == aim_planet_id and aim_enabled:
		draw_arc(pos, r + _px(14.0), 0.0, TAU, 48, Color(0.55, 0.95, 0.6, 0.5 + 0.3 * sin(_time * 4.0)), _px(2.0), true)
	# Barras e nome
	var w := _px(90.0)
	var top := pos + Vector2(-w * 0.5, -r - _px(42.0))
	var c := p.combat
	draw_rect(Rect2(top, Vector2(w, _px(7.0))), Color(0.1, 0.1, 0.15, 0.9))
	draw_rect(Rect2(top, Vector2(w * float(c.core) / float(c.core_max), _px(7.0))), Color(0.95, 0.4, 0.35))
	var top2 := top + Vector2(0, _px(9.0))
	draw_rect(Rect2(top2, Vector2(w, _px(5.0))), Color(0.1, 0.1, 0.15, 0.9))
	if c.shield_max > 0:
		draw_rect(Rect2(top2, Vector2(w * float(c.shield) / float(c.shield_max), _px(5.0))), Color(0.4, 0.8, 1.0))
	draw_string(_font, top + Vector2(0, -_px(6.0)), Loc.t(def.name_key), HORIZONTAL_ALIGNMENT_LEFT, -1, int(_px(20.0)), Color(0.9, 0.95, 1.0))


func _draw_preview() -> void:
	var pts := preview.points
	# Linha pontilhada
	var dash := 0
	for i in range(1, pts.size()):
		dash += 1
		if (dash / 3) % 2 == 0:
			draw_line(pts[i - 1], pts[i], Color(0.6, 0.95, 1.0, 0.85), _px(2.5), true)
	var end := preview.impact_position
	match preview.outcome:
		TrajectoryResult.Outcome.HIT:
			var col := UiTheme.DANGER if session.state.get_planet(preview.hit_body_id) != null else Color(1, 0.8, 0.3)
			draw_arc(end, _px(12.0), 0.0, TAU, 24, col, _px(3.0), true)
			draw_line(end + Vector2(-_px(16), 0), end + Vector2(_px(16), 0), col, _px(2.0))
			draw_line(end + Vector2(0, -_px(16)), end + Vector2(0, _px(16)), col, _px(2.0))
		TrajectoryResult.Outcome.HORIZON:
			# Indicação de continuação além do horizonte (sem previsão adicional).
			var dir := preview.impact_velocity.normalized()
			draw_line(end, end + dir * _px(40.0), Color(0.6, 0.95, 1.0, 0.35), _px(2.0), true)
			draw_circle(end, _px(4.0), Color(0.6, 0.95, 1.0, 0.8))
		_:
			draw_circle(end, _px(6.0), Color(0.7, 0.7, 0.7, 0.8))
	# Seta de mira saindo do planeta
	if _body_pos.has(aim_planet_id):
		var origin: Vector2 = _body_pos[aim_planet_id]
		var dir := Vector2(cos(aim_angle), sin(aim_angle))
		var r := session.state.get_planet(aim_planet_id).radius_uw
		draw_line(origin + dir * r, origin + dir * (r + _px(30.0 + 70.0 * aim_power)), UiTheme.OK, _px(4.0), true)
