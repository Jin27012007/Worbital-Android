class_name VoxelPlanet
extends MeshInstance3D
## Planeta visual em voxels, destrutível: crosta, manto, núcleo externo e interno.
## O estado de dano vem do domínio (crateras + fração do núcleo + eliminado), então a malha é
## reconstruída de forma determinística a partir do save; nada aqui altera a simulação.

const N := 12                      # voxels por raio
const CRUST := 0.78                # d/R acima disto: crosta
const MANTLE := 0.42               # manto entre MANTLE e CRUST
const OUTER_CORE := 0.2            # núcleo externo entre OUTER_CORE e MANTLE; abaixo, interno
const SHADER := preload("res://shaders/voxel_planet.gdshader")

var radius: float = 1.0
var voxel: float = 1.0
var seed_value: int = 0
var _side := 2 * N + 1
var _solid := PackedByteArray()
var _base := PackedByteArray()     # sólido intacto (relevo da superfície)
var _mat: ShaderMaterial
var _sig := ""
var last_removed: PackedVector3Array = PackedVector3Array()  # centros removidos na última reconstrução
var last_removed_layers: PackedByteArray = PackedByteArray()


func setup(p_radius: float, pdef: PlanetDefinition, p_seed: int) -> void:
	radius = p_radius
	voxel = radius / float(N)
	seed_value = p_seed
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("radius", radius)
	_mat.set_shader_parameter("seed", float(absi(p_seed) % 997) * 0.37)
	apply_palette(_mat, pdef)
	material_override = _mat
	# Relevo: a superfície varia ±0,6 voxel por ruído determinístico (montanhas e vales).
	var noise := FastNoiseLite.new()
	noise.seed = p_seed
	noise.frequency = 1.6
	_base.resize(_side * _side * _side)
	for x in _side:
		for y in _side:
			for z in _side:
				var c := Vector3(x - N, y - N, z - N)
				var d := c.length()
				var dir := c / maxf(d, 0.001)
				var relief := 0.6 * noise.get_noise_3dv(dir * 1.0)
				_base[_idx(x, y, z)] = 1 if d <= float(N) - 0.35 + relief else 0
	_solid = _base.duplicate()
	_rebuild()


## Paleta e propriedades de superfície pela composição e ficha física do planeta.
static func apply_palette(m: ShaderMaterial, pdef: PlanetDefinition) -> void:
	var base := pdef.base_color
	var accent := pdef.accent_color
	var land_a := accent.darkened(0.25)
	var land_b := base.lerp(Color(0.45, 0.36, 0.26), 0.5)
	var peak := Color(0.82, 0.82, 0.8)
	var water := Color(0.06, 0.22, 0.5)
	var water_level := clampf(float(pdef.water_coverage_pct) / 100.0, 0.0, 0.9) * 0.62
	var ice := 0.1
	var metallic := 0.0
	var lava := 0.0
	var mantle := Color(0.42, 0.15, 0.08)
	match String(pdef.composition):
		"rocky":
			land_a = Color(0.22, 0.45, 0.2)
			land_b = Color(0.55, 0.46, 0.3)
			water = base.darkened(0.45)
		"volcanic":
			land_a = Color(0.22, 0.16, 0.14)
			land_b = base.darkened(0.35)
			peak = Color(0.35, 0.3, 0.28)
			lava = 1.0
			ice = 0.0
			mantle = Color(0.5, 0.14, 0.06)
		"metallic":
			land_a = Color(0.5, 0.5, 0.52)
			land_b = Color(0.62, 0.5, 0.36)
			peak = Color(0.8, 0.78, 0.74)
			metallic = 0.75
			ice = 0.04
		"icy":
			land_a = Color(0.78, 0.88, 0.98)
			land_b = Color(0.55, 0.72, 0.9)
			peak = Color(0.96, 0.98, 1.0)
			water = Color(0.25, 0.45, 0.7)
			water_level = 0.22
			ice = 0.35
			mantle = Color(0.2, 0.25, 0.35)
		"oceanic":
			land_a = Color(0.2, 0.55, 0.35)
			land_b = Color(0.75, 0.7, 0.5)
			water = Color(0.04, 0.24, 0.45)
		"carbonaceous":
			land_a = Color(0.16, 0.14, 0.16)
			land_b = accent.darkened(0.55)
			peak = accent.darkened(0.2)
			ice = 0.0
			mantle = Color(0.3, 0.12, 0.25)
	if pdef.temperature_c > 60:
		ice = 0.0
	elif pdef.temperature_c < -60:
		ice = maxf(ice, 0.25)
	m.set_shader_parameter("land_a", land_a)
	m.set_shader_parameter("land_b", land_b)
	m.set_shader_parameter("peak", peak)
	m.set_shader_parameter("water", water)
	m.set_shader_parameter("water_level", water_level)
	m.set_shader_parameter("ice_caps", ice)
	m.set_shader_parameter("metallic_surface", metallic)
	m.set_shader_parameter("lava_surface", lava)
	m.set_shader_parameter("mantle", mantle)


func _idx(x: int, y: int, z: int) -> int:
	return (x * _side + y) * _side + z


## Direção da cratera: longitude vem do domínio (ângulo local); a latitude é decorativa, estável por índice.
static func crater_dir(angle: float, index: int) -> Vector3:
	var lat := deg_to_rad(float((index * 37) % 50) - 25.0)
	return Vector3(cos(lat) * cos(angle), sin(lat), cos(lat) * sin(angle))


## Reconstrói a malha a partir do dano público. Devolve true se mudou.
func apply_damage(craters: Array, core_frac: float, destroyed: bool) -> bool:
	var sig := "%d|%s|%d|%s" % [craters.size(), str(craters[-1]) if craters.size() > 0 else "", int(core_frac * 20.0), destroyed]
	if sig == _sig:
		return false
	_sig = sig
	var before := _solid
	_solid = _base.duplicate()
	var wound := 1.0 + 0.9 * (1.0 - clampf(core_frac, 0.0, 1.0))  # crateras mais fundas com o núcleo ferido
	var i := 0
	for c in craters:
		var dir := crater_dir(float(c["angle"]), i)
		i += 1
		var rc := (1.3 + 0.8 * float(c.get("size", 1))) * wound
		var center := dir * (float(N) - rc * 0.35)
		_carve_sphere(center, rc)
	# Núcleo muito ferido: uma fenda profunda a partir da última cratera expõe o manto e o núcleo.
	if core_frac < 0.4 and not craters.is_empty():
		var d := crater_dir(float(craters[-1]["angle"]), craters.size() - 1)
		var depth := lerpf(float(N) * 0.55, float(N) * 0.15, clampf((0.4 - core_frac) / 0.4, 0.0, 1.0))
		var steps := 6
		for k in steps + 1:
			var r := lerpf(float(N), depth, float(k) / float(steps))
			_carve_sphere(d * r, 2.2)
	if destroyed:
		_shatter()
	# Voxels que saíram nesta atualização: viram destroços na vista.
	last_removed = PackedVector3Array()
	last_removed_layers = PackedByteArray()
	if before.size() == _solid.size():
		for x in _side:
			for y in _side:
				for z in _side:
					var k := _idx(x, y, z)
					if before[k] == 1 and _solid[k] == 0:
						var c := Vector3(x - N, y - N, z - N)
						last_removed.append(c * voxel)
						last_removed_layers.append(_layer_of(c))
	_mat.set_shader_parameter("heat", 1.0 + 0.6 * (1.0 - clampf(core_frac, 0.0, 1.0)))
	_rebuild()
	return true


func _carve_sphere(center: Vector3, r: float) -> void:
	var lo := Vector3i(floori(center.x - r), floori(center.y - r), floori(center.z - r))
	var hi := Vector3i(ceili(center.x + r), ceili(center.y + r), ceili(center.z + r))
	var r2 := r * r
	for x in range(maxi(lo.x, -N), mini(hi.x, N) + 1):
		for y in range(maxi(lo.y, -N), mini(hi.y, N) + 1):
			for z in range(maxi(lo.z, -N), mini(hi.z, N) + 1):
				if Vector3(x, y, z).distance_squared_to(center) <= r2:
					_solid[_idx(x + N, y + N, z + N)] = 0


## Planeta destruído: o núcleo explode e sobram fragmentos irregulares da crosta e do manto.
func _shatter() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value + 7
	noise.frequency = 0.22
	for x in _side:
		for y in _side:
			for z in _side:
				var k := _idx(x, y, z)
				if _solid[k] == 0:
					continue
				var c := Vector3(x - N, y - N, z - N)
				var d := c.length() / float(N)
				if d < MANTLE + 0.05 or noise.get_noise_3dv(c) > -0.05:
					_solid[k] = 0


func _layer_of(c: Vector3) -> int:
	var d := c.length() / float(N)
	if d > CRUST:
		return 0
	if d > MANTLE:
		return 1
	if d > OUTER_CORE:
		return 2
	return 3


func _is_solid(x: int, y: int, z: int) -> bool:
	if x < 0 or y < 0 or z < 0 or x >= _side or y >= _side or z >= _side:
		return false
	return _solid[_idx(x, y, z)] == 1


const _DIRS := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]


## Só as faces expostas viram geometria (a malha de um planeta intacto tem ~3 mil quads).
func _rebuild() -> void:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var h := voxel * 0.5
	for x in _side:
		for y in _side:
			for z in _side:
				if _solid[_idx(x, y, z)] == 0:
					continue
				var c := Vector3(x - N, y - N, z - N)
				var layer := _layer_of(c)
				var rnd := float(((x * 73856093) ^ (y * 19349663) ^ (z * 83492791)) & 255) / 255.0
				var col := Color(float(layer) / 3.0, rnd, 0.0, 1.0)
				var center := c * voxel
				for d: Vector3i in _DIRS:
					if _is_solid(x + d.x, y + d.y, z + d.z):
						continue
					var n := Vector3(d)
					# Dois eixos tangentes da face.
					var u := Vector3(n.y, n.z, n.x)
					var v := n.cross(u)
					var base := verts.size()
					var fc := center + n * h
					verts.append(fc + (-u - v) * h)
					verts.append(fc + (u - v) * h)
					verts.append(fc + (u + v) * h)
					verts.append(fc + (-u + v) * h)
					for q in 4:
						norms.append(n)
						cols.append(col)
					uvs.append(Vector2(0, 0))
					uvs.append(Vector2(1, 0))
					uvs.append(Vector2(1, 1))
					uvs.append(Vector2(0, 1))
					# Ordem anti-horária vista de fora (Godot: frente = horário na tela, então invertemos).
					idx.append_array([base, base + 2, base + 1, base, base + 3, base + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	if verts.size() > 0:
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = am


func solid_count() -> int:
	var n := 0
	for b in _solid:
		n += b
	return n
