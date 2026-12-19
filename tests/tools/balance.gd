extends SceneTree

## Tempo de partida simulado por turno (mira + animação em câmera lenta), para o relógio de 20 min.
const SIM_TURN_MS: int = 25000
## Simulação de balanceamento: partidas IA × IA em lote, uma linha JSON por partida.
## Uso: godot --headless --path . -s res://tests/tools/balance.gd -- <saida.jsonl> <shard> <shards> <seeds> [conjunto]
## Conjuntos: "matrix" (arquétipo × arquétipo no duelo clássico), "new" (arquétipos novos × originais) e "modes" (mapas e modos).
## Sementes ímpares da matriz invertem os planetas: quem joga primeiro fica na órbita externa,
## separando a vantagem de iniciativa da vantagem de órbita.

const ARCHS: Array[StringName] = [&"faction.archetype.industrial", &"faction.archetype.energetic", &"faction.archetype.belligerent",
	&"faction.archetype.fortified", &"faction.archetype.scientific", &"faction.archetype.logistics"]
## Conjunto "new": os arquétipos novos contra os seis originais, nas duas ordens de jogada.
const NEW_ARCHS: Array[StringName] = [&"faction.archetype.gravitic", &"faction.archetype.corsair",
	&"faction.archetype.crystalline", &"faction.archetype.siege"]
const MODE_CONFIGS: Array = [
	["scenario.duel.two_planets", "mode.duel.classic", -1],
	["scenario.duel.belt", "mode.duel.classic", -1],
	["scenario.duel.belt", "mode.duel.points", -1],
	["scenario.duel.belt", "mode.duel.control", -1],
	["scenario.duel.storm", "mode.duel.classic", -1],
	["scenario.arena.procedural", "mode.duel.classic", 0],
	["scenario.arena.procedural", "mode.duel.control", 0],
]
const MAX_TURNS: int = 90

var catalog: ContentCatalog


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out_path := args[0]
	var shard := int(args[1])
	var shards := int(args[2])
	var seeds := int(args[3])
	var set_name := args[4] if args.size() > 4 else "matrix"
	catalog = ContentCatalog.new()
	catalog.load_manifest("res://data/catalogs/content_manifest.tres")
	var jobs := []
	if set_name == "matrix":
		for a in ARCHS:
			for b in ARCHS:
				for sd in seeds:
					jobs.append({"scenario": "scenario.duel.two_planets", "mode": "mode.duel.classic", "arena": -1, "a": a, "b": b, "seed": 1000 + sd, "swap": sd % 2 == 1})
	elif set_name == "new":
		for a in NEW_ARCHS:
			for b in ARCHS:
				for sd in seeds:
					jobs.append({"scenario": "scenario.duel.two_planets", "mode": "mode.duel.classic", "arena": -1, "a": a, "b": b, "seed": 1000 + sd, "swap": sd % 2 == 1})
					jobs.append({"scenario": "scenario.duel.two_planets", "mode": "mode.duel.classic", "arena": -1, "a": b, "b": a, "seed": 1000 + sd, "swap": sd % 2 == 1})
	else:
		var i := 0
		for cfg in MODE_CONFIGS:
			for sd in seeds:
				var a := ARCHS[(sd * 7 + i) % ARCHS.size()]
				var b := ARCHS[(sd * 5 + i * 3 + 1) % ARCHS.size()]
				var arena: int = 3000 + sd if int(cfg[2]) >= 0 else -1
				jobs.append({"scenario": cfg[0], "mode": cfg[1], "arena": arena, "a": a, "b": b, "seed": 2000 + sd})
			i += 1
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	for j in jobs.size():
		if j % shards != shard:
			continue
		var t0 := Time.get_ticks_msec()
		var r := _play(jobs[j])
		r["ms"] = Time.get_ticks_msec() - t0
		f.store_line(JSON.stringify(r))
		f.flush()
	f.close()
	quit()


func _play(job: Dictionary) -> Dictionary:
	var options := {"mode_id": job["mode"], "ai_profile_id": "ai.profile.standard"}
	if int(job["arena"]) >= 0:
		options["arena_seed"] = job["arena"]
	var swap: bool = job.get("swap", false)
	var scen := catalog.scenario(StringName(job["scenario"]))
	var original_planets := scen.planets.duplicate()
	if swap:
		var reversed := scen.planets.duplicate()
		reversed.reverse()
		scen.planets = reversed
	var s := MatchSession.new_match(catalog, StringName(job["scenario"]), int(job["seed"]), {0: job["a"], 1: job["b"]}, options)
	scen.planets = original_planets
	var st := s.state
	for p in st.participants:
		p.ai_profile_id = &"ai.profile.standard"
	var actions := [{}, {}]
	var rejected := 0
	for i in MAX_TURNS:
		if st.is_finished():
			break
		var actor := st.active_participant()
		var idx := st.participants.find(actor)
		var fd := SimpleAI.decide_free(s, actor.entity_id)
		if not fd.is_empty():
			s.submit(GameCommand.create(st, actor.entity_id, fd["command_type"], fd["payload"], StringName("bf_%d" % i)))
			actions[idx][String(fd["command_type"])] = int(actions[idx].get(String(fd["command_type"]), 0)) + 1
			if st.is_finished():
				break
		s.advance_clock(SIM_TURN_MS)  # relógio de 20 min: tempo médio estimado de um turno com animação
		var d := SimpleAI.decide(s, actor.entity_id)
		var res := s.submit(GameCommand.create(st, actor.entity_id, d["command_type"], d["payload"], StringName("b_%d" % i)))
		if not res.accepted:
			rejected += 1
		actions[idx][String(d["command_type"])] = int(actions[idx].get(String(d["command_type"]), 0)) + 1
	# Métricas pelo log de eventos
	var homes := [st.participants[0].home_planet_id, st.participants[1].home_planet_id]
	var proj_owner := {}
	var shots := [0, 0]
	var hits_enemy := [0, 0]
	var hits_self := [0, 0]
	var hits_body := [0, 0]
	var hits_star := [0, 0]
	var lost := [0, 0]
	var intercepted := [0, 0]
	var core_dmg := [0, 0]
	var struct_dmg := [0, 0]
	var first_hit := -1
	var destroyed := [0, 0]
	var claims := [0, 0]
	var truces := 0
	var events_started := 0
	var weapons_used := {}
	for e in st.event_log:
		match e.event_type:
			&"projectile.spawned":
				var side := homes.find(e.source_entity_id)
				proj_owner[e.target_entity_id] = side
				if side >= 0:
					shots[side] += 1
					var wid := String(e.payload.get("weapon_definition_id", ""))
					weapons_used[wid] = int(weapons_used.get(wid, 0)) + 1
			&"projectile.impact_resolved":
				var side: int = proj_owner.get(e.source_entity_id, -1)
				if side < 0:
					continue
				var tgt := homes.find(e.target_entity_id)
				if tgt == 1 - side:
					hits_enemy[side] += 1
					core_dmg[side] += int(e.payload.get("core_damage", 0))
					for sd in e.payload.get("structures", []):
						struct_dmg[side] += int(sd.get("damage", 0))
					if first_hit < 0:
						first_hit = int(st.round_number if false else e.payload.get("round", -1))
				elif tgt == side:
					hits_self[side] += 1
				elif st.get_minor_body(e.target_entity_id) != null:
					hits_body[side] += 1
				else:
					hits_star[side] += 1
			&"projectile.out_of_bounds", &"projectile.expired":
				var side: int = proj_owner.get(e.target_entity_id if proj_owner.has(e.target_entity_id) else e.source_entity_id, -1)
				if side >= 0:
					lost[side] += 1
			&"projectile.intercepted":
				var side: int = proj_owner.get(e.target_entity_id, -1)
				if side >= 0:
					intercepted[side] += 1
			&"structure.destroyed":
				var side := st.participants.find(st.get_participant(e.source_entity_id))
				if side >= 0:
					destroyed[side] += 1
			&"body.claimed":
				var side := st.participants.find(st.get_participant(e.source_entity_id))
				if side >= 0:
					claims[side] += 1
			&"diplomacy.truce_accepted":
				truces += 1
			&"dynamic_event.started":
				events_started += 1
	var winner := -1
	var reason := "unfinished"
	if st.result != null:
		reason = String(st.result.reason)
		winner = st.participants.find(st.get_participant(st.result.winner_participant_id))
	return {"scenario": job["scenario"], "mode": job["mode"], "arena": job["arena"], "seed": job["seed"],
		"a": String(job["a"]).get_slice(".", 2), "b": String(job["b"]).get_slice(".", 2),
		"swap": swap, "winner": winner, "reason": reason, "rounds": st.round_number, "fury_round": st.solar_fury_round,
		"core": [st.get_planet(homes[0]).combat.core, st.get_planet(homes[1]).combat.core],
		"shots": shots, "hits": hits_enemy, "self": hits_self, "body": hits_body, "star": hits_star, "lost": lost,
		"intercepted": intercepted, "core_dmg": core_dmg, "struct_dmg": struct_dmg, "destroyed": destroyed,
		"claims": claims, "truces": truces, "weapons": weapons_used, "events": events_started, "rejected": rejected,
		"score": [st.participants[0].score_total(), st.participants[1].score_total()], "actions": actions}
