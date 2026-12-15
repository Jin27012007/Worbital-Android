class_name PlanetSurface
extends RefCounted
## Superfície em setores discretos (FISICA_PLANETARIA §7, P3): os slots são distribuídos
## uniformemente pelo equador e acompanham a rotação. A posição do impacto define o slot atingido.


static func rotation_angle(period_ticks: int, tick: int, frac: float = 0.0) -> float:
	if period_ticks <= 0:
		return 0.0
	return TAU * (float(posmod(tick, period_ticks)) + frac) / float(period_ticks)


## Ângulo do slot no referencial do mundo.
static func slot_world_angle(slot: int, slots: int, period_ticks: int, tick: int, frac: float = 0.0) -> float:
	return rotation_angle(period_ticks, tick, frac) + TAU * float(slot) / float(maxi(slots, 1))


## Converte um ponto de impacto em (slot mais próximo, ângulo local no referencial do planeta).
static func impact_slot(center: Vector2, impact: Vector2, slots: int, period_ticks: int, tick: int, frac: float) -> Dictionary:
	var world_angle := (impact - center).angle()
	var local := wrapf(world_angle - rotation_angle(period_ticks, tick, frac), 0.0, TAU)
	var n := maxi(slots, 1)
	var slot := posmod(int(round(local / (TAU / float(n)))), n)
	return {"slot": slot, "local_angle": local}


## Slots a até `radius` posições de cada lado (sem repetir e sem o próprio slot).
static func slots_around(slot: int, slots: int, radius: int) -> Array[int]:
	var out: Array[int] = []
	for k in range(1, maxi(radius, 1) + 1):
		for n in [posmod(slot - k, slots), posmod(slot + k, slots)]:
			if n != slot and not out.has(n):
				out.append(n)
	return out


static func neighbor_slots(slot: int, slots: int) -> Array[int]:
	var out: Array[int] = []
	if slots <= 1:
		return out
	out.append(posmod(slot - 1, slots))
	if slots > 2:
		out.append(posmod(slot + 1, slots))
	return out
