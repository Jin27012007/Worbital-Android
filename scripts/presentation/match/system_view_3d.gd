extends Node3D
## Vista 3D em perspectiva ¾ do sistema estelar (apresentação). A simulação continua coplanar:
## o plano orbital (x, y) do domínio é o plano XZ do mundo 3D. Nunca altera o estado autoritativo.

signal aim_changed(angle_rad: float, power: float)

const S: float = 0.01  # unidades de mundo 3D por UW
const ATMOSPHERE_SHADER := preload("res://shaders/atmosphere.gdshader")
const SHIELD_SHADER := preload("res://shaders/shield.gdshader")
const SKY_SHADER := preload("res://shaders/space_sky.gdshader")
const STAR_SHADER := preload("res://shaders/star_surface.gdshader")
const CORONA_SHADER := preload("res://shaders/star_corona.gdshader")
const DEBRIS_LIFETIME := 7.0
## Exagero visual do tamanho (só na vista; colisão e física usam o raio real): numa órbita de
## ~1000 UW, um planeta de 26 UW ficaria com poucos pixels. A prévia de trajetória continua exata.
const MINOR_SHADER := preload("res://shaders/minor_toon.gdshader")
const PLANET_VIS_SCALE := 3.6
const MINOR_VIS_SCALE := 2.4
const AIM_MAX_DRAG_PX: float = 220.0
const TRAIL_LEN: int = 40
const BOOM_TIME := 1.3  # duração da explosão de desenho (s)
## Câmera fixa em ¾: sem girar nem inclinar. Enquadra o sistema inteiro; o dedo arrasta a vista
## pelo sistema e a pinça (ou a roda do mouse) aproxima até ZOOM_MIN_FRACTION do enquadramento.
const PITCH_DEFAULT: float = deg_to_rad(90.0)  # vista de cima
const ZOOM_MIN_FRACTION: float = 0.05
const HUD_RIGHT_PX: float = 384.0
const HUD_TOP_PX: float = 56.0
const HUD_BOTTOM_PX: float = 172.0
const MARKER_MIN_PX: float = 15.0

const WEAPON_COLORS: Dictionary = {
	&"weapon.kinetic_cannon": Color(1.0, 0.92, 0.65),
	&"weapon.heavy_cannon": Color(1.0, 0.6, 0.25),
	&"weapon.unguided_rocket": Color(1.0, 0.4, 0.3),
	&"weapon.guided_missile": Color(1.0, 0.45, 0.9),
	&"weapon.pulse_laser": Color(0.4, 1.0, 1.0),
	&"weapon.fragmentation_cannon": Color(1.0, 0.75, 0.35),
	&"weapon.orbital_mortar": Color(0.85, 0.85, 0.7),
	&"weapon.core_piercer": Color(1.0, 1.0, 1.0),
	&"weapon.micro_missile_swarm": Color(1.0, 0.55, 0.75),
	&"weapon.piercing_missile": Color(0.9, 0.4, 1.0),
	&"weapon.gravity_torpedo": Color(0.6, 0.5, 1.0),
	&"weapon.plasma_cannon": Color(1.0, 0.45, 0.15),
	&"weapon.particle_lance": Color(0.7, 1.0, 0.5),
	&"weapon.emp_pulse": Color(0.45, 0.7, 1.0),
	&"weapon.seismic_charge": Color(0.8, 0.6, 0.35),
}
## Projéteis maiores para armas pesadas; enxame menor.
const WEAPON_SIZES: Dictionary = {&"weapon.heavy_cannon": 0.07, &"weapon.core_piercer": 0.075,
	&"weapon.gravity_torpedo": 0.09, &"weapon.plasma_cannon": 0.08, &"weapon.micro_missile_swarm": 0.035}
const CATEGORY_COLORS: Dictionary = {
	&"economic": Color(1.0, 0.82, 0.35),
	&"research": Color(0.7, 0.55, 1.0),
	&"support": Color(0.5, 1.0, 0.6),
	&"defense": Color(0.4, 0.85, 1.0),
	&"weapon": Color(1.0, 0.4, 0.35),
}

var session: MatchSession
var hud_blocker: Callable  # func(screen_pos) -> bool
var aim_enabled: bool = false
var aim_angle: float = 0.0
var aim_power: float = 0.6
var preview: TrajectoryResult = null
## Semiângulo da dispersão conhecida da arma selecionada (rad); desenhado como cone na seta de mira.
var aim_dispersion_rad: float = 0.0
var aim_planet_id: StringName = &""
## Arma usada na prévia (só para a cor da linha).
var aim_weapon_definition_id: StringName = &""
var playback_weapons: Dictionary = {}

var camera: Camera3D
var _yaw: float = 0.0
var _pitch: float = PITCH_DEFAULT
var _dist: float = 14.0
var _target: Vector3 = Vector3.ZERO
var _h_px: float = 0.0
var _v_px: float = 0.0

var _overlay: Control
var _font: Font
var _static_lines: MeshInstance3D
var _dyn: MeshInstance3D
var _dyn_mesh: ImmediateMesh
var _line_mat: StandardMaterial3D
var _planet_nodes: Dictionary = {}  # id -> {"root", "sphere", "shield", "shield_mat", "structs", "sig", "craters", "crater_sig"}
var _minor_nodes: Dictionary = {}  # id -> MeshInstance3D
var _ship_nodes: Dictionary = {}  # id -> MeshInstance3D
## Tick exibido (estado atual ou playback interpolado); dirige rotação, naves e rótulos.
var _view_tick: float = 0.0
var _proj_pos: Dictionary = {}  # id -> Vector2 (UW)
var _trails: Dictionary = {}  # id -> PackedVector2Array
var _body_pos: Dictionary = {}  # id -> Vector2 (UW)
var _moon_host: Dictionary = {}  # lua -> [planeta hospedeiro, afastamento extra de desenho (UW)]
var _flashes: Array[Dictionary] = []
var _time: float = 0.0

var _touches: Dictionary = {}
var _aiming_touch: int = -1
var _star_mat: ShaderMaterial
var _star_core: Color = Color.WHITE
var _star_glow: MeshInstance3D
var _corona_mat: ShaderMaterial
var _star_glow_color: Color = Color.WHITE
var _env: Environment
var _star_light: OmniLight3D
var _flare_rings: Array[MeshInstance3D] = []
var _debris: Array = []
var _pinch_start_dist: float = 0.0
var _pinch_start_zoom: float = 14.0
var _fit_dist: float = 14.0
var _home_dist: float = 10.0  # enquadramento dos planetas (vista inicial)
var _home_target := Vector3.ZERO
var _extent: float = 6.4  # raio do sistema em unidades 3D


func _ready() -> void:
	_font = ThemeDB.fallback_font
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.01, 0.012, 0.03)
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.35, 0.4, 0.6)
	e.ambient_light_energy = 0.6
	e.glow_enabled = true
	e.glow_intensity = 0.9
	e.glow_bloom = 0.15
	env.environment = e
	_env = e
	add_child(env)

	camera = Camera3D.new()
	camera.fov = 50.0
	camera.near = 0.05
	camera.far = 400.0
	add_child(camera)
	camera.make_current()

	_line_mat = StandardMaterial3D.new()
	_line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line_mat.vertex_color_use_as_albedo = true
	_line_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_line_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_line_mat.no_depth_test = false

	_static_lines = MeshInstance3D.new()
	add_child(_static_lines)
	_dyn_mesh = ImmediateMesh.new()
	_dyn = MeshInstance3D.new()
	_dyn.mesh = _dyn_mesh
	add_child(_dyn)

	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	layer.add_child(_overlay)
	get_viewport().size_changed.connect(fit_camera)


func set_session(s: MatchSession) -> void:
	session = s
	_build_static()
	sync_from_state()
	fit_camera()


static func w3(v: Vector2, h: float = 0.0) -> Vector3:
	return Vector3(v.x * S, h, v.y * S)


# ---------------------------------------------------------------- Cena

## Céu procedural (estrelas coloridas, faixa galáctica, nebulosas); cores e orientação variam por arena.
func _build_sky(arena_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = arena_seed * 7919 + 17  # apenas decoração
	var mat := ShaderMaterial.new()
	mat.shader = SKY_SHADER
	mat.set_shader_parameter("seed", rng.randf_range(0.0, 50.0))
	var palettes := [
		[Color(0.42, 0.12, 0.6), Color(0.05, 0.38, 0.65)],
		[Color(0.6, 0.15, 0.3), Color(0.2, 0.2, 0.65)],
		[Color(0.1, 0.45, 0.5), Color(0.45, 0.2, 0.6)],
		[Color(0.65, 0.3, 0.12), Color(0.3, 0.12, 0.5)],
		[Color(0.15, 0.5, 0.3), Color(0.08, 0.25, 0.6)],
	]
	var pal: Array = palettes[rng.randi() % palettes.size()]
	mat.set_shader_parameter("nebula_a", pal[0])
	mat.set_shader_parameter("nebula_b", pal[1])
	mat.set_shader_parameter("band_normal", Vector3(rng.randf_range(-0.5, 0.5), 1.0, rng.randf_range(-0.5, 0.5)).normalized())
	mat.set_shader_parameter("nebula_strength", rng.randf_range(0.8, 1.3))
	var sky := Sky.new()
	sky.sky_material = mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	_env.sky = sky
	_env.background_mode = Environment.BG_SKY


func _build_static() -> void:
	var s := session.state
	var catalog := session.catalog
	# Luas: como o planeta é desenhado maior, a órbita desenhada da lua cresce o mesmo tanto.
	_moon_host.clear()
	for o in s.orbits:
		var host := s.get_planet(o.parent_body_id)
		var moon := s.get_minor_body(o.orbiter_body_id)
		if host != null:
			var mr: float = moon.radius_uw if moon != null else 6.0
			_moon_host[o.orbiter_body_id] = [o.parent_body_id, host.radius_uw * (PLANET_VIS_SCALE - 1.0) + mr * (MINOR_VIS_SCALE - 1.0)]
	# Estrela: núcleo emissivo, halo e luz pontual.
	var sdef := catalog.star(s.star.definition_id)
	_build_sky(s.root_seed + maxi(s.arena_seed, 0) * 31)
	var star := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = s.star.radius_uw * S
	sm.height = sm.radius * 2.0
	sm.radial_segments = 96
	sm.rings = 48
	star.mesh = sm
	var smat := ShaderMaterial.new()
	smat.shader = STAR_SHADER
	smat.set_shader_parameter("core_color", sdef.core_color)
	smat.set_shader_parameter("hot_color", sdef.core_color.lerp(Color.WHITE, 0.4))
	smat.set_shader_parameter("seed", float(hash(s.star.definition_id) % 97))
	smat.set_shader_parameter("intensity", 1.15)
	star.material_override = smat
	star.position = w3(s.star.position_uw)
	add_child(star)
	_star_mat = smat
	_star_core = sdef.core_color
	# Coroa: quad em billboard com halo, raios e filamentos; o disco ocupa `inner` do quad.
	var glow := MeshInstance3D.new()
	var qm := QuadMesh.new()
	var corona_size := s.star.radius_uw * S * 8.0
	qm.size = Vector2(corona_size, corona_size)
	glow.mesh = qm
	var cmat := ShaderMaterial.new()
	cmat.shader = CORONA_SHADER
	cmat.set_shader_parameter("glow", sdef.glow_color)
	cmat.set_shader_parameter("inner", 0.5 / 4.0)
	cmat.set_shader_parameter("seed", float(hash(s.star.definition_id) % 31))
	glow.material_override = cmat
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.position = star.position
	add_child(glow)
	_star_glow = glow
	_corona_mat = cmat
	_star_glow_color = sdef.glow_color
	# Fúria solar: anéis de plasma que se expandem da estrela (ocultos até o relógio estourar).
	for i in 3:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.96
		tm.outer_radius = 1.0
		tm.rings = 64
		tm.ring_segments = 6
		ring.mesh = tm
		var rmat := StandardMaterial3D.new()
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.albedo_color = Color(1.0, 0.45, 0.15, 0.0)
		rmat.emission_enabled = true
		rmat.emission = Color(1.0, 0.4, 0.1)
		ring.material_override = rmat
		ring.position = star.position
		ring.visible = false
		add_child(ring)
		_flare_rings.append(ring)
	var light := OmniLight3D.new()
	light.position = star.position
	light.light_color = sdef.core_color.lerp(Color.WHITE, 0.6)
	light.light_energy = 2.8
	light.omni_range = 60.0
	light.omni_attenuation = 0.4
	add_child(light)
	_star_light = light

	# Órbitas e região válida
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _line_mat)
	for o in s.orbits:
		if o.parent_body_id != s.star.entity_id:
			continue
		var is_planet := s.get_planet(o.orbiter_body_id) != null
		_ribbon_circle(im, s.star.position_uw, o.semi_major_axis_uw, 0.018 if is_planet else 0.008,
			Color(0.4, 0.55, 0.95, 0.45) if is_planet else Color(0.6, 0.55, 0.45, 0.25))
	_ribbon_circle(im, Vector2.ZERO, session.scenario.region_radius_uw, 0.025, Color(0.8, 0.25, 0.25, 0.25))
	im.surface_end()
	_static_lines.mesh = im

	# Planetas
	for p in s.planets:
		var pdef := catalog.planet(p.definition_id)
		var root := Node3D.new()
		add_child(root)
		# Planeta em voxels destrutíveis: crosta texturizada, manto e núcleo (expostos pelas crateras).
		var sphere := VoxelPlanet.new()
		sphere.setup(p.radius_uw * PLANET_VIS_SCALE * S, pdef, hash("%s:%d" % [p.entity_id, s.root_seed]))
		sphere.set_light_position(w3(s.star.position_uw))
		root.add_child(sphere)
		var shield := MeshInstance3D.new()
		var shm := SphereMesh.new()
		shm.radius = p.radius_uw * PLANET_VIS_SCALE * S + 0.06
		shm.height = shm.radius * 2.0
		shield.mesh = shm
		var shmat := ShaderMaterial.new()
		shmat.shader = SHIELD_SHADER
		shield.material_override = shmat
		root.add_child(shield)
		# Atmosfera: casca translúcida até a altura em que o arrasto atua (FISICA_PLANETARIA §4).
		if pdef.atmosphere_pressure_atm > 0.0:
			var atm := MeshInstance3D.new()
			var am := SphereMesh.new()
			am.radius = p.radius_uw * PLANET_VIS_SCALE * (1.0 + PlanetDefinition.ATMOSPHERE_HEIGHT_FRACTION) * S
			am.height = am.radius * 2.0
			atm.mesh = am
			var amat := ShaderMaterial.new()
			amat.shader = ATMOSPHERE_SHADER
			amat.set_shader_parameter("tint", pdef.accent_color.lerp(Color(0.55, 0.78, 1.0), 0.55))
			amat.set_shader_parameter("strength", clampf(0.35 + 0.35 * pdef.atmosphere_pressure_atm, 0.35, 1.1))
			atm.material_override = amat
			root.add_child(atm)
		var structs := Node3D.new()
		sphere.add_child(structs)
		var craters := Node3D.new()
		sphere.add_child(craters)
		_planet_nodes[p.entity_id] = {"root": root, "sphere": sphere, "shield": shield, "shield_mat": shmat,
			"structs": structs, "sig": "", "craters": craters, "crater_sig": ""}

	# Corpos menores: luas, asteroides e planetoide.
	for b in s.minor_bodies:
		var bdef := catalog.minor_body(b.definition_id)
		var mi := MeshInstance3D.new()
		var bm := SphereMesh.new()
		bm.radius = b.radius_uw * MINOR_VIS_SCALE * S
		bm.height = bm.radius * (2.0 if b.kind != MinorBodyDefinition.KIND_ASTEROID else 1.4)
		bm.radial_segments = 24
		bm.rings = 12
		mi.mesh = bm
		var bmat := ShaderMaterial.new()
		bmat.shader = MINOR_SHADER
		var bc := Color.from_hsv(bdef.base_color.h, clampf(bdef.base_color.s * 1.5 + 0.15, 0.0, 1.0), clampf(bdef.base_color.v * 1.1 + 0.15, 0.0, 1.0))
		bmat.set_shader_parameter("base", bc)
		bmat.set_shader_parameter("accent", Color.from_hsv(fposmod(bc.h + 0.05, 1.0), bc.s, bc.v * 0.72))
		bmat.set_shader_parameter("seed", float(hash(b.entity_id) % 997) * 0.37)
		bmat.set_shader_parameter("light_pos", w3(s.star.position_uw))
		mi.material_override = bmat
		add_child(mi)
		_minor_nodes[b.entity_id] = mi


func _ribbon_circle(im: ImmediateMesh, center: Vector2, radius: float, width: float, color: Color) -> void:
	var pts := PackedVector3Array()
	var n := 160
	for i in n + 1:
		var a := TAU * float(i) / float(n)
		pts.append(w3(center + Vector2(cos(a), sin(a)) * radius, 0.0))
	_ribbon(im, pts, width, color, color, false)


## Fita plana no plano orbital (linhas de 1 px ficam ilegíveis no celular).
func _ribbon(im: ImmediateMesh, pts: PackedVector3Array, width: float, c0: Color, c1: Color, dashed: bool) -> void:
	var n := pts.size()
	for i in range(1, n):
		if dashed and (i / 3) % 2 == 1:
			continue
		var a := pts[i - 1]
		var b := pts[i]
		var d := Vector3(b.x - a.x, 0.0, b.z - a.z)
		if d.length_squared() < 1e-10:
			continue
		var nrm := Vector3(-d.z, 0.0, d.x).normalized() * (width * 0.5)
		var ca := c0.lerp(c1, float(i - 1) / float(maxi(n - 1, 1)))
		var cb := c0.lerp(c1, float(i) / float(maxi(n - 1, 1)))
		for v in [[a + nrm, ca], [a - nrm, ca], [b + nrm, cb], [b + nrm, cb], [a - nrm, ca], [b - nrm, cb]]:
			im.surface_set_color(v[1])
			im.surface_add_vertex(v[0])


# ---------------------------------------------------------------- Câmera

## Duas distâncias: o enquadramento dos planetas (vista inicial e "Ver sistema") e o do sistema
## inteiro, com cinturões e corpos externos (limite da pinça para afastar).
func fit_camera() -> void:
	if camera == null or session == null:
		return
	var full := 640.0
	for o in session.state.orbits:
		full = maxf(full, o.semi_major_axis_uw + 90.0)
	_extent = full * S
	_fit_dist = _frame_dist(full * S, full * S, HUD_BOTTOM_PX)
	# Vista inicial: a caixa que contém a estrela e os planetas onde estão agora (não as órbitas
	# inteiras), para que os planetas apareçam grandes; a pinça e o arraste levam ao resto.
	var sr := session.state.star.radius_uw * 1.8
	var lo := Vector2(-sr, -sr)
	var hi := -lo
	for p in session.state.planets:
		var pos: Vector2 = _body_pos.get(p.entity_id, Vector2.ZERO)
		var r := p.radius_uw * PLANET_VIS_SCALE + 40.0
		lo = Vector2(minf(lo.x, pos.x - r), minf(lo.y, pos.y - r))
		hi = Vector2(maxf(hi.x, pos.x + r), maxf(hi.y, pos.y + r))
	var half := (hi - lo) * 0.5 * S
	_home_dist = minf(_frame_dist(half.x, half.y, HUD_BOTTOM_PX), _fit_dist)
	_home_target = Vector3((lo.x + hi.x) * 0.5 * S, 0.0, (lo.y + hi.y) * 0.5 * S)
	_dist = _home_dist
	_target = _home_target
	_h_px = HUD_RIGHT_PX * 0.5
	_v_px = -(HUD_BOTTOM_PX - HUD_TOP_PX) * 0.5
	_update_camera()


## Distância que enquadra meia-largura hx e meia-profundidade hz na área livre de HUD.
func _frame_dist(hx: float, hz: float, bottom_px: float) -> float:
	var vp := get_viewport().get_visible_rect().size
	var usable := Vector2(maxf(vp.x - HUD_RIGHT_PX, 200.0), maxf(vp.y - HUD_TOP_PX - bottom_px, 200.0))
	var t := tan(deg_to_rad(camera.fov) * 0.5)
	var d1 := 2.0 * hx * (vp.y * 0.5) / (usable.x * t)
	var d2 := 2.0 * hz * sin(_pitch) * 1.08 * (vp.y * 0.5) / (usable.y * t)
	return maxf(d1, d2) * 1.02


func _update_camera() -> void:
	_dist = clampf(_dist, _fit_dist * ZOOM_MIN_FRACTION, _fit_dist)
	# A vista não sai do sistema: quanto mais longe, menos se arrasta (no enquadramento total, nada).
	var zoom_k := 1.0 - (_dist - _fit_dist * ZOOM_MIN_FRACTION) / maxf(_fit_dist * (1.0 - ZOOM_MIN_FRACTION), 0.001)
	var max_off := _extent * (0.25 + 0.75 * zoom_k)
	if Vector2(_target.x, _target.z).length() > max_off:
		var v := Vector2(_target.x, _target.z).limit_length(max_off)
		_target = Vector3(v.x, 0.0, v.y)
	var dir := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	camera.position = _target + dir * _dist
	camera.look_at(_target, Vector3.FORWARD if _pitch > deg_to_rad(80.0) else Vector3.UP)
	var vp := get_viewport().get_visible_rect().size
	var ppu := (vp.y * 0.5) / (_dist * tan(deg_to_rad(camera.fov) * 0.5))
	camera.h_offset = _h_px / ppu
	camera.v_offset = _v_px / ppu


func _ground_point(screen: Vector2) -> Variant:
	var o := camera.project_ray_origin(screen)
	var n := camera.project_ray_normal(screen)
	if absf(n.y) < 1e-5:
		return null
	var t := -o.y / n.y
	if t < 0.0:
		return null
	return o + n * t


func _screen_of(uw: Vector2) -> Vector2:
	return camera.unproject_position(w3(uw))


# ---------------------------------------------------------------- Estado

func sync_from_state() -> void:
	if session == null:
		return
	var s := session.state
	_body_pos.clear()
	_view_tick = float(s.simulation_tick)
	for p in s.planets:
		_body_pos[p.entity_id] = s.planet_position(p.entity_id, s.simulation_tick)
	for b in s.minor_bodies:
		_body_pos[b.entity_id] = s.body_position(b.entity_id, s.simulation_tick)
	var live := {}
	for pr in s.projectiles:
		_proj_pos[pr.entity_id] = pr.position_uw
		playback_weapons[pr.entity_id] = pr.weapon_definition_id
		live[pr.entity_id] = true
	for id in _proj_pos.keys():
		if not live.has(id):
			_proj_pos.erase(id)
			_trails.erase(id)
	_sync_structures()


func _sync_structures() -> void:
	for p in session.state.planets:
		var nodes: Dictionary = _planet_nodes.get(p.entity_id, {})
		if nodes.is_empty():
			continue
		_sync_craters(p, nodes)
		var sig := ""
		for st in p.structures:
			sig += "%s@%d:%s;" % [st.definition_id, st.slot_index, st.condition()]
		if sig == nodes["sig"]:
			continue
		nodes["sig"] = sig
		var holder: Node3D = nodes["structs"]
		for c in holder.get_children():
			c.queue_free()
		var r := p.radius_uw * PLANET_VIS_SCALE * S
		for st in p.structures:
			var def := session.catalog.structure(st.definition_id)
			var lon := TAU * float(st.slot_index) / float(maxi(p.build_slots, 1))
			var lat := deg_to_rad(35.0 if st.slot_index % 2 == 0 else 10.0)
			var n := Vector3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon))
			var mi := MeshInstance3D.new()
			var col: Color = CATEGORY_COLORS.get(def.category, Color.WHITE)
			var cond := st.condition()
			if cond == StructureState.CONDITION_DESTROYED:
				var rubble := BoxMesh.new()
				rubble.size = Vector3(0.07, 0.02, 0.06)
				mi.mesh = rubble
				col = Color(0.25, 0.22, 0.2)
			elif def.is_weapon():
				var cyl := CylinderMesh.new()
				cyl.top_radius = 0.018
				cyl.bottom_radius = 0.03
				cyl.height = 0.12
				mi.mesh = cyl
			elif def.is_interceptor():
				var sph := SphereMesh.new()
				sph.radius = 0.035
				sph.height = 0.07
				mi.mesh = sph
			else:
				var box := BoxMesh.new()
				box.size = Vector3(0.06, 0.05, 0.06)
				mi.mesh = box
			var m := StandardMaterial3D.new()
			match cond:
				StructureState.CONDITION_BUILDING:
					col = Color(col.r, col.g, col.b, 0.35)
					m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				StructureState.CONDITION_DAMAGED:
					col = col.lerp(Color(1.0, 0.55, 0.2), 0.45)
				StructureState.CONDITION_CRITICAL:
					col = col.lerp(Color(1.0, 0.15, 0.1), 0.7)
			m.albedo_color = col
			m.emission_enabled = cond != StructureState.CONDITION_DESTROYED
			m.emission = Color(col.r, col.g, col.b)
			m.emission_energy_multiplier = 0.6
			mi.material_override = m
			holder.add_child(mi)
			mi.position = n * (r + 0.02)
			mi.look_at_from_position(mi.position, mi.position + n, Vector3.UP if absf(n.y) < 0.99 else Vector3.FORWARD)
			mi.rotate_object_local(Vector3.RIGHT, -PI * 0.5)


## Crateras: manchas escuras no referencial do planeta (giram com ele).
func _sync_craters(p: PlanetState, nodes: Dictionary) -> void:
	var vp: VoxelPlanet = nodes["sphere"]
	var frac := float(p.combat.core) / float(maxi(p.combat.core_max, 1))
	var destroyed := p.combat.core <= 0
	var first := String(nodes["crater_sig"]).is_empty()
	nodes["crater_sig"] = "x"
	if vp.apply_damage(p.craters, frac, destroyed) and not first and vp.last_removed.size() > 0:
		_spawn_debris(vp, destroyed)


## Voxels arrancados viram destroços que voam do planeta e somem (a explosão final é bem maior).
func _spawn_debris(vp: VoxelPlanet, destroyed: bool) -> void:
	var count := mini(vp.last_removed.size(), 260 if destroyed else 70)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = count
	var box := BoxMesh.new()
	box.size = Vector3.ONE * vp.voxel
	mm.mesh = box
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = m
	add_child(mi)
	var origin := vp.global_transform
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(vp.get_instance_id()) + vp.last_removed.size()
	var parts := []
	var step := float(vp.last_removed.size()) / float(count)
	for k in count:
		var src := int(float(k) * step)
		var local: Vector3 = vp.last_removed[src]
		var layer: int = vp.last_removed_layers[src]
		var pos := origin * local
		var out := (pos - origin.origin).normalized()
		var speed := rng.randf_range(0.15, 0.6) * (2.2 if destroyed else 1.0)
		var vel := (out + Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4))) * speed
		var col: Color = [Color(0.82, 0.6, 0.38), Color(1.0, 0.38, 0.2), Color(1.0, 0.72, 0.15), Color(1.0, 0.97, 0.65)][layer]
		parts.append({"pos": pos, "vel": vel, "spin": Vector3(rng.randf(), rng.randf(), rng.randf()).normalized(), "rate": rng.randf_range(2.0, 7.0), "col": col})
		mm.set_instance_color(k, col)
	_debris.append({"node": mi, "mm": mm, "parts": parts, "age": 0.0})


func _update_debris(delta: float) -> void:
	for i in range(_debris.size() - 1, -1, -1):
		var d: Dictionary = _debris[i]
		d["age"] = float(d["age"]) + delta
		var age: float = d["age"]
		if age > DEBRIS_LIFETIME:
			(d["node"] as Node).queue_free()
			_debris.remove_at(i)
			continue
		var mm: MultiMesh = d["mm"]
		var fade := clampf(1.0 - age / DEBRIS_LIFETIME, 0.0, 1.0)
		var parts: Array = d["parts"]
		for k in parts.size():
			var pt: Dictionary = parts[k]
			pt["pos"] = (pt["pos"] as Vector3) + (pt["vel"] as Vector3) * delta
			pt["vel"] = (pt["vel"] as Vector3) * (1.0 - 0.25 * delta)
			var basis := Basis(pt["spin"], age * float(pt["rate"])).scaled(Vector3.ONE * (0.4 + 0.6 * fade))
			mm.set_instance_transform(k, Transform3D(basis, pt["pos"]))
			var c: Color = pt["col"]
			mm.set_instance_color(k, Color(c.r, c.g, c.b, fade))

func _owner_color(owner_id: StringName) -> Color:
	var s := session.state
	var human := s.owner_participant_of_planet(aim_planet_id)
	return UiTheme.participant_color(s, owner_id, human.entity_id if human != null else &"")


## Aplica um frame interpolado do playback.
func show_frame(a: Dictionary, b: Dictionary, t: float) -> void:
	_view_tick = lerpf(float(a["tick"]), float(b["tick"]), t)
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


func add_flash(pos: Vector2, damage: int, kind: String = "impact") -> void:
	pos = _vis(pos)
	var col := Color(0.4, 0.95, 1.0) if kind == "intercept" else Color(1.0, 0.6, 0.25)
	_flashes.append({"age": 0.0, "pos": pos, "damage": damage, "kind": kind, "color": col,
		"seed": float(absi(hash(pos)) % 1000) * 0.0137})


# ---------------------------------------------------------------- Quadro

func _process(delta: float) -> void:
	_time += delta
	if session == null:
		return
	_update_solar_fury()
	_update_debris(delta)
	# Planetas
	for p in session.state.planets:
		var nodes: Dictionary = _planet_nodes.get(p.entity_id, {})
		if nodes.is_empty():
			continue
		var root: Node3D = nodes["root"]
		root.position = w3(_body_pos.get(p.entity_id, Vector2.ZERO))
		# Rotação determinística: os slots giram com o planeta (o impacto escolhe o slot pela posição).
		var period := session.catalog.planet(p.definition_id).rotation_period_ticks
		var whole := int(floor(_view_tick))
		(nodes["sphere"] as Node3D).rotation.y = -PlanetSurface.rotation_angle(period, whole, _view_tick - float(whole))
		var c := p.combat
		var shield: MeshInstance3D = nodes["shield"]
		shield.visible = c.shield > 0 and c.shield_max > 0
		if shield.visible:
			var frac := float(c.shield) / float(c.shield_max)
			(nodes["shield_mat"] as ShaderMaterial).set_shader_parameter("color", Color(0.4, 0.85, 1.0, 0.25 + 0.55 * frac))
	# Corpos menores
	for id in _minor_nodes:
		var mn: MeshInstance3D = _minor_nodes[id]
		mn.position = w3(draw_pos(id))
		mn.rotation.y = _time * 0.3
	# Naves em trânsito (apresentação interpola a rota pelo tick exibido)
	var live_ships := {}
	for ship in session.state.ships:
		live_ships[ship.entity_id] = true
		var sn: MeshInstance3D = _ship_nodes.get(ship.entity_id)
		if sn == null:
			sn = MeshInstance3D.new()
			var pm := PrismMesh.new()
			var big := ship.definition_id == &"ship.frigate"
			pm.size = Vector3(0.11, 0.18, 0.06) if big else Vector3(0.07, 0.12, 0.04)
			sn.mesh = pm
			var sm := StandardMaterial3D.new()
			sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			sm.albedo_color = _owner_color(ship.owner_participant_id).lightened(0.3)
			sm.emission_enabled = true
			sm.emission = sm.albedo_color
			sm.emission_energy_multiplier = 2.0
			sn.material_override = sm
			add_child(sn)
			_ship_nodes[ship.entity_id] = sn
		if ship.is_stationed() and _body_pos.has(ship.target_body_id):
			# Em posição (cerco/patrulha): órbita curta em volta do planeta.
			var host := session.state.get_planet(ship.target_body_id)
			var r := (host.radius_uw * PLANET_VIS_SCALE if host != null else 20.0) + 14.0
			var ang := _time * 0.9 + float(String(ship.entity_id).hash() % 628) * 0.01
			var orbit_pos: Vector2 = _body_pos[ship.target_body_id] + Vector2.from_angle(ang) * r
			sn.position = w3(orbit_pos, 0.06)
			sn.rotation = Vector3(-PI * 0.5, -(ang + PI * 0.5) - PI * 0.5, 0.0)
			continue
		var sp := ship.position_at(int(_view_tick))
		sn.position = w3(sp, 0.06)
		var heading := ship.end_uw - ship.start_uw
		sn.rotation = Vector3(-PI * 0.5, -heading.angle() - PI * 0.5, 0.0)
	for id in _ship_nodes.keys():
		if not live_ships.has(id):
			(_ship_nodes[id] as Node).queue_free()
			_ship_nodes.erase(id)
	# Impactos (desenhados no overlay em estilo cartoon)
	var alive: Array[Dictionary] = []
	for f in _flashes:
		if not f.get("frozen", false):  # "frozen": só nas capturas de teste
			f["age"] = float(f["age"]) + delta
		if float(f["age"]) < BOOM_TIME:
			alive.append(f)
	_flashes = alive
	_rebuild_dynamic()
	_overlay.queue_redraw()


func _rebuild_dynamic() -> void:
	_dyn_mesh.clear_surfaces()
	var any := false
	_dyn_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _line_mat)
	var s := session.state
	# Órbitas das luas (acompanham o planeta hospedeiro)
	for o in s.orbits:
		if o.parent_body_id == s.star.entity_id or not _body_pos.has(o.parent_body_id):
			continue
		_ribbon_circle(_dyn_mesh, _body_pos[o.parent_body_id], o.semi_major_axis_uw + float(_moon_host[o.orbiter_body_id][1]) if _moon_host.has(o.orbiter_body_id) else o.semi_major_axis_uw, 0.008, Color(0.55, 0.6, 0.8, 0.35))
		any = true
	# Postos: anel na cor do dono
	for b in s.minor_bodies:
		if b.is_claimed() and _body_pos.has(b.entity_id):
			var oc := _owner_color(b.owner_participant_id)
			_ribbon_circle(_dyn_mesh, draw_pos(b.entity_id), b.radius_uw * MINOR_VIS_SCALE + 6.0, 0.025, Color(oc.r, oc.g, oc.b, 0.85))
			any = true
	# Rotas das naves
	for ship in s.ships:
		if ship.is_stationed():
			continue
		var oc := _owner_color(ship.owner_participant_id)
		var route := PackedVector3Array()
		var from := ship.position_at(int(_view_tick))
		for k in 13:
			route.append(w3(from.lerp(ship.end_uw, float(k) / 12.0), 0.015))
		_ribbon(_dyn_mesh, route, 0.02, Color(oc.r, oc.g, oc.b, 0.7), Color(oc.r, oc.g, oc.b, 0.25), true)
		any = true
	# Prévia de mira
	if preview != null and aim_enabled and preview.points.size() >= 2:
		var pts := PackedVector3Array()
		for v in preview.points:
			pts.append(w3(_vis(v), 0.01))
		var pc := Color(0.6, 0.95, 1.0, 0.9)
		_ribbon(_dyn_mesh, pts, 0.035, pc, pc, true)
		var end := _vis(preview.impact_position)
		match preview.outcome:
			TrajectoryResult.Outcome.HIT:
				var col := UiTheme.DANGER if session.state.get_planet(preview.hit_body_id) != null else Color(1, 0.8, 0.3)
				_ribbon_circle(_dyn_mesh, end, 14.0, 0.03, col)
				_ribbon_circle(_dyn_mesh, end, 6.0, 0.03, col)
			TrajectoryResult.Outcome.HORIZON:
				var dir := preview.impact_velocity.normalized()
				var ext := PackedVector3Array([w3(end, 0.01), w3(end + dir * 45.0, 0.01)])
				_ribbon(_dyn_mesh, ext, 0.03, Color(0.6, 0.95, 1.0, 0.5), Color(0.6, 0.95, 1.0, 0.0), false)
				_ribbon_circle(_dyn_mesh, end, 4.0, 0.03, Color(0.6, 0.95, 1.0, 0.8))
			_:
				_ribbon_circle(_dyn_mesh, end, 5.0, 0.03, Color(0.7, 0.7, 0.7, 0.8))
		any = true
	# Seta de mira e anel do planeta ativo
	if aim_enabled and _body_pos.has(aim_planet_id):
		var origin: Vector2 = _body_pos[aim_planet_id]
		var r := session.state.get_planet(aim_planet_id).radius_uw * PLANET_VIS_SCALE
		var dir := Vector2(cos(aim_angle), sin(aim_angle))
		var arrow := PackedVector3Array([w3(origin + dir * (r + 4.0), 0.02), w3(origin + dir * (r + 25.0 + 70.0 * aim_power), 0.02)])
		_ribbon(_dyn_mesh, arrow, 0.06, UiTheme.OK, UiTheme.OK, false)
		if aim_dispersion_rad > 0.0:
			var cone_len := r + 60.0 + 110.0 * aim_power
			var cone_col := Color(UiTheme.OK.r, UiTheme.OK.g, UiTheme.OK.b, 0.35)
			for sgn in [-1.0, 1.0]:
				var edge := dir.rotated(sgn * aim_dispersion_rad)
				_ribbon(_dyn_mesh, PackedVector3Array([w3(origin + edge * (r + 4.0), 0.02), w3(origin + edge * cone_len, 0.02)]),
					0.03, cone_col, Color(cone_col, 0.0), false)
		var pulse := 0.5 + 0.3 * sin(_time * 4.0)
		_ribbon_circle(_dyn_mesh, origin, r + 14.0, 0.025, Color(0.55, 0.95, 0.6, pulse))
		any = true
	if not any:
		# Superfície vazia não é permitida: um triângulo degenerado mantém a malha válida.
		for i in 3:
			_dyn_mesh.surface_set_color(Color(0, 0, 0, 0))
			_dyn_mesh.surface_add_vertex(Vector3.ZERO)
	_dyn_mesh.surface_end()


func _draw_overlay() -> void:
	if session == null:
		return
	# Massas temporárias (anomalia gravitacional, cometa) e minas orbitais: só símbolos, sem texto.
	var sim := session.simulator
	for i in sim.extra_mass_count():
		var mp := sim.extra_position(i, int(_view_tick))
		var mc3 := w3(mp)
		if camera.is_position_behind(mc3):
			continue
		var msp := camera.unproject_position(mc3)
		if sim.extra_gm(i) < 0.0:
			# Lente gravitacional: anéis cianos pulsando para fora (repulsão).
			for k in 3:
				var ph := fmod(_time * 0.6 + float(k) / 3.0, 1.0)
				_overlay.draw_arc(msp, 26.0 + 26.0 * ph, 0.0, TAU, 40, Color(0.45, 0.95, 1.0, 0.55 * (1.0 - ph)), 2.0, true)
			continue
		var moving := sim.extra_position(i, int(_view_tick) + 60).distance_to(mp) > 1.0
		if moving:
			var back := camera.unproject_position(w3(sim.extra_position(i, int(_view_tick) - 240)))
			_overlay.draw_line(msp, back, Color(0.75, 0.9, 1.0, 0.35), 6.0, true)
			_overlay.draw_circle(msp, 7.0, Color(0.9, 0.97, 1.0, 0.95))
		else:
			for k in 3:
				var rr := 10.0 + 9.0 * float(k) + 4.0 * sin(_time * 2.0 + float(k))
				_overlay.draw_arc(msp, rr, _time * (1.5 + k), _time * (1.5 + k) + PI * 1.4, 24, Color(0.75, 0.45, 1.0, 0.75 - 0.2 * k), 2.5, true)
			_overlay.draw_circle(msp, 5.0, Color(0.85, 0.6, 1.0, 0.95))
	# Naves em posição: setas na cor do dono girando em volta do planeta (fragata maior).
	for ship in session.state.ships:
		if not ship.is_stationed() or not _body_pos.has(ship.target_body_id):
			continue
		var host_sp := camera.unproject_position(w3(_body_pos[ship.target_body_id]))
		var big := ship.definition_id == &"ship.frigate"
		var ang := _time * (0.7 if big else 1.4) + float(String(ship.entity_id).hash() % 628) * 0.01
		var rad := 30.0 if big else 22.0
		var at := host_sp + Vector2.from_angle(ang) * rad
		var fwd := Vector2.from_angle(ang + PI * 0.5)
		var side := fwd.orthogonal()
		var sz := 9.0 if big else 6.0
		var tri := PackedVector2Array([at + fwd * sz, at - fwd * sz * 0.6 + side * sz * 0.7, at - fwd * sz * 0.6 - side * sz * 0.7])
		_overlay.draw_colored_polygon(tri, _owner_color(ship.owner_participant_id).lightened(0.25))
	for body in session.state.minor_bodies:
		if String(body.mine_owner_id).is_empty() or not _body_pos.has(body.entity_id):
			continue
		var bsp := camera.unproject_position(w3(draw_pos(body.entity_id)))
		var mcol := _owner_color(body.mine_owner_id)
		for k in 4:
			var ang := _time * 0.8 + float(k) * PI / 2.0
			_overlay.draw_circle(bsp + Vector2.from_angle(ang) * 16.0, 3.0, mcol)
	# Sem textos sobre o sistema: cada planeta ganha um anel na cor do participante (a do painel)
	# e duas barras finas (núcleo e escudo). Nomes, ETAs e detalhes ficam nas abas da HUD.
	for p in session.state.planets:
		var pos: Vector2 = _body_pos.get(p.entity_id, Vector2.ZERO)
		var c3 := w3(pos)
		if camera.is_position_behind(c3):
			continue
		var sp := camera.unproject_position(c3)
		var rad_px := maxf(MARKER_MIN_PX, camera.unproject_position(c3 + Vector3(p.radius_uw * PLANET_VIS_SCALE * S, 0, 0)).distance_to(sp) + 6.0)
		if p.is_neutral():
			_overlay.draw_arc(sp, rad_px, 0.0, TAU, 40, Color(0.7, 0.72, 0.8, 0.45), 1.5, true)
			continue
		var owner := session.state.owner_participant_of_planet(p.entity_id)
		var col: Color = _owner_color(owner.entity_id) if owner != null else Color(0.9, 0.95, 1.0)
		if owner != null and owner.is_eliminated:
			_overlay.draw_arc(sp, rad_px, 0.0, TAU, 40, Color(0.5, 0.5, 0.55, 0.5), 1.5, true)
			_overlay.draw_line(sp + Vector2(-rad_px, -rad_px) * 0.6, sp + Vector2(rad_px, rad_px) * 0.6, Color(0.6, 0.6, 0.65, 0.7), 2.0, true)
			continue
		var mine := p.entity_id == aim_planet_id
		_overlay.draw_arc(sp, rad_px, 0.0, TAU, 48, Color(col.r, col.g, col.b, 0.9), 3.0 if mine else 2.0, true)
		if mine:
			# Seu planeta: marcador triangular acima do anel.
			var tip := sp + Vector2(0, -rad_px - 4.0)
			_overlay.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-7, -11), tip + Vector2(7, -11)]), col)
		var c := p.combat
		var w := maxf(36.0, rad_px * 2.0)
		var top := sp + Vector2(-w * 0.5, rad_px + 5.0)
		_overlay.draw_rect(Rect2(top, Vector2(w, 5)), Color(0.1, 0.1, 0.15, 0.85))
		_overlay.draw_rect(Rect2(top, Vector2(w * float(c.core) / float(maxi(c.core_max, 1)), 5)), Color(0.95, 0.4, 0.35))
		if c.shield_max > 0:
			var top2 := top + Vector2(0, 7)
			_overlay.draw_rect(Rect2(top2, Vector2(w, 4)), Color(0.1, 0.1, 0.15, 0.85))
			_overlay.draw_rect(Rect2(top2, Vector2(w * float(c.shield) / float(c.shield_max), 4)), Color(0.4, 0.8, 1.0))
	_draw_fx()


# ---------------------------------------------------------------- Efeitos cartoon
# Projéteis, rastros e explosões desenhados em 2D sobre a vista de cima: formas chapadas com
# contorno escuro, brilho branco e animação exagerada (estilo desenho animado).

const FX_OUTLINE := Color(0.08, 0.06, 0.14)


func _px_per_unit() -> float:
	var vp := get_viewport().get_visible_rect().size
	return (vp.y * 0.5) / (_dist * tan(deg_to_rad(camera.fov) * 0.5))


func _is_missile(wid: StringName) -> bool:
	var w := String(wid)
	return w.contains("missile") or w.contains("rocket") or w.contains("torpedo")


func _draw_fx() -> void:
	var ppu := _px_per_unit()
	for id in _proj_pos:
		var wid: StringName = playback_weapons.get(id, &"")
		var col: Color = WEAPON_COLORS.get(wid, Color(1, 0.95, 0.75))
		var r := maxf(float(WEAPON_SIZES.get(wid, 0.05)) * ppu * 2.2, 5.0)
		var sp := _screen_of(_vis(_proj_pos[id]))
		var trail: PackedVector2Array = _trails.get(id, PackedVector2Array())
		var fwd := Vector2.RIGHT
		if trail.size() >= 2:
			var back := _screen_of(_vis(trail[maxi(trail.size() - 3, 0)]))
			if sp.distance_to(back) > 0.5:
				fwd = (sp - back).normalized()
		_draw_trail(trail, col, r, _is_missile(wid), float(absi(hash(id)) % 97))
		_draw_projectile(sp, fwd, r, col, _is_missile(wid))
	for f in _flashes:
		_draw_boom(f, ppu)


func _draw_trail(trail: PackedVector2Array, col: Color, r: float, smoke: bool, sd: float) -> void:
	var n := trail.size()
	if n < 2:
		return
	if smoke:
		# Fumaça em bolinhas que crescem e somem atrás do míssil.
		for i in range(n - 1, -1, -2):
			var t := float(i) / float(n - 1)
			var sp := _screen_of(_vis(trail[i]))
			var jit := Vector2(sin(sd + float(i) * 1.7), cos(sd + float(i) * 2.3)) * r * 0.5 * (1.0 - t)
			var pr := r * (0.6 + 1.1 * (1.0 - t))
			var a := t * 0.85
			_overlay.draw_circle(sp + jit, pr + 1.5, Color(FX_OUTLINE.r, FX_OUTLINE.g, FX_OUTLINE.b, a * 0.6))
			_overlay.draw_circle(sp + jit, pr, Color(0.92, 0.9, 0.98, a))
			_overlay.draw_circle(sp + jit - Vector2(pr, pr) * 0.3, pr * 0.45, Color(1, 1, 1, a * 0.8))
	else:
		# Rastro de velocidade: faixa opaca na cor da arma, afinando para trás, com contorno e
		# miolo branco (opaca para os segmentos não marcarem listras ao se sobrepor).
		var pts := PackedVector2Array()
		for i in n:
			pts.append(_screen_of(_vis(trail[i])))
		var layers := [[FX_OUTLINE, 1.6, 3.0], [col, 1.6, 0.0], [col.lightened(0.55), 0.55, 0.0]]
		for L in layers:
			for i in range(1, n):
				var t := float(i) / float(n - 1)
				var w: float = r * float(L[1]) * t + float(L[2]) * t
				if w < 0.6:
					continue
				_overlay.draw_line(pts[i - 1], pts[i], L[0], w, true)
				_overlay.draw_circle(pts[i], w * 0.5, L[0])


func _draw_projectile(sp: Vector2, fwd: Vector2, r: float, col: Color, missile: bool) -> void:
	var side := fwd.orthogonal()
	if missile:
		r *= 1.3
		# Míssil de desenho: corpo alongado, ponta clara, aletas e chama tremulando.
		var flick := 0.75 + 0.25 * sin(_time * 40.0 + sp.x)
		var tail := sp - fwd * r * 1.4
		var flame := PackedVector2Array([tail + side * r * 0.55, tail - fwd * r * 2.2 * flick, tail - side * r * 0.55])
		_overlay.draw_colored_polygon(flame, Color(1.0, 0.55, 0.1))
		var inner := PackedVector2Array([tail + side * r * 0.3, tail - fwd * r * 1.3 * flick, tail - side * r * 0.3])
		_overlay.draw_colored_polygon(inner, Color(1.0, 0.95, 0.4))
		var body := PackedVector2Array([sp + fwd * r * 1.6, sp + fwd * r * 0.6 + side * r * 0.6, tail + side * r * 0.6,
			tail - side * r * 0.6, sp + fwd * r * 0.6 - side * r * 0.6])
		var fins := PackedVector2Array([tail + side * r * 0.5, tail + side * r * 1.2 - fwd * r * 0.4, tail - side * r * 1.2 - fwd * r * 0.4, tail - side * r * 0.5])
		_overlay.draw_colored_polygon(fins, col.darkened(0.3))
		var outline := body.duplicate()
		outline.append(body[0])
		_overlay.draw_colored_polygon(body, col)
		_overlay.draw_polyline(outline, FX_OUTLINE, 2.0, true)
		_overlay.draw_circle(sp + fwd * r * 0.7, r * 0.3, Color(1, 1, 1, 0.9))
	else:
		# Bala de desenho: bolinha com contorno, sombra de um lado e brilho branco do outro.
		_overlay.draw_circle(sp, r + 2.0, FX_OUTLINE)
		_overlay.draw_circle(sp, r, col)
		_overlay.draw_circle(sp - fwd * r * 0.25 - side * r * 0.25, r * 0.72, col.lightened(0.25))
		_overlay.draw_circle(sp + fwd * r * 0.3 - side * r * 0.3, r * 0.3, Color(1, 1, 1, 0.95))


func _star_poly(c: Vector2, r_out: float, r_in: float, spikes: int, rot: float, sd: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in spikes * 2:
		var a := rot + PI * float(i) / float(spikes)
		var rr := r_out * (0.85 + 0.3 * absf(sin(sd * 7.0 + float(i) * 2.1))) if i % 2 == 0 else r_in
		pts.append(c + Vector2.from_angle(a) * rr)
	return pts


## Explosão de desenho: estrela de pontas (branco → amarelo → laranja, com contorno), anel de
## choque, faíscas, nuvens de fumaça que se espalham e o número de dano saltando.
func _draw_boom(f: Dictionary, ppu: float) -> void:
	var p3 := w3(f["pos"])
	if camera.is_position_behind(p3):
		return
	var c := camera.unproject_position(p3)
	var k := float(f["age"]) / BOOM_TIME
	var sd: float = f["seed"]
	var intercept: bool = f["kind"] == "intercept"
	var dmg := int(f["damage"])
	var R := ppu * (0.24 if intercept else clampf(0.24 + float(dmg) * 0.007, 0.24, 0.62))
	var hot := Color(0.75, 1.0, 1.0) if intercept else Color(1.0, 0.93, 0.35)
	var warm := Color(0.3, 0.8, 1.0) if intercept else Color(1.0, 0.5, 0.12)
	var smoke := Color(0.55, 0.62, 0.85) if intercept else Color(0.5, 0.42, 0.6)
	# Fumaça (atrás da estrela).
	if k > 0.1:
		var ks := (k - 0.1) / 0.9
		var e := 1.0 - pow(1.0 - ks, 3.0)
		var a := clampf((1.0 - ks) * 1.4, 0.0, 1.0)
		for i in 7:
			var ang := sd * 3.0 + TAU * float(i) / 7.0
			var pc := c + Vector2.from_angle(ang) * R * (0.3 + 0.55 * e)
			var pr := R * (0.42 - 0.1 * float(i % 3) * 0.5) * (1.0 - 0.6 * ks)
			_overlay.draw_circle(pc, pr + 2.0, Color(FX_OUTLINE.r, FX_OUTLINE.g, FX_OUTLINE.b, a))
			_overlay.draw_circle(pc, pr, Color(smoke.r, smoke.g, smoke.b, a))
			_overlay.draw_circle(pc - Vector2(pr, pr) * 0.28, pr * 0.5, Color(smoke.lightened(0.35).r, smoke.lightened(0.35).g, smoke.lightened(0.35).b, a))
	# Anel de choque.
	if k < 0.45:
		var kr := k / 0.45
		_overlay.draw_arc(c, R * (0.6 + 1.3 * kr), 0.0, TAU, 48, Color(1, 1, 1, 0.9 * (1.0 - kr)), maxf(6.0 * (1.0 - kr), 1.0), true)
	# Faíscas em traços.
	if k < 0.55:
		var kf := k / 0.55
		for i in 10:
			var ang := sd * 5.0 + TAU * (float(i) + 0.5) / 10.0
			var d0 := R * (0.7 + 0.9 * kf)
			var d1 := d0 + R * 0.35 * (1.0 - kf)
			_overlay.draw_line(c + Vector2.from_angle(ang) * d0, c + Vector2.from_angle(ang) * d1, hot, 3.0 * (1.0 - kf) + 1.0, true)
	# Estrela de pontas: cresce rápido, segura e encolhe.
	if k < 0.5:
		var g := minf(k / 0.12, 1.0)
		var sc := (1.0 - pow(1.0 - g, 3.0)) * (1.0 if k < 0.28 else 1.0 - (k - 0.28) / 0.22)
		sc *= 1.0 + 0.08 * sin(k * 60.0)
		var rot := sd + k * 0.8
		if sc > 0.01:
			_overlay.draw_colored_polygon(_star_poly(c, R * 1.12 * sc, R * 0.62 * sc, 9, rot, sd), FX_OUTLINE)
			_overlay.draw_colored_polygon(_star_poly(c, R * sc, R * 0.55 * sc, 9, rot, sd), warm)
			_overlay.draw_colored_polygon(_star_poly(c, R * 0.7 * sc, R * 0.4 * sc, 9, rot + 0.2, sd + 1.0), hot)
			_overlay.draw_circle(c, R * 0.3 * sc * (1.0 - k), Color(1, 1, 1))
	# Texto saltando, com contorno.
	var bounce := -30.0 - 50.0 * k + 12.0 * absf(sin(k * 9.0)) * (1.0 - k)
	var sp := c + Vector2(0, bounce)
	var ta := clampf((1.0 - k) * 1.6, 0.0, 1.0)
	if intercept:
		_outlined_text(sp, "INTERCEPTADO", 18, Color(0.55, 1, 1, ta), ta)
	elif dmg > 0:
		_outlined_text(sp, "-%d" % dmg, 28 + mini(dmg / 4, 14), Color(1.0, 0.85, 0.25, ta), ta)


func _outlined_text(sp: Vector2, text: String, size: int, col: Color, a: float) -> void:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pos := sp - Vector2(w * 0.5, 0)
	_overlay.draw_string_outline(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(FX_OUTLINE.r, FX_OUTLINE.g, FX_OUTLINE.b, a))
	_overlay.draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


# ---------------------------------------------------------------- Entrada

func _unhandled_input(event: InputEvent) -> void:
	if camera == null:
		return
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
				_pinch_start_zoom = _dist
		else:
			_touches.erase(e.index)
			if e.index == _aiming_touch:
				_aiming_touch = -1
			if _touches.size() < 2:
				_pinch_start_dist = 0.0
	elif event is InputEventScreenDrag:
		var e := event as InputEventScreenDrag
		if not _touches.has(e.index):
			return
		var prev: Vector2 = _touches[e.index]
		_touches[e.index] = e.position
		if e.index == _aiming_touch:
			_update_aim_from_screen(e.position)
		elif _touches.size() == 2 and _pinch_start_dist > 0.0:
			var pts := _touches.values()
			var d := (pts[0] as Vector2).distance_to(pts[1])
			_dist = _pinch_start_zoom * _pinch_start_dist / maxf(d, 1.0)
			_update_camera()
		elif _touches.size() == 1:
			_pan(prev, e.position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_dist /= 1.1
			_update_camera()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_dist *= 1.1
			_update_camera()
	elif event is InputEventMagnifyGesture:
		_dist /= (event as InputEventMagnifyGesture).factor
		_update_camera()


func _pan(from: Vector2, to: Vector2) -> void:
	var a: Variant = _ground_point(from)
	var b: Variant = _ground_point(to)
	if a == null or b == null:
		return
	_target += (a as Vector3) - (b as Vector3)
	_target.y = 0.0
	_update_camera()


## Volta ao enquadramento do sistema inteiro (botão "Ver sistema" da HUD).
## Posição de desenho de um ponto da simulação (projétil, rastro, prévia, impacto). Como planetas e
## corpos menores são desenhados maiores que o raio real, perto de cada um o ponto é empurrado para
## fora com uma queda suave: a superfície real cai sobre a desenhada e, longe dos corpos, nada muda.
## Assim, um quase-acerto raspa o planeta desenhado e um acerto termina na superfície visível.
func _vis(pos: Vector2) -> Vector2:
	var out := pos
	for p in session.state.planets:
		out = _push_out(out, pos, p.entity_id, p.radius_uw, PLANET_VIS_SCALE)
	for b in session.state.minor_bodies:
		if _moon_host.has(b.entity_id) and _body_pos.has(b.entity_id):
			# Perto de uma lua, o ponto acompanha o deslocamento dela até a órbita desenhada.
			var real: Vector2 = _body_pos[b.entity_id]
			var shift := draw_pos(b.entity_id) - real
			var band := 3.0 * b.radius_uw * MINOR_VIS_SCALE
			var w := clampf(1.0 - (pos.distance_to(real) - b.radius_uw) / band, 0.0, 1.0)
			var moved := pos + shift * w
			out += shift * w
			out = _push_out_at(out, moved, real + shift, b.radius_uw, MINOR_VIS_SCALE)
		else:
			out = _push_out(out, pos, b.entity_id, b.radius_uw, MINOR_VIS_SCALE)
	return out


## Centro de desenho de um corpo: igual ao da simulação, exceto luas, afastadas do planeta
## hospedeiro (desenhado maior) pelo mesmo tanto que ele cresceu.
func draw_pos(id: StringName) -> Vector2:
	var c: Vector2 = _body_pos.get(id, Vector2.ZERO)
	if not _moon_host.has(id):
		return c
	var h: Array = _moon_host[id]
	if not _body_pos.has(h[0]):
		return c
	var hc: Vector2 = _body_pos[h[0]]
	var off := c - hc
	var d := off.length()
	return c if d < 0.001 else hc + off / d * (d + float(h[1]))


func _push_out(out: Vector2, pos: Vector2, id: StringName, r: float, k: float) -> Vector2:
	if not _body_pos.has(id):
		return out
	return _push_out_at(out, pos, _body_pos[id], r, k)


func _push_out_at(out: Vector2, pos: Vector2, c: Vector2, r: float, k: float) -> Vector2:
	var off := pos - c
	var d := off.length()
	var rv := r * k
	var band := 2.0 * rv
	if d >= r + band or d < 0.001:
		return out
	var push := (rv - r) * clampf(1.0 - (maxf(d, r) - r) / band, 0.0, 1.0)
	return out + off / d * push


## "Ver sistema": volta ao enquadramento dos planetas; tocado de novo ali, mostra o sistema inteiro.
func reset_camera() -> void:
	var at_home := absf(_dist - _home_dist) < _home_dist * 0.02 and _target.distance_to(_home_target) < 0.01
	fit_camera()
	if at_home and _fit_dist > _home_dist * 1.05:
		_dist = _fit_dist
		_target = Vector3.ZERO
		_update_camera()


func _near_aim_planet(screen_pos: Vector2) -> bool:
	if not _body_pos.has(aim_planet_id):
		return false
	return _screen_of(_body_pos[aim_planet_id]).distance_to(screen_pos) < 130.0


func _update_aim_from_screen(screen_pos: Vector2) -> void:
	var origin: Vector2 = _body_pos[aim_planet_id]
	var g: Variant = _ground_point(screen_pos)
	if g == null:
		return
	var gp := Vector2((g as Vector3).x, (g as Vector3).z) / S
	var d := gp - origin
	var screen_d := screen_pos - _screen_of(origin)
	if screen_d.length() < 8.0:
		return
	aim_angle = d.angle()
	aim_power = clampf(screen_d.length() / AIM_MAX_DRAG_PX, 0.0, 1.0)
	aim_changed.emit(aim_angle, aim_power)


## Fúria solar: a estrela pulsa vermelho-alaranjada e solta anéis de plasma em direção às órbitas.
func _update_solar_fury() -> void:
	if _star_glow == null:
		return
	var fury := session.state.is_solar_fury()
	if not fury:
		if _flare_rings.size() > 0 and _flare_rings[0].visible:
			_corona_mat.set_shader_parameter("glow", _star_glow_color)
			_corona_mat.set_shader_parameter("fury", 0.0)
			_star_glow.scale = Vector3.ONE
			_star_mat.set_shader_parameter("fury", 0.0)
			_star_mat.set_shader_parameter("intensity", 1.15)
			_star_light.light_color = _star_core.lerp(Color.WHITE, 0.6)
			for r in _flare_rings:
				r.visible = false
		return
	var pulse := 0.5 + 0.5 * sin(_time * 5.0)
	var hot := Color(1.0, 0.42, 0.12)
	var hc := hot.lerp(Color(1.0, 0.8, 0.3), pulse * 0.4)
	_corona_mat.set_shader_parameter("glow", Color(hc.r, hc.g, hc.b, 0.55))
	_corona_mat.set_shader_parameter("fury", 1.0)
	_star_glow.scale = Vector3.ONE * (1.3 + 0.2 * pulse)
	_star_mat.set_shader_parameter("fury", 1.0)
	_star_mat.set_shader_parameter("intensity", 1.8 + 0.6 * pulse)
	_star_light.light_color = hot.lerp(Color.WHITE, 0.3)
	var star_r := session.state.star.radius_uw * S
	var reach := star_r * 9.0
	for i in _flare_rings.size():
		var r := _flare_rings[i]
		var phase := fmod(_time * 0.45 + float(i) / float(_flare_rings.size()), 1.0)
		var radius := lerpf(star_r * 1.1, reach, phase)
		r.visible = true
		r.scale = Vector3(radius, radius * 0.6, radius)
		(r.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.45, 0.15, 0.55 * (1.0 - phase))
