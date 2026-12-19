class_name DynamicEventDefinition
extends ContentDefinition
## Evento dinâmico com causa, aviso e consequência (EVENTOS_DINAMICOS §2–3, P0/P1).
## Sorteado por um fluxo RNG próprio salvo na partida; sempre simétrico no duelo.

const EFFECT_SHIELD_DRAIN: StringName = &"event.shield_drain"
const EFFECT_PREVIEW_PENALTY: StringName = &"event.preview_horizon_penalty"
const EFFECT_RESOURCE_RAIN: StringName = &"event.resource_rain"
## P1 — eventos locais.
const EFFECT_METEOROID_STRIKE: StringName = &"event.meteoroid_strike"     # dano no mesmo slot dos dois planetas
const EFFECT_DEPOSIT_DISCOVERY: StringName = &"event.deposit_discovery"   # rendimento extra de asteroides
const EFFECT_LOGISTICS_DELAY: StringName = &"event.logistics_delay"       # naves em trânsito atrasam
const EFFECT_VOLCANIC_ACTIVITY: StringName = &"event.volcanic_activity"   # planetas vulcânicos: +Metal, sem recarga de escudo
## P2 — massas temporárias que entram no simulador (prévia, IA e resolução).
const EFFECT_GRAVITY_ANOMALY: StringName = &"event.gravity_anomaly"     # ponto de massa parado entre as órbitas
const EFFECT_COMET: StringName = &"event.comet"                         # massa que atravessa o sistema em linha reta
## Fenda cósmica: um planeta errante menor surge na borda em rota de colisão com um participante.
const EFFECT_COSMIC_RIFT: StringName = &"event.cosmic_rift"
const EFFECTS: Array[StringName] = [EFFECT_SHIELD_DRAIN, EFFECT_PREVIEW_PENALTY, EFFECT_RESOURCE_RAIN,
	EFFECT_METEOROID_STRIKE, EFFECT_DEPOSIT_DISCOVERY, EFFECT_LOGISTICS_DELAY, EFFECT_VOLCANIC_ACTIVITY,
	EFFECT_GRAVITY_ANOMALY, EFFECT_COMET, EFFECT_COSMIC_RIFT]


func is_mass_event() -> bool:
	return effect_kind == EFFECT_GRAVITY_ANOMALY or effect_kind == EFFECT_COMET
const CATEGORIES: Array[StringName] = [&"stellar", &"planetary", &"orbital", &"economic"]

@export var category: StringName = &"stellar"
@export var warning_rounds: int = 1
@export var duration_rounds: int = 1
@export var effect_kind: StringName
@export var effect_value: int = 0
@export var weight: int = 1
@export var min_round: int = 1


func expected_namespace() -> String:
	return "event"


func _validate_specific(r: ValidationResult, _c: ContentCatalog, p: String) -> void:
	if not CATEGORIES.has(category):
		r.add_error(&"ERR_UNKNOWN_ENUM", p + ".category", category)
	if not EFFECTS.has(effect_kind):
		r.add_error(&"ERR_UNKNOWN_ENUM", p + ".effect_kind", effect_kind)
	if warning_rounds < 1:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".warning_rounds", "evento exige aviso prévio")
	if duration_rounds < 1 or weight < 1 or min_round < 1 or effect_value < 0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".params")
