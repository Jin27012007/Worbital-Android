extends SceneTree
## Sonda dos corpos errantes: velocidades, captura, propulsores. godot --headless --path . -s res://tests/tools/rogue_probe.gd
func _init() -> void:
	var catalog := ContentCatalog.new()
	catalog.load_manifest("res://data/catalogs/content_manifest.tres")
	for mode in ["mode.incursion", "mode.incursion_triple"]:
		var session := MatchSession.new_match(catalog, &"scenario.arena.procedural", 31,
			{0: &"faction.archetype.belligerent", 1: &"faction.archetype.belligerent"}, {"mode_id": mode, "arena_seed": 7})
		var s := session.state
		for e in s.incursions:
			var pid := StringName(e["planet"])
			var f := IncursionRules.forecast(s, e)
			var eff := IncursionRules.push_efficiency(s, e)
			print("%s %s v=%.1f rel0=%.1f cap<%.1f rounds=%d coll=%s eff lat=%.1f brake=%.1f ratio=%.2f thr=%d" % [mode, e["kind"],
				s.body_velocity(pid, 0).length(), float(e["rel_speed0"]), IncursionRules.capture_speed(e), int(f["rounds_left"]),
				str(f["collision"]), float(eff.get("lateral", 0)), float(eff.get("brake", 0)), float(eff.get("ratio", 0)),
				s.get_planet(pid).structures.size()])
	quit()
