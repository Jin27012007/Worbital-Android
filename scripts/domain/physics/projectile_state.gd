class_name ProjectileState
extends RefCounted
## Projétil persistente. Avança durante o T_turn de qualquer participante.

var entity_id: StringName
var owner_participant_id: StringName
var origin_planet_id: StringName
var weapon_definition_id: StringName
var position_uw: Vector2
var velocity_uw_s: Vector2
var spawn_tick: int
var age_ticks: int = 0
var lifetime_ticks: int
var damage: int
var damage_type: StringName = &"kinetic"
## Parâmetros de voo copiados da arma no disparo (o simulador não consulta o catálogo).
var gravity_scale: float = 1.0
var thrust_accel_uw_s2: float = 0.0
var thrust_ticks: int = 0
var guidance_turn_rate_rad_s: float = 0.0
var guidance_target_id: StringName = &""
var interceptable: bool = false
var drag_factor: float = 1.0
var ammo_id: StringName = &""
var shield_bypass_pct: int = 0


func duplicate_state() -> ProjectileState:
	return ProjectileState.from_dict(to_dict())


func to_dict() -> Dictionary:
	return {"entity_id": String(entity_id), "owner_participant_id": String(owner_participant_id),
		"origin_planet_id": String(origin_planet_id), "weapon_definition_id": String(weapon_definition_id),
		"position_uw": CanonicalJson.vec_to_array(position_uw),
		"velocity_uw_s": CanonicalJson.vec_to_array(velocity_uw_s),
		"spawn_tick": spawn_tick, "age_ticks": age_ticks, "lifetime_ticks": lifetime_ticks, "damage": damage,
		"damage_type": String(damage_type), "gravity_scale": gravity_scale, "thrust_accel_uw_s2": thrust_accel_uw_s2,
		"thrust_ticks": thrust_ticks, "guidance_turn_rate_rad_s": guidance_turn_rate_rad_s,
		"guidance_target_id": String(guidance_target_id), "interceptable": interceptable,
		"drag_factor": drag_factor, "ammo_id": String(ammo_id), "shield_bypass_pct": shield_bypass_pct}


static func from_dict(d: Dictionary) -> ProjectileState:
	var p := ProjectileState.new()
	p.entity_id = StringName(d.get("entity_id", ""))
	p.owner_participant_id = StringName(d.get("owner_participant_id", ""))
	p.origin_planet_id = StringName(d.get("origin_planet_id", ""))
	p.weapon_definition_id = StringName(d.get("weapon_definition_id", ""))
	p.position_uw = CanonicalJson.array_to_vec(d.get("position_uw"))
	p.velocity_uw_s = CanonicalJson.array_to_vec(d.get("velocity_uw_s"))
	p.spawn_tick = int(d.get("spawn_tick", -1))
	p.age_ticks = int(d.get("age_ticks", -1))
	p.lifetime_ticks = int(d.get("lifetime_ticks", 0))
	p.damage = int(d.get("damage", 0))
	p.damage_type = StringName(d.get("damage_type", "kinetic"))
	p.gravity_scale = float(d.get("gravity_scale", 1.0))
	p.thrust_accel_uw_s2 = float(d.get("thrust_accel_uw_s2", 0.0))
	p.thrust_ticks = int(d.get("thrust_ticks", 0))
	p.guidance_turn_rate_rad_s = float(d.get("guidance_turn_rate_rad_s", 0.0))
	p.guidance_target_id = StringName(d.get("guidance_target_id", ""))
	p.interceptable = bool(d.get("interceptable", false))
	p.drag_factor = float(d.get("drag_factor", 1.0))
	p.ammo_id = StringName(d.get("ammo_id", ""))
	p.shield_bypass_pct = int(d.get("shield_bypass_pct", 0))
	return p
