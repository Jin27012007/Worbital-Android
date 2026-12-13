extends Node2D
## Composição da cena de partida: liga sessão, vista, HUD e IA.
## Converte intenções da interface em comandos; nunca altera o estado diretamente.

enum Mode { INPUT, PLAYBACK, AI_THINKING, FINISHED }

const SystemView := preload("res://scripts/presentation/match/system_view.gd")
const Hud := preload("res://scripts/presentation/match/hud.gd")
const PLAYBACK_SPEED: float = 1.0

var session: MatchSession
var view: SystemView
var hud: Hud
var mode: Mode = Mode.INPUT
var _playback: TurnPlayback = null
var _pb_time: float = 0.0
var _pb_impacts_shown: int = 0
var _cmd_counter: int = 0
var _human_id: StringName
var _ai_delay: float = 0.0


func _ready() -> void:
	session = AppState.session
	if session == null:
		session = MatchSession.new_match(AppState.catalog, AppState.DEFAULT_SCENARIO, 1)
		AppState.session = session
	for p in session.state.participants:
		if not p.is_ai():
			_human_id = p.entity_id
	view = SystemView.new()
	add_child(view)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	layer.add_child(hud)
	hud.build(session.catalog)
	view.hud_blocker = hud.blocks_point
	view.aim_planet_id = session.state.home_planet(_human_id).entity_id
	view.set_session(session)
	view.fit_camera()

	view.aim_changed.connect(_on_aim_from_view)
	hud.aim_slider_changed.connect(_on_aim_from_slider)
	hud.fire_requested.connect(_on_fire)
	hud.repair_requested.connect(func(): _submit(GameCommand.REPAIR, {"planet_id": String(view.aim_planet_id)}))
	hud.build_requested.connect(_on_build)
	hud.research_requested.connect(func(tid): _submit(GameCommand.RESEARCH, {"planet_id": String(view.aim_planet_id), "technology_id": String(tid)}))
	hud.pass_requested.connect(func(): _submit(GameCommand.PASS, {}))
	hud.menu_requested.connect(_on_menu)
	hud.skip_requested.connect(_skip_playback)
	hud.new_match_requested.connect(func(): AppState.start_new_match())

	# Mira inicial apontando para o adversário.
	var me := session.state.home_planet(_human_id)
	var enemy := session.state.home_planet(session.state.opponent_of(_human_id).entity_id)
	var s := session.state
	view.aim_angle = (s.planet_position(enemy.entity_id, s.simulation_tick) - s.planet_position(me.entity_id, s.simulation_tick)).angle()
	view.aim_power = 0.6
	hud.set_aim(view.aim_angle, view.aim_power)
	if not AppState.last_message.is_empty():
		hud.toast(AppState.last_message)
		AppState.last_message = ""
	_append_log("[color=#8cf]Partida %s · seed %d[/color]" % [s.match_id, s.root_seed])
	_enter_next_mode()


# ---------------------------------------------------------------- Fluxo

func _enter_next_mode() -> void:
	view.sync_from_state()
	view.aim_enabled = false
	if session.state.is_finished():
		mode = Mode.FINISHED
		_show_result()
	elif session.state.active_participant().is_ai():
		mode = Mode.AI_THINKING
		_ai_delay = 0.35
	else:
		mode = Mode.INPUT
		view.aim_enabled = true
		_autosave()
		_refresh_preview()
	_refresh_hud()


func _process(delta: float) -> void:
	match mode:
		Mode.PLAYBACK:
			_advance_playback(delta)
		Mode.AI_THINKING:
			_ai_delay -= delta
			if _ai_delay <= 0.0:
				_run_ai()


func _run_ai() -> void:
	var actor := session.state.active_participant()
	var t0 := Time.get_ticks_msec()
	var d := SimpleAI.decide(session, actor.entity_id)
	var cmd := GameCommand.create(session.state, actor.entity_id, d["command_type"], d["payload"],
		StringName("ai_t%d" % session.state.turn_number))
	actor.ai_state = {"last_reason": d["reason"]}
	var res := session.submit(cmd)
	print("[IA] %s (%s) em %d ms -> %s" % [d["command_type"], d["reason"], Time.get_ticks_msec() - t0, "ok" if res.accepted else res.error_code])
	_append_log("[color=#f98]IA:[/color] %s — %s" % [_command_label(d["command_type"]), d["reason"]])
	_after_result(res)


func _submit(type: StringName, payload: Dictionary) -> void:
	if mode != Mode.INPUT:
		return
	_cmd_counter += 1
	var cmd := GameCommand.create(session.state, _human_id, type, payload,
		StringName("human_t%d_%d" % [session.state.turn_number, _cmd_counter]))
	var res := session.submit(cmd)
	if not res.accepted:
		hud.toast("Ação recusada: " + Loc.t(res.error_code))
		return
	_append_log("[color=#9f9]Você:[/color] " + _command_label(type))
	_after_result(res)


func _after_result(res: CommandResult) -> void:
	if not res.accepted:
		_enter_next_mode()
		return
	for e in res.events:
		_log_event(e)
	_playback = res.playback
	_pb_time = 0.0
	_pb_impacts_shown = 0
	mode = Mode.PLAYBACK
	view.aim_enabled = false
	hud.skip_btn.visible = true
	_refresh_hud()


func _advance_playback(delta: float) -> void:
	_pb_time += delta * PLAYBACK_SPEED
	var frames := _playback.frames
	var tick_f := float(_playback.start_tick) + _pb_time * SimConstants.TICKS_PER_SECOND
	var idx := 0
	while idx < frames.size() - 1 and float(frames[idx + 1]["tick"]) <= tick_f:
		idx += 1
	if idx >= frames.size() - 1:
		_finish_playback()
		return
	var a: Dictionary = frames[idx]
	var b: Dictionary = frames[idx + 1]
	var span := float(int(b["tick"]) - int(a["tick"]))
	var t := clampf((tick_f - float(a["tick"])) / maxf(span, 1.0), 0.0, 1.0)
	view.show_frame(a, b, t)
	while _pb_impacts_shown < _playback.impacts.size() and float(_playback.impacts[_pb_impacts_shown]["tick"]) <= tick_f:
		var imp: Dictionary = _playback.impacts[_pb_impacts_shown]
		view.add_flash(imp["position"], int(imp["damage"]))
		_pb_impacts_shown += 1


func _finish_playback() -> void:
	while _pb_impacts_shown < _playback.impacts.size():
		var imp: Dictionary = _playback.impacts[_pb_impacts_shown]
		view.add_flash(imp["position"], int(imp["damage"]))
		_pb_impacts_shown += 1
	_playback = null
	hud.skip_btn.visible = false
	_enter_next_mode()


func _skip_playback() -> void:
	if mode == Mode.PLAYBACK:
		_finish_playback()


# ---------------------------------------------------------------- Mira

func _on_aim_from_view(angle: float, power: float) -> void:
	hud.set_aim(angle, power)
	_refresh_preview()


func _on_aim_from_slider(angle: float, power: float) -> void:
	view.aim_angle = angle
	view.aim_power = power
	_refresh_preview()


func _refresh_preview() -> void:
	if mode != Mode.INPUT:
		view.preview = null
		return
	var enemy_id := session.state.home_planet(session.state.opponent_of(_human_id).entity_id).entity_id
	view.preview = session.preview_fire(view.aim_planet_id, view.aim_angle, view.aim_power, enemy_id)
	var p := view.preview
	var txt := ""
	match p.outcome:
		TrajectoryResult.Outcome.HIT:
			var planet := session.state.get_planet(p.hit_body_id)
			if planet != null:
				var name := Loc.def_name(session.catalog, planet.definition_id)
				txt = "Impacto previsto: %s em %.1fs" % [name, p.flight_seconds()]
				if planet.entity_id == view.aim_planet_id:
					txt += "  (CUIDADO: seu planeta!)"
			else:
				txt = "Impacto na estrela em %.1fs" % p.flight_seconds()
		TrajectoryResult.Outcome.HORIZON:
			txt = "Prévia até %.1fs · aproximação mínima do alvo: %d UW" % [p.flight_seconds(), int(p.closest_target_distance_uw)]
		TrajectoryResult.Outcome.OUT_OF_BOUNDS:
			txt = "Sai da região de combate em %.1fs" % p.flight_seconds()
		_:
			txt = "Expira sem impacto em %.1fs" % p.flight_seconds()
	hud.preview_label.text = txt
	_refresh_hud()


func _on_fire() -> void:
	var w := session.state.weapon_of_planet(view.aim_planet_id)
	_submit(GameCommand.FIRE, {"weapon_instance_id": String(w.entity_id), "origin_entity_id": String(view.aim_planet_id),
		"angle_rad": view.aim_angle, "power": view.aim_power})


func _on_build(sid: StringName) -> void:
	var planet := session.state.get_planet(view.aim_planet_id)
	_submit(GameCommand.BUILD, {"planet_id": String(planet.entity_id), "structure_definition_id": String(sid),
		"slot_id": planet.free_slot_index()})


func _on_menu() -> void:
	if mode == Mode.PLAYBACK:
		_finish_playback()
	if session.is_safe_save_point() and not session.state.is_finished():
		var r := AppState.save_current()
		if not r.is_valid():
			hud.toast("Falha ao salvar: " + ", ".join(r.error_codes()))
			return
	AppState.go_to_menu()


func _autosave() -> void:
	var r := AppState.save_current()
	if not r.is_valid():
		hud.toast("Falha no salvamento automático")
		push_warning(r.describe())


# ---------------------------------------------------------------- HUD

func _probe(type: StringName, payload: Dictionary) -> StringName:
	if mode != Mode.INPUT:
		return &"ERR_WRONG_PHASE"
	return session.check_command(GameCommand.create(session.state, _human_id, type, payload, &"ui_probe"))


func _cost_text(costs: Dictionary) -> String:
	var parts: PackedStringArray = []
	for k in costs:
		if int(costs[k]) > 0:
			parts.append("%d %s" % [costs[k], Loc.def_name(session.catalog, k)])
	return ", ".join(parts) if parts.size() > 0 else "grátis"


func _set_btn(b: Button, title: String, detail: String, code: StringName) -> void:
	b.disabled = code != &""
	b.text = "%s\n%s" % [title, detail if code == &"" or code == &"ERR_WRONG_PHASE" else Loc.t(code)]


func _refresh_hud() -> void:
	var s := session.state
	var cat := session.catalog
	var me := s.home_planet(_human_id)
	var enemy_part := s.opponent_of(_human_id)
	var enemy := s.home_planet(enemy_part.entity_id)
	var who := "Seu turno" if s.active_participant().entity_id == _human_id else "Turno da IA"
	if mode == Mode.PLAYBACK:
		who = "Simulando…"
	elif mode == Mode.FINISHED:
		who = "Partida encerrada"
	hud.top_label.text = "Rodada %d/%d · %s" % [s.round_number, session.scenario.max_rounds, who]
	var prod := EconomyRules.production_for(me, session.scenario, cat)
	var parts: PackedStringArray = []
	for rid in EconomyRules.SLICE_RESOURCES:
		parts.append("[b]%s[/b] %d [color=#7c9](+%d)[/color]" % [Loc.def_name(cat, rid), me.wallet.get_balance(rid), int(prod.get(rid, 0))])
	hud.res_label.text = "   ".join(parts)
	hud.status_label.text = "%s\n%s" % [_planet_status(me, "#9f9"), _planet_status(enemy, "#f98")]

	var w := s.weapon_of_planet(me.entity_id)
	var fire_payload := {"weapon_instance_id": String(w.entity_id), "origin_entity_id": String(me.entity_id),
		"angle_rad": view.aim_angle, "power": view.aim_power}
	_set_btn(hud.fire_btn, "DISPARAR", _cost_text(session.fire_costs(me.entity_id)), _probe(GameCommand.FIRE, fire_payload))
	var rep_code := _probe(GameCommand.REPAIR, {"planet_id": String(me.entity_id)})
	var rep_detail := "+%d núcleo · %s" % [CombatRules.repair_amount(me.combat, session.scenario), _cost_text(CombatRules.repair_costs(session.scenario))]
	if rep_code == &"ERR_COOLDOWN":
		rep_detail = "disponível na rodada %d" % me.combat.repair_ready_round
		hud.repair_btn.disabled = true
		hud.repair_btn.text = "Reparar núcleo\n" + rep_detail
	else:
		_set_btn(hud.repair_btn, "Reparar núcleo", rep_detail, rep_code)
	for sid in hud.build_buttons:
		var sdef := cat.structure(sid)
		var slot := me.free_slot_index()
		var code := &"ERR_LIMIT_REACHED" if slot < 0 else _probe(GameCommand.BUILD, {"planet_id": String(me.entity_id), "structure_definition_id": String(sid), "slot_id": slot})
		var built := 0
		for st in me.structures:
			if st.definition_id == sid:
				built += 1
		var title := Loc.def_name(cat, sid) + (" (x%d)" % built if built > 0 else "")
		_set_btn(hud.build_buttons[sid], title, "+%d %s/rodada · %s" % [sdef.production_per_round, Loc.def_name(cat, sdef.produces_resource_id), _cost_text(EconomyRules.structure_costs(sdef))], code)
	for tid in hud.research_buttons:
		var tech := cat.technology(tid)
		var btn: Button = hud.research_buttons[tid]
		var title := Loc.def_name(cat, tid)
		if me.research.has_completed(tid):
			btn.disabled = true
			btn.text = title + "\nconcluída ✓"
			continue
		if me.research.active_technology_id == tid:
			btn.disabled = true
			btn.text = "%s\nem andamento %d/%d" % [title, me.research.progress, tech.data_cost]
			continue
		var code := _probe(GameCommand.RESEARCH, {"planet_id": String(me.entity_id), "technology_id": String(tid)})
		var effect := "+%d dano" % tech.effect_value if tech.effect_kind == TechnologyDefinition.EFFECT_KINETIC_DAMAGE_BONUS else "+%d escudo máx." % tech.effect_value
		_set_btn(btn, title, "%s · %d Dados" % [effect, tech.data_cost], code)
	_set_btn(hud.pass_btn, "Passar turno", "", _probe(GameCommand.PASS, {}))


func _planet_status(p: PlanetState, color: String) -> String:
	var c := p.combat
	return "[color=%s][b]%s[/b][/color]  Núcleo %d/%d · Escudo %d/%d" % [color, Loc.def_name(session.catalog, p.definition_id), c.core, c.core_max, c.shield, c.shield_max]


func _command_label(type: StringName) -> String:
	match type:
		GameCommand.FIRE: return "disparou"
		GameCommand.REPAIR: return "reparou o núcleo"
		GameCommand.BUILD: return "construiu"
		GameCommand.RESEARCH: return "iniciou pesquisa"
		GameCommand.PASS: return "passou o turno"
	return String(type)


func _log_event(e: DomainEvent) -> void:
	var cat := session.catalog
	match e.event_type:
		&"projectile.impact_resolved":
			var planet := session.state.get_planet(e.target_entity_id)
			if planet != null:
				_append_log("[color=#fc6]Impacto em %s: -%d (escudo %d, núcleo %d)[/color]" % [Loc.def_name(cat, planet.definition_id),
					int(e.payload.get("damage", 0)), int(e.payload.get("shield_damage", 0)), int(e.payload.get("core_damage", 0))])
			else:
				_append_log("Projétil destruído pela estrela")
		&"projectile.expired":
			_append_log("Projétil expirou sem impacto")
		&"projectile.out_of_bounds":
			_append_log("Projétil saiu da região")
		&"research.completed":
			_append_log("Pesquisa concluída: " + Loc.def_name(cat, StringName(e.payload["technology_id"])))
		&"planet.shield_recharged":
			pass
		&"construction.completed":
			_append_log("Estrutura: " + Loc.def_name(cat, StringName(e.payload["definition_id"])))


func _append_log(text: String) -> void:
	hud.log_label.append_text(text + "\n")


func _show_result() -> void:
	var r := session.state.result
	var text := ""
	if r.outcome == MatchResult.OUTCOME_DRAW:
		text = "EMPATE"
	elif r.winner_participant_id == _human_id:
		text = "VITÓRIA"
	else:
		text = "DERROTA"
	var reason: String = {
		MatchResult.REASON_CORE_DESTROYED: "Núcleo planetário destruído",
		MatchResult.REASON_SIMULTANEOUS: "Destruição simultânea dos núcleos",
		MatchResult.REASON_ROUND_LIMIT_TIEBREAK: "Limite de rodadas (desempate por núcleo/escudo)",
		MatchResult.REASON_ROUND_LIMIT_DRAW: "Limite de rodadas sem desempate",
	}.get(r.reason, String(r.reason))
	hud.result_label.text = "%s\n%s\nRodada %d" % [text, reason, r.finished_round]
	hud.result_panel.visible = true
	view.preview = null
	# Partida terminada: o save do slot fica com o estado final (Continuar mostra o resultado).
	AppState.save_current()
