extends Control
## Minimapa do planeta do jogador, em tempo real: uma câmera ortográfica olha o planeta de cima
## (polo norte), girando junto com ele, então os setores ficam parados na tela. O disco é dividido
## em pizza, um setor por slot de estrutura; tocar num setor o seleciona (a arma de disparo vem
## dele). Só apresentação: os dados dos setores vêm do controlador.

signal sector_selected(index: int)

const CATEGORY_COLORS: Dictionary = {
	&"economic": Color(1.0, 0.82, 0.35),
	&"research": Color(0.7, 0.55, 1.0),
	&"support": Color(0.5, 1.0, 0.6),
	&"defense": Color(0.4, 0.85, 1.0),
	&"weapon": Color(1.0, 0.42, 0.36),
}
## Meia altura do enquadramento, em raios do planeta (o anel dos setores fica fora do disco).
const FRAME_R := 1.36
const RING_IN := 1.04
const RING_OUT := 1.3

## Um por slot: {color, kind ("empty", "building", "ok", "damaged", "critical", "destroyed"),
## weapon (bool), ready (bool)}.
var sectors: Array = []
var selected: int = -1
var _view: Node = null
var _planet_id: StringName = &""
var _vp: SubViewport
var _cam: Camera3D
var _pulse: float = 0.0
var _frame: int = 0


func _init() -> void:
	custom_minimum_size = Vector2(0, 232)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_vp = SubViewport.new()
	# Desempenho: a cena 3D é renderizada de novo aqui. Textura menor, sem MSAA, a ~30 quadros
	# por segundo e parada quando o minimapa não está na tela.
	_vp.size = Vector2i(320, 320)
	_vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	add_child(_vp)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.62, 0.7)
	_cam.environment = env
	_vp.add_child(_cam)


## Liga o minimapa ao mundo 3D da vista do sistema e ao planeta mostrado.
func bind(view: Node, planet_id: StringName) -> void:
	_view = view
	_planet_id = planet_id
	_vp.world_3d = (view as Node3D).get_world_3d()
	_cam.current = true


func _sphere() -> Node3D:
	if _view == null:
		return null
	var nodes: Dictionary = (_view.get("_planet_nodes") as Dictionary).get(_planet_id, {})
	return nodes.get("sphere") as Node3D


func _process(delta: float) -> void:
	_pulse += delta
	var sp := _sphere()
	if sp == null or not is_visible_in_tree():
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	_frame += 1
	var every := Graphics.minimap_every()
	var side := Graphics.minimap_size()
	if _vp.size.x != side:
		_vp.size = Vector2i(side, side)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE if _frame % every == 0 else SubViewport.UPDATE_DISABLED
	var vp := sp as VoxelPlanet
	var r: float = vp.radius if vp != null else 1.0
	# Câmera acima do polo, presa à rotação do planeta (setores fixos na tela).
	var b := sp.global_transform.basis
	var bx := Vector3(b.x.x, 0.0, b.x.z).normalized()
	var bz := Vector3(b.z.x, 0.0, b.z.z).normalized()
	if bx.length() < 0.5 or bz.length() < 0.5:
		bx = Vector3.RIGHT
		bz = Vector3.BACK
	var center := (sp.get_parent() as Node3D).global_position
	_cam.global_transform = Transform3D(Basis(bx, -bz, Vector3.UP), center + Vector3.UP * r * 4.0)
	_cam.size = r * FRAME_R * 2.0
	_cam.near = r * 1.5
	_cam.far = r * 7.0
	if _frame % every == 0:
		queue_redraw()


func _geom() -> Array:
	var side := minf(size.x, size.y)
	var c := size * 0.5
	var rp := side * 0.5 / FRAME_R
	return [c, rp, side]


func _draw() -> void:
	var g := _geom()
	var c: Vector2 = g[0]
	var rp: float = g[1]
	var side: float = g[2]
	# Fundo: disco escuro com borda.
	draw_circle(c, rp * (RING_OUT + 0.04), Color(0.03, 0.05, 0.1, 0.9))
	draw_texture_rect(_vp.get_texture(), Rect2(c - Vector2.ONE * side * 0.5, Vector2.ONE * side), false)
	var n := sectors.size()
	if n == 0:
		return
	var step := TAU / float(n)
	for i in n:
		var s: Dictionary = sectors[i]
		var a0 := float(i) * step - step * 0.5
		var a1 := a0 + step
		var kind := String(s.get("kind", "empty"))
		var sel := i == selected
		# Setor selecionado: cunha translúcida por cima do planeta e contorno branco.
		if sel:
			var wedge := PackedVector2Array([c])
			for k in 17:
				wedge.append(c + Vector2.from_angle(lerpf(a0, a1, float(k) / 16.0)) * rp * RING_OUT)
			draw_colored_polygon(wedge, Color(1, 1, 1, 0.12 + 0.05 * sin(_pulse * 5.0)))
			var outline := wedge.duplicate()
			outline.append(c)
			draw_polyline(outline, Color(1, 1, 1, 0.95), 2.5, true)
		# Sem texto: a estrutura aparece pelo modelo 3D no próprio planeta. Na faixa, só um sinal
		# de "livre" (+) ou "destruída" (×).
		var mid := c + Vector2.from_angle(float(i) * step) * rp * (RING_IN + RING_OUT) * 0.5
		var mk := rp * 0.07
		if kind == "empty":
			draw_line(mid - Vector2(mk, 0), mid + Vector2(mk, 0), Color(0.85, 0.9, 1.0, 0.75), 2.0, true)
			draw_line(mid - Vector2(0, mk), mid + Vector2(0, mk), Color(0.85, 0.9, 1.0, 0.75), 2.0, true)
		elif kind == "destroyed":
			draw_line(mid - Vector2(mk, mk), mid + Vector2(mk, mk), Color(0.9, 0.9, 0.9, 0.8), 2.0, true)
			draw_line(mid - Vector2(mk, -mk), mid + Vector2(mk, -mk), Color(0.9, 0.9, 0.9, 0.8), 2.0, true)
		if bool(s.get("weapon", false)) and bool(s.get("ready", false)):
			draw_circle(c + Vector2.from_angle(float(i) * step) * rp * (RING_OUT + 0.0), 4.0, Color(1, 1, 0.8))
	# Linhas da pizza por cima do planeta (sem faixas coloridas: só um anel neutro fino).
	for i in n:
		var a := float(i) * step - step * 0.5
		draw_line(c + Vector2.from_angle(a) * rp * 0.12, c + Vector2.from_angle(a) * rp * RING_OUT, Color(1, 1, 1, 0.35), 1.5, true)
	draw_arc(c, rp * RING_IN, 0.0, TAU, 64, Color(1, 1, 1, 0.3), 1.5, true)
	draw_arc(c, rp * RING_OUT, 0.0, TAU, 64, Color(1, 1, 1, 0.25), 1.5, true)


func sector_at(p: Vector2) -> int:
	var g := _geom()
	var d := p - (g[0] as Vector2)
	if sectors.is_empty() or d.length() > (g[1] as float) * (RING_OUT + 0.1):
		return -1
	var step := TAU / float(sectors.size())
	return posmod(int(round(wrapf(d.angle(), 0.0, TAU) / step)), sectors.size())


func _gui_input(event: InputEvent) -> void:
	# Toque e mouse chegam em dobro (um emulado a partir do outro): só o evento real conta.
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var pos := Vector2.INF
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		pos = (event as InputEventScreenTouch).position
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		pos = (event as InputEventMouseButton).position
	if pos == Vector2.INF:
		return
	if touch_tap(pos):
		accept_event()


## Toque num ponto (coordenadas locais): seleciona o setor sob ele. Usado também pelo TouchScroll.
func touch_tap(pos: Vector2) -> bool:
	var i := sector_at(pos)
	if i < 0:
		return false
	sector_selected.emit(i)
	return true
