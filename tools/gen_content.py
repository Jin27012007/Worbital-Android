#!/usr/bin/env python3
"""Gera as definições de conteúdo (.tres) e o manifesto a partir de tabelas legíveis.

Uso: python3 tools/gen_content.py   (na raiz do projeto)
Os valores são parâmetros provisórios de balanceamento; editar aqui e regenerar.
Recursos (resource.*) são mantidos à mão em data/definitions/resources/.
"""
import glob
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
DATA = os.path.join(ROOT, "data")
CONTENT_VERSION = 3


def fmt(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, int):
        return str(v)
    if isinstance(v, float):
        return repr(v)
    if isinstance(v, tuple) and v[0] == "sn":
        return '&"%s"' % v[1]
    if isinstance(v, tuple) and v[0] == "str":
        return '"%s"' % v[1]
    if isinstance(v, tuple) and v[0] == "psa":
        return "PackedStringArray(%s)" % ", ".join('"%s"' % x for x in v[1])
    if isinstance(v, tuple) and v[0] == "color":
        return "Color(%s)" % ", ".join(str(x) for x in v[1])
    if isinstance(v, tuple) and v[0] == "raw":
        return v[1]
    if isinstance(v, dict):
        return "{\n" + ",\n".join('"%s": %d' % (k, x) for k, x in v.items()) + "\n}"
    raise Exception(repr(v))


def sn(x):
    return ("sn", x)


def psa(*x):
    return ("psa", list(x))


def color(*x):
    return ("color", list(x))


SN_KEYS = {"category", "produces_resource_id", "required_structure_id", "required_technology_id",
           "exclusive_archetype_id", "grants_weapon_id", "ability_kind", "weapon_class", "damage_type",
           "branch", "effect_kind", "effect_target_id", "composition", "secondary_composition",
           "magnetic_field", "kind", "yield_resource_id", "role", "damage_type_override", "param",
           "reward_resource_id", "victory_kind", "spectral_class", "scenario_id", "mode_id",
           "ai_archetype_id", "ai_profile_id", "reward_technology_id", "context_key", "briefing_key",
           "restrictions_key", "intro_key", "epilogue_key", "star_definition_id"}
PSA_KEYS = {"tags", "prerequisites", "ammo_ids", "objective_ids", "allowed_player_archetypes",
            "requires_mission_ids", "mission_ids", "event_definition_ids", "signature_technology_ids",
            "starting_structure_ids", "ai_build_bias", "ai_research_bias"}


def norm(k, v):
    if isinstance(v, tuple):
        return v
    if k in SN_KEYS:
        return sn(v)
    if k in PSA_KEYS:
        return psa(*v)
    return v


def write(relpath, cls, script, props, subs=None):
    """subs: lista de (id, script_rel, props) para sub_resources."""
    path = os.path.join(DATA, relpath)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    lines = ['[gd_resource type="Resource" script_class="%s" format=3]' % cls, "",
             '[ext_resource type="Script" path="res://scripts/domain/content/%s" id="1_script"]' % script]
    sub_scripts = {}
    for _, sscript, _ in (subs or []):
        if sscript not in sub_scripts:
            sub_scripts[sscript] = "%d_sub" % (len(sub_scripts) + 2)
            lines.append('[ext_resource type="Script" path="res://scripts/domain/content/%s" id="%s"]' % (sscript, sub_scripts[sscript]))
    lines.append("")
    for sid, sscript, sprops in (subs or []):
        lines.append('[sub_resource type="Resource" id="%s"]' % sid)
        lines.append('script = ExtResource("%s")' % sub_scripts[sscript])
        for k, v in sprops.items():
            lines.append("%s = %s" % (k, fmt(norm(k, v))))
        lines.append("")
    lines += ["[resource]", 'script = ExtResource("1_script")']
    for k, v in props.items():
        lines.append("%s = %s" % (k, fmt(norm(k, v))))
    open(path, "w").write("\n".join(lines) + "\n")


def keys(ns, key):
    return {"name_key": sn("content.%s.%s.name" % (ns, key)), "description_key": sn("content.%s.%s.desc" % (ns, key))}


def definition(relpath, cls, script, did, ns, key, **kw):
    props = {"definition_id": sn(did)}
    props.update(keys(ns, key))
    props.update(kw)
    write(relpath, cls, script, props)


# ============================================================ Estrelas
def star(file, did, key, **kw):
    definition("definitions/stars/%s.tres" % file, "StarDefinition", "star_definition.gd", did, "star", key, **kw)


star("yellow_main_sequence", "star.main_sequence.yellow", "yellow", spectral_class="G", base_mass_um=5400000.0,
     base_radius_uw=110.0, base_temperature_k=5780.0, base_luminosity=1.0,
     core_color=color(1, 0.88, 0.55, 1), glow_color=color(1, 0.62, 0.22, 0.35))
star("red_dwarf", "star.main_sequence.red", "red", spectral_class="M", base_mass_um=4000000.0,
     base_radius_uw=85.0, base_temperature_k=3400.0, base_luminosity=0.3,
     core_color=color(1, 0.55, 0.38, 1), glow_color=color(1, 0.3, 0.18, 0.38))
star("white_main_sequence", "star.main_sequence.white", "white", spectral_class="F", base_mass_um=6900000.0,
     base_radius_uw=125.0, base_temperature_k=7000.0, base_luminosity=2.0,
     core_color=color(0.92, 0.95, 1, 1), glow_color=color(0.6, 0.75, 1, 0.35))
star("orange_main_sequence", "star.main_sequence.orange", "orange", spectral_class="K", base_mass_um=4700000.0,
     base_radius_uw=100.0, base_temperature_k=4600.0, base_luminosity=0.6,
     core_color=color(1, 0.72, 0.42, 1), glow_color=color(1, 0.48, 0.2, 0.36))
star("blue_giant", "star.giant.blue", "blue", spectral_class="B", base_mass_um=7800000.0,
     base_radius_uw=135.0, base_temperature_k=15000.0, base_luminosity=3.2,
     core_color=color(0.72, 0.84, 1, 1), glow_color=color(0.35, 0.55, 1, 0.4))

# ============================================================ Planetas (ficha física)
def planet(file, did, key, **kw):
    kw.setdefault("build_slots", 6)
    definition("definitions/planets/%s.tres" % file, "PlanetDefinition", "planet_definition.gd", did, "planet", key, **kw)


planet("terra_nova", "planet.terrestrial.terra_nova", "terra_nova", base_mass_um=30000.0, base_radius_uw=26.0,
       composition="rocky", atmosphere_pressure_atm=1.0, temperature_c=15, magnetic_field="moderate",
       water_coverage_pct=60, axial_tilt_deg=23.0, rotation_period_ticks=2400, laboratory_bonus=1, reactor_bonus=1,
       base_color=color(0.22, 0.52, 0.95, 1), accent_color=color(0.55, 0.9, 0.6, 1))
planet("kharon", "planet.rocky.kharon", "kharon", base_mass_um=40000.0, base_radius_uw=32.0,
       composition="volcanic", secondary_composition="rocky", atmosphere_pressure_atm=0.6, temperature_c=120,
       magnetic_field="weak", water_coverage_pct=0, axial_tilt_deg=8.0, rotation_period_ticks=3000,
       mine_bonus=1, reactor_bonus=1,
       base_color=color(0.85, 0.36, 0.25, 1), accent_color=color(1, 0.75, 0.45, 1))
planet("ferrum", "planet.metallic.ferrum", "ferrum", base_mass_um=28000.0, base_radius_uw=22.0,
       composition="metallic", atmosphere_pressure_atm=0.0, temperature_c=-40, magnetic_field="strong",
       water_coverage_pct=0, axial_tilt_deg=3.0, rotation_period_ticks=1800, mine_bonus=3, core_resistance_pct=10,
       base_color=color(0.55, 0.52, 0.5, 1), accent_color=color(0.85, 0.7, 0.5, 1))
planet("glacies", "planet.icy.glacies", "glacies", base_mass_um=26000.0, base_radius_uw=30.0,
       composition="icy", atmosphere_pressure_atm=0.15, temperature_c=-140, magnetic_field="none",
       water_coverage_pct=70, axial_tilt_deg=31.0, rotation_period_ticks=3600, laboratory_bonus=2, core_resistance_pct=-5,
       base_color=color(0.78, 0.9, 1, 1), accent_color=color(0.45, 0.7, 0.95, 1))
planet("thalassa", "planet.oceanic.thalassa", "thalassa", base_mass_um=32000.0, base_radius_uw=28.0,
       composition="oceanic", atmosphere_pressure_atm=1.8, temperature_c=25, magnetic_field="moderate",
       water_coverage_pct=90, axial_tilt_deg=17.0, rotation_period_ticks=2000, laboratory_bonus=1, core_resistance_pct=5,
       base_color=color(0.1, 0.4, 0.6, 1), accent_color=color(0.3, 0.85, 0.8, 1))
planet("umbra", "planet.carbon.umbra", "umbra", base_mass_um=24000.0, base_radius_uw=24.0,
       composition="carbonaceous", atmosphere_pressure_atm=0.4, temperature_c=-10, magnetic_field="weak",
       water_coverage_pct=5, axial_tilt_deg=12.0, rotation_period_ticks=2800, laboratory_bonus=2,
       base_color=color(0.32, 0.26, 0.3, 1), accent_color=color(0.7, 0.45, 0.85, 1))

# ============================================================ Corpos menores
def body(file, did, key, **kw):
    definition("definitions/bodies/%s.tres" % file, "MinorBodyDefinition", "minor_body_definition.gd", did, "body", key, **kw)


body("moon_rocky", "body.moon.rocky", "moon_rocky", kind="moon", composition="rocky", base_mass_um=400.0, base_radius_uw=5.0,
     yield_resource_id="resource.metal", yield_per_round=2, control_points_per_round=1, outpost_integrity=20,
     base_color=color(0.62, 0.6, 0.58, 1))
body("moon_icy", "body.moon.icy", "moon_icy", kind="moon", composition="icy", base_mass_um=300.0, base_radius_uw=5.0,
     yield_resource_id="resource.science_data", yield_per_round=2, control_points_per_round=1, outpost_integrity=20,
     base_color=color(0.82, 0.9, 0.98, 1))
body("moon_metallic", "body.moon.metallic", "moon_metallic", kind="moon", composition="metallic", base_mass_um=450.0, base_radius_uw=4.5,
     yield_resource_id="resource.metal", yield_per_round=3, control_points_per_round=1, outpost_integrity=20,
     base_color=color(0.55, 0.5, 0.45, 1))
body("asteroid_rocky", "body.asteroid.rocky", "asteroid_rocky", kind="asteroid", composition="rocky", base_mass_um=0.0, base_radius_uw=5.0,
     yield_resource_id="resource.metal", yield_per_round=3, control_points_per_round=1, outpost_integrity=15,
     base_color=color(0.55, 0.5, 0.45, 1))
body("asteroid_metallic", "body.asteroid.metallic", "asteroid_metallic", kind="asteroid", composition="metallic", base_mass_um=0.0, base_radius_uw=6.0,
     yield_resource_id="resource.metal", yield_per_round=4, control_points_per_round=1, outpost_integrity=15,
     base_color=color(0.6, 0.55, 0.5, 1))
body("asteroid_crystal", "body.asteroid.crystal", "asteroid_crystal", kind="asteroid", composition="carbonaceous", base_mass_um=0.0, base_radius_uw=5.0,
     yield_resource_id="resource.crystal", yield_per_round=2, control_points_per_round=1, outpost_integrity=15,
     base_color=color(0.6, 0.45, 0.9, 1))
body("planetoid_carbonaceous", "body.planetoid.carbonaceous", "planetoid", kind="planetoid", composition="carbonaceous", base_mass_um=600.0, base_radius_uw=11.0,
     yield_resource_id="resource.science_data", yield_per_round=3, control_points_per_round=3, outpost_integrity=35,
     base_color=color(0.42, 0.36, 0.33, 1))

# ============================================================ Estruturas
def structure(file, did, key, **kw):
    definition("definitions/structures/%s.tres" % file, "StructureDefinition", "structure_definition.gd", did, "structure", key, **kw)


structure("basic_reactor", "structure.basic_reactor", "reactor", category="economic", metal_cost=30, produces_resource_id="resource.energy", production_per_round=8, storage_bonus=20, integrity=40)
structure("basic_mine", "structure.basic_mine", "mine", category="economic", metal_cost=25, energy_cost=10, produces_resource_id="resource.metal", production_per_round=8, integrity=40)
structure("depot", "structure.depot", "depot", category="economic", metal_cost=25, storage_bonus=80, integrity=50)
structure("refinery", "structure.refinery", "refinery", category="economic", metal_cost=40, energy_cost=10, produces_resource_id="resource.crystal", production_per_round=2, required_structure_id="structure.basic_mine", build_rounds=1, integrity=40)
structure("basic_laboratory", "structure.basic_laboratory", "laboratory", category="research", metal_cost=30, energy_cost=10, produces_resource_id="resource.science_data", production_per_round=6, integrity=35)
structure("radar", "structure.radar", "radar", category="support", metal_cost=30, preview_horizon_bonus_ticks=60, max_per_planet=1, integrity=30)
structure("workshop", "structure.workshop", "workshop", category="support", metal_cost=35, repair_bonus=10, max_per_planet=1, integrity=45)
structure("orbital_dock", "structure.orbital_dock", "orbital_dock", category="support", metal_cost=30, energy_cost=5, max_per_planet=1, integrity=40)
structure("shield_generator", "structure.shield_generator", "shield_generator", category="defense", metal_cost=50, crystal_cost=10, shield_max_bonus=20, shield_recharge_bonus=5, max_per_planet=1, build_rounds=1, integrity=50)
structure("point_defense", "structure.point_defense", "point_defense", category="defense", metal_cost=35, energy_cost=5, intercept_range_uw=90.0, intercept_charges_per_round=1, intercept_energy_cost=4, max_per_planet=2, integrity=35)
structure("kinetic_battery", "structure.weapon.kinetic_battery", "kinetic_battery", category="weapon", metal_cost=30, grants_weapon_id="weapon.kinetic_cannon", integrity=45)
structure("heavy_cannon_battery", "structure.weapon.heavy_cannon_battery", "heavy_cannon_battery", category="weapon", metal_cost=55, energy_cost=10, grants_weapon_id="weapon.heavy_cannon", required_structure_id="structure.workshop", tags=["weapon.advanced"], build_rounds=1, integrity=60)
structure("rocket_launcher", "structure.weapon.rocket_launcher", "rocket_launcher", category="weapon", metal_cost=40, energy_cost=5, grants_weapon_id="weapon.unguided_rocket", build_rounds=1, integrity=45)
structure("missile_silo", "structure.weapon.missile_silo", "missile_silo", category="weapon", metal_cost=50, energy_cost=10, crystal_cost=5, grants_weapon_id="weapon.guided_missile", required_technology_id="technology.artillery.guidance_1", required_structure_id="structure.radar", tags=["weapon.advanced"], build_rounds=2, integrity=50)
# Arsenal ampliado (SISTEMA_DE_COMBATE §7.1–7.5, CONCEITO_BASE §8): cada arma troca alcance, precisão,
# custo, área, recarga ou risco por outra característica (§7 "não apenas superar as básicas").
structure("fragmentation_battery", "structure.weapon.fragmentation_battery", "fragmentation_battery", category="weapon", metal_cost=45, energy_cost=5, grants_weapon_id="weapon.fragmentation_cannon", required_technology_id="technology.artillery.fragmentation_1", required_structure_id="structure.workshop", tags=["weapon.advanced"], build_rounds=1, integrity=50)
structure("mortar_emplacement", "structure.weapon.mortar_emplacement", "mortar_emplacement", category="weapon", metal_cost=35, grants_weapon_id="weapon.orbital_mortar", required_technology_id="technology.ballistics.kinetic_artillery_1", build_rounds=1, integrity=45)
structure("core_piercer_battery", "structure.weapon.core_piercer_battery", "core_piercer_battery", category="weapon", metal_cost=70, energy_cost=15, crystal_cost=10, grants_weapon_id="weapon.core_piercer", required_technology_id="technology.artillery.core_piercer_1", required_structure_id="structure.workshop", tags=["weapon.advanced"], build_rounds=2, max_per_planet=1, integrity=60)
structure("swarm_pod", "structure.weapon.swarm_pod", "swarm_pod", category="weapon", metal_cost=50, energy_cost=10, crystal_cost=4, grants_weapon_id="weapon.micro_missile_swarm", required_technology_id="technology.artillery.micro_missiles_1", tags=["weapon.advanced"], build_rounds=1, integrity=40)
structure("piercing_missile_silo", "structure.weapon.piercing_missile_silo", "piercing_missile_silo", category="weapon", metal_cost=55, energy_cost=10, crystal_cost=6, grants_weapon_id="weapon.piercing_missile", required_technology_id="technology.artillery.advanced_ordnance_1", required_structure_id="structure.radar", tags=["weapon.advanced"], build_rounds=2, integrity=50)
structure("torpedo_bay", "structure.weapon.torpedo_bay", "torpedo_bay", category="weapon", metal_cost=65, energy_cost=15, crystal_cost=12, grants_weapon_id="weapon.gravity_torpedo", required_technology_id="technology.energy.gravitic_1", tags=["weapon.advanced"], build_rounds=2, max_per_planet=1, integrity=55)
# Gravitacionais avançadas (CONCEITO_BASE §8, SISTEMA_DE_COMBATE §7.6): poço de singularidade,
# canhão repulsor (projétil repelido pelas massas) e lente gravitacional defensiva.
structure("singularity_projector", "structure.weapon.singularity_projector", "singularity_projector", category="weapon", metal_cost=70, energy_cost=20, crystal_cost=12, grants_weapon_id="weapon.singularity_projector", required_technology_id="technology.energy.singularity_1", tags=["weapon.advanced"], build_rounds=2, max_per_planet=1, integrity=50)
structure("repulsor_battery", "structure.weapon.repulsor_battery", "repulsor_battery", category="weapon", metal_cost=55, energy_cost=15, crystal_cost=6, grants_weapon_id="weapon.repulsor_cannon", required_technology_id="technology.energy.repulsor_1", tags=["weapon.advanced"], build_rounds=1, integrity=50)
structure("gravity_lens", "structure.gravity_lens", "gravity_lens", category="defense", metal_cost=60, energy_cost=15, crystal_cost=10, gravity_lens_um=-36000.0, required_technology_id="technology.defense.gravity_lens_1", build_rounds=2, max_per_planet=1, integrity=45)
structure("plasma_projector", "structure.weapon.plasma_projector", "plasma_projector", category="weapon", metal_cost=50, energy_cost=20, crystal_cost=10, grants_weapon_id="weapon.plasma_cannon", required_technology_id="technology.energy.plasma_containment_1", tags=["weapon.advanced"], build_rounds=2, integrity=45)
structure("particle_lance_array", "structure.weapon.particle_lance_array", "particle_lance_array", category="weapon", metal_cost=55, energy_cost=20, crystal_cost=12, grants_weapon_id="weapon.particle_lance", required_technology_id="technology.energy.particle_lance_1", tags=["weapon.advanced"], build_rounds=2, integrity=45)
structure("emp_projector", "structure.weapon.emp_projector", "emp_projector", category="weapon", metal_cost=45, energy_cost=15, crystal_cost=8, grants_weapon_id="weapon.emp_pulse", required_technology_id="technology.energy.emp_1", tags=["weapon.advanced"], build_rounds=1, max_per_planet=1, integrity=40)
structure("seismic_launcher", "structure.weapon.seismic_launcher", "seismic_launcher", category="weapon", metal_cost=55, energy_cost=10, crystal_cost=5, grants_weapon_id="weapon.seismic_charge", required_technology_id="technology.industry.seismic_1", required_structure_id="structure.workshop", tags=["weapon.advanced"], build_rounds=1, integrity=50)
structure("pulse_laser_array", "structure.weapon.pulse_laser_array", "pulse_laser_array", category="weapon", metal_cost=45, energy_cost=15, crystal_cost=5, grants_weapon_id="weapon.pulse_laser", required_technology_id="technology.energy.pulse_laser_1", tags=["weapon.advanced"], build_rounds=2, integrity=45)
# Contramedidas e unidades orbitais (SISTEMA_DE_COMBATE P2, CONCEITO_BASE §8.4): estruturas com efeito automático.
structure("orbital_defense_platform", "structure.orbital_defense_platform", "orbital_defense_platform", category="defense", metal_cost=60, energy_cost=10, crystal_cost=6, intercept_range_uw=170.0, intercept_charges_per_round=2, intercept_energy_cost=5, required_technology_id="technology.defense.interception_1", max_per_planet=1, build_rounds=2, integrity=55)
structure("recon_satellite", "structure.recon_satellite", "recon_satellite", category="support", metal_cost=35, crystal_cost=4, preview_horizon_bonus_ticks=45, ability_kind="ability.intel", ability_value=1, required_technology_id="technology.defense.tracking_1", max_per_planet=1, build_rounds=1, integrity=30)
structure("reactive_armor", "structure.reactive_armor", "reactive_armor", category="defense", metal_cost=45, energy_cost=5, damage_reduction_types=psa("kinetic", "explosive", "seismic"), damage_reduction_pct=20, required_technology_id="technology.defense.structural_armor_1", max_per_planet=1, build_rounds=1, integrity=60)
structure("dispersion_field", "structure.dispersion_field", "dispersion_field", category="defense", metal_cost=40, energy_cost=10, crystal_cost=6, damage_reduction_types=psa("energy", "thermal", "electromagnetic"), damage_reduction_pct=30, required_technology_id="technology.defense.shield_harmonics_1", max_per_planet=1, build_rounds=1, integrity=40)
structure("auto_repairer", "structure.auto_repairer", "auto_repairer", category="support", metal_cost=45, energy_cost=5, auto_repair_per_round=8, required_structure_id="structure.workshop", max_per_planet=1, build_rounds=1, integrity=45)
structure("decoy_launcher", "structure.decoy_launcher", "decoy_launcher", category="defense", metal_cost=30, energy_cost=5, decoy_charges_per_round=1, required_technology_id="technology.defense.tracking_1", max_per_planet=2, integrity=30)
structure("exclusive_manufacturing_complex", "structure.exclusive.manufacturing_complex", "manufacturing_complex", category="support", metal_cost=50, max_per_planet=1, exclusive_archetype_id="faction.archetype.industrial", ability_kind="ability.build_discount_pct", ability_value=20, ability_cooldown_rounds=3, build_rounds=1, integrity=60)
structure("exclusive_capacitor_bank", "structure.exclusive.capacitor_bank", "capacitor_bank", category="support", metal_cost=45, crystal_cost=5, max_per_planet=1, exclusive_archetype_id="faction.archetype.energetic", ability_kind="ability.energy_release", ability_value=25, ability_cooldown_rounds=3, build_rounds=1, integrity=60)
structure("exclusive_campaign_arsenal", "structure.exclusive.campaign_arsenal", "campaign_arsenal", category="support", metal_cost=45, crystal_cost=5, max_per_planet=1, exclusive_archetype_id="faction.archetype.belligerent", ability_kind="ability.free_shot_metal", ability_value=1, ability_cooldown_rounds=2, build_rounds=1, integrity=60)
structure("exclusive_defense_bastion", "structure.exclusive.defense_bastion", "defense_bastion", category="defense", metal_cost=55, crystal_cost=8, max_per_planet=1, exclusive_archetype_id="faction.archetype.fortified", ability_kind="ability.impact_reduction_pct", ability_value=15, ability_cooldown_rounds=3, build_rounds=1, integrity=70)
structure("exclusive_tactical_observatory", "structure.exclusive.tactical_observatory", "tactical_observatory", category="support", metal_cost=40, crystal_cost=8, max_per_planet=1, exclusive_archetype_id="faction.archetype.scientific", ability_kind="ability.intel", ability_value=1, preview_horizon_bonus_ticks=30, build_rounds=1, integrity=50)
structure("exclusive_logistics_center", "structure.exclusive.logistics_center", "logistics_center", category="support", metal_cost=45, crystal_cost=5, max_per_planet=1, exclusive_archetype_id="faction.archetype.logistics", ability_kind="ability.free_recycle", ability_value=100, ability_cooldown_rounds=2, build_rounds=1, integrity=60)

# ============================================================ Munições
def ammo(file, did, key, **kw):
    definition("definitions/ammo/%s.tres" % file, "AmmoDefinition", "ammo_definition.gd", did, "ammo", key, **kw)


ammo("standard", "ammo.kinetic.standard", "standard")
ammo("piercing", "ammo.kinetic.piercing", "piercing", damage_pct=90, shield_bypass_pct=40, extra_metal_cost=4,
     required_technology_id="technology.industry.precision_metallurgy_1")
ammo("explosive", "ammo.kinetic.explosive", "explosive", damage_type_override="explosive", extra_metal_cost=3,
     extra_crystal_cost=1, required_technology_id="technology.ballistics.kinetic_artillery_1")
ammo("high_velocity", "ammo.kinetic.high_velocity", "high_velocity", damage_pct=85, speed_pct=125, extra_metal_cost=2,
     required_technology_id="technology.industry.precision_metallurgy_1")
ammo("calibrated", "ammo.kinetic.calibrated", "calibrated", dispersion_pct=40, extra_metal_cost=2,
     required_technology_id="technology.defense.tracking_1")
ammo("fragmentation", "ammo.kinetic.fragmentation", "fragmentation", damage_pct=85, splash_pct=40, extra_metal_cost=3,
     required_technology_id="technology.artillery.fragmentation_1")
ammo("incendiary", "ammo.kinetic.incendiary", "incendiary", damage_type_override="thermal", extra_metal_cost=2, extra_crystal_cost=1,
     required_technology_id="technology.energy.plasma_containment_1")
KINETIC_AMMO = ["ammo.kinetic.standard", "ammo.kinetic.piercing", "ammo.kinetic.explosive", "ammo.kinetic.high_velocity",
                "ammo.kinetic.calibrated", "ammo.kinetic.fragmentation", "ammo.kinetic.incendiary"]
# Ogivas de foguetes e mísseis (CONCEITO_BASE: "Ogiva especializada").
ammo("warhead_standard", "ammo.warhead.standard", "warhead_standard")
ammo("warhead_piercing", "ammo.warhead.piercing", "warhead_piercing", damage_pct=90, shield_bypass_pct=30, extra_metal_cost=3,
     required_technology_id="technology.industry.precision_metallurgy_1")
ammo("warhead_fragmentation", "ammo.warhead.fragmentation", "warhead_fragmentation", damage_pct=85, splash_pct=45, extra_metal_cost=3,
     required_technology_id="technology.artillery.fragmentation_1")
ammo("warhead_thermal", "ammo.warhead.thermal", "warhead_thermal", damage_type_override="thermal", extra_metal_cost=2, extra_crystal_cost=1,
     required_technology_id="technology.energy.plasma_containment_1")
WARHEAD_AMMO = ["ammo.warhead.standard", "ammo.warhead.piercing", "ammo.warhead.fragmentation", "ammo.warhead.thermal"]

# ============================================================ Armas
def weapon(file, did, key, **kw):
    definition("definitions/weapons/%s.tres" % file, "WeaponDefinition", "weapon_definition.gd", did, "weapon", key, **kw)


weapon("kinetic_cannon", "weapon.kinetic_cannon", "kinetic_cannon", weapon_class="ballistic", damage_type="kinetic", dispersion_deg=1.0, base_damage=25, energy_cost=8, metal_cost=4, min_speed_uw_s=70.0, max_speed_uw_s=240.0, projectile_lifetime_ticks=900, drag_factor=1.0, ammo_ids=KINETIC_AMMO)
weapon("heavy_cannon", "weapon.heavy_cannon", "heavy_cannon", weapon_class="ballistic", damage_type="kinetic", dispersion_deg=1.5, base_damage=45, energy_cost=8, metal_cost=10, min_speed_uw_s=50.0, max_speed_uw_s=170.0, projectile_lifetime_ticks=1000, cooldown_rounds=1, drag_factor=1.2, ammo_ids=KINETIC_AMMO)
weapon("unguided_rocket", "weapon.unguided_rocket", "unguided_rocket", weapon_class="rocket", damage_type="explosive", dispersion_deg=2.2, base_damage=32, energy_cost=4, metal_cost=7, min_speed_uw_s=40.0, max_speed_uw_s=150.0, projectile_lifetime_ticks=900, thrust_accel_uw_s2=60.0, thrust_ticks=60, interceptable=True, drag_factor=0.6, ammo_ids=WARHEAD_AMMO)
weapon("guided_missile", "weapon.guided_missile", "guided_missile", weapon_class="guided", damage_type="explosive", dispersion_deg=1.8, base_damage=30, energy_cost=8, metal_cost=8, min_speed_uw_s=50.0, max_speed_uw_s=160.0, projectile_lifetime_ticks=900, thrust_accel_uw_s2=40.0, thrust_ticks=90, guidance_turn_rate_rad_s=0.8, interceptable=True, max_active_projectiles_per_owner=3, drag_factor=0.5, ammo_ids=WARHEAD_AMMO)
weapon("pulse_laser", "weapon.pulse_laser", "pulse_laser", weapon_class="energy", damage_type="energy", dispersion_deg=0.2, base_damage=20, energy_cost=16, metal_cost=0, min_speed_uw_s=800.0, max_speed_uw_s=900.0, projectile_lifetime_ticks=150, gravity_scale=0.0, drag_factor=0.0)
# Balísticas
weapon("fragmentation_cannon", "weapon.fragmentation_cannon", "fragmentation_cannon", weapon_class="ballistic", damage_type="explosive", dispersion_deg=1.4, base_damage=26, energy_cost=8, metal_cost=7, min_speed_uw_s=60.0, max_speed_uw_s=210.0, projectile_lifetime_ticks=900, drag_factor=1.0, proximity_fuse_uw=30.0, splash_pct=45, splash_radius_slots=2)
weapon("orbital_mortar", "weapon.orbital_mortar", "orbital_mortar", weapon_class="ballistic", damage_type="kinetic", dispersion_deg=3.0, base_damage=34, energy_cost=6, metal_cost=6, min_speed_uw_s=35.0, max_speed_uw_s=190.0, projectile_lifetime_ticks=1500, drag_factor=0.8, ammo_ids=KINETIC_AMMO)
weapon("core_piercer", "weapon.core_piercer", "core_piercer", weapon_class="ballistic", damage_type="kinetic", dispersion_deg=1.2, base_damage=60, energy_cost=14, metal_cost=16, min_speed_uw_s=60.0, max_speed_uw_s=200.0, projectile_lifetime_ticks=1000, cooldown_rounds=2, drag_factor=1.1, shield_bypass_pct=30, structure_share_pct=20)
# Mísseis e guiadas
weapon("micro_missile_swarm", "weapon.micro_missile_swarm", "micro_missile_swarm", weapon_class="rocket", damage_type="explosive", dispersion_deg=2.0, base_damage=9, energy_cost=6, metal_cost=10, min_speed_uw_s=50.0, max_speed_uw_s=170.0, projectile_lifetime_ticks=800, thrust_accel_uw_s2=70.0, thrust_ticks=50, interceptable=True, drag_factor=0.6, projectiles_per_shot=5, salvo_spread_deg=5.0, max_active_projectiles_per_owner=10, ammo_ids=WARHEAD_AMMO)
weapon("piercing_missile", "weapon.piercing_missile", "piercing_missile", weapon_class="guided", damage_type="explosive", dispersion_deg=1.8, base_damage=28, energy_cost=8, metal_cost=10, min_speed_uw_s=50.0, max_speed_uw_s=150.0, projectile_lifetime_ticks=900, thrust_accel_uw_s2=40.0, thrust_ticks=90, guidance_turn_rate_rad_s=0.5, interceptable=True, drag_factor=0.5, shield_bypass_pct=35, structure_share_pct=80)
weapon("gravity_torpedo", "weapon.gravity_torpedo", "gravity_torpedo", weapon_class="rocket", damage_type="explosive", dispersion_deg=1.0, base_damage=70, energy_cost=14, metal_cost=14, min_speed_uw_s=30.0, max_speed_uw_s=120.0, projectile_lifetime_ticks=1600, cooldown_rounds=2, gravity_scale=2.0, interceptable=True, max_active_projectiles_per_owner=2, drag_factor=0.8, splash_pct=35)
weapon("singularity_projector", "weapon.singularity_projector", "singularity_projector", weapon_class="gravitic", damage_type="kinetic", dispersion_deg=0.8, base_damage=16, energy_cost=22, metal_cost=6, min_speed_uw_s=60.0, max_speed_uw_s=200.0, projectile_lifetime_ticks=600, cooldown_rounds=2, drag_factor=0.5, max_active_projectiles_per_owner=2, gravity_well_um=45000.0, gravity_well_rounds=2)
weapon("repulsor_cannon", "weapon.repulsor_cannon", "repulsor_cannon", weapon_class="gravitic", damage_type="kinetic", dispersion_deg=1.0, base_damage=34, energy_cost=12, metal_cost=8, min_speed_uw_s=70.0, max_speed_uw_s=230.0, projectile_lifetime_ticks=1000, cooldown_rounds=1, gravity_scale=-1.0, drag_factor=0.8, ammo_ids=KINETIC_AMMO)
# Energia
weapon("plasma_cannon", "weapon.plasma_cannon", "plasma_cannon", weapon_class="energy", damage_type="thermal", dispersion_deg=0.8, base_damage=38, energy_cost=20, metal_cost=0, min_speed_uw_s=90.0, max_speed_uw_s=210.0, projectile_lifetime_ticks=900, cooldown_rounds=1, gravity_scale=0.5, interceptable=True, drag_factor=0.3, splash_pct=30)
weapon("particle_lance", "weapon.particle_lance", "particle_lance", weapon_class="energy", damage_type="energy", dispersion_deg=0.1, base_damage=30, energy_cost=26, metal_cost=0, min_speed_uw_s=1000.0, max_speed_uw_s=1100.0, projectile_lifetime_ticks=150, cooldown_rounds=1, gravity_scale=0.0, drag_factor=0.0, shield_bypass_pct=25, structure_share_pct=55)
weapon("emp_pulse", "weapon.emp_pulse", "emp_pulse", weapon_class="energy", damage_type="electromagnetic", dispersion_deg=1.0, base_damage=14, energy_cost=18, metal_cost=2, min_speed_uw_s=110.0, max_speed_uw_s=260.0, projectile_lifetime_ticks=900, cooldown_rounds=3, gravity_scale=0.4, drag_factor=0.2, emp_rounds=1)
# Área
weapon("seismic_charge", "weapon.seismic_charge", "seismic_charge", weapon_class="rocket", damage_type="seismic", dispersion_deg=1.8, base_damage=45, energy_cost=10, metal_cost=12, min_speed_uw_s=40.0, max_speed_uw_s=160.0, projectile_lifetime_ticks=900, thrust_accel_uw_s2=40.0, thrust_ticks=60, cooldown_rounds=1, interceptable=True, drag_factor=0.7)

# ============================================================ Naves
def ship(file, did, key, **kw):
    definition("definitions/ships/%s.tres" % file, "ShipDefinition", "ship_definition.gd", did, "ship", key, **kw)


ship("probe", "ship.probe", "probe", role="probe", metal_cost=10, energy_cost=10, speed_uw_per_round=490.0,
     required_structure_id="structure.orbital_dock", intel_rounds=4, max_active_per_owner=1)
ship("extractor", "ship.extractor", "extractor", role="extractor", metal_cost=30, energy_cost=10, speed_uw_per_round=380.0,
     required_structure_id="structure.orbital_dock", max_active_per_owner=2)
# P1 (NAVES_FROTAS_E_GUERRA_ORBITAL §5): corveta de ataque, cargueiro e mina orbital.
ship("corvette", "ship.corvette", "corvette", role="corvette", metal_cost=45, energy_cost=15, crystal_cost=3, speed_uw_per_round=420.0,
     required_structure_id="structure.orbital_dock", required_technology_id="technology.industry.corvette_hull_1", attack_damage=22, max_active_per_owner=2)
ship("cargo", "ship.cargo", "cargo", role="cargo", metal_cost=25, energy_cost=5, speed_uw_per_round=360.0,
     required_structure_id="structure.orbital_dock", required_technology_id="technology.industry.orbital_logistics_1", cargo_rounds=3, max_active_per_owner=1)
ship("orbital_mine", "ship.orbital_mine", "orbital_mine", role="mine", metal_cost=20, energy_cost=5, speed_uw_per_round=400.0,
     required_structure_id="structure.orbital_dock", required_technology_id="technology.defense.orbital_mines_1", max_active_per_owner=2)
# P2: fragata (cerco com casco) e interceptador (patrulha defensiva).
ship("frigate", "ship.frigate", "frigate", role="frigate", metal_cost=80, energy_cost=25, crystal_cost=6, speed_uw_per_round=340.0,
     required_structure_id="structure.orbital_dock", required_technology_id="technology.industry.frigate_hull_1", attack_damage=18, hull_points=4, station_rounds=2, max_active_per_owner=1)
ship("interceptor", "ship.interceptor", "interceptor", role="interceptor", metal_cost=30, energy_cost=10, crystal_cost=1, speed_uw_per_round=520.0,
     required_structure_id="structure.orbital_dock", required_technology_id="technology.defense.interceptor_wing_1", attack_damage=2, hull_points=1, station_rounds=4, max_active_per_owner=3)

# ============================================================ Tecnologias
def tech(file, did, key, **kw):
    # Teto de gasto de Dados por rodada cresce com o nível: a árvore inteira cabe numa partida longa.
    kw.setdefault("max_data_per_round", {1: 6, 2: 8, 3: 10, 4: 12}[kw.get("tier", 1)])
    definition("definitions/technologies/%s.tres" % file, "TechnologyDefinition", "technology_definition.gd", did, "technology", key, **kw)


tech("kinetic_artillery_1", "technology.ballistics.kinetic_artillery_1", "kinetic_1", branch="artillery", tier=1, data_cost=24, energy_start_cost=5, effect_kind="combat.kinetic_damage_bonus", effect_value=10)
tech("shield_harmonics_1", "technology.defense.shield_harmonics_1", "shield_1", branch="defense", tier=1, data_cost=24, energy_start_cost=5, effect_kind="combat.shield_max_bonus", effect_value=20)
tech("precision_metallurgy_1", "technology.industry.precision_metallurgy_1", "metallurgy_1", branch="industry", tier=1, data_cost=18, energy_start_cost=5, effect_kind="economy.metal_per_producer_bonus", effect_value=3)
tech("high_density_reactors_1", "technology.energy.high_density_reactors_1", "reactors_1", branch="energy", tier=1, data_cost=18, energy_start_cost=5, effect_kind="economy.energy_per_producer_bonus", effect_value=3)
tech("tracking_1", "technology.defense.tracking_1", "tracking_1", branch="defense", tier=1, data_cost=18, energy_start_cost=5, effect_kind="sensor.preview_horizon_bonus", effect_value=45)
tech("guidance_1", "technology.artillery.guidance_1", "guidance_1", branch="artillery", tier=2, data_cost=30, energy_start_cost=8, prerequisites=["technology.ballistics.kinetic_artillery_1"], effect_kind="unlock.structure", effect_target_id="structure.weapon.missile_silo")
tech("pulse_laser_1", "technology.energy.pulse_laser_1", "pulse_laser_1", branch="energy", tier=2, data_cost=30, energy_start_cost=8, crystal_start_cost=4, prerequisites=["technology.energy.high_density_reactors_1"], effect_kind="unlock.structure", effect_target_id="structure.weapon.pulse_laser_array")
tech("interception_1", "technology.defense.interception_1", "interception_1", branch="defense", tier=2, data_cost=30, energy_start_cost=8, prerequisites=["technology.defense.tracking_1"], effect_kind="defense.intercept_charges_bonus", effect_value=1)
tech("structural_armor_1", "technology.defense.structural_armor_1", "structural_armor_1", branch="defense", tier=2, data_cost=28, energy_start_cost=8, prerequisites=["technology.defense.shield_harmonics_1"], effect_kind="defense.structure_armor_pct", effect_value=25)
tech("orbital_logistics_1", "technology.industry.orbital_logistics_1", "orbital_logistics_1", branch="industry", tier=2, data_cost=26, energy_start_cost=8, prerequisites=["technology.industry.precision_metallurgy_1"], effect_kind="logistics.extraction_bonus", effect_value=1)
tech("ion_drives_1", "technology.energy.ion_drives_1", "ion_drives_1", branch="energy", tier=2, data_cost=24, energy_start_cost=8, prerequisites=["technology.energy.high_density_reactors_1"], effect_kind="logistics.ship_speed_pct", effect_value=30)
tech("fragmentation_1", "technology.artillery.fragmentation_1", "fragmentation_1", branch="artillery", tier=2, data_cost=28, energy_start_cost=8, prerequisites=["technology.ballistics.kinetic_artillery_1"], effect_kind="unlock.structure", effect_target_id="structure.weapon.fragmentation_battery")
tech("micro_missiles_1", "technology.artillery.micro_missiles_1", "micro_missiles_1", branch="artillery", tier=3, data_cost=34, energy_start_cost=10, crystal_start_cost=3, prerequisites=["technology.artillery.guidance_1"], effect_kind="unlock.structure", effect_target_id="structure.weapon.swarm_pod")
tech("core_piercer_1", "technology.artillery.core_piercer_1", "core_piercer_1", branch="artillery", tier=4, data_cost=44, energy_start_cost=12, crystal_start_cost=6, prerequisites=["technology.artillery.advanced_ordnance_1"], effect_kind="unlock.structure", effect_target_id="structure.weapon.core_piercer_battery")
tech("emp_1", "technology.energy.emp_1", "emp_1", branch="energy", tier=2, data_cost=28, energy_start_cost=8, crystal_start_cost=2, prerequisites=["technology.energy.high_density_reactors_1"], effect_kind="unlock.structure", effect_target_id="structure.weapon.emp_projector")
tech("plasma_containment_1", "technology.energy.plasma_containment_1", "plasma_containment_1", branch="energy", tier=3, data_cost=34, energy_start_cost=10, crystal_start_cost=4, prerequisites=["technology.energy.pulse_laser_1"], effect_kind="unlock.structure", effect_target_id="structure.weapon.plasma_projector")
tech("particle_lance_1", "technology.energy.particle_lance_1", "particle_lance_1", branch="energy", tier=3, data_cost=36, energy_start_cost=10, crystal_start_cost=5, prerequisites=["technology.energy.pulse_laser_1"], effect_kind="unlock.structure", effect_target_id="structure.weapon.particle_lance_array")
tech("gravitic_1", "technology.energy.gravitic_1", "gravitic_1", branch="energy", tier=4, data_cost=46, energy_start_cost=12, crystal_start_cost=8, prerequisites=["technology.energy.plasma_containment_1", "technology.defense.structural_armor_1"], effect_kind="unlock.structure", effect_target_id="structure.weapon.torpedo_bay")
tech("singularity_1", "technology.energy.singularity_1", "singularity_1", branch="energy", tier=4, data_cost=52, energy_start_cost=14, crystal_start_cost=10, prerequisites=["technology.energy.gravitic_1"], effect_kind="unlock.structure", effect_target_id="structure.weapon.singularity_projector")
tech("repulsor_1", "technology.energy.repulsor_1", "repulsor_1", branch="energy", tier=4, data_cost=48, energy_start_cost=12, crystal_start_cost=8, prerequisites=["technology.energy.gravitic_1"], effect_kind="unlock.structure", effect_target_id="structure.weapon.repulsor_battery")
tech("gravity_lens_1", "technology.defense.gravity_lens_1", "gravity_lens_1", branch="defense", tier=4, data_cost=48, energy_start_cost=12, crystal_start_cost=8, prerequisites=["technology.energy.gravitic_1", "technology.defense.interception_1"], effect_kind="unlock.structure", effect_target_id="structure.gravity_lens")
tech("frigate_hull_1", "technology.industry.frigate_hull_1", "frigate_hull_1", branch="industry", tier=4, data_cost=40, energy_start_cost=12, crystal_start_cost=4, prerequisites=["technology.industry.corvette_hull_1"], effect_kind="unlock.ship", effect_target_id="ship.frigate")
tech("interceptor_wing_1", "technology.defense.interceptor_wing_1", "interceptor_wing_1", branch="defense", tier=3, data_cost=30, energy_start_cost=8, crystal_start_cost=2, prerequisites=["technology.defense.interception_1"], effect_kind="unlock.ship", effect_target_id="ship.interceptor")
tech("seismic_1", "technology.industry.seismic_1", "seismic_1", branch="industry", tier=3, data_cost=32, energy_start_cost=10, crystal_start_cost=3, prerequisites=["technology.industry.orbital_logistics_1"], effect_kind="unlock.structure", effect_target_id="structure.weapon.seismic_launcher")
tech("corvette_hull_1", "technology.industry.corvette_hull_1", "corvette_hull_1", branch="industry", tier=3, data_cost=32, energy_start_cost=10, crystal_start_cost=2, prerequisites=["technology.industry.orbital_logistics_1"], effect_kind="unlock.ship", effect_target_id="ship.corvette")
tech("orbital_mines_1", "technology.defense.orbital_mines_1", "orbital_mines_1", branch="defense", tier=3, data_cost=30, energy_start_cost=8, prerequisites=["technology.defense.interception_1"], effect_kind="unlock.ship", effect_target_id="ship.orbital_mine")
tech("advanced_ordnance_1", "technology.artillery.advanced_ordnance_1", "advanced_ordnance_1", branch="artillery", tier=3, data_cost=36, energy_start_cost=10, crystal_start_cost=4, prerequisites=["technology.artillery.guidance_1"], effect_kind="combat.explosive_damage_bonus", effect_value=8)

# ============================================================ Arquétipos
def arch(file, did, key, col, core, mods, excl, sig, start, build_bias, research_bias):
    props = {"definition_id": sn(did), "doctrine_id": sn("doctrine.%s" % key), "display_color": color(*col),
             "prototype_core": core, "modifiers": mods, "exclusive_structure_id": sn(excl),
             "signature_technology_ids": psa(*sig), "starting_structure_ids": psa(*start),
             "bonus_key": sn("content.archetype.%s.bonus" % key), "limitation_key": sn("content.archetype.%s.limitation" % key),
             "playstyle_key": sn("content.archetype.%s.style" % key), "counterplay_key": sn("content.archetype.%s.counter" % key),
             "ai_build_bias": psa(*build_bias), "ai_research_bias": psa(*research_bias)}
    props.update(keys("archetype", key))
    write("definitions/factions/%s.tres" % file, "FactionArchetype", "faction_archetype.gd", props)


arch("industrial", "faction.archetype.industrial", "industrial", (1.0, 0.68, 0.3, 1), True,
     {"production.metal_pct": 20, "recycle.refund_pct": 10, "cost.advanced_weapon_metal_pct": 10},
     "structure.exclusive.manufacturing_complex", ["technology.industry.precision_metallurgy_1"], ["structure.basic_mine"],
     ["structure.weapon.kinetic_battery", "structure.basic_mine", "structure.exclusive.manufacturing_complex", "structure.orbital_dock", "structure.workshop", "structure.weapon.heavy_cannon_battery", "structure.weapon.mortar_emplacement"],
     ["technology.industry.precision_metallurgy_1", "technology.ballistics.kinetic_artillery_1", "technology.industry.orbital_logistics_1", "technology.industry.corvette_hull_1", "technology.industry.frigate_hull_1"])
arch("energetic", "faction.archetype.energetic", "energetic", (1.0, 0.9, 0.35, 1), False,
     {"production.energy_pct": 15, "cost.active_energy_pct": -5, "defense.reactor_damage_pct": 25},
     "structure.exclusive.capacitor_bank", ["technology.energy.high_density_reactors_1", "technology.energy.pulse_laser_1"], ["structure.basic_reactor"],
     ["structure.weapon.kinetic_battery", "structure.basic_laboratory", "structure.basic_mine", "structure.refinery", "structure.weapon.pulse_laser_array", "structure.exclusive.capacitor_bank", "structure.weapon.plasma_projector"],
     ["technology.energy.high_density_reactors_1", "technology.energy.pulse_laser_1", "technology.defense.shield_harmonics_1", "technology.energy.plasma_containment_1", "technology.defense.structural_armor_1", "technology.energy.gravitic_1", "technology.energy.singularity_1"])
arch("belligerent", "faction.archetype.belligerent", "belligerent", (1.0, 0.45, 0.35, 1), True,
     {"cost.fire_metal_pct": -15, "combat.dispersion_pct": -20, "production.metal_pct": -10, "cost.economic_metal_pct": 5},
     "structure.exclusive.campaign_arsenal", ["technology.ballistics.kinetic_artillery_1", "technology.artillery.guidance_1"], ["structure.weapon.kinetic_battery"],
     ["structure.basic_mine", "structure.weapon.rocket_launcher", "structure.basic_laboratory", "structure.exclusive.campaign_arsenal", "structure.radar", "structure.weapon.missile_silo", "structure.weapon.swarm_pod"],
     ["technology.ballistics.kinetic_artillery_1", "technology.artillery.guidance_1", "technology.artillery.advanced_ordnance_1", "technology.artillery.micro_missiles_1"])
arch("fortified", "faction.archetype.fortified", "fortified", (0.45, 0.85, 1.0, 1), True,
     {"defense.shield_absorb_pct": 5, "defense.repair_pct": 5, "cost.weapon_metal_pct": 10},
     "structure.exclusive.defense_bastion", ["technology.defense.shield_harmonics_1", "technology.defense.interception_1"], ["structure.point_defense"],
     ["structure.weapon.kinetic_battery", "structure.basic_mine", "structure.workshop", "structure.refinery", "structure.shield_generator", "structure.exclusive.defense_bastion", "structure.weapon.fragmentation_battery"],
     ["technology.defense.shield_harmonics_1", "technology.defense.structural_armor_1", "technology.ballistics.kinetic_artillery_1", "technology.artillery.fragmentation_1", "technology.defense.interceptor_wing_1"])
arch("scientific", "faction.archetype.scientific", "scientific", (0.65, 0.55, 1.0, 1), False,
     {"production.science_pct": 20, "research.tier1_data_cost_pct": -10, "cost.research_metal_pct": 10, "cost.defense_metal_pct": 5},
     "structure.exclusive.tactical_observatory", ["technology.defense.tracking_1"], ["structure.basic_laboratory"],
     ["structure.weapon.kinetic_battery", "structure.basic_mine", "structure.radar", "structure.orbital_dock", "structure.exclusive.tactical_observatory", "structure.weapon.missile_silo", "structure.weapon.emp_projector"],
     ["technology.defense.tracking_1", "technology.ballistics.kinetic_artillery_1", "technology.artillery.guidance_1", "technology.energy.high_density_reactors_1", "technology.energy.emp_1"])
arch("logistics", "faction.archetype.logistics", "logistics", (0.5, 1.0, 0.6, 1), False,
     {"storage.capacity_pct": 20, "recycle.refund_pct": 5, "logistics.ship_speed_pct": 20},
     "structure.exclusive.logistics_center", ["technology.industry.orbital_logistics_1"], ["structure.weapon.kinetic_battery"],
     ["structure.basic_mine", "structure.orbital_dock", "structure.depot", "structure.basic_reactor", "structure.exclusive.logistics_center", "structure.weapon.rocket_launcher", "structure.weapon.mortar_emplacement"],
     ["technology.industry.precision_metallurgy_1", "technology.industry.orbital_logistics_1", "technology.ballistics.kinetic_artillery_1", "technology.industry.corvette_hull_1", "technology.industry.frigate_hull_1"])

# ============================================================ Eventos dinâmicos
def event(file, did, key, **kw):
    definition("definitions/events/%s.tres" % file, "DynamicEventDefinition", "dynamic_event_definition.gd", did, "event", key, **kw)


event("solar_flare", "event.star.solar_flare", "solar_flare", category=sn("stellar"), warning_rounds=1, duration_rounds=1, effect_kind="event.shield_drain", effect_value=15, weight=3, min_round=4)
event("ion_storm", "event.orbital.ion_storm", "ion_storm", category=sn("orbital"), warning_rounds=1, duration_rounds=2, effect_kind="event.preview_horizon_penalty", effect_value=60, weight=2, min_round=5)
event("metal_meteors", "event.orbital.metal_meteors", "metal_meteors", category=sn("orbital"), warning_rounds=1, duration_rounds=2, effect_kind="event.resource_rain", effect_value=10, weight=2, min_round=3)
event("meteoroid_strike", "event.planetary.meteoroid_strike", "meteoroid_strike", category=sn("planetary"), warning_rounds=1, duration_rounds=1, effect_kind="event.meteoroid_strike", effect_value=18, weight=2, min_round=4)
event("deposit_discovery", "event.economic.deposit_discovery", "deposit_discovery", category=sn("economic"), warning_rounds=1, duration_rounds=3, effect_kind="event.deposit_discovery", effect_value=3, weight=2, min_round=3)
event("logistics_disruption", "event.orbital.logistics_disruption", "logistics_disruption", category=sn("orbital"), warning_rounds=1, duration_rounds=1, effect_kind="event.logistics_delay", effect_value=1, weight=1, min_round=4)
event("volcanic_activity", "event.planetary.volcanic_activity", "volcanic_activity", category=sn("planetary"), warning_rounds=1, duration_rounds=2, effect_kind="event.volcanic_activity", effect_value=6, weight=2, min_round=3)
# P2: massas temporárias no simulador (anunciadas com posição; mudam a prévia de todos igualmente).
event("gravity_anomaly", "event.orbital.gravity_anomaly", "gravity_anomaly", category=sn("orbital"), warning_rounds=1, duration_rounds=3, effect_kind="event.gravity_anomaly", effect_value=70, weight=2, min_round=5)
event("comet", "event.orbital.comet", "comet", category=sn("orbital"), warning_rounds=1, duration_rounds=2, effect_kind="event.comet", effect_value=25, weight=1, min_round=6)
ALL_EVENTS = ["event.orbital.gravity_anomaly", "event.orbital.comet", "event.orbital.ion_storm", "event.orbital.metal_meteors", "event.star.solar_flare", "event.planetary.meteoroid_strike",
              "event.economic.deposit_discovery", "event.orbital.logistics_disruption", "event.planetary.volcanic_activity"]

# ============================================================ Objetivos e modos
def objective(file, did, key, **kw):
    definition("definitions/objectives/%s.tres" % file, "ObjectiveDefinition", "objective_definition.gd", did, "objective", key, **kw)


objective("first_core_hit", "objective.first_core_hit", "first_core_hit", kind="objective.first_core_hit", reward_resource_id="resource.metal", reward_amount=15, reward_score=8)
objective("claim_asteroid", "objective.claim_asteroid", "claim_asteroid", kind="objective.claim_body_kind", param="asteroid", reward_resource_id="resource.crystal", reward_amount=5, reward_score=10)
objective("claim_planetoid", "objective.claim_planetoid", "claim_planetoid", kind="objective.claim_body_kind", param="planetoid", reward_resource_id="resource.metal", reward_amount=20, reward_score=15)
objective("research_tier2", "objective.research_tier2", "research_tier2", kind="objective.research_tier", value=2, reward_resource_id="resource.science_data", reward_amount=10, reward_score=10)
objective("destroy_weapon", "objective.destroy_weapon", "destroy_weapon", kind="objective.destroy_enemy_structure", param="weapon", reward_resource_id="resource.metal", reward_amount=20, reward_score=12)
objective("hold_two_bodies", "objective.hold_two_bodies", "hold_two_bodies", kind="objective.hold_bodies", value=2, reward_resource_id="resource.energy", reward_amount=20, reward_score=12)


def mode(file, did, key, **kw):
    definition("definitions/modes/%s.tres" % file, "MatchModeDefinition", "match_mode_definition.gd", did, "mode", key, **kw)


mode("classic", "mode.duel.classic", "classic", victory_kind="core",
     objective_ids=["objective.first_core_hit", "objective.claim_asteroid", "objective.research_tier2", "objective.destroy_weapon"])
mode("points", "mode.duel.points", "points", victory_kind="points", max_rounds=24,
     objective_ids=["objective.first_core_hit", "objective.claim_asteroid", "objective.claim_planetoid", "objective.research_tier2", "objective.destroy_weapon", "objective.hold_two_bodies"])
mode("control", "mode.duel.control", "control", victory_kind="control", control_rounds_to_win=6,
     objective_ids=["objective.claim_planetoid", "objective.first_core_hit", "objective.hold_two_bodies"])
# Combate livre: disparos sem custo e sem limite de rodadas, mas com progressão natural (as armas vêm da pesquisa e da construção).
mode("survival", "mode.survival", "survival", victory_kind="survival", max_rounds=18, ai_coalition=True,
     objective_ids=["objective.first_core_hit", "objective.destroy_weapon"])
mode("economic", "mode.economic_domination", "economic", victory_kind="economy", economy_target=45, max_rounds=40,
     objective_ids=["objective.claim_asteroid", "objective.research_tier2", "objective.hold_two_bodies"])
mode("free", "mode.free_combat", "free", victory_kind="core", max_rounds=999, free_fire=True)

# ============================================================ IA
def ai(file, did, key, **kw):
    definition("definitions/ai/%s.tres" % file, "AIProfileDefinition", "ai_profile_definition.gd", did, "ai", key, **kw)


ai("trainee", "ai.profile.trainee", "trainee", aim_angle_samples=8, aim_power_samples=3, aim_refine_passes=1, estimate_with_star_gravity=False,
   weight_fire_hit=55.0, weight_build=34.0, weight_research=30.0)
ai("standard", "ai.profile.standard", "standard")
ai("veteran", "ai.profile.veteran", "veteran", aim_angle_samples=24, aim_power_samples=5, aim_refine_passes=3,
   repair_core_threshold=0.65, weight_fire_hit=80.0)

# ============================================================ Cenários
def planet_setup(pdef, r, period, phase, kind, arch_id, ai_profile=None):
    d = {"planet_definition_id": sn(pdef), "orbit_radius_uw": float(r), "period_ticks": period,
         "initial_phase_rad": float(phase), "participant_kind": sn(kind), "faction_archetype_id": sn(arch_id)}
    if ai_profile:
        d["ai_profile_id"] = sn(ai_profile)
    return d


def body_setup(bdef, parent, r, period, phase):
    return {"body_definition_id": sn(bdef), "parent": ("str", parent), "orbit_radius_uw": float(r),
            "period_ticks": period, "initial_phase_rad": float(phase)}


def kepler(r):
    return int(round(5400 * (r / 600.0) ** 1.5))


def scenario(file, did, key, planets, bodies, **kw):
    subs = []
    refs = []
    for i, p in enumerate(planets):
        subs.append(("planet_%d" % i, "scenario_planet_setup.gd", p))
        refs.append('SubResource("planet_%d")' % i)
    brefs = []
    for i, b in enumerate(bodies):
        subs.append(("body_%d" % i, "scenario_body_setup.gd", b))
        brefs.append('SubResource("body_%d")' % i)
    props = {"definition_id": sn(did)}
    props.update(keys("scenario", key))
    props.update({"star_definition_id": sn("star.main_sequence.yellow"), "gravitational_constant": 1.0,
                  "region_radius_uw": 2600.0, "turn_physics_ticks": 120, "initial_phase_jitter_rad": 0.35,
                  "preview_horizon_ticks": 150, "max_rounds": 40,
                  "planets": ("raw", "Array[Resource]([%s])" % ", ".join(refs)),
                  "minor_bodies": ("raw", "Array[Resource]([%s])" % ", ".join(brefs)),
                  "starting_crystal": 10, "core_max": 200, "shield_max": 60, "shield_recharge_per_round": 15,
                  "event_first_round": 3, "event_min_gap_rounds": 4, "event_chance_pct": 45})
    props.update(kw)
    write("scenarios/%s.tres" % file, "ScenarioDefinition", "scenario_definition.gd", props, subs)


DUEL_PLANETS = [planet_setup("planet.terrestrial.terra_nova", 600, 5400, 0.0, "human", "faction.archetype.belligerent"),
                planet_setup("planet.rocky.kharon", 1065, 9000, 1.9, "local_ai", "faction.archetype.fortified", "ai.profile.standard")]
scenario("duel_two_planets", "scenario.duel.two_planets", "duel", DUEL_PLANETS, [],
         event_definition_ids=["event.orbital.ion_storm", "event.orbital.metal_meteors", "event.star.solar_flare", "event.planetary.meteoroid_strike", "event.planetary.volcanic_activity"])
scenario("duel_belt", "scenario.duel.belt", "belt", DUEL_PLANETS, [
    body_setup("body.moon.rocky", "planet:0", 45.0, 1200, 0.5),
    body_setup("body.moon.icy", "planet:1", 60.0, 1680, 2.4),
    body_setup("body.asteroid.metallic", "star", 835.0, kepler(835), 0.9),
    body_setup("body.asteroid.rocky", "star", 845.0, kepler(845), 3.0),
    body_setup("body.asteroid.crystal", "star", 825.0, kepler(825), 5.0),
    body_setup("body.planetoid.carbonaceous", "star", 1435.0, kepler(1435), 4.2),
], event_definition_ids=ALL_EVENTS)
scenario("duel_storm", "scenario.duel.storm", "storm", [
    planet_setup("planet.oceanic.thalassa", 625, kepler(625), 0.4, "human", "faction.archetype.belligerent"),
    planet_setup("planet.icy.glacies", 1100, kepler(1100), 2.5, "local_ai", "faction.archetype.energetic", "ai.profile.standard")],
    [body_setup("body.asteroid.rocky", "star", 860.0, kepler(860), 1.2), body_setup("body.asteroid.crystal", "star", 850.0, kepler(850), 4.3)],
    event_definition_ids=ALL_EVENTS, event_first_round=2, event_min_gap_rounds=2, event_chance_pct=75,
    star_definition_id=sn("star.main_sequence.white"))
scenario("arena_procedural", "scenario.arena.procedural", "arena", DUEL_PLANETS, [], event_definition_ids=ALL_EVENTS)

# ============================================================ Campanha
def mission(file, did, key, **kw):
    props = {"definition_id": sn(did), "context_key": sn("content.mission.%s.context" % key),
             "briefing_key": sn("content.mission.%s.briefing" % key), "restrictions_key": sn("content.mission.%s.restrictions" % key)}
    props.update(keys("mission", key))
    props.update(kw)
    write("campaign/missions/%s.tres" % file, "MissionDefinition", "mission_definition.gd", props)


mission("m01_first_contact", "mission.m01_first_contact", "m01", scenario_id="scenario.duel.two_planets", mode_id="mode.duel.classic",
        allowed_player_archetypes=["faction.archetype.belligerent"], ai_archetype_id="faction.archetype.industrial",
        ai_profile_id="ai.profile.trainee", match_seed=101, reward_starting_metal=15)
mission("m02_iron_belt", "mission.m02_iron_belt", "m02", scenario_id="scenario.duel.belt", mode_id="mode.duel.points",
        allowed_player_archetypes=["faction.archetype.industrial", "faction.archetype.belligerent", "faction.archetype.logistics"],
        ai_archetype_id="faction.archetype.belligerent", match_seed=202, requires_mission_ids=["mission.m01_first_contact"],
        reward_starting_crystal=5, reward_metal_per_secondary=5)
mission("m03_sentinel_moon", "mission.m03_sentinel_moon", "m03", scenario_id="scenario.arena.procedural", arena_seed=7,
        mode_id="mode.duel.classic", ai_archetype_id="faction.archetype.fortified", match_seed=303,
        requires_mission_ids=["mission.m02_iron_belt"], reward_technology_id="technology.defense.shield_harmonics_1")
mission("m04_storm_season", "mission.m04_storm_season", "m04", scenario_id="scenario.duel.storm", mode_id="mode.duel.classic",
        ai_archetype_id="faction.archetype.energetic", match_seed=404, requires_mission_ids=["mission.m02_iron_belt"],
        optional=True, reward_starting_metal=10)
mission("m05_wandering_planetoid", "mission.m05_wandering_planetoid", "m05", scenario_id="scenario.duel.belt", mode_id="mode.duel.control",
        ai_archetype_id="faction.archetype.belligerent", ai_profile_id="ai.profile.veteran", match_seed=505,
        requires_mission_ids=["mission.m03_sentinel_moon"], branch_group=sn("finale"), ending_key=sn("content.mission.m05.ending"))
# Ramificação (CAMPANHA P2): depois da Lua sentinela, escolher a rota militar (m05) ou a comercial (m06).
mission("m06_crystal_route", "mission.m06_crystal_route", "m06", scenario_id="scenario.duel.belt", mode_id="mode.economic_domination",
        ai_archetype_id="faction.archetype.industrial", ai_profile_id="ai.profile.standard", match_seed=606,
        requires_mission_ids=["mission.m03_sentinel_moon"], branch_group=sn("finale"), ending_key=sn("content.mission.m06.ending"))
props = {"definition_id": sn("campaign.kharon_frontier"),
         "mission_ids": psa("mission.m01_first_contact", "mission.m02_iron_belt", "mission.m03_sentinel_moon", "mission.m04_storm_season", "mission.m05_wandering_planetoid", "mission.m06_crystal_route"),
         "intro_key": sn("content.campaign.kharon_frontier.intro"), "epilogue_key": sn("content.campaign.kharon_frontier.epilogue")}
props.update(keys("campaign", "kharon_frontier"))
write("campaign/kharon_frontier.tres", "CampaignDefinition", "campaign_definition.gd", props)

# ============================================================ Manifesto
paths = sorted(glob.glob(os.path.join(DATA, "definitions", "**", "*.tres"), recursive=True)
               + glob.glob(os.path.join(DATA, "scenarios", "*.tres"))
               + glob.glob(os.path.join(DATA, "campaign", "**", "*.tres"), recursive=True))
res = ["res://data/" + os.path.relpath(p, DATA).replace(os.sep, "/") for p in paths]
manifest = ['[gd_resource type="Resource" script_class="ContentManifest" format=3]', "",
            '[ext_resource type="Script" path="res://scripts/domain/content/content_manifest.gd" id="1_script"]', "",
            "[resource]", 'script = ExtResource("1_script")', 'manifest_id = &"content.base"',
            "content_version = %d" % CONTENT_VERSION,
            "definition_paths = PackedStringArray(%s)" % ", ".join('"%s"' % p for p in res)]
open(os.path.join(DATA, "catalogs", "content_manifest.tres"), "w").write("\n".join(manifest) + "\n")
print("%d definições no manifesto" % len(res))
