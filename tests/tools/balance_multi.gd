extends SceneTree

## Tempo de partida simulado por turno (mira + animação em câmera lenta), para o relógio de 20 min.
const SIM_TURN_MS: int = 25000
## Balanceamento com N participantes (todos IA): todos contra todos com alianças, sobrevivência
## contra coalizão e combate livre longo (onde a árvore de pesquisa chega ao fim: fragatas,
## interceptadores e armas gravitacionais). Uma linha JSON por partida, métricas por participante.
## Uso: godot --headless --path . -s res://tests/tools/balance_multi.gd -- <saida.jsonl> <shard> <shards> <seeds> [conjunto]
## Conjuntos: "ffa" (3 e 4 participantes), "survival" (3), "free" (duelo de combate livre), "all".

const ARCHS: Array[StringName] = [&"faction.archetype.industrial", &"faction.archetype.energetic", &"faction.archetype.belligerent",
	&"faction.archetype.fortified", &"faction.archetype.scientific", &"faction.archetype.logistics"]
const GRAVITIC: Array[String] = ["weapon.singularity_projector", "weapon.repulsor_cannon", "weapon.gravity_torpedo"]

var catalog: ContentCatalog


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out_path := args[0]
	var shard := int(args[1])
	var shards := int(args[2])
	var seeds := int(args[3])
	var set_name := args[4] if args.size() > 4 else "all"
	catalog = ContentCatalog.new()
	catalog.load_manifest("res://data/catalogs/content_manifest.tres")
	var jobs := []
	for sd in seeds:
		if set_name in ["ffa", "all"]:
			for n in [3, 4]:
				jobs.append({"kind": "ffa", "mode": "mode.duel.classic", "n": n, "seed": 5000 + sd * 10 + n, "rounds": 40})
		if set_name in ["survival", "all"]:
			jobs.append({"kind": "survival", "mode": "mode.survival", "n": 3, "seed": 6000 + sd, "rounds": 18})
		if set_name in ["free", "all"]:
			jobs.append({"kind": "free", "mode": "mode.free_combat", "n": 2, "seed": 7000 + sd, "rounds": 60})
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	for j in jobs.size():
		if j % shards != shard:
			continue
		var t0 := Time.get_ticks_msec()
		var r := _play(jobs[j], j)
		r["ms"] = Time.get_ticks_msec() - t0
		f.store_line(JSON.stringify(r))
		f.flush()
	f.close()
	quit()


func _play(job: Dictionary, index: int) -> Dictionary:
	var n: int = job["n"]
	var archs := {}
	for i in n:
		archs[i] = ARCHS[(index * 5 + i * 7 + int(job["seed"])) % ARCHS.size()]
	var options := {"mode_id": job["mode"], "ai_profile_id": "ai.profile.standard"}
	var scenario := &"scenario.duel.two_planets"
	if n > 2:
		scenario = &"scenario.arena.procedural"
		options["participants"] = n
		options["arena_seed"] = int(job["seed"])
	var s := MatchSession.new_match(catalog, scenario, int(job["seed"]), archs, options)
	var st := s.state
	for p in st.participants:
		p.ai_profile_id = &"ai.profile.standard"
	var rejected := 0
	var max_turns: int = int(job["rounds"]) * n
	for i in max_turns:
		if st.is_finished():
			break
		var actor := st.active_participant()
		var fd := SimpleAI.decide_free(s, actor.entity_id)
		if not fd.is_empty():
			if not s.submit(GameCommand.create(st, actor.entity_id, fd["command_type"], fd["payload"], StringName("mf_%d" % i))).accepted:
				rejected += 1
			if st.is_finished():
				break
		s.advance_clock(SIM_TURN_MS)  # relógio de 20 min: tempo médio estimado de um turno com animação
		var d := SimpleAI.decide(s, actor.entity_id)
		if not s.submit(GameCommand.create(st, actor.entity_id, d["command_type"], d["payload"], StringName("m_%d" % i))).accepted:
			rejected += 1
	return _metrics(job, s, archs, rejected)


func _metrics(job: Dictionary, s: MatchSession, archs: Dictionary, rejected: int) -> Dictionary:
	var st := s.state
	var n := st.participants.size()
	var idx_of := {}  # participante ou planeta -> índice
	for i in n:
		idx_of[st.participants[i].entity_id] = i
		idx_of[st.participants[i].home_planet_id] = i
	var per := []
	for i in n:
		per.append({"arch": String(archs[i]).get_slice(".", 2), "shots": 0, "hits": 0, "core_dmg": 0, "weapons": {},
			"ships": {}, "built": {}, "techs": 0, "tech_ids": [], "elim_round": -1, "sieges": 0, "siege_attacks": 0, "ship_kills": 0, "wells": 0})
	var proj_owner := {}
	var alliances := 0
	var broken := 0
	var proposals := 0
	var ships_lost := {}
	var round_now := 1
	for e in st.event_log:
		var src: int = idx_of.get(e.source_entity_id, -1)
		match e.event_type:
			&"round.closed":
				round_now = int(e.payload.get("round", round_now)) + 1
			&"projectile.spawned":
				proj_owner[e.target_entity_id] = src
				if src >= 0:
					per[src]["shots"] += 1
					var wid := String(e.payload.get("weapon_definition_id", ""))
					per[src]["weapons"][wid] = int(per[src]["weapons"].get(wid, 0)) + 1
			&"projectile.impact_resolved":
				var side: int = proj_owner.get(e.source_entity_id, -1)
				var tgt: int = idx_of.get(e.target_entity_id, -1)
				if side >= 0 and tgt >= 0 and tgt != side:
					per[side]["hits"] += 1
					per[side]["core_dmg"] += int(e.payload.get("core_damage", 0))
			&"fleet.launched":
				if src >= 0:
					var sid := String(e.payload.get("definition_id", ""))
					per[src]["ships"][sid] = int(per[src]["ships"].get(sid, 0)) + 1
			&"fleet.siege_started":
				if src >= 0:
					per[src]["sieges"] += 1
			&"fleet.corvette_attack":
				if src >= 0 and String(e.payload.get("definition_id", "")) == "ship.frigate":
					per[src]["siege_attacks"] += 1
			&"fleet.ship_destroyed":
				var sid := String(e.payload.get("definition_id", ""))
				ships_lost[sid] = int(ships_lost.get(sid, 0)) + 1
				if src >= 0:
					per[src]["ship_kills"] += 1
			&"construction.completed":
				var owner: int = idx_of.get(e.source_entity_id, -1)
				if owner >= 0:
					var did := String(e.payload.get("definition_id", ""))
					per[owner]["built"][did] = int(per[owner]["built"].get(did, 0)) + 1
			&"research.completed":
				if src >= 0:
					per[src]["techs"] += 1
					per[src]["tech_ids"].append(String(e.payload.get("technology_id", "")).get_slice(".", 2))
			&"combat.gravity_well_opened":
				if src >= 0:
					per[src]["wells"] += 1
			&"faction.eliminated", &"faction.surrendered":
				if src >= 0:
					per[src]["elim_round"] = round_now
			&"diplomacy.alliance_formed":
				alliances += 1
			&"diplomacy.alliance_broken":
				broken += 1
			&"diplomacy.proposed":
				if String(e.payload.get("kind", "")) == "alliance":
					proposals += 1
	var winners := []
	var reason := "unfinished"
	if st.result != null:
		reason = String(st.result.reason)
		for i in n:
			if st.result.is_winner(st.participants[i].entity_id):
				winners.append(i)
	for i in n:
		per[i]["score"] = st.participants[i].score_total()
		per[i]["core"] = st.home_planet(st.participants[i].entity_id).combat.core
		per[i]["human_kind"] = not st.participants[i].is_ai()
	return {"kind": job["kind"], "mode": job["mode"], "n": n, "seed": job["seed"], "rounds": st.round_number, "fury_round": st.solar_fury_round, "turns": st.turn_number,
		"reason": reason, "winners": winners, "rejected": rejected, "alliances": alliances, "alliances_broken": broken,
		"alliance_proposals": proposals, "ships_lost": ships_lost, "per": per,
		"alliances_end": st.diplomacy.alliances.size()}
