class_name ArenaGenerator
extends RefCounted
## Gerador reproduzível de arenas (GERACAO_PROCEDURAL P0, DINAMICA_ORBITAL §10).
## A partir de um cenário-base e de uma seed, sorteia estrela, planetas do catálogo (dois no duelo,
## até 7 na partida customizada, com neutros),
## órbitas, luas, cinturão de asteroides e planetoide, e valida legibilidade e justiça.
## A mesma (cenário-base, seed) gera sempre a mesma arena: o save guarda apenas a seed.

const MAX_ATTEMPTS: int = 12
const MIN_ORBIT_GAP_UW: float = 70.0
const REFERENCE_RADIUS_UW: float = 600.0
const REFERENCE_PERIOD_TICKS: float = 5400.0

static var _cache: Dictionary = {}


## Cenário efetivo da partida: o do catálogo ou a arena gerada a partir dele.
## `participants` (2–5, humano incluso) e `neutrals` (planetas sem dono) customizam a arena;
## com 2 e 0 a geração é a do duelo.
static func resolve(catalog: ContentCatalog, scenario_id: StringName, arena_seed: int,
		participants: int = 2, neutrals: int = 0) -> ScenarioDefinition:
	var base := catalog.scenario(scenario_id)
	if base == null or arena_seed < 0:
		return base
	participants = clampi(participants, 2, ScenarioDefinition.MAX_PARTICIPANTS)
	neutrals = clampi(neutrals, 0, ScenarioDefinition.MAX_PLANETS - participants)
	var key := "%s|%s|%d|%d|%d" % [catalog.content_hash, scenario_id, arena_seed, participants, neutrals]
	if not _cache.has(key):
		_cache[key] = generate(catalog, base, arena_seed, participants, neutrals)
	return _cache[key]


## Período controlado pela 3ª lei de Kepler a partir do raio (inteiro de ticks).
static func kepler_period(radius_uw: float) -> int:
	return int(round(REFERENCE_PERIOD_TICKS * pow(radius_uw / REFERENCE_RADIUS_UW, 1.5)))


static func generate(catalog: ContentCatalog, base: ScenarioDefinition, arena_seed: int,
		participants: int = 2, neutrals: int = 0) -> ScenarioDefinition:
	var custom := participants != 2 or neutrals != 0
	for attempt in MAX_ATTEMPTS:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("arena:%d:%d" % [arena_seed, attempt]) if not custom else \
			hash("arena:%d:%d:%d:%d" % [arena_seed, participants, neutrals, attempt])
		var s := _roll(catalog, base, rng) if not custom else _roll_custom(catalog, base, rng, participants, neutrals)
		if validate(catalog, s).is_valid():
			return s
	# Sem arena válida: usa o cenário-base (nunca deixa a partida sem mapa).
	return base


static func _ids_of(catalog: ContentCatalog, script: Script, filter: Callable = Callable()) -> Array[StringName]:
	var out: Array[StringName] = []
	for id in catalog.ids_of(script):
		if not filter.is_valid() or filter.call(catalog.get_definition(id)):
			out.append(id)
	return out


static func _pick(rng: RandomNumberGenerator, ids: Array[StringName]) -> StringName:
	return ids[rng.randi_range(0, ids.size() - 1)] if not ids.is_empty() else &""


static func _roll(catalog: ContentCatalog, base: ScenarioDefinition, rng: RandomNumberGenerator) -> ScenarioDefinition:
	var s := base.duplicate(false) as ScenarioDefinition
	# Cópias explícitas dos sub-recursos: o cenário-base do catálogo nunca é alterado.
	var copies: Array[Resource] = []
	for src in base.planet_setups():
		var c := ScenarioPlanetSetup.new()
		for prop in ["planet_definition_id", "orbit_radius_uw", "period_ticks", "initial_phase_rad",
				"participant_kind", "faction_archetype_id", "ai_profile_id"]:
			c.set(prop, src.get(prop))
		copies.append(c)
	s.planets = copies
	s.event_definition_ids = base.event_definition_ids.duplicate()
	var stars := _ids_of(catalog, StarDefinition)
	s.star_definition_id = _pick(rng, stars)
	var planet_ids := _ids_of(catalog, PlanetDefinition, func(d): return not (d as PlanetDefinition).tags.has("arena.excluded"))
	var a := _pick(rng, planet_ids)
	planet_ids.erase(a)
	var b := _pick(rng, planet_ids)
	var inner_r := snappedf(rng.randf_range(530.0, 680.0), 5.0)
	var outer_r := snappedf(inner_r + rng.randf_range(355.0, 565.0), 5.0)
	var phase := rng.randf_range(0.0, TAU)
	# O lado que recebe a órbita interna é sorteado (nenhum lado é sempre favorecido).
	var human_inner := rng.randi_range(0, 1) == 0
	var setups := s.planet_setups()
	var human := setups[0]
	var ai := setups[1]
	human.planet_definition_id = a
	ai.planet_definition_id = b
	human.orbit_radius_uw = inner_r if human_inner else outer_r
	ai.orbit_radius_uw = outer_r if human_inner else inner_r
	human.period_ticks = kepler_period(human.orbit_radius_uw)
	ai.period_ticks = kepler_period(ai.orbit_radius_uw)
	human.initial_phase_rad = phase
	ai.initial_phase_rad = phase + rng.randf_range(1.6, 2.6) * (1.0 if rng.randi_range(0, 1) == 0 else -1.0)
	var bodies: Array[Resource] = []
	# Luas: mesma quantidade para os dois lados (0 ou 1), dentro da esfera de Hill.
	var moon_ids := _ids_of(catalog, MinorBodyDefinition, func(d): return (d as MinorBodyDefinition).kind == MinorBodyDefinition.KIND_MOON)
	var moons := rng.randi_range(0, 1) if not moon_ids.is_empty() else 0
	if moons > 0:
		var star_def := catalog.star(s.star_definition_id)
		var planned := []
		for i in 2:
			var pdef := catalog.planet(setups[i].planet_definition_id)
			var moon_id := _pick(rng, moon_ids)
			var bounds := moon_orbit_bounds(pdef, catalog.minor_body(moon_id), setups[i].orbit_radius_uw, star_def)
			if bounds.x > bounds.y:
				planned.clear()
				break
			planned.append([i, moon_id, snappedf(rng.randf_range(bounds.x, bounds.y), 0.5)])
		for m in planned:
			var bs := ScenarioBodySetup.new()
			bs.body_definition_id = m[1]
			bs.parent = "planet:%d" % m[0]
			bs.orbit_radius_uw = m[2]
			bs.period_ticks = rng.randi_range(9, 14) * 120
			bs.initial_phase_rad = rng.randf_range(0.0, TAU)
			bodies.append(bs)
	# Cinturão entre as órbitas: 2 a 4 asteroides espaçados.
	var asteroid_ids := _ids_of(catalog, MinorBodyDefinition, func(d): return (d as MinorBodyDefinition).kind == MinorBodyDefinition.KIND_ASTEROID)
	var belt_r := snappedf((inner_r + outer_r) * 0.5, 5.0)
	var count := rng.randi_range(2, 4) if not asteroid_ids.is_empty() else 0
	var start := rng.randf_range(0.0, TAU)
	for i in count:
		var bs := ScenarioBodySetup.new()
		bs.body_definition_id = _pick(rng, asteroid_ids)
		bs.parent = "star"
		bs.orbit_radius_uw = belt_r + rng.randf_range(-22.0, 22.0)
		bs.period_ticks = kepler_period(bs.orbit_radius_uw)
		bs.initial_phase_rad = start + TAU * float(i) / float(count) + rng.randf_range(-0.3, 0.3)
		bodies.append(bs)
	# Planetoide neutro na órbita externa (objetivo disputado do modo de controle).
	var planetoid_ids := _ids_of(catalog, MinorBodyDefinition, func(d): return (d as MinorBodyDefinition).kind == MinorBodyDefinition.KIND_PLANETOID)
	if not planetoid_ids.is_empty():
		var bs := ScenarioBodySetup.new()
		bs.body_definition_id = _pick(rng, planetoid_ids)
		bs.parent = "star"
		bs.orbit_radius_uw = snappedf(outer_r + rng.randf_range(280.0, 435.0), 5.0)
		bs.period_ticks = kepler_period(bs.orbit_radius_uw)
		bs.initial_phase_rad = rng.randf_range(0.0, TAU)
		bodies.append(bs)
	s.minor_bodies = bodies
	s.initial_phase_jitter_rad = 0.0
	return s


## Arena customizada: `participants` planetas com dono (humano no índice 0) e `neutrals` sem dono.
## Órbitas espaçadas a partir da estrela; quem fica em cada órbita é sorteado (ninguém tem a interna
## garantida); fases dos participantes espalhadas em volta da estrela.
static func _roll_custom(catalog: ContentCatalog, base: ScenarioDefinition, rng: RandomNumberGenerator,
		participants: int, neutrals: int) -> ScenarioDefinition:
	var s := base.duplicate(false) as ScenarioDefinition
	s.event_definition_ids = base.event_definition_ids.duplicate()
	var stars := _ids_of(catalog, StarDefinition)
	s.star_definition_id = _pick(rng, stars)
	var total := participants + neutrals
	var radii: Array[float] = []
	var r := snappedf(rng.randf_range(530.0, 615.0), 5.0)
	# Sistemas cheios (até 16 planetas) usam órbitas mais juntas para a região não explodir;
	# o mínimo (200) ainda deixa espaço para o cinturão longe das duas órbitas vizinhas.
	var step_lo := 245.0 if total <= 7 else 200.0
	var step_hi := 300.0 if total <= 7 else 230.0
	for i in total:
		radii.append(r)
		r = snappedf(r + rng.randf_range(step_lo, step_hi), 5.0)
	# Sorteio de órbitas: embaralhamento de Fisher–Yates com o RNG da arena.
	var slots: Array = range(total)
	for i in range(total - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = slots[i]
		slots[i] = slots[j]
		slots[j] = t
	var planet_ids := _ids_of(catalog, PlanetDefinition, func(d): return not (d as PlanetDefinition).tags.has("arena.excluded"))
	var pool := planet_ids.duplicate()
	var src := base.planet_setups()
	var setups: Array[Resource] = []
	var phase0 := rng.randf_range(0.0, TAU)
	for i in total:
		var c := ScenarioPlanetSetup.new()
		var template: ScenarioPlanetSetup = src[0] if i == 0 else src[mini(1, src.size() - 1)]
		if i < participants:
			for prop in ["participant_kind", "faction_archetype_id", "ai_profile_id"]:
				c.set(prop, template.get(prop))
			c.initial_phase_rad = phase0 + TAU * float(i) / float(participants) + rng.randf_range(-0.35, 0.35)
		else:
			c.participant_kind = ScenarioDefinition.KIND_NEUTRAL
			c.initial_phase_rad = rng.randf_range(0.0, TAU)
		if pool.is_empty():
			pool = planet_ids.duplicate()
		var pid := _pick(rng, pool)
		pool.erase(pid)
		c.planet_definition_id = pid
		c.orbit_radius_uw = radii[slots[i]]
		c.period_ticks = kepler_period(c.orbit_radius_uw)
		setups.append(c)
	s.planets = setups
	var bodies: Array[Resource] = []
	# Luas: mesma quantidade para todos os participantes (0 ou 1), dentro da esfera de Hill.
	var moon_ids := _ids_of(catalog, MinorBodyDefinition, func(d): return (d as MinorBodyDefinition).kind == MinorBodyDefinition.KIND_MOON)
	if not moon_ids.is_empty() and rng.randi_range(0, 1) == 1:
		var star_def := catalog.star(s.star_definition_id)
		var planned := []
		for i in participants:
			var ps := setups[i] as ScenarioPlanetSetup
			var moon_id := _pick(rng, moon_ids)
			var bounds := moon_orbit_bounds(catalog.planet(ps.planet_definition_id), catalog.minor_body(moon_id), ps.orbit_radius_uw, star_def)
			if bounds.x > bounds.y:
				planned.clear()
				break
			planned.append([i, moon_id, snappedf(rng.randf_range(bounds.x, bounds.y), 0.5)])
		for m in planned:
			var bs := ScenarioBodySetup.new()
			bs.body_definition_id = m[1]
			bs.parent = "planet:%d" % m[0]
			bs.orbit_radius_uw = m[2]
			bs.period_ticks = rng.randi_range(9, 14) * 120
			bs.initial_phase_rad = rng.randf_range(0.0, TAU)
			bodies.append(bs)
	# Cinturão entre duas órbitas vizinhas sorteadas: 2 a 4 asteroides por participante (até 8).
	var asteroid_ids := _ids_of(catalog, MinorBodyDefinition, func(d): return (d as MinorBodyDefinition).kind == MinorBodyDefinition.KIND_ASTEROID)
	if not asteroid_ids.is_empty():
		var k := rng.randi_range(0, total - 2)
		var belt_r := snappedf((radii[k] + radii[k + 1]) * 0.5, 5.0)
		var count := mini(8, rng.randi_range(2, 4) + participants - 2)
		var start := rng.randf_range(0.0, TAU)
		for i in count:
			var bs := ScenarioBodySetup.new()
			bs.body_definition_id = _pick(rng, asteroid_ids)
			bs.parent = "star"
			bs.orbit_radius_uw = belt_r + rng.randf_range(-17.0, 17.0)
			bs.period_ticks = kepler_period(bs.orbit_radius_uw)
			bs.initial_phase_rad = start + TAU * float(i) / float(count) + rng.randf_range(-0.2, 0.2)
			bodies.append(bs)
	# Planetoide neutro além da última órbita (objetivo do modo de controle).
	var outer := radii[total - 1]
	var planetoid_ids := _ids_of(catalog, MinorBodyDefinition, func(d): return (d as MinorBodyDefinition).kind == MinorBodyDefinition.KIND_PLANETOID)
	if not planetoid_ids.is_empty():
		var bs := ScenarioBodySetup.new()
		bs.body_definition_id = _pick(rng, planetoid_ids)
		bs.parent = "star"
		bs.orbit_radius_uw = snappedf(outer + rng.randf_range(250.0, 335.0), 5.0)
		bs.period_ticks = kepler_period(bs.orbit_radius_uw)
		bs.initial_phase_rad = rng.randf_range(0.0, TAU)
		bodies.append(bs)
		outer = bs.orbit_radius_uw
	s.minor_bodies = bodies
	# A região cresce com o sistema (margens exigidas pela validação).
	s.region_radius_uw = maxf(base.region_radius_uw, snappedf(outer + 420.0, 50.0))
	s.initial_phase_jitter_rad = 0.0
	return s


## Faixa de órbita de lua: acima do topo da atmosfera do planeta e dentro de 95% da esfera de Hill.
static func moon_orbit_bounds(pdef: PlanetDefinition, moon: MinorBodyDefinition, planet_orbit_uw: float, star: StarDefinition) -> Vector2:
	var hill := planet_orbit_uw * pow(pdef.base_mass_um / (3.0 * star.base_mass_um), 1.0 / 3.0)
	var atm := PlanetDefinition.ATMOSPHERE_HEIGHT_FRACTION if pdef.atmosphere_pressure_atm > 0.0 else 0.0
	return Vector2(pdef.base_radius_uw * (1.0 + atm) + moon.base_radius_uw + 4.0, hill * 0.95)


## Validação de legibilidade e justiça: órbitas separadas, dentro da região, luas estáveis
## (dentro de 60% da esfera de Hill e fora da atmosfera), mesmas luas e slots para os dois lados.
static func validate(catalog: ContentCatalog, s: ScenarioDefinition) -> ValidationResult:
	var r := ValidationResult.new()
	var star := catalog.star(s.star_definition_id)
	if star == null:
		r.add_error(&"ERR_BROKEN_REFERENCE", "arena.star")
		return r
	var setups := s.planet_setups()
	var radii: Array[float] = []
	for setup in setups:
		var pdef := catalog.planet(setup.planet_definition_id)
		if setup.orbit_radius_uw - pdef.base_radius_uw < star.base_radius_uw + MIN_ORBIT_GAP_UW:
			r.add_error(&"ERR_ARENA_TOO_CLOSE_TO_STAR", "arena.planets")
		radii.append(setup.orbit_radius_uw)
	# Justiça entre participantes (neutros fora): mesmos slots e mesma quantidade de luas.
	var owned: Array[int] = []
	for i in setups.size():
		if setups[i].participant_kind != ScenarioDefinition.KIND_NEUTRAL:
			owned.append(i)
	for i in owned:
		if catalog.planet(setups[i].planet_definition_id).build_slots != catalog.planet(setups[owned[0]].planet_definition_id).build_slots:
			r.add_error(&"ERR_ARENA_UNFAIR", "arena.slots")
	var moons_per_planet := []
	moons_per_planet.resize(setups.size())
	moons_per_planet.fill(0)
	for bs in s.body_setups():
		var bdef := catalog.minor_body(bs.body_definition_id)
		var pi := bs.parent_planet_index()
		if pi >= 0:
			moons_per_planet[pi] += 1
			var pdef := catalog.planet(setups[pi].planet_definition_id)
			var bounds := moon_orbit_bounds(pdef, bdef, setups[pi].orbit_radius_uw, star)
			if bs.orbit_radius_uw < bounds.x - 0.01 or bs.orbit_radius_uw > bounds.y + 0.01:
				r.add_error(&"ERR_ARENA_UNSTABLE_MOON", "arena.moon")
		else:
			if bs.orbit_radius_uw + bdef.base_radius_uw > s.region_radius_uw - 120.0:
				r.add_error(&"ERR_ARENA_OUT_OF_REGION", "arena.body")
			for pr in radii:
				if absf(bs.orbit_radius_uw - pr) < MIN_ORBIT_GAP_UW:
					r.add_error(&"ERR_ARENA_ORBIT_OVERLAP", "arena.body")
	for i in owned:
		if moons_per_planet[i] != moons_per_planet[owned[0]]:
			r.add_error(&"ERR_ARENA_UNFAIR", "arena.moons")
	for i in radii.size():
		for j in range(i + 1, radii.size()):
			if absf(radii[i] - radii[j]) < MIN_ORBIT_GAP_UW * 2.0:
				r.add_error(&"ERR_ARENA_ORBIT_OVERLAP", "arena.planets")
	for pr in radii:
		if pr > s.region_radius_uw - 250.0:
			r.add_error(&"ERR_ARENA_OUT_OF_REGION", "arena.planets")
	return r
