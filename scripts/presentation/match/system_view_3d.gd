extends Node3D
## Vista 3D em perspectiva ¾ do sistema estelar (apresentação). A simulação continua coplanar:
## o plano orbital (x, y) do domínio é o plano XZ do mundo 3D. Nunca altera o estado autoritativo.

signal aim_changed(angle_rad: float, power: float)
## Toque duplo na vista com a mira ligada: disparar.
signal fire_gesture

const S: float = 0.01  # unidades de mundo 3D por UW
const ATMOSPHERE_SHADER := preload("res://shaders/atmosphere.gdshader")
const SHIELD_SHADER := preload("res://shaders/shield.gdshader")
const SKY_SHADER := preload("res://shaders/space_sky.gdshader")
const STAR_SHADER := preload("res://shaders/star_surface.gdshader")
const CORONA_SHADER := preload("res://shaders/star_corona.gdshader")
const BH_DISK_SHADER := preload("res://shaders/black_hole_disk.gdshader")
const BH_LENS_SHADER := preload("res://shaders/black_hole_lens.gdshader")
const BH_SHADOW_SHADER := preload("res://shaders/black_hole_shadow.gdshader")
## Colapso da estrela: encolhe (BH_SHRINK s), detona e o buraco negro surge (até BH_ANIM s).
const BH_SHRINK := 1.3
const BH_ANIM := 3.6
const DEBRIS_LIFETIME := 7.0
## Exagero visual do tamanho (só na vista; colisão e física usam o raio real): numa órbita de
## ~1000 UW, um planeta de 26 UW ficaria com poucos pixels. A prévia de trajetória continua exata.
const MINOR_SHADER := preload("res://shaders/minor_toon.gdshader")
const PLANET_VIS_SCALE := 3.6
const MINOR_VIS_SCALE := 2.4
## Afastamento de desenho: as distâncias até a estrela são desenhadas multiplicadas por este fator
## (a física não muda: alcance, tempos de voo e balanceamento seguem os mesmos). Perto de cada
## corpo o desenho volta a ser rígido, então mira, impactos e luas não se deformam.
const ORBIT_VIS_SPREAD := 1.75
## A estrela desenhada é bem maior que a da simulação; trajetórias que passam perto dela são
## empurradas para fora do disco desenhado, como já acontece com os planetas.
const STAR_VIS_SCALE := 3.2
const AIM_MAX_DRAG_PX: float = 220.0
const TRAIL_LEN: int = 40
const BOOM_TIME := 1.3  # duração da explosão no ar (s)
const SURF_TIME := 1.7  # duração da explosão de impacto em superfície (s)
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
	&"weapon.railgun": Color(0.55, 0.85, 1.0),
	&"weapon.thermobaric_rocket": Color(1.0, 0.5, 0.15),
	&"weapon.cruise_missile": Color(0.95, 0.35, 0.3),
	&"weapon.antimatter_cannon": Color(0.85, 0.45, 1.0),
	&"weapon.kinetic_ram": Color(0.75, 0.78, 0.85),
	&"weapon.standoff_charge": Color(1.0, 0.85, 0.3),
	&"weapon.ablation_laser": Color(1.0, 0.6, 0.25),
	&"weapon.tug_anchor": Color(0.45, 0.95, 0.8),
}
## Projéteis maiores para armas pesadas; enxame menor.
const WEAPON_SIZES: Dictionary = {&"weapon.heavy_cannon": 0.07, &"weapon.core_piercer": 0.075,
	&"weapon.cruise_missile": 0.075, &"weapon.antimatter_cannon": 0.09, &"weapon.kinetic_ram": 0.085,
	&"weapon.tug_anchor": 0.075, &"weapon.standoff_charge": 0.065, &"weapon.railgun": 0.045,
	&"weapon.gravity_torpedo": 0.09, &"weapon.plasma_cannon": 0.08, &"weapon.micro_missile_swarm": 0.035}
## Estruturas na superfície: latitude dos slots e tamanho do modelo (fração do raio do planeta).
const STRUCT_LAT_DEG := 38.0
const STRUCT_SCALE := 0.38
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
## Último toque (ms, posição) para reconhecer o toque duplo.
var _last_tap_ms: int = -100000
var _last_tap_pos := Vector2.INF
const DOUBLE_TAP_MS := 380
const DOUBLE_TAP_PX := 60.0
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
var _proj_nodes: Dictionary = {}  # id -> Node3D (modelo 3D do projétil)
var _trails: Dictionary = {}  # id -> PackedVector2Array
var _body_pos: Dictionary = {}  # id -> Vector2 (UW) onde o corpo é desenhado (afastado da estrela)
var _body_dom: Dictionary = {}  # id -> Vector2 (UW) posição na simulação
var _crater_pending: Dictionary = {}  # planeta -> crateras do turno ainda não mostradas (aparecem no impacto)
var _moon_host: Dictionary = {}  # lua -> [planeta hospedeiro, afastamento extra de desenho (UW)]
var _flashes: Array[Dictionary] = []
## Incursão: fenda, surgimento do planeta errante, rota prevista e choque.
const RIFT_SHADER := preload("res://shaders/rift.gdshader")
## Uma fenda por corpo errante que saiu de fenda (id da entrada -> {node, halo, open}).
var _rifts: Dictionary = {}
## Planetas surgindo (fenda ou estilhaço): id -> progresso 0..1 da escala.
var _emerging: Dictionary = {}
var _forecasts: Dictionary = {}  # id da entrada -> [chave, previsão]
var _moon_sig: String = ""
var _shatter_pending: Dictionary = {}
## Explosões planetárias em andamento (núcleo destruído ou choque): o planeta incha, brilha e
## treme por `build` segundos e então se despedaça. Enquanto isso fica em `_blast_hold`.
var _blasts: Array[Dictionary] = []
var _blast_hold: Dictionary = {}
const BLAST_BUILD := 0.6
var _in_playback: bool = false
## Aproximação suave da câmera (choque da incursão): {from_t, from_d, to_t, to_d, k}.
var _cam_glide: Dictionary = {}
var _forecast_cache: Dictionary = {}
var _forecast_key: String = ""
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
var _star_node: MeshInstance3D
var _sky_vp: SubViewport
var _sky_cam: Camera3D
var _sky_rect: TextureRect
var _sky_key := ""
## Buraco negro: horizonte, disco de acreção, redemoinho das órbitas, anel de fótons e onda.
var _bh: Dictionary = {}
var _bh_anim: float = -1.0       # -1 = sem animação; >= 0 tempo desde o início do colapso
var _bh_pending: bool = false    # colapso ainda por acontecer na animação do turno
var _swallow_pending: Dictionary = {}  # corpos engolidos cuja captura ainda vai ser exibida
var _swallow: Dictionary = {}          # id -> tempo da animação de captura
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
	# Brilho de pós-processamento só na qualidade alta (caro em GPU de celular).
	e.glow_enabled = Graphics.glow_enabled()
	Graphics.changed.connect(func(): e.glow_enabled = Graphics.glow_enabled())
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
	# Desempenho: o céu é caro (vários ruídos por pixel) e a câmera nunca gira, só desloca e
	# aproxima, então a imagem do céu na tela não muda. Ele é renderizado uma vez numa textura do
	# tamanho da tela (de novo só se a janela mudar) e desenhado como fundo, num CanvasLayer.
	var bake_env := Environment.new()
	bake_env.background_mode = Environment.BG_SKY
	bake_env.sky = sky
	bake_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	bake_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	if _sky_vp == null:
		_sky_vp = SubViewport.new()
		_sky_vp.own_world_3d = true
		_sky_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(_sky_vp)
		_sky_cam = Camera3D.new()
		_sky_vp.add_child(_sky_cam)
		_sky_cam.current = true
		var layer := CanvasLayer.new()
		layer.layer = -50
		add_child(layer)
		_sky_rect = TextureRect.new()
		_sky_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_sky_rect.stretch_mode = TextureRect.STRETCH_SCALE
		_sky_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_sky_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sky_rect.texture = _sky_vp.get_texture()
		layer.add_child(_sky_rect)
	_sky_cam.environment = bake_env
	_env.sky = null
	_env.background_mode = Environment.BG_CANVAS
	_env.background_canvas_max_layer = -1
	_sky_key = ""


func _build_static() -> void:
	var s := session.state
	var catalog := session.catalog
	_rebuild_moon_hosts()
	# Estrela: núcleo emissivo, halo e luz pontual.
	var sdef := catalog.star(s.star.definition_id)
	_build_sky(s.root_seed + maxi(s.arena_seed, 0) * 31)
	var star := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = _star_r0() * STAR_VIS_SCALE * S
	sm.height = sm.radius * 2.0
	sm.radial_segments = 64
	sm.rings = 32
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
	_star_node = star
	_star_mat = smat
	_star_core = sdef.core_color
	# Coroa: quad em billboard com halo, raios e filamentos; o disco ocupa `inner` do quad.
	var glow := MeshInstance3D.new()
	var qm := QuadMesh.new()
	var corona_size := _star_r0() * STAR_VIS_SCALE * S * 8.0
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
	light.omni_range = 60.0 * ORBIT_VIS_SPREAD
	light.omni_attenuation = 0.4
	add_child(light)
	_star_light = light

	_rebuild_static_lines()
	if s.star.is_black_hole():
		_set_black_hole_visual(1.0)

	# Planetas
	for p in s.planets:
		_build_planet_node(p)

	# Partida começando agora: os planetas errantes saem das fendas.
	if s.simulation_tick < 30:
		for e in s.incursions:
			_emerging[StringName(e["planet"])] = 0.0
	_build_rift()

	_build_minor_bodies()


## Luas: como o planeta é desenhado maior, a órbita desenhada da lua cresce o mesmo tanto (vale
## também para o errante capturado, que vira lua do alvo).
func _rebuild_moon_hosts() -> void:
	var s := session.state
	_moon_host.clear()
	var sig := ""
	for o in s.orbits:
		var host := s.get_planet(o.parent_body_id)
		if host == null:
			continue
		var moon := s.get_minor_body(o.orbiter_body_id)
		var as_planet := s.get_planet(o.orbiter_body_id)
		var extra := host.radius_uw * (PLANET_VIS_SCALE - 1.0)
		if as_planet != null:
			extra += as_planet.radius_uw * (PLANET_VIS_SCALE - 1.0)
		else:
			extra += (moon.radius_uw if moon != null else 6.0) * (MINOR_VIS_SCALE - 1.0)
		_moon_host[o.orbiter_body_id] = [o.parent_body_id, extra]
		sig += String(o.orbiter_body_id) + ";"
	_moon_sig = sig


## Planetas criados durante a partida (fenda aleatória, escoltas, estilhaços) e luas capturadas.
func _refresh_dynamic_bodies() -> void:
	var s := session.state
	for p in s.planets:
		if not _planet_nodes.has(p.entity_id):
			_build_planet_node(p)
			var e := IncursionRules.entry_for_planet(s, p.entity_id)
			_emerging[p.entity_id] = 0.35 if String(e.get("kind", "")) == IncursionRules.KIND_FRAGMENT else 0.0
			_sync_craters(p, _planet_nodes[p.entity_id])
	_build_rift()
	var sig := ""
	for o in s.orbits:
		if s.get_planet(o.parent_body_id) != null:
			sig += String(o.orbiter_body_id) + ";"
	if sig != _moon_sig:
		_rebuild_moon_hosts()


func _build_planet_node(p: PlanetState) -> void:
	var s := session.state
	var catalog := session.catalog
	if true:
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
		shm.radial_segments = 32
		shm.rings = 16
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
			am.radial_segments = 32
			am.rings = 16
			atm.mesh = am
			var amat := ShaderMaterial.new()
			amat.shader = ATMOSPHERE_SHADER
			amat.set_shader_parameter("tint", pdef.accent_color.lerp(Color(0.55, 0.78, 1.0), 0.55))
			amat.set_shader_parameter("strength", clampf(0.35 + 0.35 * pdef.atmosphere_pressure_atm, 0.35, 1.1))
			atm.material_override = amat
			root.add_child(atm)
		var atm_node: Node3D = root.get_child(root.get_child_count() - 1) if pdef.atmosphere_pressure_atm > 0.0 else null
		var structs := Node3D.new()
		sphere.add_child(structs)
		var craters := Node3D.new()
		sphere.add_child(craters)
		_planet_nodes[p.entity_id] = {"root": root, "sphere": sphere, "shield": shield, "shield_mat": shmat,
			"structs": structs, "sig": "", "craters": craters, "crater_sig": "", "atm": atm_node}


func _build_minor_bodies() -> void:
	var s := session.state
	var catalog := session.catalog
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


## Faixa que afina do fim (largura cheia) para o começo (zero), sem sobreposição de segmentos.
## Tubo 3D que afina para trás (seção de 8 lados): o rastro tem volume de qualquer ângulo.
func _tube_taper(im: ImmediateMesh, pts: PackedVector3Array, width: float, c0: Color, c1: Color, sides: int = 8) -> void:
	var n := pts.size()
	var prev_ring := PackedVector3Array()
	var prev_col := c0
	for i in n:
		var a := pts[i]
		var d := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)])
		if d.length_squared() < 1e-12:
			continue
		d = d.normalized()
		var side := d.cross(Vector3.UP)
		if side.length_squared() < 1e-6:
			side = d.cross(Vector3.RIGHT)
		side = side.normalized()
		var up := side.cross(d)
		var t := float(i) / float(n - 1)
		var r := width * 0.5 * t
		var ring := PackedVector3Array()
		for j in sides:
			var th := TAU * float(j) / float(sides)
			ring.append(a + (side * cos(th) + up * sin(th)) * r)
		var col := c0.lerp(c1, t)
		if prev_ring.size() == sides:
			for j in sides:
				var j2 := (j + 1) % sides
				for v in [[prev_ring[j], prev_col], [prev_ring[j2], prev_col], [ring[j], col],
						[ring[j], col], [prev_ring[j2], prev_col], [ring[j2], col]]:
					im.surface_set_color(v[1])
					im.surface_add_vertex(v[0])
		prev_ring = ring
		prev_col = col


# ---------------------------------------------------------------- Câmera

## Duas distâncias: o enquadramento dos planetas (vista inicial e "Ver sistema") e o do sistema
## inteiro, com cinturões e corpos externos (limite da pinça para afastar).
func fit_camera() -> void:
	if camera == null or session == null:
		return
	var full := 640.0
	for o in session.state.orbits:
		full = maxf(full, o.semi_major_axis_uw * ORBIT_VIS_SPREAD + 90.0)
	for e in session.state.incursions:
		full = maxf(full, CanonicalJson.array_to_vec(e["rift"]).length() * ORBIT_VIS_SPREAD + 260.0)
	_extent = full * S
	_fit_dist = _frame_dist(full * S, full * S, HUD_BOTTOM_PX)
	# Vista inicial: a caixa que contém a estrela e os planetas onde estão agora (não as órbitas
	# inteiras), para que os planetas apareçam grandes; a pinça e o arraste levam ao resto.
	var sr := session.state.star.radius_uw * STAR_VIS_SCALE * 1.25
	var lo := Vector2(-sr, -sr)
	var hi := -lo
	for p in session.state.planets:
		var pos: Vector2 = _body_pos.get(p.entity_id, Vector2.ZERO)
		var r := p.radius_uw * PLANET_VIS_SCALE + 40.0
		lo = Vector2(minf(lo.x, pos.x - r), minf(lo.y, pos.y - r))
		hi = Vector2(maxf(hi.x, pos.x + r), maxf(hi.y, pos.y + r))
	for e in session.state.incursions:
		# Incursão: as fendas ativas entram no enquadramento inicial.
		if not IncursionRules.entry_active(e) or String(e["kind"]) == IncursionRules.KIND_FRAGMENT:
			continue
		var rp := _spread(CanonicalJson.array_to_vec(e["rift"]))
		lo = Vector2(minf(lo.x, rp.x - 380.0), minf(lo.y, rp.y - 380.0))
		hi = Vector2(maxf(hi.x, rp.x + 380.0), maxf(hi.y, rp.y + 380.0))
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
	_refresh_dynamic_bodies()
	_view_tick = float(s.simulation_tick)
	_crater_pending.clear()
	var dom := {}
	for p in s.planets:
		dom[p.entity_id] = s.planet_position(p.entity_id, s.simulation_tick)
	for b in s.minor_bodies:
		dom[b.entity_id] = s.body_position(b.entity_id, s.simulation_tick)
	_store_bodies(dom)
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


## Órbitas fixas e região válida. Depois do colapso, as órbitas da estrela viram espirais e
## somem daqui (o redemoinho do buraco negro mostra o movimento).
func _rebuild_static_lines() -> void:
	var s := session.state
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _line_mat)
	for o in s.orbits:
		if o.parent_body_id != s.star.entity_id or o.is_incursion() or s.star.is_black_hole():
			continue
		var is_planet := s.get_planet(o.orbiter_body_id) != null
		_ribbon_circle(im, s.star.position_uw, o.semi_major_axis_uw * ORBIT_VIS_SPREAD, 0.018 if is_planet else 0.008,
			Color(0.4, 0.55, 0.95, 0.45) if is_planet else Color(0.6, 0.55, 0.45, 0.25))
	_ribbon_circle(im, _spread(Vector2.ZERO), session.scenario.region_radius_uw * ORBIT_VIS_SPREAD, 0.025, Color(0.8, 0.25, 0.25, 0.25))
	im.surface_end()
	_static_lines.mesh = im


## Ponto da simulação levado para o desenho afastado (escala radial a partir da estrela).
func _spread(p: Vector2) -> Vector2:
	var sc := session.state.star.position_uw
	return sc + (p - sc) * ORBIT_VIS_SPREAD


## Guarda as posições da simulação e calcula onde cada corpo é desenhado. Luas acompanham o
## planeta hospedeiro sem afastamento (a órbita delas não é esticada).
func _store_bodies(dom: Dictionary) -> void:
	_body_dom = dom
	_body_pos = {}
	for id in dom:
		if _moon_host.has(id) and dom.has(_moon_host[id][0]):
			var host: StringName = _moon_host[id][0]
			_body_pos[id] = _spread(dom[host]) + (dom[id] as Vector2 - dom[host])
		else:
			_body_pos[id] = _spread(dom[id])


## Início da animação de um turno: as crateras dos impactos que ainda vão acontecer ficam
## escondidas e são escavadas uma a uma, no instante de cada impacto.
func begin_playback(impacts: Array) -> void:
	# Estilhaços nascidos neste turno já existem no estado: ganham nó (ocultos até aparecerem).
	for p in session.state.planets:
		if not _planet_nodes.has(p.entity_id):
			_build_planet_node(p)
			_emerging[p.entity_id] = 0.35
	_crater_pending.clear()
	_shatter_pending.clear()
	_in_playback = true
	for imp in impacts:
		if String(imp.get("kind", "")) == "collapse":
			_bh_pending = true
			continue
		if String(imp.get("kind", "")) == "consumed":
			_swallow_pending[StringName(imp.get("body_id", ""))] = true
			continue
		if String(imp.get("kind", "")) == "collision":
			# Choque da incursão: os dois planetas só se despedaçam no instante do contato.
			_shatter_pending[StringName(imp.get("body_id", ""))] = true
			_shatter_pending[StringName(imp.get("projectile_id", ""))] = true
			continue
		if String(imp.get("kind", "")) != "impact":
			continue
		var bid := StringName(imp.get("body_id", ""))
		if session.state.get_planet(bid) != null:
			_crater_pending[bid] = int(_crater_pending.get(bid, 0)) + 1
	for pid in _crater_pending:
		var p := session.state.get_planet(pid)
		if p != null and _planet_nodes.has(pid):
			_sync_craters(p, _planet_nodes[pid])


func end_playback() -> void:
	_in_playback = false
	if _bh_pending:
		_start_collapse()
	for id in _swallow_pending.keys():
		_start_swallow(id)
	if not _shatter_pending.is_empty():
		_shatter_pending.clear()
		_sync_structures()


func _reveal_crater(pid: StringName) -> void:
	if not _crater_pending.has(pid):
		return
	_crater_pending[pid] = maxi(int(_crater_pending[pid]) - 1, 0)
	var p := session.state.get_planet(pid)
	if p != null and _planet_nodes.has(pid):
		_sync_craters(p, _planet_nodes[pid])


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
		# Um modelo 3D por arma e por função (StructureModels), na latitude 38° do slot: aparece na
		# vista ¾ e dentro do setor correspondente do minimapa (que olha o planeta de cima).
		var lat := deg_to_rad(STRUCT_LAT_DEG)
		for st in p.structures:
			var def := session.catalog.structure(st.definition_id)
			var lon := TAU * float(st.slot_index) / float(maxi(p.build_slots, 1))
			var n := Vector3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon))
			var out_dir := Vector3(sin(lat) * cos(lon), -cos(lat), sin(lat) * sin(lon))  # para o equador
			var side := out_dir.cross(n)
			var model := StructureModels.build(st.definition_id, def.category, st.condition())
			model.transform = Transform3D(Basis(out_dir, n, side).scaled(Vector3.ONE * r * STRUCT_SCALE), n * r * 0.97)
			holder.add_child(model)


## Crateras: manchas escuras no referencial do planeta (giram com ele).
## Durante a animação do turno, as crateras novas só aparecem quando o projétil chega.
func _sync_craters(p: PlanetState, nodes: Dictionary) -> void:
	if session.state.star.is_consumed(p.entity_id):
		return
	var vp: VoxelPlanet = nodes["sphere"]
	var frac := float(p.combat.core) / float(maxi(p.combat.core_max, 1))
	var pending := int(_crater_pending.get(p.entity_id, 0))
	var shown := p.craters.slice(0, maxi(p.craters.size() - pending, 0))
	var destroyed := p.combat.core <= 0 and pending == 0 and not _shatter_pending.has(p.entity_id) and not _blast_hold.has(p.entity_id)
	var first := String(nodes["crater_sig"]).is_empty()
	nodes["crater_sig"] = "x"
	if vp.apply_damage(shown, frac, destroyed) and not first and vp.last_removed.size() > 0:
		_spawn_debris(vp, destroyed)


## Voxels arrancados viram destroços que voam do planeta e somem (a explosão final é bem maior).
func _spawn_debris(vp: VoxelPlanet, destroyed: bool, chunk: float = 1.0, boost: float = 1.0) -> void:
	var count := mini(vp.last_removed.size(), (420 if chunk <= 1.0 else 26) if destroyed else 70)
	if count <= 0:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = count
	var box := BoxMesh.new()
	box.size = Vector3.ONE * vp.voxel * chunk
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
	rng.seed = hash(vp.get_instance_id()) + vp.last_removed.size() + int(chunk * 10.0)
	var parts := []
	var step := float(vp.last_removed.size()) / float(count)
	for k in count:
		var src := int(float(k) * step)
		var local: Vector3 = vp.last_removed[src]
		var layer: int = vp.last_removed_layers[src]
		var pos := origin * local
		var out := (pos - origin.origin).normalized()
		var speed := rng.randf_range(0.15, 0.6) * (2.2 if destroyed else 1.0) * boost / sqrt(chunk)
		var vel := (out + Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4))) * speed
		var col: Color = [Color(0.82, 0.6, 0.38), Color(1.0, 0.38, 0.2), Color(1.0, 0.72, 0.15), Color(1.0, 0.97, 0.65)][layer]
		var sc := rng.randf_range(0.6, 1.4) if chunk > 1.0 else 1.0
		parts.append({"pos": pos, "vel": vel, "spin": Vector3(rng.randf(), rng.randf(), rng.randf()).normalized(), "rate": rng.randf_range(2.0, 7.0) / chunk, "col": col, "sc": sc})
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
			var basis := Basis(pt["spin"], age * float(pt["rate"])).scaled(Vector3.ONE * (0.4 + 0.6 * fade) * float(pt.get("sc", 1.0)))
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
	var dom := {}
	for id in ba:
		dom[id] = (ba[id] as Vector2).lerp(bb.get(id, ba[id]), t)
	_store_bodies(dom)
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


## Perfil visual da explosão por arma: tamanho, cores da esfera, brilho, tranco no planeta, estilhaços,
## coluna de luz, cachos de explosões menores e um efeito especial ("extra").
func _boom_profile(wid: StringName) -> Dictionary:
	var w := String(wid)
	var p := {"scale": 1.0, "body": Color(0.72, 0.88, 1.0), "mid": Color(0.93, 0.97, 1.0), "core": Color(1, 1, 1),
		"fr_out": Color(1.0, 0.25, 0.35), "fr_in": Color(0.35, 0.95, 1.0), "bloom": Color(0.75, 0.9, 1.0),
		"bright": 1.0, "jolt": 1.0, "ejecta": 16, "beam": 1.0, "flare": 1.0, "cluster": 1, "extra": "",
		"hot": Color(1.0, 0.8, 0.35), "wave": Vector3(0.4, 1.6, 1.0)}
	var fire := {"body": Color(1.0, 0.8, 0.5), "mid": Color(1.0, 0.95, 0.82), "fr_out": Color(1.0, 0.38, 0.15),
		"fr_in": Color(1.0, 0.9, 0.45), "bloom": Color(1.0, 0.75, 0.45)}
	match _proj_kind(w):
		"shell":
			p.merge(fire, true)
			if w.contains("heavy"):
				p.merge({"scale": 1.25, "ejecta": 22, "jolt": 1.4, "beam": 0.9, "wave": Vector3(0.65, 1.8, 1.1)}, true)
			else:
				p.merge({"scale": 0.75, "ejecta": 12, "beam": 0.6, "flare": 0.5, "wave": Vector3(0.32, 1.5, 0.8)}, true)
		"frag":
			p.merge(fire, true)
			p.merge({"scale": 0.42, "cluster": 6, "jolt": 0.5, "ejecta": 7, "beam": 0.3, "flare": 0.3, "wave": Vector3(0.16, 1.2, 0.5)}, true)
		"mortar":
			p.merge(fire, true)
			p.merge({"scale": 1.9, "jolt": 2.2, "ejecta": 34, "beam": 1.1, "extra": "quake_ring", "wave": Vector3(1.35, 2.2, 1.6)}, true)
		"missile":
			p.merge({"scale": 0.95, "body": Color(1.0, 0.72, 0.38), "mid": Color(1.0, 0.92, 0.66), "fr_out": Color(1.0, 0.28, 0.12),
				"fr_in": Color(1.0, 0.85, 0.3), "bloom": Color(1.0, 0.65, 0.3), "ejecta": 18, "wave": Vector3(0.45, 1.6, 0.9)}, true)
			if w.contains("piercing"):
				p.merge({"extra": "pierce", "beam": 1.6, "fr_out": Color(1.0, 0.2, 0.55), "wave": Vector3(0.3, 1.4, 0.7)}, true)
			elif w.contains("cruise"):
				# Ogiva pesada: bola de fogo grande e tremor.
				p.merge({"scale": 1.55, "jolt": 1.7, "ejecta": 26, "beam": 1.2, "wave": Vector3(0.8, 1.8, 1.3)}, true)
			elif w.contains("thermobaric"):
				# Nuvem que detona sobre a superfície: esfera larga e baixa, anel que corre pela crosta.
				p.merge({"scale": 1.35, "body": Color(1.0, 0.62, 0.25), "fr_out": Color(1.0, 0.3, 0.05), "bright": 1.4, "jolt": 1.1,
					"ejecta": 14, "flare": 1.4, "extra": "quake_ring", "wave": Vector3(0.95, 1.7, 0.9)}, true)
			elif w.contains("standoff"):
				# Detonação afastada: clarão amarelo e onda de choque forte, pouca cratera.
				p.merge({"scale": 1.2, "body": Color(1.0, 0.9, 0.55), "mid": Color(1.0, 1.0, 0.85), "fr_out": Color(1.0, 0.7, 0.2),
					"bloom": Color(1.0, 0.9, 0.5), "bright": 1.8, "flare": 1.8, "jolt": 1.6, "ejecta": 6, "beam": 0.5,
					"wave": Vector3(1.4, 2.4, 1.6)}, true)
		"swarm":
			p.merge({"scale": 0.36, "body": Color(1.0, 0.72, 0.38), "mid": Color(1.0, 0.92, 0.66), "fr_out": Color(1.0, 0.35, 0.6),
				"fr_in": Color(1.0, 0.85, 0.3), "bloom": Color(1.0, 0.65, 0.45), "cluster": 5, "jolt": 0.35, "ejecta": 5,
				"beam": 0.25, "flare": 0.25, "wave": Vector3(0.12, 1.1, 0.4)}, true)
		"torpedo":
			p.merge({"scale": 1.25, "body": Color(0.5, 0.32, 0.95), "mid": Color(0.78, 0.62, 1.0), "core": Color(1.0, 0.95, 1.0),
				"fr_out": Color(1.0, 0.3, 0.85), "fr_in": Color(0.5, 0.9, 1.0), "bloom": Color(0.6, 0.4, 1.0),
				"bright": 1.2, "jolt": 0.8, "extra": "implode", "hot": Color(0.85, 0.6, 1.0), "wave": Vector3(0.75, 1.5, 1.0)}, true)
		"rail":
			p.merge({"scale": 0.65, "body": Color(0.7, 0.9, 1.0), "mid": Color(0.92, 0.98, 1.0), "fr_out": Color(0.3, 0.6, 1.0),
				"fr_in": Color(1, 1, 1), "bloom": Color(0.6, 0.85, 1.0), "bright": 1.6, "beam": 2.6, "flare": 1.4, "jolt": 1.0,
				"ejecta": 18, "extra": "pierce", "hot": Color(0.7, 0.9, 1.0), "wave": Vector3(0.35, 2.0, 0.9)}, true)
		"antimatter":
			# Aniquilação: esfera branco-violeta enorme, muito brilho, implosão no fim.
			p.merge({"scale": 1.45, "body": Color(0.8, 0.5, 1.0), "mid": Color(0.97, 0.9, 1.0), "core": Color(1, 1, 1),
				"fr_out": Color(0.75, 0.2, 1.0), "fr_in": Color(1.0, 0.9, 1.0), "bloom": Color(0.85, 0.55, 1.0), "bright": 1.9,
				"flare": 1.6, "beam": 1.6, "jolt": 1.6, "ejecta": 30, "extra": "energy", "hot": Color(0.95, 0.75, 1.0),
				"wave": Vector3(1.1, 2.2, 1.2)}, true)
		"ram":
			p.merge(fire, true)
			p.merge({"scale": 1.0, "body": Color(0.95, 0.82, 0.62), "jolt": 2.6, "ejecta": 30, "beam": 0.5, "flare": 0.5,
				"extra": "quake_ring", "wave": Vector3(1.0, 1.6, 1.8)}, true)
		"anchor":
			p.merge({"scale": 0.9, "body": Color(0.4, 0.9, 0.78), "mid": Color(0.8, 1.0, 0.95), "fr_out": Color(0.2, 0.6, 1.0),
				"fr_in": Color(0.6, 1.0, 0.9), "bloom": Color(0.4, 0.95, 0.85), "bright": 1.3, "jolt": 1.8, "ejecta": 12,
				"extra": "implode", "hot": Color(0.6, 1.0, 0.9), "wave": Vector3(0.7, 1.4, 1.4)}, true)
		"bolt":
			var c := Color(0.75, 1.0, 0.5) if w.contains("lance") else (Color(1.0, 0.6, 0.25) if w.contains("ablation") else Color(0.45, 1.0, 1.0))
			p.merge({"scale": 0.7, "body": c, "mid": c.lerp(Color(1, 1, 1), 0.7), "fr_out": c.darkened(0.2), "fr_in": Color(1, 1, 1),
				"bloom": c, "bright": 2.4, "flare": 2.4, "beam": 1.8, "jolt": 0.3, "ejecta": 10, "extra": "energy", "hot": c.lightened(0.4), "wave": Vector3(0.0, 1.0, 0.0)}, true)
		"plasma":
			p.merge({"scale": 1.0, "body": Color(1.0, 0.5, 0.3), "mid": Color(1.0, 0.82, 0.62), "fr_out": Color(1.0, 0.2, 0.55),
				"fr_in": Color(1.0, 0.92, 0.4), "bloom": Color(1.0, 0.45, 0.25), "bright": 1.8, "jolt": 0.6, "ejecta": 24,
				"extra": "energy", "hot": Color(1.0, 0.6, 0.25), "wave": Vector3(0.28, 1.3, 0.6)}, true)
		"emp":
			p.merge({"scale": 0.7, "body": Color(0.5, 0.72, 1.0), "mid": Color(0.85, 0.93, 1.0), "fr_out": Color(0.6, 0.4, 1.0),
				"fr_in": Color(0.6, 1.0, 1.0), "bloom": Color(0.45, 0.7, 1.0), "bright": 1.5, "jolt": 0.0, "ejecta": 0,
				"beam": 0.4, "extra": "emp", "wave": Vector3(1.0, 3.0, 0.0)}, true)
		"drill":
			p.merge(fire, true)
			p.merge({"scale": 0.6, "jolt": 2.4, "ejecta": 28, "beam": 0.3, "flare": 0.4, "extra": "quake", "wave": Vector3(3.2, 1.9, 1.8)}, true)
		"spike":
			p.merge({"scale": 0.6, "body": Color(1.0, 0.62, 0.55), "mid": Color(1.0, 0.9, 0.88), "fr_out": Color(1.0, 0.15, 0.2),
				"fr_in": Color(1.0, 0.85, 0.5), "bloom": Color(1.0, 0.4, 0.35), "beam": 2.4, "jolt": 0.7, "extra": "pierce", "wave": Vector3(0.4, 1.6, 0.9)}, true)
	return p


## Impacto na tela. Com `body_id` de um corpo atingido, vira explosão de superfície (esfera de
## explosão, reação do planeta e estilhaços para fora da superfície); sem corpo, ou interceptação,
## é a explosão no ar (bola de fogo). O visual segue o perfil da arma (`projectile_id`).
func add_flash(pos: Vector2, damage: int, kind: String = "impact", body_id: StringName = &"", projectile_id: StringName = &"") -> void:
	if kind == "collision":
		_collision_flash(pos, body_id, projectile_id)
		return
	if kind == "capture":
		# Captura: clarão suave e frio no errante, sem dano.
		var cf := {"age": 0.0, "pos": _vis(pos), "damage": 0, "kind": "intercept", "seed": 1.7, "dur": BOOM_TIME * 1.4,
			"prof": _boom_profile(&"weapon.emp_pulse"), "calm": true}
		_make_air_boom(cf)
		_flashes.append(cf)
		return
	if kind == "collapse":
		_start_collapse()
		return
	if kind == "consumed":
		_start_swallow(body_id)
		return
	if kind == "star" and session.state.star.is_black_hole() and not _bh_pending and _bh_anim < 0.0:
		return  # engolido pelo horizonte, sem explosão
	var prof := _boom_profile(playback_weapons.get(projectile_id, &""))
	var n_cluster: int = prof["cluster"]
	var surf := {}
	if kind != "intercept" and String(body_id) != "":
		surf = _surface_of(body_id)
	var center: Vector2 = surf.get("center", Vector2.INF)
	var base_seed := float(absi(hash(pos)) % 1000) * 0.0137
	for i in n_cluster:
		var p := pos
		var delay := 0.0
		if i > 0:
			# Cacho: explosões menores espalhadas em volta do ponto, em sequência.
			var spread := 34.0 * float(prof["scale"]) * 2.4
			var jit := Vector2(_h(base_seed + float(i) * 3.7) - 0.5, _h(base_seed + float(i) * 5.1) - 0.5) * 2.0 * spread
			p = pos + jit
			if center != Vector2.INF:
				var r_now := (pos - center).length()
				p = center + (p - center).normalized() * r_now   # continua na superfície
			delay = 0.06 * float(i) + 0.05 * _h(base_seed + float(i))
		var f := {"age": -delay, "pos": _vis(p), "damage": damage if i == 0 else 0, "kind": kind,
			"seed": base_seed + float(i) * 1.37, "dur": BOOM_TIME * (0.7 + 0.3 * minf(float(prof["scale"]), 1.6)), "prof": prof}
		if center != Vector2.INF:
			var nrm := p - center
			if i == 0 and kind == "impact":
				_planet_react(body_id, nrm, prof, f)
			f["surface"] = true
			f["normal"] = nrm.normalized() if nrm.length() > 0.001 else Vector2.RIGHT
			f["dust"] = surf["dust"]
			f["dur"] = SURF_TIME * clampf(0.6 + 0.35 * float(prof["scale"]), 0.6, 1.4)
			_make_boom_sphere(f)
		else:
			_make_air_boom(f)
		_flashes.append(f)


## Reação do planeta ao impacto: escava a cratera agora (com destroços), registra o impacto no
## shader (clarão, calor e onda de choque que deforma a superfície) e dá um tranco no planeta.
func _planet_react(body_id: StringName, nrm_uw: Vector2, prof: Dictionary, f: Dictionary) -> void:
	if not _planet_nodes.has(body_id):
		return
	# Golpe final: o núcleo chegou a zero e esta é a última cratera pendente -> explosão planetária.
	var pl := session.state.get_planet(body_id)
	var killing := pl != null and pl.combat.core <= 0 and int(_crater_pending.get(body_id, 0)) == 1 and not _blast_hold.has(body_id)
	if killing:
		_blast_hold[body_id] = true
	_reveal_crater(body_id)
	if killing:
		start_planet_blast(body_id, BLAST_BUILD)
	var nodes: Dictionary = _planet_nodes[body_id]
	var vp: VoxelPlanet = nodes["sphere"]
	var world_n := Vector3(nrm_uw.x, 0.0, nrm_uw.y).normalized()
	var local_n := (vp.global_transform.basis.inverse() * world_n).normalized()
	var strength := clampf(0.45 + 0.5 * float(prof["scale"]), 0.4, 1.6) * clampf(0.8 + 0.2 * float(prof["bright"]), 0.8, 1.4)
	vp.add_impact(local_n, prof["bloom"], strength, prof["wave"], 1.25 if prof["extra"] == "quake" else 0.0)
	f["vp"] = vp
	f["vp_dir"] = local_n
	nodes["shake"] = {"t": 0.0, "dir": world_n, "amp": 0.03 * clampf(float(prof["scale"]), 0.4, 1.9) * float(prof["jolt"])}


## Raio (unidades 3D) da esfera de impacto: vem do dano e da escala da arma.
func _boom_r3(f: Dictionary) -> float:
	var scl: float = (f["prof"] as Dictionary)["scale"]
	var dmg := int(f["damage"])
	if dmg == 0:
		return 0.15 * scl
	return clampf(0.12 + float(dmg) * 0.0032, 0.12, 0.34) * scl


## Curva da esfera: abre rápido, segura pulsando e colapsa.
static func _boom_curve(k: float) -> float:
	var open := 1.0 - pow(1.0 - minf(k / 0.1, 1.0), 3.0)
	var hold := 1.0 + 0.1 * clampf((k - 0.1) / 0.32, 0.0, 1.0) + 0.025 * sin(k * 70.0)
	var collapse := 1.0 - smoothstep(0.42, 0.58, k)
	return open * hold * collapse


## Esfera de explosão 3D no ponto atingido. A parte que fica dentro do planeta some pelo teste de
## profundidade, então de qualquer ângulo ela aparece como uma cúpula saindo da superfície.
func _make_boom_sphere(f: Dictionary) -> void:
	var pf: Dictionary = f["prof"]
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 40
	sm.rings = 20
	mi.mesh = sm
	var mat := ShaderMaterial.new()
	mat.shader = BOOM_SHADER
	for key in ["body", "mid", "core", "fr_out", "fr_in"]:
		mat.set_shader_parameter(key, pf[key])
	mat.set_shader_parameter("core_size", 0.55 + 0.12 * minf(float(pf["bright"]), 2.0))
	mat.set_shader_parameter("seed", float(f["seed"]) * 7.0)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	var root := Node3D.new()
	add_child(root)
	root.add_child(mi)
	f["mesh"] = root
	f["sphere"] = mi
	f["mat"] = mat
	# Brilho, coluna de luz, estilhaços e cratera em brasa, todos em 3D.
	var sd: float = f["seed"]
	var parts := {"halo": _halo_part(root), "halo_wide": _halo_part(root), "halo_white": _halo_part(root),
		"ember": _halo_part(root), "ember_core": _puff_part(root, 2, 12), "beam": [], "ejecta": []}
	for j in 3:
		var b := _puff_part(root, 2, 12)
		(b.material_override as ShaderMaterial).render_priority = 1 + j
		parts["beam"].append(b)
	var n3 := Vector3(f["normal"].x, 0.0, f["normal"].y).normalized()
	var t2 := n3.cross(Vector3.UP).normalized()
	for i in int(pf["ejecta"]):
		var a := (_h(sd + float(i) * 2.7) - 0.5) * 2.6
		var phi := TAU * _h(sd + float(i) * 4.9)
		var dir := (n3 * cos(a) + (t2 * cos(phi) + Vector3.UP * sin(phi)) * sin(a)).normalized()
		parts["ejecta"].append({"node": _puff_part(root, 2, 8), "dir": dir, "spd": 0.6 + 0.9 * _h(sd + float(i) * 8.3),
			"sz": 0.035 + 0.05 * _h(sd + float(i) * 1.9)})
	# Extras por arma em 3D: cascas de tremor, anéis e raios do EMP, implosão gravitacional.
	match String(pf["extra"]):
		"quake", "quake_ring":
			parts["shells"] = [_puff_part(root, 1, 40), _puff_part(root, 1, 40), _puff_part(root, 1, 40)]
		"emp":
			parts["shells"] = [_puff_part(root, 1, 40), _puff_part(root, 1, 40), _puff_part(root, 1, 40), _puff_part(root, 1, 40)]
			var bolts: Array = []
			for i in 6 * 5:
				var b := _puff_part(root, 2, 6)
				(b.material_override as ShaderMaterial).render_priority = 3
				bolts.append(b)
			parts["bolts"] = bolts
		"implode":
			parts["shells"] = [_puff_part(root, 1, 40), _puff_part(root, 1, 40), _puff_part(root, 1, 40)]
			var tori: Array = []
			for i in 3:
				var tmi := MeshInstance3D.new()
				var tm := TorusMesh.new()
				tm.inner_radius = 0.9
				tm.outer_radius = 1.0
				tm.rings = 48
				tm.ring_segments = 8
				tmi.mesh = tm
				var mat2 := ShaderMaterial.new()
				mat2.shader = PUFF_SHADER
				mat2.set_shader_parameter("mode", 2)
				mat2.render_priority = 2
				tmi.material_override = mat2
				tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(tmi)
				tori.append(tmi)
			parts["tori"] = tori
			var core := _puff_part(root, 2, 24)
			(core.material_override as ShaderMaterial).render_priority = 4
			parts["core"] = core
			var core_rim := _puff_part(root, 1, 24)
			(core_rim.material_override as ShaderMaterial).render_priority = 5
			parts["core_rim"] = core_rim
	f["parts"] = parts
	f["n3"] = n3
	_update_boom_sphere(f)


func _update_boom_sphere(f: Dictionary) -> void:
	if not f.has("mesh"):
		return
	if f.has("air"):
		_update_air_boom(f)
		return
	var root: Node3D = f["mesh"]
	var mi: MeshInstance3D = f["sphere"]
	var k := float(f["age"]) / float(f["dur"])
	root.visible = k >= 0.0
	if k < 0.0:
		return
	root.position = w3(f["pos"])
	_update_surface_parts(f, k)
	var r := _boom_r3(f) * 1.1 * _boom_curve(k)
	mi.visible = r > 0.002
	if not mi.visible:
		return
	# Centro um pouco para fora da superfície: só um terço enterrado, para a cúpula não virar um
	# meio disco de corte reto quando vista de cima.
	mi.position = (f["n3"] as Vector3) * r * 0.4
	mi.scale = Vector3.ONE * r
	var mat: ShaderMaterial = f["mat"]
	mat.set_shader_parameter("fringe", 0.25 + 0.75 * (1.0 - smoothstep(0.3, 0.6, k)))
	mat.set_shader_parameter("alpha", 0.96)
	mat.set_shader_parameter("wobble", 0.035 * (1.0 - smoothstep(0.1, 0.5, k)))


## Raio (unidades 3D) da explosão no ar.
func _air_r3(f: Dictionary) -> float:
	if f.has("r3"):
		return float(f["r3"])
	var pscale := float((f.get("prof", {}) as Dictionary).get("scale", 1.0))
	var r := 0.22 if f["kind"] == "intercept" else clampf(0.16 + float(f["damage"]) * 0.005, 0.16, 0.45)
	return r * clampf(pscale, 0.4, 1.8)


func _halo_part(root: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 32
	sm.rings = 16
	mi.mesh = sm
	var mat := ShaderMaterial.new()
	mat.shader = HALO_SHADER
	mat.render_priority = -1  # antes das esferas e bolhas, que ficam por cima do brilho
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	root.add_child(mi)
	return mi


func _set_halo(mi: MeshInstance3D, pos: Vector3, r: float, col: Color, inten: float, falloff: float = 2.0) -> void:
	mi.visible = inten > 0.01 and r > 0.0005
	if not mi.visible:
		return
	mi.position = pos
	mi.basis = Basis.from_scale(Vector3.ONE * r)
	var m: ShaderMaterial = mi.material_override
	m.set_shader_parameter("color", col)
	m.set_shader_parameter("intensity", inten)
	m.set_shader_parameter("falloff", falloff)


## Gota alongada: centro em `pos`, eixo longo na direção `dir`.
func _set_streak(mi: MeshInstance3D, pos: Vector3, dir: Vector3, half_len: float, wd: float, col: Color, a: float) -> void:
	mi.visible = a > 0.01 and wd > 0.0002
	if not mi.visible:
		return
	var up := Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT
	mi.position = pos
	mi.basis = Basis.looking_at(dir, up) * Basis.from_scale(Vector3(wd, wd, maxf(half_len, wd)))
	var m: ShaderMaterial = mi.material_override
	m.set_shader_parameter("color", col)
	m.set_shader_parameter("alpha", a)


## Partes 3D do impacto em superfície (posições relativas ao ponto atingido).
func _update_surface_parts(f: Dictionary, k: float) -> void:
	var pf: Dictionary = f["prof"]
	var parts: Dictionary = f["parts"]
	var R := _boom_r3(f)
	var n3: Vector3 = f["n3"]
	var bright: float = pf["bright"]
	var bloom: Color = pf["bloom"]
	var extra: String = pf["extra"]
	var open := 1.0 - pow(1.0 - minf(k / 0.1, 1.0), 3.0)
	# Brilho em volta do ponto (o planeta tapa a parte de trás).
	_set_halo(parts["halo"], Vector3.ZERO, R * (2.0 + 0.6 * k) * (0.8 + 0.25 * bright), bloom, 0.9 * bright * pow(1.0 - k, 2.0), 1.6)
	if extra == "energy":
		_set_halo(parts["halo_wide"], Vector3.ZERO, R * 3.6, bloom, 0.6 * bright * pow(1.0 - k, 1.5), 1.3)
		_set_halo(parts["halo_white"], Vector3.ZERO, R * 2.2, Color(1, 1, 1), 0.9 * bright * pow(1.0 - minf(k / 0.5, 1.0), 2.0), 2.2)
	else:
		(parts["halo_wide"] as Node3D).visible = false
		(parts["halo_white"] as Node3D).visible = false
	# Coluna de luz saindo da superfície, em três camadas (a mais clara por dentro).
	var beam: float = pf["beam"]
	var kb := k / 0.4
	for j in 3:
		var b: MeshInstance3D = parts["beam"][j]
		if kb >= 1.0 or beam <= 0.0:
			b.visible = false
			continue
		var ln := R * (1.1 + 2.4 * open) * beam * (1.0 - 0.15 * float(j))
		var wd := R * 0.17 * (1.0 - kb) * (0.6 + 0.4 * minf(beam, 1.5)) * (1.0 - 0.3 * float(j))
		var cj: Color = [bloom.lerp(Color(1, 1, 1), 0.2), bloom.lerp(Color(1, 1, 1), 0.65), Color(1, 1, 1)][j]
		var aj: float = [0.35, 0.7, 0.95][j] * (1.0 - kb)
		_set_streak(b, n3 * ln * 0.5, n3, ln * 0.5, wd, cj, aj)
	# Estilhaços e respingos: gotas que saem em leque em volta da normal, em todas as direções
	# do hemisfério, e caem de volta de leve.
	var ke := k / 0.85
	var ee := 1.0 - pow(1.0 - minf(ke, 1.0), 2.4)
	var ae := 1.0 - smoothstep(0.6, 1.0, ke)
	var hotc: Color = pf["hot"]
	var dust: Color = f["dust"]
	for e in parts["ejecta"]:
		var mi: MeshInstance3D = e["node"]
		if ke >= 1.0:
			mi.visible = false
			continue
		var spd: float = e["spd"]
		var dir: Vector3 = e["dir"]
		var d := R * (0.5 + 3.2 * spd * ee)
		var head := dir * d - n3 * R * 0.9 * ke * ke
		var ln := R * (0.25 + 0.6 * spd) * (1.0 - 0.6 * ke)
		var sz := R * float(e["sz"]) * (1.0 - 0.4 * ke)
		var hot := clampf(1.0 - ke * (3.0 if extra != "energy" else 1.6), 0.0, 1.0)
		var cc := dust.darkened(0.25).lerp(hotc, hot)
		_set_streak(mi, head - dir * ln * 0.5, dir, ln * 0.5, sz, cc, ae)
	match extra:
		"quake", "quake_ring":
			_update_quake3d(parts, R * (1.6 if extra == "quake" else 1.0), k)
		"emp":
			_update_emp3d(parts, R, k, float(f["seed"]), n3)
		"implode":
			_update_implode3d(parts, R, k, float(f["seed"]), n3)
	# Cratera em brasa depois do colapso.
	var ember := Color(1.0, 0.5, 0.15) if extra != "implode" and extra != "emp" else bloom
	if k > 0.45:
		var kc := (k - 0.45) / 0.55
		_set_halo(parts["ember"], Vector3.ZERO, R * 0.9, ember, 1.3 * (1.0 - kc), 1.8)
		_set_part(parts["ember_core"], Vector3.ZERO, R * 0.22 * (1.0 - 0.5 * kc), ember.lightened(0.5), 1.0 - kc)
	else:
		(parts["ember"] as Node3D).visible = false
		(parts["ember_core"] as Node3D).visible = false


func _puff_part(root: Node3D, mode: int, segs: int = 20) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = segs
	sm.rings = segs / 2
	mi.mesh = sm
	var mat := ShaderMaterial.new()
	mat.shader = PUFF_SHADER
	mat.set_shader_parameter("mode", mode)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


## Explosão no ar em 3D: bolhas de fogo espalhadas em volume em volta do centro, casca da onda de
## choque, clarão, faíscas e brasas voando em todas as direções (inclusive para cima e para baixo).
func _make_air_boom(f: Dictionary) -> void:
	var root := Node3D.new()
	root.visible = false
	add_child(root)
	var sd: float = f["seed"]
	var dmg := int(f["damage"])
	var n := 6 if f["kind"] == "intercept" else 7 + mini(dmg / 10, 6)
	var puffs: Array = []
	for i in n:
		var u := _h(sd + float(i) * 3.1)
		var ang := sd * 2.0 + TAU * float(i) / float(n) + 0.6 * _h(sd + float(i))
		var el := (_h(sd + float(i) * 4.3) - 0.5) * 1.6
		var dir := Vector3(cos(ang) * cos(el), sin(el), sin(ang) * cos(el)).normalized()
		puffs.append({"node": _puff_part(root, 0), "dir": dir, "q": 0.12 + 0.62 * u, "rs": 0.34 + 0.26 * _h(sd + float(i) * 7.7)})
	var sparks: Array = []
	for i in 14:
		var ang := sd * 4.0 + TAU * (float(i) + 0.5 * _h(sd + float(i))) / 14.0
		var el := (_h(sd + float(i) * 6.1) - 0.5) * 1.8
		var dir := Vector3(cos(ang) * cos(el), sin(el), sin(ang) * cos(el)).normalized()
		sparks.append({"node": _puff_part(root, 2, 8), "dir": dir, "spd": 0.6 + 0.8 * _h(sd + float(i) * 5.3)})
	var embers: Array = []
	for i in 10:
		var ang := sd * 6.0 + TAU * _h(sd + float(i) * 9.1)
		var el := (_h(sd + float(i) * 1.3) - 0.5) * 1.4
		var dir := Vector3(cos(ang) * cos(el), sin(el), sin(ang) * cos(el)).normalized()
		embers.append({"node": _puff_part(root, 2, 8), "dir": dir, "d": 0.6 + 1.2 * _h(sd + float(i) * 2.9)})
	var shell := _puff_part(root, 1, 40)
	var flash := _puff_part(root, 2, 24)
	(flash.material_override as ShaderMaterial).render_priority = 2
	f["mesh"] = root
	f["air"] = {"puffs": puffs, "sparks": sparks, "embers": embers, "shell": shell, "flash": flash,
		"halo": _halo_part(root), "halo_flash": _halo_part(root)}
	_update_air_boom(f)


func _set_part(mi: MeshInstance3D, pos: Vector3, r: float, col: Color, a: float) -> void:
	mi.visible = a > 0.01 and r > 0.0005
	if not mi.visible:
		return
	mi.position = pos
	mi.basis = Basis.from_scale(Vector3.ONE * r)
	var m: ShaderMaterial = mi.material_override
	m.set_shader_parameter("color", col)
	m.set_shader_parameter("alpha", a)


func _update_air_boom(f: Dictionary) -> void:
	var root: Node3D = f["mesh"]
	var k := float(f["age"]) / float(f.get("dur", BOOM_TIME))
	root.visible = k >= 0.0
	if k < 0.0:
		return
	root.position = w3(f["pos"])
	var air: Dictionary = f["air"]
	var R := _air_r3(f)
	# As bolhas encolhem ao esfriar (em vez de ficarem translúcidas) e só somem no fim.
	var fade := 1.0 - smoothstep(0.82, 0.96, k)
	var e := 1.0 - pow(1.0 - minf(k / 0.28, 1.0), 3.0)
	var grow := e + 0.4 * maxf(k - 0.28, 0.0)
	# Bolas de fogo planetárias ("calm"): encolhem e se dissolvem cedo e não chegam ao vermelho
	# escuro, para não virarem balões grandes e opacos sobre os destroços.
	var calm := bool(f.get("calm", false))
	for p in air["puffs"]:
		var q: float = p["q"]
		var shrink := smoothstep(0.25, 0.7, k + 0.15 * q) if calm else smoothstep(0.45, 0.95, k + 0.15 * q)
		var pr: float = R * float(p["rs"]) * (0.3 + 0.8 * e) * (1.0 - (0.95 if calm else 0.8) * shrink)
		var heat_t := k * 1.35 + 0.3 * q - 0.08
		var pa := fade
		if calm:
			heat_t = minf(heat_t, 0.5)
			pa *= 1.0 - 0.7 * smoothstep(0.2, 0.6, k)
		_set_part(p["node"], (p["dir"] as Vector3) * R * q * (0.45 + grow), pr, _fire(heat_t, false), pa)
	# Brilho em volta e clarão inicial.
	_set_halo(air["halo"], Vector3.ZERO, R * (1.8 + 0.6 * k), _fire(0.35, false), 1.0 * (1.0 - k), 1.6)
	_set_halo(air["halo_flash"], Vector3.ZERO, R * (1.0 + 0.8 * minf(k / 0.2, 1.0)), Color(1, 1, 0.9), 1.6 * maxf(1.0 - k / 0.2, 0.0), 1.8)
	# Onda de choque: casca esférica que se expande.
	var kr := k / 0.4
	_set_part(air["shell"], Vector3.ZERO, R * (0.8 + 2.2 * (1.0 - pow(1.0 - minf(kr, 1.0), 2.0))), Color(1, 0.97, 0.88), 0.85 * (1.0 - kr))
	# Clarão inicial, por cima das bolhas.
	var kf := k / 0.2
	_set_part(air["flash"], Vector3.ZERO, R * 0.55 * (1.0 - minf(kf, 1.0) * 0.6), Color(1, 1, 1), 1.0 - kf)
	# Faíscas: gotas alongadas na direção do voo.
	var ks := k / 0.6
	for s in air["sparks"]:
		var mi: MeshInstance3D = s["node"]
		var spd: float = s["spd"]
		var dir: Vector3 = s["dir"]
		var a := 1.0 - ks
		mi.visible = a > 0.01
		if not mi.visible:
			continue
		var d := R * (0.4 + 2.4 * spd * (1.0 - pow(1.0 - ks, 2.0)))
		var ln := R * (0.06 + 0.45 * spd * (1.0 - ks))
		var wd := R * 0.03 * (1.0 + 1.5 * (1.0 - ks))
		var up := Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT
		mi.position = dir * (d - ln * 0.5)
		mi.basis = Basis.looking_at(dir, up) * Basis.from_scale(Vector3(wd, wd, ln * 0.5 + wd))
		var m: ShaderMaterial = mi.material_override
		m.set_shader_parameter("color", _fire(0.15 + 0.5 * ks, false))
		m.set_shader_parameter("alpha", a)
	# Brasas que flutuam depois.
	var kb := (k - 0.25) / 0.75
	for b in air["embers"]:
		var a2 := (1.0 - kb) * 0.9 if k > 0.25 else 0.0
		_set_part(b["node"], (b["dir"] as Vector3) * R * (float(b["d"]) + 0.5 * maxf(kb, 0.0)), R * 0.03 * (1.0 + (1.0 - kb)), _fire(0.45 + 0.3 * kb, false), a2)


## Apaga todas as explosões em andamento (e as reações nos planetas).
func clear_flashes() -> void:
	for f in _flashes:
		if f.has("mesh") and is_instance_valid(f["mesh"]):
			(f["mesh"] as Node).queue_free()
	_flashes.clear()
	for id in _planet_nodes:
		var vp: VoxelPlanet = (_planet_nodes[id] as Dictionary)["sphere"]
		vp.clear_impacts()


func _surface_of(body_id: StringName) -> Dictionary:
	var st := session.state
	var pl := st.get_planet(body_id)
	if pl != null and _body_dom.has(body_id):
		var look := VoxelPlanet.palette(session.catalog.planet(pl.definition_id), hash("%s:%d" % [pl.entity_id, st.root_seed]))
		return {"center": _body_dom[body_id], "dust": (look["land_b"] as Color).lerp(Color(0.7, 0.66, 0.66), 0.18)}
	var mb := st.get_minor_body(body_id)
	if mb != null and _body_dom.has(body_id):
		return {"center": _body_dom[body_id], "dust": session.catalog.minor_body(mb.definition_id).base_color.lerp(Color(0.7, 0.66, 0.66), 0.3)}
	if body_id == st.star.entity_id:
		return {"center": st.star.position_uw, "dust": Color(1.0, 0.75, 0.35)}
	return {}


# ---------------------------------------------------------------- Quadro

func _process(delta: float) -> void:
	_time += delta
	if session == null:
		return
	_update_sky_bake()
	_update_solar_fury()
	_update_black_hole(delta)
	_update_debris(delta)
	_update_rift(delta)
	if not _cam_glide.is_empty():
		_cam_glide["k"] = minf(1.0, float(_cam_glide["k"]) + delta / 0.9)
		var e := ease(float(_cam_glide["k"]), -2.0)
		_target = (_cam_glide["from_t"] as Vector3).lerp(_cam_glide["to_t"], e)
		_dist = lerpf(float(_cam_glide["from_d"]), float(_cam_glide["to_d"]), e)
		_update_camera()
		if float(_cam_glide["k"]) >= 1.0:
			_cam_glide = {}
	# Planetas
	for p in session.state.planets:
		var nodes: Dictionary = _planet_nodes.get(p.entity_id, {})
		if nodes.is_empty():
			continue
		var root: Node3D = nodes["root"]
		root.position = w3(_body_pos.get(p.entity_id, Vector2.ZERO))
		# Engolido pelo buraco negro: encolhe no horizonte e some.
		var swk := _swallow_scale(p.entity_id)
		# Ainda não nasceu neste quadro da animação, ou saiu da região: oculto.
		var gone := not _body_pos.has(p.entity_id) or String(IncursionRules.entry_for_planet(session.state, p.entity_id).get("status", "")) == IncursionRules.STATUS_LOST
		root.visible = swk > 0.0 and not gone
		if swk < 1.0 or gone:
			root.scale = Vector3.ONE * maxf(swk, 0.001)
			continue
		if _emerging.has(p.entity_id):
			var em := minf(1.0, float(_emerging[p.entity_id]) + delta / 2.6)
			_emerging[p.entity_id] = em
			root.scale = Vector3.ONE * maxf(0.01, ease(em, 0.4))
			if em >= 1.0:
				_emerging.erase(p.entity_id)
		elif root.scale != Vector3.ONE and not nodes.has("blast"):
			root.scale = Vector3.ONE
		# Tranco do impacto: o planeta recua na direção do golpe e volta oscilando.
		var sphere_n: Node3D = nodes["sphere"]
		if nodes.has("shake"):
			var sh: Dictionary = nodes["shake"]
			sh["t"] = float(sh["t"]) + delta
			var t := float(sh["t"])
			if t > 0.8:
				nodes.erase("shake")
				sphere_n.position = Vector3.ZERO
			else:
				var off := -float(sh["amp"]) * exp(-t * 7.0) * cos(t * 38.0)
				sphere_n.position = (sh["dir"] as Vector3) * off
		(sphere_n as VoxelPlanet).tick_impacts(delta)
		if nodes.has("frags"):
			_update_frags(nodes, delta)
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
	_update_blasts(delta)
	# Corpos menores
	for id in _minor_nodes:
		var mn: MeshInstance3D = _minor_nodes[id]
		mn.position = w3(draw_pos(id))
		mn.rotation.y = _time * 0.3
		var mk := _swallow_scale(id)
		mn.visible = mk > 0.0
		mn.scale = Vector3.ONE * maxf(mk, 0.001)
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
		var sp := _vis(ship.position_at(int(_view_tick)))
		sn.position = w3(sp, 0.06)
		var heading := ship.end_uw - ship.start_uw
		sn.rotation = Vector3(-PI * 0.5, -heading.angle() - PI * 0.5, 0.0)
	for id in _ship_nodes.keys():
		if not live_ships.has(id):
			(_ship_nodes[id] as Node).queue_free()
			_ship_nodes.erase(id)
	# Projéteis 3D, apontados na direção do voo.
	for id in _proj_nodes.keys():
		if not _proj_pos.has(id):
			(_proj_nodes[id] as Node).queue_free()
			_proj_nodes.erase(id)
	for id in _proj_pos:
		var node: Node3D = _proj_nodes.get(id)
		var wid: StringName = playback_weapons.get(id, &"")
		if node == null:
			node = _make_projectile(wid)
			add_child(node)
			_proj_nodes[id] = node
		var head := _vis(_proj_pos[id])
		node.position = w3(head, 0.06)
		var trail: PackedVector2Array = _trails.get(id, PackedVector2Array())
		if trail.size() >= 2:
			var back := _vis(trail[maxi(trail.size() - 3, 0)])
			var d := head - back
			if d.length() > 0.01:
				node.rotation.y = -atan2(d.y, d.x)
		_animate_projectile(node, String(wid))
	# Impactos (desenhados no overlay)
	var alive: Array[Dictionary] = []
	for f in _flashes:
		if not f.get("frozen", false):  # "frozen": só nas capturas de teste
			f["age"] = float(f["age"]) + delta
		if f.has("vp") and is_instance_valid(f["vp"]):
			(f["vp"] as VoxelPlanet).link_impact_age(f["vp_dir"], float(f["age"]))
		if float(f["age"]) < float(f.get("dur", BOOM_TIME)):
			alive.append(f)
			_update_boom_sphere(f)
		elif f.has("mesh"):
			(f["mesh"] as Node).queue_free()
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
	any = _draw_incursion_route() or any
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
			route.append(w3(_vis(from.lerp(ship.end_uw, float(k) / 12.0)), 0.015))
		_ribbon(_dyn_mesh, route, 0.02, Color(oc.r, oc.g, oc.b, 0.7), Color(oc.r, oc.g, oc.b, 0.25), true)
		any = true
	# Rastros: tubo 3D na cor da arma com miolo claro, afinando para trás.
	for id in _trails:
		var trail: PackedVector2Array = _trails[id]
		if trail.size() < 2:
			continue
		var wid: StringName = playback_weapons.get(id, &"")
		var pts := PackedVector3Array()
		for v in trail:
			pts.append(w3(_vis(v), 0.0))
		var col: Color = WEAPON_COLORS.get(wid, Color(1, 0.85, 0.5))
		var w := float(WEAPON_SIZES.get(wid, 0.05)) * 1.8
		if _is_missile(wid):
			# Jato do motor (sem fumaça no vácuo): laranja quente com miolo amarelo, curto.
			var n_keep := mini(pts.size(), 14)
			pts = pts.slice(pts.size() - n_keep)
			col = Color(1.0, 0.55, 0.18)
			w *= 0.9
		_tube_taper(_dyn_mesh, pts, w, Color(col.r, col.g, col.b, 0.0), Color(col.r, col.g, col.b, 0.55))
		_tube_taper(_dyn_mesh, pts, w * 0.35, Color(1, 1, 1, 0.0), Color(1, 0.97, 0.75, 0.9))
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
		var mc3 := w3(_vis(mp))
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
			var back := camera.unproject_position(w3(_vis(sim.extra_position(i, int(_view_tick) - 240))))
			_overlay.draw_line(msp, back, Color(0.75, 0.9, 1.0, 0.35), 6.0, true)
			_overlay.draw_circle(msp, 7.0, Color(0.9, 0.97, 1.0, 0.95), true, -1.0, true)
		else:
			for k in 3:
				var rr := 10.0 + 9.0 * float(k) + 4.0 * sin(_time * 2.0 + float(k))
				_overlay.draw_arc(msp, rr, _time * (1.5 + k), _time * (1.5 + k) + PI * 1.4, 24, Color(0.75, 0.45, 1.0, 0.75 - 0.2 * k), 2.5, true)
			_overlay.draw_circle(msp, 5.0, Color(0.85, 0.6, 1.0, 0.95), true, -1.0, true)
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
			_overlay.draw_circle(bsp + Vector2.from_angle(ang) * 16.0, 3.0, mcol, true, -1.0, true)
	# Sem textos sobre o sistema: cada planeta ganha um anel na cor do participante (a do painel)
	# (sem barras nem números). Núcleo, escudo, nomes e detalhes ficam nas abas da HUD.
	for p in session.state.planets:
		var pos: Vector2 = _body_pos.get(p.entity_id, Vector2.ZERO)
		var c3 := w3(pos)
		if camera.is_position_behind(c3):
			continue
		var sp := camera.unproject_position(c3)
		var rad_px := maxf(MARKER_MIN_PX, camera.unproject_position(c3 + Vector3(p.radius_uw * PLANET_VIS_SCALE * S, 0, 0)).distance_to(sp) + 6.0)
		# Planeta explodindo ou já em pedaços: sem anel por cima dos destroços.
		var pn: Dictionary = _planet_nodes.get(p.entity_id, {})
		if pn.has("frags") or pn.has("blast") or (p.combat.core <= 0 and not _shatter_pending.has(p.entity_id) and int(_crater_pending.get(p.entity_id, 0)) == 0):
			continue
		if not _body_pos.has(p.entity_id):
			continue
		if p.is_neutral():
			var rogue := IncursionRules.is_rogue_planet(session.state, p.entity_id)
			_overlay.draw_arc(sp, rad_px, 0.0, TAU, 40, Color(0.85, 0.5, 1.0, 0.7) if rogue else Color(0.7, 0.72, 0.8, 0.45), 2.0 if rogue else 1.5, true)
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
	_draw_fx()


# ---------------------------------------------------------------- Efeitos
# Projéteis são modelos 3D pequenos (uma silhueta por família de arma), com luz em bandas, sem
# contorno e com halo 3D de brilho. Rastros são tubos 3D no mesh dinâmico. Explosões são 3D
# (esferas, halos, faíscas e estilhaços); no overlay 2D ficam só o risco de lente e os
# extras desenhados por arma.

const PROJ_SHADER := preload("res://shaders/projectile_toon.gdshader")
const BOOM_SHADER := preload("res://shaders/boom_sphere.gdshader")
const PUFF_SHADER := preload("res://shaders/fire_puff.gdshader")
const HALO_SHADER := preload("res://shaders/glow_halo.gdshader")
const HALO_DEPTH_SHADER := preload("res://shaders/glow_halo_depth.gdshader")


func _px_per_unit() -> float:
	var vp := get_viewport().get_visible_rect().size
	return (vp.y * 0.5) / (_dist * tan(deg_to_rad(camera.fov) * 0.5))


func _is_missile(wid: StringName) -> bool:
	var k := _proj_kind(String(wid))
	return k == "missile" or k == "swarm" or k == "torpedo"


func _proj_kind(w: String) -> String:
	if w.contains("railgun"):
		return "rail"
	if w.contains("antimatter"):
		return "antimatter"
	if w.contains("kinetic_ram"):
		return "ram"
	if w.contains("tug_anchor"):
		return "anchor"
	if w.contains("standoff") or w.contains("thermobaric") or w.contains("cruise"):
		return "missile"
	if w.contains("laser") or w.contains("lance"):
		return "bolt"
	if w.contains("plasma"):
		return "plasma"
	if w.contains("emp"):
		return "emp"
	if w.contains("seismic"):
		return "drill"
	if w.contains("core_piercer"):
		return "spike"
	if w.contains("torpedo"):
		return "torpedo"
	if w.contains("swarm"):
		return "swarm"
	if w.contains("missile") or w.contains("rocket"):
		return "missile"
	if w.contains("mortar"):
		return "mortar"
	if w.contains("fragmentation"):
		return "frag"
	return "shell"


## Peça do modelo: malha + material toon. `axis_x`: gira a malha (eixo Y) para o eixo X (frente).
func _ppart(root: Node3D, mesh: Mesh, col: Color, glow: float, x: float, axis_x: int = 1, pname: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := ShaderMaterial.new()
	m.shader = PROJ_SHADER
	m.set_shader_parameter("color", col)
	m.set_shader_parameter("glow", glow)
	mi.material_override = m
	mi.position = Vector3(x, 0, 0)
	if axis_x == 1:
		mi.rotation.z = -PI * 0.5   # +Y da malha aponta para +X (frente)
	elif axis_x == -1:
		mi.rotation.z = PI * 0.5    # +Y da malha aponta para trás
	if pname != "":
		mi.name = pname
	root.add_child(mi)
	return mi


func _cyl(r_bottom: float, r_top: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = r_bottom
	c.top_radius = r_top
	c.height = h
	c.radial_segments = 16
	c.rings = 1
	return c


func _sph(r: float, stretch: float = 1.0) -> SphereMesh:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0 * stretch
	sm.radial_segments = 16
	sm.rings = 8
	return sm


func _make_projectile(wid: StringName) -> Node3D:
	var col: Color = WEAPON_COLORS.get(wid, Color(1, 0.95, 0.75))
	var u := float(WEAPON_SIZES.get(wid, 0.05)) * 2.2
	var root := Node3D.new()
	var kind := _proj_kind(String(wid))
	var metal := Color(0.86, 0.88, 0.93)
	match kind:
		"shell", "frag", "mortar":
			var fat := 1.3 if kind == "mortar" else 1.0
			var long := 0.7 if kind == "mortar" else 1.0
			_ppart(root, _cyl(0.42 * u * fat, 0.42 * u * fat, 1.3 * u * long), col.darkened(0.08), 0.0, 0.0)
			_ppart(root, _cyl(0.42 * u * fat, 0.0, 0.95 * u * long), col.lightened(0.3), 0.0, 1.1 * u * long)
			_ppart(root, _cyl(0.46 * u * fat, 0.46 * u * fat, 0.22 * u), col.darkened(0.35), 0.0, -0.62 * u * long)
			if kind == "frag":
				_ppart(root, _cyl(0.45 * u, 0.45 * u, 0.16 * u), Color(1.0, 0.85, 0.3), 1.0, 0.25 * u)
			_ppart(root, _sph(0.26 * u), Color(1.0, 0.7, 0.3), 1.0, -0.8 * u, 0, "flame")
		"missile", "swarm":
			var k := 0.7 if kind == "swarm" else 1.0
			var v := u * k
			_ppart(root, _cyl(0.3 * v, 0.3 * v, 2.2 * v), metal, 0.0, 0.0)
			_ppart(root, _cyl(0.3 * v, 0.0, 0.85 * v), col, 0.0, 1.52 * v)
			_ppart(root, _cyl(0.31 * v, 0.31 * v, 0.3 * v), col, 0.0, 0.55 * v)
			var fin := BoxMesh.new()
			fin.size = Vector3(0.65 * v, 0.05 * v, 1.35 * v)
			_ppart(root, fin, col.darkened(0.2), 0.0, -0.85 * v, 0)
			var flame := Node3D.new()
			flame.name = "flame"
			flame.position = Vector3(-1.1 * v, 0, 0)
			root.add_child(flame)
			_ppart(flame, _cyl(0.27 * v, 0.0, 1.2 * v), Color(1.0, 0.55, 0.12), 1.0, -0.6 * v, -1)
			_ppart(flame, _cyl(0.15 * v, 0.0, 0.75 * v), Color(1.0, 0.95, 0.55), 1.0, -0.38 * v, -1)
		"torpedo":
			_ppart(root, _cyl(0.5 * u, 0.5 * u, 1.9 * u), col.darkened(0.15), 0.0, 0.0)
			_ppart(root, _sph(0.5 * u), col.lightened(0.2), 0.0, 0.95 * u, 0)
			var ring := TorusMesh.new()
			ring.inner_radius = 0.5 * u
			ring.outer_radius = 0.66 * u
			_ppart(root, ring, col.lightened(0.4), 1.0, 0.2 * u, 1, "pulse")
			var fin := BoxMesh.new()
			fin.size = Vector3(0.7 * u, 0.06 * u, 1.7 * u)
			_ppart(root, fin, col.darkened(0.35), 0.0, -0.85 * u, 0)
			_ppart(root, _sph(0.32 * u), col.lightened(0.5), 1.0, -1.0 * u, 0, "flame")
		"bolt":
			var cap := CapsuleMesh.new()
			cap.radius = 0.24 * u
			cap.height = 3.4 * u
			_ppart(root, cap, col, 1.0, 0.0)
			var core := CapsuleMesh.new()
			core.radius = 0.11 * u
			core.height = 3.0 * u
			_ppart(root, core, Color(1, 1, 1), 1.0, 0.05 * u)
		"plasma":
			_ppart(root, _sph(0.62 * u), col, 1.0, 0.0, 0, "pulse")
			_ppart(root, _cyl(0.55 * u, 0.0, 1.6 * u), col.darkened(0.1), 1.0, -0.8 * u, -1)
			_ppart(root, _sph(0.32 * u), Color(1, 0.95, 0.75), 1.0, 0.1 * u, 0)
		"emp":
			var ring := TorusMesh.new()
			ring.inner_radius = 0.5 * u
			ring.outer_radius = 0.78 * u
			_ppart(root, ring, col, 1.0, 0.0, 0, "pulse")
			_ppart(root, _sph(0.32 * u), Color(0.9, 0.97, 1.0), 1.0, 0.0, 0)
		"drill":
			var spin := Node3D.new()
			spin.name = "spin"
			root.add_child(spin)
			_ppart(spin, _cyl(0.46 * u, 0.0, 1.4 * u), metal, 0.0, 0.95 * u)
			_ppart(spin, _cyl(0.46 * u, 0.46 * u, 1.0 * u), col, 0.0, -0.25 * u)
			_ppart(spin, _cyl(0.48 * u, 0.48 * u, 0.15 * u), col.darkened(0.4), 0.0, 0.25 * u)
			_ppart(root, _sph(0.3 * u), Color(1.0, 0.7, 0.3), 1.0, -0.85 * u, 0, "flame")
		"rail":
			# Dardo fino de metal com anéis de aceleração acesos.
			_ppart(root, _cyl(0.16 * u, 0.0, 1.2 * u), Color(0.95, 0.97, 1.0), 0.0, 1.5 * u)
			_ppart(root, _cyl(0.16 * u, 0.16 * u, 2.2 * u), metal, 0.0, 0.0)
			for i in 3:
				var rr := TorusMesh.new()
				rr.inner_radius = 0.17 * u
				rr.outer_radius = 0.3 * u
				_ppart(root, rr, col, 1.0, (-0.8 + 0.7 * float(i)) * u, 1)
		"antimatter":
			_ppart(root, _sph(0.7 * u), col, 1.0, 0.0, 0, "pulse")
			_ppart(root, _sph(0.36 * u), Color(1, 1, 1), 1.0, 0.0, 0)
			var cage := TorusMesh.new()
			cage.inner_radius = 0.78 * u
			cage.outer_radius = 0.92 * u
			_ppart(root, cage, Color(0.3, 0.1, 0.5), 0.0, 0.0, 0, "spin")
		"ram":
			# Bloco maciço, chanfrado na frente.
			var blk := BoxMesh.new()
			blk.size = Vector3(1.6 * u, 0.9 * u, 0.9 * u)
			_ppart(root, blk, col, 0.0, 0.0, 0)
			_ppart(root, _cyl(0.5 * u, 0.2 * u, 0.6 * u), col.lightened(0.25), 0.0, 1.0 * u)
			var band := BoxMesh.new()
			band.size = Vector3(0.18 * u, 1.0 * u, 1.0 * u)
			_ppart(root, band, Color(1.0, 0.75, 0.25), 0.4, -0.4 * u, 0)
		"anchor":
			var spin := Node3D.new()
			spin.name = "spin"
			root.add_child(spin)
			_ppart(spin, _cyl(0.4 * u, 0.0, 1.1 * u), metal, 0.0, 0.9 * u)
			for a in [0.0, 120.0, 240.0]:
				var hook := _cyl(0.07 * u, 0.07 * u, 0.9 * u)
				var mi := _ppart(spin, hook, col, 0.8, 0.0)
				mi.rotation = Vector3(deg_to_rad(a), 0.0, deg_to_rad(60.0))
				mi.position += Vector3(0.0, cos(deg_to_rad(a)), sin(deg_to_rad(a))) * 0.3 * u
			var ring := TorusMesh.new()
			ring.inner_radius = 0.35 * u
			ring.outer_radius = 0.5 * u
			_ppart(root, ring, col, 1.0, -0.3 * u, 1, "pulse")
		"spike":
			_ppart(root, _cyl(0.3 * u, 0.0, 2.6 * u), Color(0.97, 0.98, 1.0), 0.0, 1.3 * u)
			_ppart(root, _cyl(0.3 * u, 0.3 * u, 0.8 * u), col.darkened(0.3), 0.0, -0.4 * u)
			_ppart(root, _sph(0.26 * u), Color(0.8, 0.95, 1.0), 1.0, -0.85 * u, 0, "flame")
	# Projéteis de energia ganham um halo 3D de brilho (os de metal não brilham).
	if kind in ["bolt", "plasma", "emp", "torpedo", "antimatter", "anchor", "rail"]:
		var halo := _halo_part(root)
		halo.name = "halo"
		(halo.material_override as ShaderMaterial).shader = HALO_DEPTH_SHADER
		_set_halo(halo, Vector3.ZERO, u * 1.9, col.lerp(Color(1, 1, 1), 0.15), 0.6, 2.4)
	return root


func _animate_projectile(node: Node3D, wid: String) -> void:
	var ph := float(node.get_instance_id() % 97)
	var flame := node.get_node_or_null("flame") as Node3D
	if flame != null:
		var f := 0.8 + 0.3 * sin(_time * 38.0 + ph) + 0.1 * sin(_time * 71.0)
		flame.scale = Vector3(f, 1.0, 1.0) if flame.get_child_count() > 0 else Vector3.ONE * f
	var pulse := node.get_node_or_null("pulse") as Node3D
	if pulse != null:
		pulse.scale = Vector3.ONE * (1.0 + 0.15 * sin(_time * 14.0 + ph))
	var spin := node.get_node_or_null("spin") as Node3D
	if spin != null:
		spin.rotation.x = _time * 12.0


func _draw_fx() -> void:
	var ppu := _px_per_unit()
	for f in _flashes:
		_draw_boom(f, ppu)


## Brilho difuso: discos concêntricos de alfa baixo (degradê radial).
func _glow(c: Vector2, r: float, col: Color, a: float) -> void:
	for j in 6:
		var f := 1.0 - float(j) / 6.0
		_overlay.draw_circle(c, r * f, Color(col.r, col.g, col.b, a * 0.22), true, -1.0, true)


static func _h(x: float) -> float:
	return fposmod(sin(x * 12.9898) * 43758.5453, 1.0)


## Rampa de cor do fogo: branco → amarelo → laranja → vermelho → brasa (no vácuo não há fumaça).
func _fire(t: float, intercept: bool) -> Color:
	var ramp: Array = [Color(1, 1, 0.92), Color(1.0, 0.86, 0.3), Color(1.0, 0.52, 0.14), Color(0.9, 0.24, 0.16), Color(0.55, 0.08, 0.14)]
	if intercept:
		ramp = [Color(1, 1, 1), Color(0.7, 0.97, 1.0), Color(0.3, 0.75, 1.0), Color(0.25, 0.42, 0.95), Color(0.4, 0.45, 0.68)]
	var x := clampf(t, 0.0, 1.0) * 4.0
	var i := mini(int(x), 3)
	return (ramp[i] as Color).lerp(ramp[i + 1], x - float(i))


## A explosão no ar é toda 3D (_make_air_boom); no overlay só entram extras do impacto em superfície.
func _draw_boom(f: Dictionary, ppu: float) -> void:
	if f.get("surface", false):
		_draw_surface_boom(f, ppu)


## Impacto em superfície (estilo anime), conforme o perfil da arma: esfera de explosão com franja
## cromática e brilho, coluna de luz saindo da superfície, onda
## de choque, estilhaços em leque para fora e cratera em brasa. Extras por arma: implosão
## gravitacional, anéis e raios do EMP, rachaduras sísmicas, perfuração até o núcleo, energia.
func _draw_surface_boom(f: Dictionary, ppu: float) -> void:
	var p3 := w3(f["pos"])
	if camera.is_position_behind(p3):
		return
	var pf: Dictionary = f["prof"]
	var c := camera.unproject_position(p3)
	var k := float(f["age"]) / float(f["dur"])
	if k < 0.0:
		return
	var sd: float = f["seed"]
	var nuw: Vector2 = f["normal"]
	var n := (camera.unproject_position(w3(f["pos"] + nuw * 10.0)) - c).normalized()
	var extra: String = pf["extra"]
	var R := ppu * _boom_r3(f)
	# Esfera, brilho, coluna de luz, estilhaços e brasa são 3D (_make_boom_sphere). Aqui ficam os
	# extras por arma e o risco de lente (sem números de dano).
	var bloom: Color = pf["bloom"]
	# Risco de lente e estrela de quatro pontas: efeitos da lente da câmera, por isso em 2D.
	# (A coluna de luz, o brilho, os estilhaços e a brasa são 3D: _update_surface_parts.)
	var beam: float = pf["beam"]
	if k < 0.4 and beam > 0.0:
		var kb := k / 0.4
		var flare := R * 3.6 * (1.0 - 0.5 * kb) * float(pf["flare"])
		var tang := n.orthogonal()
		_overlay.draw_line(c - tang * flare, c + tang * flare, Color(1, 1, 1, 0.8 * (1.0 - kb)), 2.0 * (1.0 - kb) + 0.8, true)
		if extra == "energy":
			# Estrela de quatro pontas e segundo risco: brilho de arma energética.
			var diag := (n + tang).normalized()
			var diag2 := (n - tang).normalized()
			for dv in [diag, diag2]:
				_overlay.draw_line(c - dv * flare * 0.6, c + dv * flare * 0.6, Color(bloom.r, bloom.g, bloom.b, 0.7 * (1.0 - kb)), 1.5, true)
			_overlay.draw_line(c - n * flare * 0.9, c + n * flare * 0.9, Color(1, 1, 1, 0.6 * (1.0 - kb)), 1.5, true)
	if extra == "pierce":
		_fx_pierce(c, n, R, k, pf)


## Sísmica e morteiro: tremores como cascas esféricas que se expandem do ponto atingido (o planeta
## esconde a parte de dentro). As rachaduras da sísmica são desenhadas na própria superfície, no
## shader do planeta (imp_par.w).
func _update_quake3d(parts: Dictionary, R: float, k: float) -> void:
	var shells: Array = parts["shells"]
	for j in shells.size():
		var kq := (k - 0.12 * float(j)) / 0.5
		var a := 0.0 if kq <= 0.0 or kq >= 1.0 else 1.3 * (1.0 - kq)
		_set_part(shells[j], Vector3.ZERO, R * (1.0 + 3.0 * clampf(kq, 0.0, 1.0)), Color(1.0, 0.82, 0.55), a)


## EMP: cascas elétricas em sequência e raios em zigue-zague que tremulam, saindo em todas as
## direções do hemisfério em volta da normal.
func _update_emp3d(parts: Dictionary, R: float, k: float, sd: float, n3: Vector3) -> void:
	var shells: Array = parts["shells"]
	for j in shells.size():
		var ke := (k - 0.1 * float(j)) / 0.55
		var a := 0.0 if ke <= 0.0 or ke >= 1.0 else 1.5 * (1.0 - ke)
		var col := Color(0.55, 0.85, 1.0) if j % 2 == 0 else Color(0.85, 0.95, 1.0)
		_set_part(shells[j], Vector3.ZERO, R * (1.0 + 4.5 * clampf(ke, 0.0, 1.0)), col, a)
	var bolts: Array = parts["bolts"]
	var t2 := n3.cross(Vector3.UP).normalized()
	var tick := floorf(_time * 24.0)
	var alive := k < 0.7
	var a2 := 1.0 - k / 0.7
	for i in 6:
		# Direção do raio: muda a cada quadro de tremulação.
		var tilt := 0.35 + 0.9 * _h(sd + tick + float(i))
		var phi := TAU * (float(i) + _h(sd + tick * 0.7 + float(i) * 3.0)) / 6.0
		var dir := (n3 * cos(tilt) + (t2 * cos(phi) + Vector3.UP * sin(phi)) * sin(tilt)).normalized()
		var side := dir.cross(n3 if absf(dir.dot(n3)) < 0.95 else Vector3.UP).normalized()
		var prev := Vector3.ZERO
		for s in 5:
			var b: MeshInstance3D = bolts[i * 5 + s]
			if not alive:
				b.visible = false
				continue
			var t := float(s + 1) / 5.0
			var off := (_h(sd + tick * 1.3 + float(i * 11 + s)) - 0.5) * R * 0.7
			var up_off := (_h(sd + tick * 2.1 + float(i * 13 + s)) - 0.5) * R * 0.5
			var cur := dir * R * 4.2 * t + side * off + side.cross(dir) * up_off
			var seg := cur - prev
			var ln := seg.length()
			if ln > 0.0001:
				_set_streak(b, (prev + cur) * 0.5, seg / ln, ln * 0.5, R * (0.16 if s % 2 == 0 else 0.11), Color(0.9, 0.97, 1.0) if s % 2 == 0 else Color(0.6, 0.85, 1.0), a2)
			prev = cur


## Implosão gravitacional: cascas que se fecham para o centro, anéis inclinados girando como um
## disco de acreção e um núcleo escuro com borda brilhante no fim.
func _update_implode3d(parts: Dictionary, R: float, k: float, sd: float, n3: Vector3) -> void:
	var shells: Array = parts["shells"]
	for j in shells.size():
		var ki := (k + 0.12 * float(j)) / 0.4
		var a := 0.0 if ki <= 0.0 or ki >= 1.0 else 1.4 * ki
		_set_part(shells[j], Vector3.ZERO, R * (3.4 * (1.0 - clampf(ki, 0.0, 1.0)) + 0.3), Color(0.78, 0.58, 1.0), a)
	var a2 := 1.0 - smoothstep(0.6, 1.0, k)
	var tori: Array = parts["tori"]
	for i in tori.size():
		var mi: MeshInstance3D = tori[i]
		mi.visible = a2 > 0.01
		if not mi.visible:
			continue
		var rr := R * (2.2 - 1.2 * k) * (1.0 - 0.22 * float(i))
		var tilt := 0.5 + 0.35 * float(i) + 0.2 * _h(sd + float(i))
		var spin := _time * (5.0 + 2.0 * float(i)) + sd + float(i) * 2.1
		var basis := Basis(n3, spin) * Basis(n3.cross(Vector3.UP).normalized(), tilt)
		mi.position = Vector3.ZERO
		mi.basis = basis * Basis.from_scale(Vector3(rr, rr * 0.6, rr))
		var m: ShaderMaterial = mi.material_override
		m.set_shader_parameter("color", Color(0.88, 0.68, 1.0) if i % 2 == 0 else Color(1.0, 0.45, 0.9))
		m.set_shader_parameter("alpha", 0.85 * a2)
	if k > 0.5:
		var kh := (k - 0.5) / 0.5
		_set_part(parts["core"], n3 * R * 0.2, R * 0.45 * (1.0 - kh), Color(0.08, 0.02, 0.14), 0.92 * (1.0 - kh))
		_set_part(parts["core_rim"], n3 * R * 0.2, R * 0.47 * (1.0 - kh), Color(0.92, 0.72, 1.0), 1.8 * (1.0 - kh))
	else:
		(parts["core"] as Node3D).visible = false
		(parts["core_rim"] as Node3D).visible = false


## Perfuração: lança de luz para dentro do planeta, rumo ao núcleo, com brilho vermelho.
func _fx_pierce(c: Vector2, n: Vector2, R: float, k: float, pf: Dictionary) -> void:
	if k > 0.65:
		return
	var kp := k / 0.65
	var depth := R * 3.0 * minf(k / 0.15, 1.0)
	var fo: Color = pf["fr_out"]
	var w := R * 0.28 * (1.0 - kp)
	_overlay.draw_line(c, c - n * depth, Color(fo.r, fo.g, fo.b, 0.6 * (1.0 - kp)), maxf(w * 1.8, 1.0), true)
	_overlay.draw_line(c, c - n * depth, Color(1, 0.9, 0.85, 0.95 * (1.0 - kp)), maxf(w * 0.6, 1.0), true)
	_glow(c - n * depth, R * 0.7, fo, 1.1 * (1.0 - kp))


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
			if _touches.size() == 1 and aim_enabled:
				# Mira ligada: tocar/arrastar em qualquer ponto aponta a arma para lá; toque duplo dispara.
				_aiming_touch = e.index
				_update_aim_from_screen(e.position)
				var now := Time.get_ticks_msec()
				if now - _last_tap_ms <= DOUBLE_TAP_MS and e.position.distance_to(_last_tap_pos) <= DOUBLE_TAP_PX:
					_last_tap_ms = -100000
					_aiming_touch = -1
					fire_gesture.emit()
				else:
					_last_tap_ms = now
					_last_tap_pos = e.position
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
	var out := _spread(pos)
	# Perto de um corpo o ponto passa a acompanhar o corpo sem afastamento (rígido), e então é
	# empurrado para fora do corpo desenhado maior.
	for p in session.state.planets:
		out = _attach(out, pos, p.entity_id, p.radius_uw, PLANET_VIS_SCALE)
	for b in session.state.minor_bodies:
		out = _attach(out, pos, b.entity_id, b.radius_uw, MINOR_VIS_SCALE)
	# Estrela: a colisão da simulação (raio real) cai na borda do disco desenhado.
	var st := session.state.star
	var off := pos - st.position_uw
	var d := off.length()
	var rs := st.radius_uw
	var band := 2.0 * rs * STAR_VIS_SCALE
	if d > 0.001 and d < rs + band:
		var push := rs * (STAR_VIS_SCALE - ORBIT_VIS_SPREAD) * clampf(1.0 - (maxf(d, rs) - rs) / band, 0.0, 1.0)
		out += off / d * push
	return out


func _attach(out: Vector2, pos: Vector2, id: StringName, r: float, k: float) -> Vector2:
	if not _body_dom.has(id):
		return out
	var cd: Vector2 = _body_dom[id]
	var off := pos - cd
	var d := off.length()
	var rv := r * k
	var rigid_in := rv * 1.5
	var rigid_out := rv * 3.5
	if d >= rigid_out:
		return out
	var w := 1.0 - smoothstep(rigid_in, rigid_out, d)
	out = out.lerp(draw_pos(id) + off, w)
	return _push_out_at(out, pos, cd, r, k)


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
	var star_r := session.state.star.radius_uw * STAR_VIS_SCALE * S
	var reach := session.state.star.radius_uw * S * 9.0 * ORBIT_VIS_SPREAD
	for i in _flare_rings.size():
		var r := _flare_rings[i]
		var phase := fmod(_time * 0.45 + float(i) / float(_flare_rings.size()), 1.0)
		var radius := lerpf(star_r * 1.1, reach, phase)
		r.visible = true
		r.scale = Vector3(radius, radius * 0.6, radius)
		(r.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.45, 0.15, 0.55 * (1.0 - phase))


## Renderiza o céu de novo só quando o tamanho da tela, o campo de visão ou a orientação mudam.
func _update_sky_bake() -> void:
	if _sky_vp == null:
		return
	var sz := get_viewport().get_visible_rect().size
	var key := "%d:%d:%.3f:%s" % [int(sz.x), int(sz.y), camera.fov, str(camera.global_basis)]
	if key == _sky_key:
		return
	_sky_key = key
	_sky_vp.size = Vector2i(maxi(int(sz.x), 2), maxi(int(sz.y), 2))
	_sky_cam.fov = camera.fov
	_sky_cam.global_basis = camera.global_basis
	_sky_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


# ---------------------------------------------------------------- Estrela destrutível / buraco negro

## Raio da estrela antes do colapso (a vista da estrela usa sempre o tamanho original).
func _star_r0() -> float:
	var st := session.state.star
	return st.original_radius_uw if st.original_radius_uw > 0.0 else st.radius_uw


func _horizon_vis() -> float:
	return _star_r0() * StarCollapseRules.HORIZON_FRACTION * STAR_VIS_SCALE * S


func _bh_disk(size: float, params: Dictionary, y: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(size, size)
	mi.mesh = pm
	var mat := ShaderMaterial.new()
	mat.shader = BH_DISK_SHADER
	for k in params:
		mat.set_shader_parameter(k, params[k])
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = w3(session.state.star.position_uw) + Vector3(0, y, 0)
	add_child(mi)
	return mi


## Cria (uma vez) os nós do buraco negro, ocultos até o colapso.
func _ensure_black_hole() -> void:
	if not _bh.is_empty():
		return
	var hz := _horizon_vis()
	var c3 := w3(session.state.star.position_uw)
	var hole := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = hz
	sm.height = hz * 2.0
	sm.radial_segments = 64
	sm.rings = 32
	hole.mesh = sm
	var hm := StandardMaterial3D.new()
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.albedo_color = Color(0.0, 0.0, 0.0)
	hole.material_override = hm
	hole.position = c3
	add_child(hole)
	# Disco de acreção levemente inclinado, colado ao horizonte.
	var disk_size := hz * 2.0 / 0.11
	var disk := _bh_disk(disk_size, {"inner": 0.055, "intensity": 1.0, "arms": 3.0, "twist": 5.0, "speed": 1.6, "falloff": 3.2,
		"hot": Color(1.0, 0.78, 0.45)}, 0.0)
	disk.rotation = Vector3(deg_to_rad(14.0), 0.0, deg_to_rad(-6.0))
	# Redemoinho grande e tênue cobrindo as órbitas: braços que giram devagar rumo ao centro.
	var outer := 0.0
	for o in session.state.orbits:
		if o.parent_body_id == session.state.star.entity_id and not o.is_incursion():
			outer = maxf(outer, o.semi_major_axis_uw)
	var swirl_size := maxf(outer * ORBIT_VIS_SPREAD * S * 2.3, disk_size * 2.0)
	var swirl := _bh_disk(swirl_size, {"inner": hz / swirl_size, "intensity": 0.32, "arms": 5.0, "twist": 3.2,
		"speed": 0.35, "falloff": 2.2, "hot": Color(0.95, 0.75, 1.0), "warm": Color(0.75, 0.35, 0.95), "cool": Color(0.25, 0.3, 0.85)}, -0.04)
	# Sombra do horizonte por cima do miolo do disco (o anel de fótons vem por cima dela).
	var shadow := MeshInstance3D.new()
	var shq := QuadMesh.new()
	shq.size = Vector2.ONE * hz * 2.1
	shadow.mesh = shq
	var shm := ShaderMaterial.new()
	shm.shader = BH_SHADOW_SHADER
	shm.set_shader_parameter("lift", hz * 1.05)
	shm.render_priority = 1
	shadow.material_override = shm
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.position = c3
	add_child(shadow)
	# Anel de fótons e halo (billboard).
	var lens := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE * hz * 2.0 / 0.4
	lens.mesh = qm
	var lm := ShaderMaterial.new()
	lm.shader = BH_LENS_SHADER
	lm.set_shader_parameter("inner", 0.2)
	lm.render_priority = 2
	lens.material_override = lm
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lens.position = c3
	add_child(lens)
	# Onda de choque do colapso: anel plano que corre pelo sistema.
	var wave := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.97
	tm.outer_radius = 1.0
	tm.rings = 96
	tm.ring_segments = 6
	wave.mesh = tm
	var wm := StandardMaterial3D.new()
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	wm.albedo_color = Color(0.85, 0.7, 1.0, 0.0)
	wave.material_override = wm
	wave.position = c3
	add_child(wave)
	_bh = {"hole": hole, "shadow": shadow, "disk": disk, "swirl": swirl, "lens": lens, "lens_mat": lm, "wave": wave, "wave_mat": wm,
		"swirl_size": swirl_size}
	_set_black_hole_visual(0.0)


## k = 0: estrela normal; k = 1: buraco negro pleno. Intermediário: o buraco negro surgindo.
func _set_black_hole_visual(k: float) -> void:
	_ensure_black_hole()
	var on := k > 0.0
	(_bh["hole"] as Node3D).visible = on
	(_bh["shadow"] as Node3D).visible = on
	(_bh["disk"] as Node3D).visible = on
	(_bh["swirl"] as Node3D).visible = on
	(_bh["lens"] as Node3D).visible = on
	if on:
		var e := ease(clampf(k, 0.0, 1.0), 0.6)
		((_bh["disk"] as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("fade", e)
		((_bh["swirl"] as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("fade", e)
		(_bh["hole"] as Node3D).scale = Vector3.ONE * lerpf(0.4, 1.0, e)
		(_bh["shadow"] as Node3D).scale = Vector3.ONE * lerpf(0.4, 1.0, e)
	if k >= 1.0:
		_star_node.visible = false
		_star_glow.visible = false
		for r in _flare_rings:
			r.visible = false
		_star_light.light_color = Color(0.85, 0.65, 1.0)
		_star_light.light_energy = 1.4


func _start_collapse() -> void:
	_bh_pending = false
	_ensure_black_hole()
	_bh_anim = 0.0
	# A câmera vem ver o colapso de perto (dá para afastar de novo com a pinça).
	var c3 := w3(session.state.star.position_uw)
	_cam_glide = {"from_t": _target, "from_d": _dist, "to_t": c3,
		"to_d": clampf(_star_r0() * STAR_VIS_SCALE * S * 16.0, _fit_dist * ZOOM_MIN_FRACTION, _home_dist * 0.5), "k": 0.0}


## Captura: o corpo encolhe e é esticado para o horizonte, com um lampejo.
func _start_swallow(body_id: StringName) -> void:
	_swallow_pending.erase(body_id)
	_swallow[body_id] = 0.0


func _swallow_scale(id: StringName) -> float:
	if _swallow.has(id):
		return maxf(0.0, 1.0 - ease(clampf(float(_swallow[id]) / 0.9, 0.0, 1.0), 1.8))
	if session.state.star.is_consumed(id) and not _swallow_pending.has(id):
		return 0.0
	return 1.0


func _update_black_hole(delta: float) -> void:
	if _star_node == null:
		return
	var st := session.state.star
	for id in _swallow.keys():
		_swallow[id] = float(_swallow[id]) + delta
		if float(_swallow[id]) > 1.0:
			_swallow.erase(id)
	if _bh_anim >= 0.0:
		_bh_anim += delta
		var t := _bh_anim
		if t < BH_SHRINK:
			# A estrela encolhe, esquenta até o branco e treme.
			var k := t / BH_SHRINK
			var sc := lerpf(1.0, StarCollapseRules.HORIZON_FRACTION, ease(k, 2.4)) * (1.0 + 0.04 * sin(t * 47.0) * k)
			_star_node.visible = true
			_star_node.scale = Vector3.ONE * sc
			_star_glow.scale = Vector3.ONE * sc * (1.0 + 0.6 * k)
			_star_mat.set_shader_parameter("intensity", 1.15 + 4.0 * k)
			_star_mat.set_shader_parameter("hot_color", _star_core.lerp(Color.WHITE, 0.4 + 0.6 * k))
			_star_light.light_energy = 2.8 + 6.0 * k
		else:
			var k2 := (t - BH_SHRINK) / (BH_ANIM - BH_SHRINK)
			if _star_node.visible:
				_star_node.visible = false
				_star_glow.visible = false
				_rebuild_static_lines()
			_set_black_hole_visual(minf(1.0, k2 * 1.4))
			# Clarão no anel de fótons e onda de choque correndo pelo sistema.
			(_bh["lens_mat"] as ShaderMaterial).set_shader_parameter("intensity", 1.0 + 7.0 * exp(-k2 * 5.0))
			var wave: MeshInstance3D = _bh["wave"]
			var rr := lerpf(_horizon_vis(), float(_bh["swirl_size"]) * 0.5, ease(k2, 0.5))
			wave.visible = k2 < 1.0
			wave.scale = Vector3(rr, rr * 0.25, rr)
			(_bh["wave_mat"] as StandardMaterial3D).albedo_color = Color(0.85, 0.7, 1.0, 0.85 * (1.0 - k2))
			_star_light.light_energy = lerpf(8.8, 1.4, minf(1.0, k2 * 2.0))
			if k2 >= 1.0:
				_bh_anim = -1.0
				_set_black_hole_visual(1.0)
		return
	if st.is_black_hole() and not _bh_pending:
		if _star_node.visible:
			_set_black_hole_visual(1.0)
			_rebuild_static_lines()
		return
	# Estrela ferida: pulsa e escurece para o vermelho conforme perde integridade.
	var dmg := 1.0 - float(st.integrity) / float(StarState.INTEGRITY_MAX)
	if dmg > 0.0 and not session.state.is_solar_fury():
		var flick := 0.5 + 0.5 * sin(_time * (3.0 + 9.0 * dmg)) * sin(_time * 1.7 + 1.3)
		_star_mat.set_shader_parameter("intensity", 1.15 + dmg * (0.3 + 0.9 * flick))
		_star_mat.set_shader_parameter("hot_color", _star_core.lerp(Color.WHITE, 0.4).lerp(Color(1.0, 0.25, 0.12), dmg * 0.7))
		_star_node.scale = Vector3.ONE * (1.0 + 0.035 * dmg * sin(_time * 6.0))


# ---------------------------------------------------------------- Incursão

func _build_rift() -> void:
	var s := session.state
	for e in s.incursions:
		var id := String(e["id"]) if e.has("id") else String(e["planet"])
		if _rifts.has(id) or String(e.get("kind", "")) == IncursionRules.KIND_FRAGMENT:
			continue
		var at := w3(_spread(CanonicalJson.array_to_vec(e["rift"])), 0.0)
		var rift := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(1.0, 1.0)
		rift.mesh = q
		var m := ShaderMaterial.new()
		m.shader = RIFT_SHADER
		m.set_shader_parameter("seed", float((s.root_seed + id.hash()) % 97))
		m.render_priority = 1
		rift.material_override = m
		rift.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var inv := s.get_planet(StringName(e["planet"]))
		var h := (inv.radius_uw if inv != null else 20.0) * PLANET_VIS_SCALE * S * 6.5
		rift.scale = Vector3(h * 0.9, h, 1.0)
		rift.position = at
		add_child(rift)
		var halo := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = 24
		sm.rings = 12
		halo.mesh = sm
		var hm := ShaderMaterial.new()
		hm.shader = HALO_SHADER
		hm.render_priority = -1
		halo.material_override = hm
		halo.position = at
		halo.scale = Vector3.ONE * h * 0.55
		add_child(halo)
		_set_halo(halo, at, h * 0.55, Color(0.75, 0.4, 1.0), 0.8)
		# Fenda recém-aberta abre do zero (o errante está surgindo); a de um save já aparece aberta.
		var fresh := _emerging.has(StringName(e["planet"]))
		_rifts[id] = {"node": rift, "halo": halo, "open": 0.15 if fresh else 1.0, "entry": e, "planet": StringName(e["planet"])}


func _update_rift(delta: float) -> void:
	for id in _rifts:
		var r: Dictionary = _rifts[id]
		var e: Dictionary = r["entry"]
		var node: MeshInstance3D = r["node"]
		var active := IncursionRules.entry_active(e)
		var em := float(_emerging.get(r["planet"], 1.0))
		# A fenda abre junto com o surgimento e se fecha quando o errante se resolve.
		var target := minf(1.0, em * 1.6) if active else 0.0
		var op := move_toward(float(r["open"]), target, delta * (0.5 if not active else 2.0))
		if em < 1.0:
			op = minf(1.0, 0.15 + em * 1.6)
		r["open"] = op
		(node.material_override as ShaderMaterial).set_shader_parameter("open", op)
		node.visible = op > 0.01
		var pulse := 0.8 + 0.2 * sin(_time * 2.3 + float(id.hash() % 7))
		_set_halo(r["halo"], node.position, node.scale.y * 0.55 * maxf(op, 0.01), Color(0.75, 0.4, 1.0), 0.85 * op * pulse)


## Rota prevista do intruso até o ponto de maior aproximação: vermelha se ainda vai colidir,
## verde se já foi desviada; anel no ponto onde o alvo estará.
func _draw_incursion_route() -> bool:
	if _in_playback:
		return false
	var s := session.state
	var any := false
	for e in s.incursions:
		if not IncursionRules.entry_active(e):
			continue
		var f := forecast_for(e)
		if f.is_empty():
			continue
		var pid := StringName(e["planet"])
		var tid := StringName(e["target"])
		var now := s.simulation_tick
		var meet_t := int(f["contact_tick"]) if bool(f["collision"]) else int(f["min_tick"])
		var end := maxi(meet_t, now + 60)
		var hit := bool(f["collision"])
		var col := Color(1.0, 0.3, 0.35, 0.85) if hit else Color(0.4, 1.0, 0.6, 0.8)
		# Estilhaços e errantes menores: traço mais fino.
		var wd := 0.06 if String(e["kind"]) == IncursionRules.KIND_MAIN else 0.04
		var pts := PackedVector3Array()
		var steps := 48
		for i in steps + 1:
			var t := now + int(float(end - now) * float(i) / float(steps))
			pts.append(w3(_spread(s.body_position(pid, t)), 0.0))
		_ribbon(_dyn_mesh, pts, wd, col, Color(col.r, col.g, col.b, 0.35), true)
		var meet := _spread(s.body_position(tid, meet_t))
		var tp := s.get_planet(tid)
		_ribbon_circle(_dyn_mesh, meet, tp.radius_uw * PLANET_VIS_SCALE + 8.0 + 3.0 * sin(_time * 4.0), 0.03, Color(col.r, col.g, col.b, 0.55))
		any = true
	return any


## Choque planetário: os dois planetas se achatam um contra o outro, brilham e explodem juntos,
## com bolas de fogo em sequência; a câmera desliza bem perto do ponto de contato.
func _collision_flash(pos: Vector2, other_id: StringName, invader_id: StringName) -> void:
	# Ponto de contato desenhado: meio do caminho entre os dois planetas como aparecem na tela.
	var mid := _spread(pos)
	if _body_pos.has(other_id) and _body_pos.has(invader_id):
		mid = (_body_pos[other_id] + _body_pos[invader_id]) * 0.5
	var c3 := w3(mid, 0.0)
	var build := 0.5
	for id in [other_id, invader_id]:
		_shatter_pending.erase(id)
		var pl := session.state.get_planet(id)
		if pl == null or not _planet_nodes.has(id):
			continue
		if pl.combat.core > 0:
			_sync_craters(pl, _planet_nodes[id])
			continue
		var me := w3(_body_pos.get(id, pos))
		var axis := c3 - me
		axis.y = 0.0
		start_planet_blast(id, build, axis.normalized() if axis.length() > 0.001 else Vector3.RIGHT)
	var inv := session.state.get_planet(invader_id)
	var rv := (inv.radius_uw if inv != null else 26.0) * PLANET_VIS_SCALE * S
	_cam_glide = {"from_t": _target, "from_d": _dist, "to_t": c3,
		"to_d": clampf(rv * 9.0, _fit_dist * ZOOM_MIN_FRACTION, _home_dist * 0.3), "k": 0.0}
	var prof := _boom_profile(&"weapon.heavy_cannon")
	prof.merge({"scale": 1.8, "extra": "", "cluster": 1}, true)
	# Clarão do contato, a grande bola de fogo da fragmentação e o rescaldo.
	var spec := [[0.0, 0.8, 1.1], [build + 0.05, 1.5, 2.2]]
	for i in spec.size():
		var jit := Vector2(_h(7.1 + float(i)) - 0.5, _h(3.3 + float(i)) - 0.5) * 24.0 * float(i)
		var f := {"age": -float(spec[i][0]), "pos": mid + jit, "damage": 120, "kind": "impact", "seed": 3.1 + float(i) * 1.7,
			"dur": BOOM_TIME * float(spec[i][2]), "prof": prof, "r3": rv * float(spec[i][1]), "calm": true}
		_make_air_boom(f)
		_flashes.append(f)


## Explosão de um planeta: inchaço e tremor crescentes com o interior brilhando (ou, no choque,
## achatamento na direção `axis`), e então o núcleo detona: clarão, onda de choque em anel e
## casca esférica, bola de fogo, blocos grandes da crosta e uma chuva de destroços.
func start_planet_blast(pid: StringName, build: float = BLAST_BUILD, axis: Vector3 = Vector3.ZERO) -> void:
	Sfx.play_later("planet_destroyed", maxf(build - 0.4, 0.0), 0.0)
	if not _planet_nodes.has(pid):
		return
	for b in _blasts:
		if b["id"] == pid:
			return
	_blast_hold[pid] = true
	var nodes: Dictionary = _planet_nodes[pid]
	var p := session.state.get_planet(pid)
	var rv := (p.radius_uw if p != null else 20.0) * PLANET_VIS_SCALE * S
	var fx := Node3D.new()
	add_child(fx)
	var b := {"id": pid, "t": 0.0, "build": build, "axis": axis, "rv": rv, "fired": false, "fx": fx,
		"glow": _halo_part(fx), "flash": _halo_part(fx), "ring": _puff_part(fx, 1, 48), "shell": _puff_part(fx, 1, 40),
		"core": _puff_part(fx, 2, 24)}
	(b["core"] as MeshInstance3D).material_override.render_priority = 2
	nodes["blast"] = b
	_blasts.append(b)


func _update_blasts(delta: float) -> void:
	for i in range(_blasts.size() - 1, -1, -1):
		var b: Dictionary = _blasts[i]
		b["t"] = float(b["t"]) + delta
		var t: float = b["t"]
		var build: float = b["build"]
		var pid: StringName = b["id"]
		var nodes: Dictionary = _planet_nodes.get(pid, {})
		var rv: float = b["rv"]
		var fx: Node3D = b["fx"]
		if nodes.is_empty() or t > build + 2.2:
			fx.queue_free()
			_blasts.remove_at(i)
			_blast_hold.erase(pid)
			if not nodes.is_empty():
				nodes.erase("blast")
			continue
		var root: Node3D = nodes["root"]
		var sphere_n: Node3D = nodes["sphere"]
		fx.position = root.position
		var axis: Vector3 = b["axis"]
		if t < build:
			var k := t / build
			var e := k * k
			# Antes de detonar: tremor e brilho crescentes; no choque, os planetas se esmagam.
			var jit := Vector3(sin(t * 91.0), sin(t * 67.0 + 1.3) * 0.5, cos(t * 79.0)) * rv * 0.05 * e
			if axis != Vector3.ZERO:
				var sa := 1.0 - 0.38 * e
				var sp := 1.0 + 0.16 * e
				var cols := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
				var bas := Basis()
				for c in 3:
					var v: Vector3 = cols[c]
					var along := axis * axis.dot(v)
					bas[c] = along * sa + (v - along) * sp
				root.basis = bas
				sphere_n.position = axis * rv * 0.35 * e + jit
			else:
				var sw := 1.0 + 0.1 * e + 0.03 * e * sin(t * 48.0)
				root.basis = Basis.from_scale(Vector3.ONE * sw)
				sphere_n.position = jit
			_set_halo(b["glow"], Vector3.ZERO, rv * (1.25 + 0.5 * e), _fire(0.3 - 0.2 * e, false), 0.3 + 2.2 * e, 2.2)
			continue
		if not b["fired"]:
			b["fired"] = true
			root.basis = Basis()
			sphere_n.position = Vector3.ZERO
			_blast_hold.erase(pid)
			nodes.erase("blast")
			_detonate(pid, nodes, axis)
		var k2 := (t - build) / 2.2
		_set_halo(b["glow"], Vector3.ZERO, rv * (1.6 + 1.6 * k2), _fire(0.25 + 0.5 * k2, false), 2.6 * pow(1.0 - k2, 2.0), 1.8)
		_set_halo(b["flash"], Vector3.ZERO, rv * (1.4 + 2.5 * minf(k2 / 0.12, 1.0)), Color(1, 1, 0.94), 3.0 * maxf(1.0 - k2 / 0.16, 0.0), 1.6)
		_set_part(b["core"], Vector3.ZERO, rv * 1.05 * (1.0 + 0.6 * minf(k2 / 0.1, 1.0)), Color(1, 1, 0.96), maxf(1.0 - k2 / 0.14, 0.0))
		# Onda de choque em anel (plano da órbita) e casca esférica, ambas em 3D.
		var kr := minf(k2 / 0.7, 1.0)
		var rr := rv * (1.2 + 7.5 * (1.0 - pow(1.0 - kr, 2.5)))
		var ring: MeshInstance3D = b["ring"]
		_set_part(ring, Vector3.ZERO, 1.0, Color(1.0, 0.86, 0.55), 0.9 * (1.0 - kr))
		ring.basis = Basis.from_scale(Vector3(rr, rr * 0.07, rr))
		var ks := minf(k2 / 0.45, 1.0)
		_set_part(b["shell"], Vector3.ZERO, rv * (1.1 + 3.4 * (1.0 - pow(1.0 - ks, 2.0))), Color(1, 0.95, 0.85), 0.7 * (1.0 - ks))


## Quebra a casca que sobrou do planeta em blocos (cada triângulo vai para o bloco da direção
## mais próxima) que voam para fora girando e ficam à deriva no lugar do planeta.
func _fracture(nodes: Dictionary, vp: VoxelPlanet, axis: Vector3) -> void:
	var am := vp.mesh as ArrayMesh
	if am == null or am.get_surface_count() == 0:
		return
	var arr := am.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx = arr[Mesh.ARRAY_INDEX]
	if idx == null or (idx as PackedInt32Array).is_empty():
		# Malha sem índices (um vértice por canto de triângulo).
		idx = PackedInt32Array(range(verts.size()))
	var rng := RandomNumberGenerator.new()
	rng.seed = vp.seed_value * 31 + 5
	var K := 18
	var cells: Array[Vector3] = []
	for i in K:
		var y := 1.0 - 2.0 * (float(i) + 0.5) / float(K)
		var rr := sqrt(maxf(1.0 - y * y, 0.0))
		var th := float(i) * 2.39996 + rng.randf_range(-0.3, 0.3)
		cells.append(Vector3(rr * cos(th), y, rr * sin(th)).normalized())
	var buckets: Array = []
	for i in K:
		buckets.append([])
	for q in range(0, idx.size(), 3):
		var cen := (verts[idx[q]] + verts[idx[q + 1]] + verts[idx[q + 2]]) / 3.0
		var dn := cen.normalized()
		var best := 0
		var bd := -2.0
		for i in K:
			var d := dn.dot(cells[i])
			if d > bd:
				bd = d
				best = i
		var bk: Array = buckets[best]
		bk.append(idx[q])
		bk.append(idx[q + 1])
		bk.append(idx[q + 2])
	var root: Node3D = nodes["root"]
	var frags: Array = []
	for i in K:
		var tri: Array = buckets[i]
		if tri.size() < 9:
			continue
		var remap := {}
		var fv := PackedVector3Array()
		var fn := PackedVector3Array()
		var fi := PackedInt32Array()
		for v in tri:
			var ni: int = remap.get(v, -1)
			if ni < 0:
				ni = fv.size()
				remap[v] = ni
				fv.append(verts[v])
				fn.append(norms[v])
			fi.append(ni)
		var a2 := []
		a2.resize(Mesh.ARRAY_MAX)
		a2[Mesh.ARRAY_VERTEX] = fv
		a2[Mesh.ARRAY_NORMAL] = fn
		a2[Mesh.ARRAY_INDEX] = fi
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = vp.material_override
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		mi.transform = vp.transform
		var dir := (vp.basis * cells[i]).normalized()
		if axis != Vector3.ZERO and dir.dot(axis) > 0.0:
			# No choque, os blocos não atravessam o outro planeta: espirram para os lados e para trás.
			dir = (dir - axis * dir.dot(axis) * 1.6).normalized()
		frags.append({"node": mi, "base": vp.transform, "dir": dir, "dist": vp.radius * rng.randf_range(1.0, 2.3),
			"spin": Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized(),
			"rate": rng.randf_range(1.5, 4.0), "age": 0.0})
	vp.visible = false
	(nodes["structs"] as Node3D).visible = false
	# Sem planeta, sem atmosfera: a casca translúcida viraria um anel sobre os destroços.
	if nodes.get("atm") != null:
		(nodes["atm"] as Node3D).visible = false
	nodes["frags"] = frags


func _update_frags(nodes: Dictionary, delta: float) -> void:
	for fr in nodes["frags"]:
		fr["age"] = float(fr["age"]) + delta
		var t: float = fr["age"]
		var mi: MeshInstance3D = fr["node"]
		var base: Transform3D = fr["base"]
		var out := float(fr["dist"]) * (1.0 - exp(-t * 1.7)) + 0.004 * t
		var ang := float(fr["rate"]) * (1.0 - exp(-t * 0.9)) + 0.05 * t
		mi.transform = Transform3D(Basis(fr["spin"], ang) * base.basis, base.origin + (fr["dir"] as Vector3) * out)


func _detonate(pid: StringName, nodes: Dictionary, axis: Vector3 = Vector3.ZERO) -> void:
	var p := session.state.get_planet(pid)
	var vp: VoxelPlanet = nodes["sphere"]
	if p != null:
		var mi_d := vp.apply_damage(p.craters.slice(0, maxi(p.craters.size() - int(_crater_pending.get(pid, 0)), 0)), 0.0, true)
		nodes["crater_sig"] = "x"
		if mi_d and vp.last_removed.size() > 0:
			_spawn_debris(vp, true, 1.0, 1.7)
		_fracture(nodes, vp, axis)
	nodes["shake"] = {"t": 0.0, "dir": Vector3.RIGHT, "amp": 0.08}
	var rv := (p.radius_uw if p != null else 20.0) * PLANET_VIS_SCALE * S
	var prof := _boom_profile(&"weapon.heavy_cannon")
	prof.merge({"scale": 1.8, "extra": "", "cluster": 1}, true)
	var pos := _body_pos.get(pid, Vector2.ZERO) as Vector2
	var f := {"age": 0.0, "pos": pos, "damage": 120, "kind": "impact", "seed": 5.3 + float(absi(hash(pid)) % 97) * 0.1,
		"dur": BOOM_TIME * 1.8, "prof": prof, "r3": rv * 1.15, "calm": true}
	_make_air_boom(f)
	_flashes.append(f)


## Previsão da incursão, recalculada só quando o estado muda (a rota é desenhada a cada quadro).
func incursion_forecast() -> Dictionary:
	return forecast_for(session.state.incursion)


func forecast_for(e: Dictionary) -> Dictionary:
	var s := session.state
	if not IncursionRules.entry_active(e):
		return {}
	var o := s.orbit_of_body(StringName(e["planet"]))
	var key := "%d|%d|%d" % [s.state_revision, s.simulation_tick, o.impulses.size() if o != null else -1]
	var id := String(e["planet"])
	var c: Array = _forecasts.get(id, [])
	if c.is_empty() or c[0] != key:
		var f := IncursionRules.forecast(s, e)
		# Eficiência do empurrão (lateral × frenagem) para o painel, junto da previsão.
		if not f.is_empty():
			f["push"] = IncursionRules.push_efficiency(s, e)
		c = [key, f]
		_forecasts[id] = c
	return c[1]
