extends SceneTree
## Simulações IA × IA do modo Incursão (balanceamento). godot --headless --path . -s res://tests/tools/incursion_sim.gd -- <n>

func _init() -> void:
	var catalog := ContentCatalog.new()
	catalog.load_manifest("res://data/catalogs/content_manifest.tres")
	var n := 6
	if not OS.get_cmdline_user_args().is_empty():
		n = int(OS.get_cmdline_user_args()[0])
	var archs := [&"faction.archetype.belligerent", &"faction.archetype.energetic", &"faction.archetype.fortified",
		&"faction.archetype.industrial", &"faction.archetype.scientific", &"faction.archetype.logistics"]
	for i in n:
		var a: StringName = archs[i % archs.size()]
		var session := MatchSession.new_match(catalog, &"scenario.arena.procedural", 100 + i,
			{0: a, 1: &"faction.archetype.belligerent"}, {"mode_id": "mode.incursion", "arena_seed": 200 + i})
		for p in session.state.participants:
			p.ai_profile_id = &"ai.profile.standard"
		var hits := 0
		var shots := 0
		for t in 80:
			if session.state.is_finished():
				break
			var actor := session.state.active_participant()
			var f := SimpleAI.decide_free(session, actor.entity_id)
			if not f.is_empty():
				session.submit(GameCommand.create(session.state, actor.entity_id, f["command_type"], f["payload"], StringName("f%d" % t)))
			var d := SimpleAI.decide(session, actor.entity_id)
			if d["command_type"] == GameCommand.FIRE and actor == session.state.participants[0]:
				shots += 1
			var r := session.submit(GameCommand.create(session.state, actor.entity_id, d["command_type"], d["payload"], StringName("c%d" % t)))
			if not r.accepted:
				session.submit(GameCommand.create(session.state, actor.entity_id, GameCommand.PASS, {}, StringName("p%d" % t)))
			for e in r.events:
				if e.event_type == &"projectile.impact_resolved" and e.payload.has("deflection_uw_s"):
					hits += 1
		var s := session.state
		var inv := s.get_planet(IncursionRules.invader_planet_id(s))
		var me := s.home_planet(s.participants[0].entity_id)
		print("seed %d %s: %s rodada %d desvio %.2f UW/s acertos %d/%d disparos; núcleo alvo %d intruso %d/%d; %s" % [100 + i, a,
			s.incursion["status"], s.round_number, float(s.incursion["deflection_uw_s"]), hits, shots, me.combat.core,
			inv.combat.core, inv.combat.core_max, str(s.result.reason) if s.result != null else "-"])
	quit()
