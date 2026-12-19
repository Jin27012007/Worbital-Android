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


func _init() -> void:
	custom_minimum_size = Vector2(0, 232)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_vp = SubViewport.new()
	_vp.size = Vector2i(512, 512)
	_vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_3d = Viewport.MSAA_2X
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
		return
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
		var col: Color = s.get("color", Color(0.5, 0.55, 0.65))
		var kind := String(s.get("kind", "empty"))
		var sel := i == selected
		var alpha := 0.35 if kind == "empty" else 0.85
		if kind == "destroyed":
			col = Color(0.35, 0.33, 0.33)
		elif kind == "building":
			alpha = 0.5
		elif kind == "critical":
			col = col.lerp(Color(1.0, 0.2, 0.1), 0.6)
		elif kind == "damaged":
			col = col.lerp(Color(1.0, 0.6, 0.2), 0.4)
		# Setor selecionado: cunha translúcida por cima do planeta.
		if sel:
			var wedge := PackedVector2Array([c])
			for k in 17:
				wedge.append(c + Vector2.from_angle(lerpf(a0, a1, float(k) / 16.0)) * rp * RING_IN)
			draw_colored_polygon(wedge, Color(1, 1, 1, 0.12 + 0.05 * sin(_pulse * 5.0)))
		# Faixa do anel externo: a cor da categoria da estrutura.
		var band := PackedVector2Array()
		var gap := 0.03
		for k in 13:
			band.append(c + Vector2.from_angle(lerpf(a0 + gap, a1 - gap, float(k) / 12.0)) * rp * RING_OUT)
		for k in 13:
			band.append(c + Vector2.from_angle(lerpf(a1 - gap, a0 + gap, float(k) / 12.0)) * rp * RING_IN)
		var bc := Color(col.r, col.g, col.b, alpha)
		if sel:
			bc = bc.lightened(0.25)
			bc.a = 1.0
		draw_colored_polygon(band, bc)
		if sel:
			var outline := band.duplicate()
			outline.append(band[0])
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
	# Linhas da pizza por cima do planeta.
	for i in n:
		var a := float(i) * step - step * 0.5
		draw_line(c + Vector2.from_angle(a) * rp * 0.12, c + Vector2.from_angle(a) * rp * RING_OUT, Color(1, 1, 1, 0.35), 1.5, true)
	draw_arc(c, rp * RING_IN, 0.0, TAU, 64, Color(1, 1, 1, 0.3), 1.5, true)


func sector_at(p: Vector2) -> int:
	var g := _geom()
	var d := p - (g[0] as Vector2)
	if sectors.is_empty() or d.length() > (g[1] as float) * (RING_OUT + 0.1):
		return -1
	var step := TAU / float(sectors.size())
	return posmod(int(round(wrapf(d.angle(), 0.0, TAU) / step)), sectors.size())


func _gui_input(event: InputEvent) -> void:
	var pos := Vector2.INF
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		pos = (event as InputEventScreenTouch).position
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		pos = (event as InputEventMouseButton).position
	if pos == Vector2.INF:
		return
	var i := sector_at(pos)
	if i >= 0:
		accept_event()
		sector_selected.emit(i)
