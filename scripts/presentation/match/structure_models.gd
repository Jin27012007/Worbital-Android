class_name StructureModels
## Modelos 3D das estruturas na superfície dos planetas, montados com primitivas no mesmo estilo
## cartoon dos projéteis (luz em bandas, partes incandescentes). Um modelo por arma e por função,
## para que a estrutura se reconheça pela forma (sem textos na vista nem no minimapa).
## Medidas em "unidades de base": 1 = largura da base. Eixo Y local = normal da superfície.
## Só apresentação.

const TOON := preload("res://shaders/projectile_toon.gdshader")

const METAL := Color(0.62, 0.66, 0.74)
const DARK := Color(0.32, 0.35, 0.42)
const ACCENT: Dictionary = {
	&"economic": Color(1.0, 0.8, 0.3),
	&"research": Color(0.72, 0.55, 1.0),
	&"support": Color(0.45, 1.0, 0.6),
	&"defense": Color(0.35, 0.82, 1.0),
	&"weapon": Color(1.0, 0.42, 0.32),
}

static var _mats: Dictionary = {}


## Monta o modelo da estrutura. `cond`: condição da estrutura (obra, avariada, crítica, destruída).
static func build(def_id: StringName, category: StringName, cond: StringName) -> Node3D:
	var root := Node3D.new()
	var acc: Color = ACCENT.get(category, Color.WHITE)
	if cond == StructureState.CONDITION_DESTROYED:
		_rubble(root, String(def_id).hash())
		return root
	var tint := Color.WHITE
	var glow_k := 1.0
	match cond:
		StructureState.CONDITION_BUILDING:
			# Em obra: holograma azul-claro brilhante (planta da estrutura).
			tint = Color(0.55, 0.9, 1.0)
		StructureState.CONDITION_DAMAGED:
			tint = Color(1.0, 0.78, 0.55)
		StructureState.CONDITION_CRITICAL:
			tint = Color(1.0, 0.45, 0.35)
			glow_k = 0.5
	var k := String(def_id).trim_prefix("structure.").trim_prefix("weapon.").trim_prefix("exclusive.")
	var parts := _shape(k, category, acc)
	for p in parts:
		var col: Color = p["c"]
		var glow: float = float(p.get("g", 0.0)) * glow_k
		if cond == StructureState.CONDITION_BUILDING:
			col = tint
			glow = 0.55
		else:
			col = Color(col.r * tint.r, col.g * tint.g, col.b * tint.b)
		var mi := MeshInstance3D.new()
		mi.mesh = p["m"]
		mi.material_override = _mat(col, glow)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.transform = p["t"]
		root.add_child(mi)
	return root


static func _mat(col: Color, glow: float) -> ShaderMaterial:
	var key := "%s|%.2f" % [col.to_html(false), glow]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = TOON
	m.set_shader_parameter("color", col)
	m.set_shader_parameter("glow", glow)
	_mats[key] = m
	return m


# ---------------------------------------------------------------- Primitivas

static func _cyl(r0: float, r1: float, h: float, segs: int = 14) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.bottom_radius = r0
	m.top_radius = r1
	m.height = h
	m.radial_segments = segs
	m.rings = 1
	return m


static func _box(x: float, y: float, z: float) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(x, y, z)
	return m


static func _sph(r: float, h: float = -1.0) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0 if h < 0.0 else h
	m.radial_segments = 16
	m.rings = 8
	return m


static func _dome(r: float) -> SphereMesh:
	var m := _sph(r)
	m.is_hemisphere = true
	m.height = r
	return m


static func _torus(r_in: float, r_out: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = r_in
	m.outer_radius = r_out
	m.rings = 20
	m.ring_segments = 8
	return m


static func _prism(x: float, y: float, z: float) -> PrismMesh:
	var m := PrismMesh.new()
	m.size = Vector3(x, y, z)
	return m


## Peça: malha, cor, brilho, posição, rotação (graus, XYZ) e escala.
static func _p(m: Mesh, c: Color, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, g: float = 0.0) -> Dictionary:
	var b := Basis.from_euler(rot_deg * (PI / 180.0))
	return {"m": m, "c": c, "g": g, "t": Transform3D(b, pos)}


## Base comum: placa achatada que assenta no solo.
static func _pad(out: Array, r: float = 0.5, c: Color = DARK) -> void:
	out.append(_p(_cyl(r, r * 0.92, 0.08, 16), c, Vector3(0, 0.04, 0)))


## Torre giratória com N canos; inclinação dos canos em graus a partir do horizonte.
static func _turret(out: Array, acc: Color, barrels: int, barrel_r: float, barrel_len: float, spread: float, tilt: float, body_r: float = 0.3) -> void:
	_pad(out, 0.48)
	out.append(_p(_cyl(body_r * 1.15, body_r, 0.16), METAL, Vector3(0, 0.16, 0)))
	out.append(_p(_dome(body_r), acc, Vector3(0, 0.24, 0)))
	for i in barrels:
		var off := (float(i) - float(barrels - 1) * 0.5) * spread
		var dir := Vector3(cos(deg_to_rad(tilt)), sin(deg_to_rad(tilt)), 0.0)
		var start := Vector3(0.0, 0.3, off)
		out.append(_p(_cyl(barrel_r, barrel_r * 0.85, barrel_len, 10), METAL, start + dir * barrel_len * 0.5, Vector3(0, 0, tilt - 90.0)))
		out.append(_p(_cyl(barrel_r * 1.35, barrel_r * 1.35, barrel_len * 0.12, 10), DARK, start + dir * barrel_len, Vector3(0, 0, tilt - 90.0)))


static func _shape(k: String, category: StringName, acc: Color) -> Array:
	var o: Array = []
	match k:
		# ---------------- Armas
		"kinetic_battery":
			_turret(o, acc, 1, 0.06, 0.62, 0.0, 28.0)
		"heavy_cannon_battery":
			_turret(o, acc, 1, 0.1, 0.8, 0.0, 22.0, 0.36)
		"fragmentation_battery":
			_turret(o, acc, 3, 0.045, 0.5, 0.11, 32.0)
		"mortar_emplacement":
			_pad(o, 0.5)
			o.append(_p(_torus(0.26, 0.42), METAL, Vector3(0, 0.1, 0)))
			o.append(_p(_cyl(0.16, 0.13, 0.5), DARK, Vector3(0.04, 0.32, 0), Vector3(0, 0, -12)))
			o.append(_p(_cyl(0.11, 0.11, 0.04), acc, Vector3(0.09, 0.57, 0), Vector3(0, 0, -12), 0.6))
		"rocket_launcher":
			_pad(o, 0.46)
			o.append(_p(_box(0.12, 0.22, 0.12), METAL, Vector3(0, 0.18, 0)))
			for i in 4:
				var z := (float(i % 2) - 0.5) * 0.17
				var y := 0.34 + float(i / 2) * 0.15
				o.append(_p(_cyl(0.07, 0.07, 0.6, 10), DARK if i % 2 == 0 else METAL, Vector3(0.05, y, z), Vector3(0, 0, -60)))
				o.append(_p(_sph(0.05), acc, Vector3(0.31, y + 0.15, z), Vector3.ZERO, 0.5))
		"missile_silo":
			_pad(o, 0.5)
			o.append(_p(_box(0.72, 0.16, 0.5), METAL, Vector3(0, 0.12, 0)))
			for z in [-0.12, 0.12]:
				o.append(_p(_cyl(0.08, 0.08, 0.36, 12), Color(0.95, 0.95, 0.98), Vector3(0.0, 0.38, z)))
				o.append(_p(_cyl(0.0, 0.08, 0.16, 12), acc, Vector3(0.0, 0.64, z)))
		"piercing_missile_silo":
			_pad(o, 0.45)
			o.append(_p(_cyl(0.24, 0.24, 0.12), METAL, Vector3(0, 0.1, 0)))
			o.append(_p(_cyl(0.1, 0.1, 0.66, 12), DARK, Vector3(0, 0.48, 0)))
			o.append(_p(_cyl(0.0, 0.1, 0.32, 12), acc, Vector3(0, 0.97, 0), Vector3.ZERO, 0.3))
			for a in [0.0, 120.0, 240.0]:
				o.append(_p(_prism(0.2, 0.2, 0.03), METAL, Vector3(cos(deg_to_rad(a)) * 0.12, 0.24, sin(deg_to_rad(a)) * 0.12), Vector3(0, -a, 0)))
		"swarm_pod":
			_pad(o, 0.48)
			o.append(_p(_dome(0.38), METAL, Vector3(0, 0.08, 0)))
			for i in 7:
				var a := TAU * float(i) / 7.0
				o.append(_p(_sph(0.06), acc, Vector3(cos(a) * 0.22, 0.32, sin(a) * 0.22), Vector3.ZERO, 0.7))
			o.append(_p(_sph(0.07), acc, Vector3(0, 0.46, 0), Vector3.ZERO, 0.7))
		"torpedo_bay":
			_pad(o, 0.5)
			for x in [-0.22, 0.22]:
				o.append(_p(_box(0.06, 0.2, 0.36), METAL, Vector3(x, 0.16, 0)))
			o.append(_p(_cyl(0.13, 0.13, 0.72, 14), DARK, Vector3(0, 0.33, 0), Vector3(0, 0, 90)))
			o.append(_p(_sph(0.13), acc, Vector3(0.36, 0.33, 0), Vector3.ZERO, 0.5))
			o.append(_p(_torus(0.11, 0.16), METAL, Vector3(-0.2, 0.33, 0), Vector3(0, 0, 90)))
		"pulse_laser_array":
			_pad(o, 0.48)
			for i in 3:
				var a := TAU * float(i) / 3.0
				var p := Vector3(cos(a) * 0.2, 0.0, sin(a) * 0.2)
				o.append(_p(_cyl(0.05, 0.035, 0.5, 8), METAL, p + Vector3(0, 0.29, 0)))
				o.append(_p(_sph(0.075), acc, p + Vector3(0, 0.57, 0), Vector3.ZERO, 0.9))
		"particle_lance_array":
			_pad(o, 0.42)
			o.append(_p(_cyl(0.07, 0.03, 0.95, 8), METAL, Vector3(0.12, 0.45, 0), Vector3(0, 0, -20)))
			for i in 3:
				var t := 0.25 + 0.22 * float(i)
				o.append(_p(_torus(0.06, 0.12), acc, Vector3(0.12 + t * 0.34, 0.08 + t * 0.94, 0), Vector3(0, 0, -20), 0.8))
		"plasma_projector":
			_pad(o, 0.46)
			for z in [-0.2, 0.2]:
				o.append(_p(_box(0.08, 0.5, 0.08), METAL, Vector3(0, 0.3, z), Vector3(z * 60.0, 0, 0)))
			o.append(_p(_sph(0.17), acc, Vector3(0, 0.5, 0), Vector3.ZERO, 1.0))
		"emp_projector":
			_pad(o, 0.44)
			o.append(_p(_cyl(0.05, 0.05, 0.3, 8), METAL, Vector3(0, 0.22, 0)))
			o.append(_p(_cyl(0.4, 0.06, 0.16, 18), METAL, Vector3(0, 0.44, 0)))
			o.append(_p(_cyl(0.015, 0.015, 0.3, 6), DARK, Vector3(0, 0.62, 0)))
			o.append(_p(_sph(0.06), Color(0.5, 0.95, 1.0), Vector3(0, 0.78, 0), Vector3.ZERO, 1.0))
		"railgun_mount":
			# Dois trilhos longos paralelos com bobinas acesas.
			_pad(o, 0.48)
			o.append(_p(_box(0.3, 0.14, 0.3), METAL, Vector3(0, 0.12, 0)))
			for z in [-0.07, 0.07]:
				o.append(_p(_box(0.9, 0.05, 0.04), METAL, Vector3(0.18, 0.4, z), Vector3(0, 0, 25)))
			for i in 3:
				var t := 0.15 + 0.25 * float(i)
				o.append(_p(_box(0.06, 0.12, 0.22), acc, Vector3(t * 0.9 * cos(deg_to_rad(25.0)) - 0.12, 0.25 + t * 0.9 * sin(deg_to_rad(25.0)), 0), Vector3(0, 0, 25), 0.9))
		"thermobaric_launcher":
			# Caixa de tubos largos e curtos, apontados para cima.
			_pad(o, 0.48)
			o.append(_p(_box(0.5, 0.22, 0.4), DARK, Vector3(0, 0.16, 0)))
			for x in [-0.12, 0.12]:
				for z in [-0.1, 0.1]:
					o.append(_p(_cyl(0.085, 0.085, 0.36, 10), METAL, Vector3(x, 0.42, z), Vector3(0, 0, -15)))
					o.append(_p(_cyl(0.06, 0.06, 0.02, 10), Color(1.0, 0.55, 0.15), Vector3(x + 0.05, 0.6, z), Vector3(0, 0, -15), 0.9))
		"cruise_missile_silo":
			# Silo largo com tampa aberta e o míssil de cruzeiro em pé.
			_pad(o, 0.5)
			o.append(_p(_cyl(0.26, 0.28, 0.24, 14), DARK, Vector3(0, 0.14, 0)))
			o.append(_p(_box(0.3, 0.03, 0.28), METAL, Vector3(-0.26, 0.4, 0), Vector3(0, 0, 70)))
			o.append(_p(_cyl(0.07, 0.07, 0.6, 10), METAL, Vector3(0, 0.5, 0)))
			o.append(_p(_cyl(0.07, 0.0, 0.16, 10), acc, Vector3(0, 0.88, 0), Vector3.ZERO, 0.5))
			o.append(_p(_box(0.26, 0.02, 0.08), acc, Vector3(0, 0.36, 0)))
		"antimatter_reactor":
			# Esfera de contenção entre três anéis, núcleo violeta brilhante.
			_pad(o, 0.5)
			o.append(_p(_cyl(0.18, 0.24, 0.2, 14), METAL, Vector3(0, 0.14, 0)))
			o.append(_p(_sph(0.16), Color(0.85, 0.5, 1.0), Vector3(0, 0.52, 0), Vector3.ZERO, 1.0))
			o.append(_p(_torus(0.22, 0.27), METAL, Vector3(0, 0.52, 0), Vector3(90, 0, 0)))
			o.append(_p(_torus(0.22, 0.27), METAL, Vector3(0, 0.52, 0), Vector3(90, 60, 0)))
			o.append(_p(_torus(0.22, 0.27), DARK, Vector3(0, 0.52, 0)))
		"kinetic_ram_driver":
			# Catapulta: braço grosso inclinado com o bloco na ponta.
			_pad(o, 0.5)
			o.append(_p(_box(0.42, 0.14, 0.34), DARK, Vector3(0, 0.12, 0)))
			o.append(_p(_box(0.7, 0.1, 0.14), METAL, Vector3(0.12, 0.36, 0), Vector3(0, 0, 32)))
			o.append(_p(_box(0.2, 0.18, 0.18), Color(0.8, 0.82, 0.9), Vector3(0.42, 0.56, 0), Vector3(0, 0, 32)))
			o.append(_p(_box(0.04, 0.2, 0.2), acc, Vector3(0.34, 0.51, 0), Vector3(0, 0, 32), 0.5))
		"standoff_charge_rack":
			# Rampa com três cargas cilíndricas amarelas e listra de perigo.
			_pad(o, 0.48)
			o.append(_p(_box(0.6, 0.05, 0.36), METAL, Vector3(0, 0.26, 0), Vector3(0, 0, 18)))
			o.append(_p(_box(0.06, 0.24, 0.3), DARK, Vector3(-0.22, 0.14, 0)))
			for z in [-0.12, 0.0, 0.12]:
				o.append(_p(_cyl(0.05, 0.05, 0.36, 10), Color(1.0, 0.82, 0.3), Vector3(0.02, 0.34, z), Vector3(0, 0, -72), 0.3))
		"ablation_laser_array":
			# Prato côncavo apontado para cima com emissor laranja no foco.
			_pad(o, 0.46)
			o.append(_p(_cyl(0.06, 0.08, 0.3, 10), METAL, Vector3(0, 0.2, 0)))
			o.append(_p(_cyl(0.34, 0.08, 0.12, 18), METAL, Vector3(0, 0.42, 0)))
			o.append(_p(_cyl(0.02, 0.02, 0.24, 6), DARK, Vector3(0, 0.6, 0)))
			o.append(_p(_sph(0.06), Color(1.0, 0.6, 0.25), Vector3(0, 0.74, 0), Vector3.ZERO, 1.0))
		"tug_anchor_launcher":
			# Âncora de três garras sobre um anel gravitacional verde-água.
			_pad(o, 0.48)
			o.append(_p(_torus(0.2, 0.3), Color(0.45, 0.95, 0.8), Vector3(0, 0.14, 0), Vector3.ZERO, 0.8))
			o.append(_p(_cyl(0.05, 0.05, 0.5, 8), METAL, Vector3(0, 0.38, 0)))
			for a in [0.0, 120.0, 240.0]:
				var d := Vector3(cos(deg_to_rad(a)), 0, sin(deg_to_rad(a)))
				o.append(_p(_cyl(0.03, 0.0, 0.26, 6), METAL, d * 0.1 + Vector3(0, 0.66, 0), Vector3(d.z * 50.0, 0, -d.x * 50.0)))
		"seismic_launcher":
			_pad(o, 0.5)
			for a in [45.0, 135.0, 225.0, 315.0]:
				var d := Vector3(cos(deg_to_rad(a)), 0, sin(deg_to_rad(a))) * 0.24
				o.append(_p(_cyl(0.03, 0.03, 0.6, 6), METAL, d * 0.7 + Vector3(0, 0.3, 0), Vector3(-d.z * 40.0, 0, d.x * 40.0)))
			o.append(_p(_box(0.3, 0.08, 0.3), DARK, Vector3(0, 0.56, 0)))
			o.append(_p(_cyl(0.13, 0.0, 0.42, 10), acc, Vector3(0, 0.3, 0), Vector3.ZERO, 0.4))
		"core_piercer_battery":
			_pad(o, 0.46)
			o.append(_p(_cyl(0.26, 0.18, 0.2), DARK, Vector3(0, 0.14, 0)))
			o.append(_p(_cyl(0.14, 0.0, 0.8, 10), METAL, Vector3(0, 0.64, 0)))
			for i in 3:
				o.append(_p(_torus(0.08 + 0.02 * float(2 - i), 0.13 + 0.03 * float(2 - i)), acc, Vector3(0, 0.36 + 0.16 * float(i), 0), Vector3.ZERO, 0.8))
		"repulsor_battery":
			_pad(o, 0.46)
			o.append(_p(_box(0.12, 0.3, 0.12), METAL, Vector3(0, 0.2, 0)))
			o.append(_p(_torus(0.2, 0.3), METAL, Vector3(0, 0.6, 0), Vector3(90, 0, 0)))
			o.append(_p(_sph(0.12), acc, Vector3(0, 0.6, 0), Vector3.ZERO, 1.0))
		"singularity_projector":
			_pad(o, 0.48)
			for a in [0.0, 120.0, 240.0]:
				var d := Vector3(cos(deg_to_rad(a)), 0, sin(deg_to_rad(a)))
				o.append(_p(_cyl(0.04, 0.02, 0.55, 6), METAL, d * 0.24 + Vector3(0, 0.3, 0), Vector3(-d.z * 25.0, 0, d.x * 25.0)))
			o.append(_p(_sph(0.17), Color(0.1, 0.05, 0.18), Vector3(0, 0.6, 0)))
			o.append(_p(_torus(0.22, 0.28), Color(0.8, 0.45, 1.0), Vector3(0, 0.6, 0), Vector3(70, 0, 0), 1.0))
		# ---------------- Economia
		"basic_mine":
			_pad(o, 0.5, Color(0.45, 0.38, 0.3))
			for a in [0.0, 120.0, 240.0]:
				var d := Vector3(cos(deg_to_rad(a)), 0, sin(deg_to_rad(a)))
				o.append(_p(_cyl(0.025, 0.025, 0.66, 6), METAL, d * 0.12 + Vector3(0, 0.36, 0), Vector3(-d.z * 12.0, 0, d.x * 12.0)))
			o.append(_p(_box(0.16, 0.1, 0.16), acc, Vector3(0, 0.7, 0), Vector3.ZERO, 0.3))
			o.append(_p(_cyl(0.06, 0.0, 0.3, 8), METAL, Vector3(0, 0.22, 0), Vector3(180, 0, 0)))
			o.append(_p(_sph(0.12, 0.14), Color(0.55, 0.45, 0.34), Vector3(0.3, 0.07, 0.12)))
			o.append(_p(_sph(0.09, 0.1), Color(0.95, 0.75, 0.3), Vector3(0.26, 0.11, -0.16), Vector3.ZERO, 0.4))
		"basic_reactor":
			_pad(o, 0.5)
			o.append(_p(_cyl(0.3, 0.2, 0.5, 18), Color(0.85, 0.87, 0.9), Vector3(-0.08, 0.32, 0)))
			o.append(_p(_torus(0.16, 0.22), acc, Vector3(-0.08, 0.58, 0), Vector3.ZERO, 0.6))
			o.append(_p(_dome(0.16), acc, Vector3(0.28, 0.08, 0.1), Vector3.ZERO, 0.9))
		"depot":
			_pad(o, 0.5)
			var cs := [Color(0.95, 0.65, 0.25), Color(0.3, 0.6, 0.95), Color(0.85, 0.3, 0.3), METAL]
			for i in 4:
				var x := (float(i % 2) - 0.5) * 0.36
				var z := (float(i / 2) - 0.5) * 0.3
				o.append(_p(_box(0.32, 0.18, 0.24), cs[i], Vector3(x, 0.17, z)))
			o.append(_p(_box(0.32, 0.18, 0.24), acc, Vector3(-0.1, 0.35, 0.0), Vector3(0, 20, 0)))
		"refinery":
			_pad(o, 0.5)
			o.append(_p(_cyl(0.15, 0.15, 0.4), METAL, Vector3(-0.18, 0.28, -0.1)))
			o.append(_p(_cyl(0.12, 0.12, 0.3), METAL, Vector3(0.16, 0.23, 0.12)))
			o.append(_p(_cyl(0.05, 0.05, 0.62), DARK, Vector3(0.18, 0.39, -0.18)))
			o.append(_p(_sph(0.06), acc, Vector3(0.18, 0.73, -0.18), Vector3.ZERO, 1.0))
			o.append(_p(_cyl(0.03, 0.03, 0.4, 6), acc, Vector3(0.0, 0.3, 0.0), Vector3(0, 30, 90)))
		# ---------------- Pesquisa
		"basic_laboratory":
			_pad(o, 0.5)
			o.append(_p(_cyl(0.36, 0.36, 0.12, 18), METAL, Vector3(0, 0.12, 0)))
			o.append(_p(_dome(0.32), Color(0.85, 0.8, 1.0), Vector3(0, 0.18, 0)))
			o.append(_p(_cyl(0.015, 0.015, 0.3, 6), DARK, Vector3(0.22, 0.4, 0.1)))
			o.append(_p(_sph(0.05), acc, Vector3(0.22, 0.56, 0.1), Vector3.ZERO, 1.0))
			o.append(_p(_torus(0.25, 0.3), acc, Vector3(0, 0.2, 0), Vector3.ZERO, 0.6))
		# ---------------- Suporte
		"auto_repairer":
			_pad(o, 0.46)
			o.append(_p(_box(0.16, 0.5, 0.16), Color(0.95, 0.8, 0.3), Vector3(0, 0.3, 0)))
			o.append(_p(_box(0.55, 0.07, 0.08), Color(0.95, 0.8, 0.3), Vector3(0.18, 0.56, 0)))
			o.append(_p(_cyl(0.008, 0.008, 0.24, 4), DARK, Vector3(0.42, 0.42, 0)))
			o.append(_p(_box(0.08, 0.06, 0.08), acc, Vector3(0.42, 0.28, 0), Vector3.ZERO, 0.6))
		"orbital_dock":
			_pad(o, 0.5)
			o.append(_p(_cyl(0.42, 0.42, 0.06, 20), METAL, Vector3(0, 0.11, 0)))
			o.append(_p(_torus(0.32, 0.38), acc, Vector3(0, 0.15, 0), Vector3.ZERO, 0.8))
			o.append(_p(_torus(0.3, 0.36), METAL, Vector3(0, 0.36, 0), Vector3(90, 0, 0)))
			o.append(_p(_prism(0.16, 0.22, 0.08), Color(0.95, 0.95, 1.0), Vector3(0.1, 0.25, 0), Vector3(0, 0, 0)))
		"radar":
			_pad(o, 0.42)
			o.append(_p(_cyl(0.04, 0.04, 0.46, 8), METAL, Vector3(0, 0.27, 0)))
			o.append(_p(_cyl(0.32, 0.05, 0.12, 18), Color(0.9, 0.92, 0.96), Vector3(0.06, 0.55, 0), Vector3(0, 0, -35)))
			o.append(_p(_sph(0.05), acc, Vector3(0.18, 0.65, 0), Vector3.ZERO, 1.0))
		"recon_satellite":
			_pad(o, 0.4)
			o.append(_p(_cyl(0.012, 0.012, 0.5, 4), DARK, Vector3(0, 0.3, 0)))
			o.append(_p(_box(0.14, 0.14, 0.14), METAL, Vector3(0, 0.62, 0)))
			for x in [-0.25, 0.25]:
				o.append(_p(_box(0.3, 0.02, 0.16), Color(0.25, 0.45, 0.95), Vector3(x, 0.62, 0), Vector3.ZERO, 0.3))
			o.append(_p(_sph(0.04), acc, Vector3(0, 0.72, 0), Vector3.ZERO, 1.0))
		"workshop":
			_pad(o, 0.5)
			o.append(_p(_box(0.62, 0.2, 0.42), METAL, Vector3(0, 0.18, 0)))
			for i in 3:
				o.append(_p(_prism(0.2, 0.16, 0.42), acc, Vector3(-0.2 + 0.2 * float(i), 0.36, 0), Vector3(0, 0, 0), 0.2))
			o.append(_p(_cyl(0.04, 0.04, 0.3), DARK, Vector3(0.24, 0.42, 0.14)))
		"campaign_arsenal":
			_pad(o, 0.5)
			o.append(_p(_dome(0.36), Color(0.55, 0.6, 0.45), Vector3(0, 0.08, 0)))
			o.append(_p(_box(0.2, 0.12, 0.06), DARK, Vector3(0.0, 0.14, 0.33)))
			o.append(_p(_cyl(0.012, 0.012, 0.5, 4), METAL, Vector3(0.2, 0.45, -0.1)))
			o.append(_p(_box(0.18, 0.11, 0.01), acc, Vector3(0.29, 0.63, -0.1), Vector3.ZERO, 0.4))
		"capacitor_bank":
			_pad(o, 0.5)
			for i in 4:
				var x := (float(i % 2) - 0.5) * 0.3
				var z := (float(i / 2) - 0.5) * 0.3
				o.append(_p(_cyl(0.1, 0.1, 0.42), METAL, Vector3(x, 0.29, z)))
				o.append(_p(_cyl(0.07, 0.07, 0.06), acc, Vector3(x, 0.53, z), Vector3.ZERO, 1.0))
		"logistics_center":
			_pad(o, 0.5)
			o.append(_p(_box(0.5, 0.24, 0.5), METAL, Vector3(0, 0.2, 0)))
			o.append(_p(_torus(0.26, 0.32), acc, Vector3(0, 0.36, 0), Vector3.ZERO, 0.7))
			o.append(_p(_cyl(0.08, 0.08, 0.3), Color(0.9, 0.92, 0.96), Vector3(0, 0.46, 0)))
		"manufacturing_complex":
			_pad(o, 0.5)
			o.append(_p(_box(0.66, 0.26, 0.4), METAL, Vector3(0, 0.21, 0)))
			for x in [-0.2, 0.0, 0.2]:
				o.append(_p(_cyl(0.05, 0.06, 0.34), DARK, Vector3(x, 0.5, -0.1)))
				o.append(_p(_sph(0.05), acc, Vector3(x, 0.7, -0.1), Vector3.ZERO, 0.8))
		"tactical_observatory":
			_pad(o, 0.48)
			o.append(_p(_cyl(0.3, 0.3, 0.2, 18), METAL, Vector3(0, 0.16, 0)))
			o.append(_p(_dome(0.3), Color(0.92, 0.93, 0.97), Vector3(0, 0.26, 0)))
			o.append(_p(_cyl(0.06, 0.08, 0.42, 10), DARK, Vector3(0.16, 0.48, 0), Vector3(0, 0, -50)))
			o.append(_p(_sph(0.05), acc, Vector3(0.32, 0.62, 0), Vector3.ZERO, 1.0))
		# ---------------- Defesa
		"shield_generator":
			_pad(o, 0.46)
			o.append(_p(_cyl(0.18, 0.06, 0.5, 10), METAL, Vector3(0, 0.3, 0)))
			o.append(_p(_sph(0.15), acc, Vector3(0, 0.66, 0), Vector3.ZERO, 1.0))
			o.append(_p(_torus(0.2, 0.25), acc, Vector3(0, 0.66, 0), Vector3(90, 0, 0), 0.6))
		"point_defense":
			_turret(o, acc, 2, 0.025, 0.42, 0.08, 55.0, 0.22)
		"decoy_launcher":
			_pad(o, 0.46)
			o.append(_p(_box(0.4, 0.14, 0.3), METAL, Vector3(0, 0.12, 0)))
			for i in 3:
				o.append(_p(_cyl(0.05, 0.05, 0.34, 8), DARK, Vector3(-0.12 + 0.12 * float(i), 0.32, 0), Vector3(-20 + 20 * float(i), 0, 0)))
				o.append(_p(_sph(0.05), acc, Vector3(-0.12 + 0.12 * float(i), 0.5, 0.06 * float(i - 1)), Vector3.ZERO, 0.8))
		"dispersion_field":
			_pad(o, 0.5)
			for a in [90.0, 210.0, 330.0]:
				var d := Vector3(cos(deg_to_rad(a)), 0, sin(deg_to_rad(a))) * 0.28
				o.append(_p(_cyl(0.06, 0.0, 0.5, 8), METAL, d + Vector3(0, 0.3, 0)))
				o.append(_p(_sph(0.045), acc, d + Vector3(0, 0.58, 0), Vector3.ZERO, 1.0))
			o.append(_p(_torus(0.26, 0.31), acc, Vector3(0, 0.36, 0), Vector3.ZERO, 0.7))
		"gravity_lens":
			_pad(o, 0.44)
			o.append(_p(_cyl(0.06, 0.06, 0.3, 8), METAL, Vector3(0, 0.2, 0)))
			o.append(_p(_torus(0.26, 0.36), Color(0.3, 0.32, 0.5), Vector3(0, 0.6, 0)))
			o.append(_p(_torus(0.12, 0.18), acc, Vector3(0, 0.6, 0), Vector3(90, 0, 0), 0.9))
			o.append(_p(_sph(0.07), Color(0.95, 0.95, 1.0), Vector3(0, 0.6, 0), Vector3.ZERO, 1.0))
		"orbital_defense_platform":
			_pad(o, 0.4)
			o.append(_p(_cyl(0.02, 0.02, 0.5, 4), DARK, Vector3(0, 0.3, 0)))
			o.append(_p(_cyl(0.4, 0.34, 0.08, 6), METAL, Vector3(0, 0.6, 0)))
			for a in [0.0, 120.0, 240.0]:
				var d := Vector3(cos(deg_to_rad(a)), 0, sin(deg_to_rad(a))) * 0.28
				o.append(_p(_sph(0.06), acc, d + Vector3(0, 0.67, 0), Vector3.ZERO, 0.8))
		"reactive_armor":
			for i in 7:
				var a := TAU * float(i) / 6.0
				var d := Vector3.ZERO if i == 6 else Vector3(cos(a), 0, sin(a)) * 0.26
				o.append(_p(_cyl(0.14, 0.14, 0.14 + 0.06 * float(i % 3), 6), acc if i == 6 else METAL, d + Vector3(0, 0.08, 0), Vector3.ZERO, 0.3 if i == 6 else 0.0))
		"defense_bastion":
			_pad(o, 0.52)
			for i in 6:
				var a := TAU * float(i) / 6.0
				o.append(_p(_box(0.3, 0.26, 0.1), METAL, Vector3(cos(a), 0, sin(a)) * 0.34 + Vector3(0, 0.17, 0), Vector3(0, -rad_to_deg(a) + 90.0, 0)))
			o.append(_p(_cyl(0.16, 0.18, 0.4, 8), DARK, Vector3(0, 0.28, 0)))
			o.append(_p(_sph(0.09), acc, Vector3(0, 0.52, 0), Vector3.ZERO, 0.8))
		# ---------------- Exclusivas dos arquétipos novos
		"tidal_lens":
			# Lente de maré: dois anéis cruzados sobre um pilar, núcleo violeta.
			_pad(o, 0.5)
			o.append(_p(_cyl(0.08, 0.1, 0.36, 8), METAL, Vector3(0, 0.22, 0)))
			o.append(_p(_torus(0.3, 0.38), Color(0.32, 0.28, 0.55), Vector3(0, 0.66, 0)))
			o.append(_p(_torus(0.2, 0.26), acc, Vector3(0, 0.66, 0), Vector3(90, 0, 0), 0.9))
			o.append(_p(_torus(0.2, 0.26), acc, Vector3(0, 0.66, 0), Vector3(0, 0, 90), 0.9))
			o.append(_p(_sph(0.09), Color(0.78, 0.6, 1.0), Vector3(0, 0.66, 0), Vector3.ZERO, 1.4))
		"plunder_dock":
			# Doca de pilhagem: plataforma com guindaste e um casco atracado.
			_pad(o, 0.52)
			o.append(_p(_box(0.62, 0.12, 0.34), METAL, Vector3(0, 0.1, 0)))
			o.append(_p(_cyl(0.035, 0.035, 0.56, 6), DARK, Vector3(-0.24, 0.42, -0.1)))
			o.append(_p(_box(0.42, 0.04, 0.05), DARK, Vector3(-0.05, 0.7, -0.1)))
			o.append(_p(_prism(0.16, 0.42, 0.14), Color(0.82, 0.55, 0.3), Vector3(0.08, 0.28, 0.06), Vector3(0, 0, -90)))
			o.append(_p(_sph(0.045), acc, Vector3(0.16, 0.64, -0.1), Vector3.ZERO, 1.0))
		"crystal_resonator":
			# Ressonador cristalino: drusa de prismas cianos em volta de um cristal alto.
			_pad(o, 0.48)
			o.append(_p(_cyl(0.08, 0.0, 0.7, 6), Color(0.55, 0.95, 1.0), Vector3(0, 0.42, 0), Vector3.ZERO, 1.1))
			for i in 5:
				var a := TAU * float(i) / 5.0
				var d := Vector3(cos(a), 0, sin(a)) * 0.22
				o.append(_p(_cyl(0.05, 0.0, 0.34 + 0.06 * float(i % 2), 6), acc, d + Vector3(0, 0.24, 0), Vector3(rad_to_deg(sin(a)) * 0.35, 0, -rad_to_deg(cos(a)) * 0.35), 0.8))
		"siege_magazine":
			# Paiol de cerco: casamata blindada com projéteis empilhados.
			_pad(o, 0.5)
			o.append(_p(_box(0.56, 0.22, 0.4), DARK, Vector3(0, 0.15, 0)))
			o.append(_p(_prism(0.6, 0.14, 0.44), METAL, Vector3(0, 0.33, 0)))
			for i in 3:
				var x := -0.16 + 0.16 * float(i)
				o.append(_p(_cyl(0.05, 0.05, 0.22, 8), Color(0.85, 0.7, 0.35), Vector3(x, 0.15, 0.26), Vector3(90, 0, 0)))
				o.append(_p(_sph(0.05), acc, Vector3(x, 0.15, 0.38), Vector3.ZERO, 0.9))
		"rogue_thruster":
			# Propulsor do errante: tubeira larga com chama azul e anel de estabilização.
			_pad(o, 0.5)
			o.append(_p(_cyl(0.2, 0.26, 0.24, 12), DARK, Vector3(0, 0.16, 0)))
			o.append(_p(_cyl(0.3, 0.14, 0.42, 14), METAL, Vector3(0, 0.48, 0)))
			o.append(_p(_torus(0.27, 0.33), acc, Vector3(0, 0.36, 0), Vector3.ZERO, 0.6))
			o.append(_p(_cyl(0.26, 0.0, 0.5, 12), Color(0.45, 0.8, 1.0), Vector3(0, 0.94, 0), Vector3.ZERO, 1.6))
		_:
			# Estrutura sem modelo próprio: bloco com a cor da categoria.
			_pad(o, 0.46)
			o.append(_p(_box(0.42, 0.3, 0.42), METAL, Vector3(0, 0.23, 0)))
			o.append(_p(_sph(0.08), acc, Vector3(0, 0.44, 0), Vector3.ZERO, 0.8))
	return o


## Destroços de uma estrutura destruída: blocos escuros tombados e uma brasa.
static func _rubble(root: Node3D, seed_v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	for i in 5:
		var mi := MeshInstance3D.new()
		mi.mesh = _box(rng.randf_range(0.1, 0.24), rng.randf_range(0.05, 0.12), rng.randf_range(0.1, 0.22))
		mi.material_override = _mat(Color(0.28, 0.26, 0.25), 0.0)
		mi.position = Vector3(rng.randf_range(-0.25, 0.25), 0.05, rng.randf_range(-0.25, 0.25))
		mi.rotation = Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5))
		root.add_child(mi)
	var ember := MeshInstance3D.new()
	ember.mesh = _sph(0.05)
	ember.material_override = _mat(Color(1.0, 0.45, 0.15), 1.0)
	ember.position = Vector3(0.05, 0.06, 0.0)
	root.add_child(ember)
