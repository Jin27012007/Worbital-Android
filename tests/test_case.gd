class_name TestCase
extends RefCounted
## Base mínima de testes headless (sem dependências externas).

var failures: Array[String] = []
var current_test: String = ""
var catalog: ContentCatalog
## Árvore do executor (testes de interface precisam da Viewport raiz).
var tree: SceneTree


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append("%s: %s" % [current_test, msg])


func check_eq(a: Variant, b: Variant, msg: String) -> void:
	if a != b:
		failures.append("%s: %s (esperado %s, obtido %s)" % [current_test, msg, str(b), str(a)])


## Padrão dos testes: ambos Bélicos (começam com Canhão cinético instalado).
const BOTH_ARMED: Dictionary = {0: &"faction.archetype.belligerent", 1: &"faction.archetype.belligerent"}


func new_session(root_seed: int = 42, archetypes: Dictionary = BOTH_ARMED, scenario_id: StringName = &"scenario.duel.two_planets",
		options: Dictionary = {}) -> MatchSession:
	return MatchSession.new_match(catalog, scenario_id, root_seed, archetypes, options)


var _cmd_counter: int = 0


func cmd(session: MatchSession, type: StringName, payload: Dictionary = {}) -> GameCommand:
	_cmd_counter += 1
	return GameCommand.create(session.state, session.state.active_participant().entity_id, type, payload,
		StringName("test_cmd_%d" % _cmd_counter))


func fire_payload(session: MatchSession, angle: float, power: float) -> Dictionary:
	var planet := session.state.home_planet(session.state.active_participant().entity_id)
	return {"weapon_instance_id": String(session.state.weapon_of_planet(planet.entity_id).entity_id),
		"origin_entity_id": String(planet.entity_id), "angle_rad": angle, "power": power}


func snapshot_text(session: MatchSession) -> String:
	return CanonicalJson.stringify(SnapshotCodec.encode(session.state, session.catalog))


## Executa uma partida IA x IA (ambos os lados decididos pela SimpleAI) por até `max_turns`.
func run_ai_turns(session: MatchSession, max_turns: int) -> void:
	for p in session.state.participants:
		if String(p.ai_profile_id).is_empty():
			p.ai_profile_id = &"ai.profile.standard"
	for i in max_turns:
		if session.state.is_finished():
			return
		var actor := session.state.active_participant()
		var f := SimpleAI.decide_free(session, actor.entity_id)
		if not f.is_empty():
			var fc := GameCommand.create(session.state, actor.entity_id, f["command_type"], f["payload"], StringName("ai_free_%d" % i))
			var fres := session.submit(fc)
			check(fres.accepted, "IA emitiu ação livre rejeitada: %s %s" % [f["command_type"], fres.error_code])
		var d := SimpleAI.decide(session, actor.entity_id)
		var c := GameCommand.create(session.state, actor.entity_id, d["command_type"], d["payload"], StringName("ai_%d" % i))
		var res := session.submit(c)
		check(res.accepted, "IA emitiu comando rejeitado: %s %s" % [d["command_type"], res.error_code])
