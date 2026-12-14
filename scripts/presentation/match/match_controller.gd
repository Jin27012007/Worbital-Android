extends Node
## Composição da cena de partida: liga sessão, vista 3D ¾, HUD e IA.
## Converte intenções da interface em comandos; nunca altera o estado diretamente.

enum Mode { INPUT, PLAYBACK, AI_THINKING, FINISHED }

const SystemView := preload("res://scripts/presentation/match/system_view_3d.gd")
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
var _weapon_id: StringName = &""
var _surrender_armed_until: float = -1.0
var _clock: float = 0.0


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
	layer.layer = 2
	add_child(layer)
	hud = Hud.new()
	layer.add_child(hud)
	var my_planet := session.state.home_planet(_human_id)
	hud.build(session.catalog, session.state.archetype_id_of_planet(my_planet.entity_id))
	view.hud_blocker = hud.blocks_point
	view.aim_planet_id = my_planet.entity_id
	view.set_session(session)

	view.aim_changed.connect(_on_aim_from_view)
	hud.aim_slider_changed.connect(_on_aim_from_slider)
	hud.fire_requested.connect(_on_fire)
	hud.repair_requested.connect(func(): _submit(GameCommand.REPAIR, {"planet_id": String(view.aim_planet_id)}))
	hud.build_requested.connect(_on_build)
	hud.research_requested.connect(func(tid): _submit(GameCommand.RESEARCH, {"planet_id": String(view.aim_planet_id), "technology_id": String(tid)}))
	hud.recycle_requested.connect(func(sid): _submit(GameCommand.RECYCLE, {"planet_id": String(view.aim_planet_id), "structure_id": String(sid)}))
	hud.weapon_selected.connect(_on_weapon_selected)
	hud.surrender_requested.connect(_on_surrender)
	hud.pass_requested.connect(func(): _submit(GameCommand.PASS, {}))
	hud.menu_requested.connect(_on_menu)
	hud.skip_requested.connect(_skip_playback)
	hud.new_match_requested.connect(func(): AppState.go_to_archetype_select())
	hud.camera_orbit_requested.connect(func(dy, dp): view.orbit_camera(dy, dp))
	hud.camera_reset_requested.connect(func(): view.reset_camera())

	# Mira inicial apontando para o adversário.
	var enemy := session.state.home_planet(session.state.opponent_of(_human_id).entity_id)
	var s := session.state
	view.aim_angle = (s.planet_position(enemy.entity_id, s.simulation_tick) - s.planet_position(my_planet.entity_id, s.simulation_tick)).angle()
	view.aim_power = 0.6
	hud.set_aim(view.aim_angle, view.aim_power)
	if not AppState.last_message.is_empty():
		hud.toast(AppState.last_message)
		AppState.last_message = ""
	var arch := session.catalog.faction(s.archetype_id_of_planet(my_planet.entity_id))
	var enemy_arch := session.catalog.faction(s.archetype_id_of_planet(enemy.entity_id))
	_append_log("[color=#8cf]Partida %s · seed %d[/color]" % [s.match_id, s.root_seed])
	_append_log("Você: [b]%s[/b] · IA: [b]%s[/b]" % [Loc.t(arch.name_key), Loc.t(enemy_arch.name_key)])
	if s.weapons_of_planet(my_planet.entity_id).is_empty():
		_append_log("[color=#fc6]Seu planeta começa sem arma: construa uma na aba Construir.[/color]")
	_enter_next_mode()


# ---------------------------------------------------------------- Fluxo

func _enter_next_mode() -> void:
	view.sync_from_state()
	view.aim_enabled = false
	_ensure_weapon_selection()
	if session.state.is_finished():
		mode = Mode.FINISHED
		_show_result()
	elif session.state.active_participant().is_ai():
		mode = Mode.AI_THINKING
		_ai_delay = 0.35
	else:
		mode = Mode.INPUT
		view.aim_enabled = not _weapon_id.is_empty()
		_autosave()
		_refresh_preview()
	_refresh_hud()


func _process(delta: float) -> void:
	_clock += delta
	if _surrender_armed_until > 0.0 and _clock > _surrender_armed_until:
		_surrender_armed_until = -1.0
		hud.surrender_btn.text = "Render-se"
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
	var label := _command_label(d["command_type"], d["payload"])
	var res := session.submit(cmd)
	print("[IA] %s (%s) em %d ms -> %s" % [d["command_type"], d["reason"], Time.get_ticks_msec() - t0, "ok" if res.accepted else res.error_code])
	_append_log("[color=#f98]IA:[/color] %s — %s" % [label, _readable(String(d["reason"]))])
	_after_result(res)


func _submit(type: StringName, payload: Dictionary) -> void:
	if mode != Mode.INPUT:
		return
	_cmd_counter += 1
	var cmd := GameCommand.create(session.state, _human_id, type, payload,
		StringName("human_t%d_%d" % [session.state.turn_number, _cmd_counter]))
	var label := _command_label(type, payload)
	var res := session.submit(cmd)
	if not res.accepted:
		hud.toast("Ação recusada: " + Loc.t(res.error_code))
		return
	_append_log("[color=#9f9]Você:[/color] " + label)
	_after_result(res)


func _after_result(res: CommandResult) -> void:
	if not res.accepted:
		_enter_next_mode()
		return
	for e in res.events:
		_log_event(e)
	if session.state.is_finished() and (res.playback == null or res.playback.frames.is_empty()):
		_enter_next_mode()
		return
	_playback = res.playback
	for id in _playback.projectile_weapons:
		view.playback_weapons[id] = _playback.projectile_weapons[id]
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
		_show_impact(_playback.impacts[_pb_impacts_shown])
		_pb_impacts_shown += 1


func _show_impact(imp: Dictionary) -> void:
	view.add_flash(imp["position"], int(imp["damage"]), String(imp.get("kind", "impact")))


func _finish_playback() -> void:
	while _pb_impacts_shown < _playback.impacts.size():
		_show_impact(_playback.impacts[_pb_impacts_shown])
		_pb_impacts_shown += 1
	_playback = null
	hud.skip_btn.visible = false
	_enter_next_mode()


func _skip_playback() -> void:
	if mode == Mode.PLAYBACK:
		_finish_playback()


# ---------------------------------------------------------------- Mira e armas

func _ensure_weapon_selection() -> void:
	var weapons := session.state.weapons_of_planet(view.aim_planet_id)
	if weapons.is_empty():
		_weapon_id = &""
		return
	for w in weapons:
		if w.entity_id == _weapon_id:
			return
	_weapon_id = weapons[0].entity_id
	for w in weapons:
		if session.state.round_number >= w.ready_round:
			_weapon_id = w.entity_id
			break


func _on_weapon_selected(id: StringName) -> void:
	_weapon_id = id
	_refresh_preview()


func _on_aim_from_view(angle: float, power: float) -> void:
	hud.set_aim(angle, power)
	_refresh_preview()


func _on_aim_from_slider(angle: float, power: float) -> void:
	view.aim_angle = angle
	view.aim_power = power
	_refresh_preview()


func _enemy_planet_id() -> StringName:
	return session.state.home_planet(session.state.opponent_of(_human_id).entity_id).entity_id


func _refresh_preview() -> void:
	if mode != Mode.INPUT or _weapon_id.is_empty():
		view.preview = null
		hud.preview_label.text = "Sem arma instalada — construa uma (aba Construir)." if _weapon_id.is_empty() else ""
		_refresh_hud()
		return
	view.aim_weapon_definition_id = session.state.get_weapon(_weapon_id).definition_id
	view.preview = session.preview_fire(view.aim_planet_id, view.aim_angle, view.aim_power, _enemy_planet_id(), false, _weapon_id)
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
	var wdef := session.catalog.weapon(view.aim_weapon_definition_id)
	if wdef.interceptable:
		txt += " · interceptável"
	hud.preview_label.text = txt
	_refresh_hud()


func _fire_payload() -> Dictionary:
	return {"weapon_instance_id": String(_weapon_id), "origin_entity_id": String(view.aim_planet_id),
		"angle_rad": view.aim_angle, "power": view.aim_power, "target_hint_id": String(_enemy_planet_id())}


func _on_fire() -> void:
	if _weapon_id.is_empty():
		hud.toast("Nenhuma arma instalada")
		return
	_submit(GameCommand.FIRE, _fire_payload())


func _on_build(sid: StringName) -> void:
	var planet := session.state.get_planet(view.aim_planet_id)
	_submit(GameCommand.BUILD, {"planet_id": String(planet.entity_id), "structure_definition_id": String(sid),
		"slot_id": planet.free_slot_index()})


func _on_surrender() -> void:
	if mode != Mode.INPUT:
		return
	if _surrender_armed_until < 0.0:
		_surrender_armed_until = _clock + 3.0
		hud.surrender_btn.text = "Confirmar rendição?"
		return
	_surrender_armed_until = -1.0
	_submit(GameCommand.SURRENDER, {})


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
	var enemy := s.home_planet(s.opponent_of(_human_id).entity_id)
	var who := "Seu turno" if s.active_participant().entity_id == _human_id else "Turno da IA"
	if mode == Mode.PLAYBACK:
		who = "Simulando…"
	elif mode == Mode.FINISHED:
		who = "Partida encerrada"
	hud.top_label.text = "Rodada %d/%d · %s" % [s.round_number, session.scenario.max_rounds, who]
	var prod := EconomyRules.production_for(cat, s, me, session.scenario)
	var parts: PackedStringArray = []
	for rid in EconomyRules.SLICE_RESOURCES:
		parts.append("[b]%s[/b] %d [color=#7c9](+%d)[/color]" % [Loc.def_name(cat, rid), me.wallet.get_balance(rid), int(prod.get(rid, 0))])
	parts.append("[color=#889]cap. %d[/color]" % me.wallet.capacity)
	hud.res_label.text = "  ".join(parts)
	hud.status_label.text = "%s\n%s" % [_planet_status(me, "#9f9"), _planet_status(enemy, "#f98")]
	_refresh_actions(me)
	_refresh_build(me)
	_refresh_research(me)
	_refresh_planet_tab(me, enemy)


func _refresh_actions(me: PlanetState) -> void:
	var s := session.state
	var cat := session.catalog
	for c in hud.weapons_box.get_children():
		c.queue_free()
	var weapons := s.weapons_of_planet(me.entity_id)
	if weapons.is_empty():
		var l := Label.new()
		l.text = "Nenhuma arma instalada.\nConstrua uma na aba Construir."
		l.add_theme_font_size_override("font_size", 15)
		l.add_theme_color_override("font_color", Color(1, 0.8, 0.5))
		hud.weapons_box.add_child(l)
	for w in weapons:
		var wdef := cat.weapon(w.definition_id)
		var b := UiTheme.big_button("", 44)
		b.add_theme_font_size_override("font_size", 14)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.toggle_mode = true
		b.button_pressed = w.entity_id == _weapon_id
		var ready := s.round_number >= w.ready_round
		var state_txt := "pronta" if ready else "recarga até rodada %d" % w.ready_round
		b.text = "%s%s · %d dano · %s" % ["» " if w.entity_id == _weapon_id else "", Loc.t(wdef.name_key),
			CombatRules.projectile_damage(wdef, me.research, cat), state_txt]
		var id := w.entity_id
		b.pressed.connect(func(): hud.weapon_selected.emit(id))
		hud.weapons_box.add_child(b)
	if _weapon_id.is_empty():
		hud.fire_btn.disabled = true
		hud.fire_btn.text = "DISPARAR\nsem arma"
	else:
		_set_btn(hud.fire_btn, "DISPARAR", _cost_text(session.fire_costs(me.entity_id, _weapon_id)), _probe(GameCommand.FIRE, _fire_payload()))
	var rep_code := _probe(GameCommand.REPAIR, {"planet_id": String(me.entity_id)})
	var rep_detail := "+%d núcleo · %s" % [EconomyRules.repair_amount_for(cat, s, me, session.scenario), _cost_text(CombatRules.repair_costs(session.scenario))]
	if rep_code == &"ERR_COOLDOWN":
		hud.repair_btn.disabled = true
		hud.repair_btn.text = "Reparar núcleo\ndisponível na rodada %d" % me.combat.repair_ready_round
	else:
		_set_btn(hud.repair_btn, "Reparar núcleo", rep_detail, rep_code)
	_set_btn(hud.pass_btn, "Passar turno", "", _probe(GameCommand.PASS, {}))
	hud.surrender_btn.disabled = mode != Mode.INPUT
	# Eventos dinâmicos
	var ev: PackedStringArray = []
	for e in s.dynamic_events:
		var ed := cat.dynamic_event(e.definition_id)
		if e.is_active(s.round_number):
			ev.append("[color=#fc6]ATIVO até rodada %d:[/color] [b]%s[/b] — %s" % [e.end_round, Loc.t(ed.name_key), Loc.t(ed.description_key)])
		elif e.is_pending(s.round_number):
			ev.append("[color=#8cf]Aviso — rodada %d:[/color] [b]%s[/b] — %s" % [e.start_round, Loc.t(ed.name_key), Loc.t(ed.description_key)])
	hud.events_label.text = "\n".join(ev) if ev.size() > 0 else "[color=#889]Nenhum evento previsto.[/color]"


func _refresh_build(me: PlanetState) -> void:
	var cat := session.catalog
	var slot := me.free_slot_index()
	for sid in hud.build_buttons:
		var sdef := cat.structure(sid)
		var code := &"ERR_LIMIT_REACHED" if slot < 0 else _probe(GameCommand.BUILD, {"planet_id": String(me.entity_id), "structure_definition_id": String(sid), "slot_id": slot})
		var built := me.count_structure(sid)
		var title := Loc.def_name(cat, sid) + (" (x%d)" % built if built > 0 else "")
		var detail := "%s · %s" % [_cost_text(session.build_costs(me.entity_id, sid)), Loc.t(sdef.description_key)]
		if code == &"ERR_REQUIREMENT_NOT_MET":
			detail = _requirement_text(sdef)
			hud.build_buttons[sid].disabled = true
			hud.build_buttons[sid].text = "%s\n%s" % [title, detail]
		elif code == &"ERR_LIMIT_REACHED" and slot < 0:
			hud.build_buttons[sid].disabled = true
			hud.build_buttons[sid].text = "%s\nsem slot livre (recicle na aba Planeta)" % title
		else:
			_set_btn(hud.build_buttons[sid], title, detail, code)


func _requirement_text(sdef: StructureDefinition) -> String:
	var req: PackedStringArray = []
	if not String(sdef.required_structure_id).is_empty():
		req.append(Loc.def_name(session.catalog, sdef.required_structure_id))
	if not String(sdef.required_technology_id).is_empty():
		req.append(Loc.def_name(session.catalog, sdef.required_technology_id))
	return "exige: " + ", ".join(req)


func _refresh_research(me: PlanetState) -> void:
	var cat := session.catalog
	var s := session.state
	for tid in hud.research_buttons:
		var tech := cat.technology(tid)
		var btn: Button = hud.research_buttons[tid]
		var title := "%s (nível %d)" % [Loc.def_name(cat, tid), tech.tier]
		var cost := EconomyRules.research_data_cost(cat, s, me, tech)
		if me.research.has_completed(tid):
			btn.disabled = true
			btn.text = title + "\nconcluída"
			continue
		if me.research.active_technology_id == tid:
			btn.disabled = true
			btn.text = "%s\nem andamento %d/%d Dados" % [title, me.research.progress, cost]
			continue
		var code := _probe(GameCommand.RESEARCH, {"planet_id": String(me.entity_id), "technology_id": String(tid)})
		var detail := "%s · %d Dados · início %s" % [Loc.t(tech.description_key), cost, _cost_text(EconomyRules.research_start_costs(tech))]
		if code == &"ERR_REQUIREMENT_NOT_MET":
			var req: PackedStringArray = []
			if not me.has_structure(tech.required_structure_id):
				req.append(Loc.def_name(cat, tech.required_structure_id))
			for pre in tech.prerequisites:
				if not me.research.has_completed(StringName(pre)):
					req.append(Loc.def_name(cat, StringName(pre)))
			btn.disabled = true
			btn.text = "%s\nexige: %s" % [title, ", ".join(req)]
		else:
			_set_btn(btn, title, detail, code)


func _refresh_planet_tab(me: PlanetState, enemy: PlanetState) -> void:
	var cat := session.catalog
	var s := session.state
	var arch := cat.faction(s.archetype_id_of_planet(me.entity_id))
	var lines: PackedStringArray = []
	lines.append("[b][color=#%s]%s[/color][/b]" % [arch.display_color.to_html(false), Loc.t(arch.name_key)])
	lines.append("[color=#9f9]+[/color] " + Loc.t(arch.bonus_key))
	lines.append("[color=#f98]−[/color] " + Loc.t(arch.limitation_key))
	var excl := cat.structure(arch.exclusive_structure_id)
	var excl_state := "não construída"
	for st in me.structures:
		if st.definition_id == excl.definition_id:
			excl_state = "pronta" if st.ability_ready(s.round_number) else "disponível na rodada %d" % st.ability_ready_round
			if excl.ability_cooldown_rounds == 0:
				excl_state = "ativa"
	lines.append("Exclusiva: [b]%s[/b] (%s)" % [Loc.t(excl.name_key), excl_state])
	lines.append("Prévia de mira: %.1f s · Interceptações: %d" % [SimConstants.ticks_to_seconds(float(session.preview_horizon(me.entity_id))), me.combat.intercept_charges])
	hud.doctrine_label.text = "\n".join(lines)
	for c in hud.structures_box.get_children():
		c.queue_free()
	for st in me.structures:
		var sdef := cat.structure(st.definition_id)
		var refund := EconomyRules.recycle_refund(cat, s, me, sdef)
		var b := UiTheme.big_button("", 44)
		b.add_theme_font_size_override("font_size", 14)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var code := _probe(GameCommand.RECYCLE, {"planet_id": String(me.entity_id), "structure_id": String(st.entity_id)})
		_set_btn(b, "Slot %d · %s" % [st.slot_index + 1, Loc.t(sdef.name_key)], "Reciclar (+%d Metal)" % int(refund[EconomyRules.METAL]), code)
		var id := st.entity_id
		b.pressed.connect(func(): hud.recycle_requested.emit(id))
		hud.structures_box.add_child(b)
	var free_slots := me.build_slots - me.structures.size()
	if free_slots > 0:
		var l := Label.new()
		l.text = "%d slot(s) livre(s)" % free_slots
		l.add_theme_font_size_override("font_size", 14)
		hud.structures_box.add_child(l)
	# Adversário: arsenal instalado é visível (estruturas na superfície); o resto exige Observatório.
	var earch := cat.faction(s.archetype_id_of_planet(enemy.entity_id))
	var el: PackedStringArray = []
	el.append("[b]%s[/b] — %s" % [Loc.t(earch.name_key), Loc.t(earch.counterplay_key)])
	var ew: PackedStringArray = []
	for w in s.weapons_of_planet(enemy.entity_id):
		ew.append(Loc.def_name(cat, w.definition_id))
	el.append("Armas visíveis: " + (", ".join(ew) if ew.size() > 0 else "nenhuma"))
	if EconomyRules.has_ability(cat, me, StructureDefinition.ABILITY_INTEL):
		var res: PackedStringArray = []
		for rid in EconomyRules.SLICE_RESOURCES:
			res.append("%s %d" % [Loc.def_name(cat, rid), enemy.wallet.get_balance(rid)])
		el.append("[color=#c9f]Observatório:[/color] " + ", ".join(res))
		var r := enemy.research
		el.append("Pesquisa: " + (Loc.def_name(cat, r.active_technology_id) if not String(r.active_technology_id).is_empty() else "nenhuma"))
	hud.intel_label.text = "\n".join(el)


func _planet_status(p: PlanetState, color: String) -> String:
	var c := p.combat
	var arch := session.catalog.faction(session.state.archetype_id_of_planet(p.entity_id))
	return "[color=%s][b]%s[/b][/color] (%s)  Núcleo %d/%d · Escudo %d/%d" % [color, Loc.def_name(session.catalog, p.definition_id),
		Loc.t(arch.name_key), c.core, c.core_max, c.shield, c.shield_max]


func _command_label(type: StringName, payload: Dictionary) -> String:
	var cat := session.catalog
	match type:
		GameCommand.FIRE:
			var w := session.state.get_weapon(StringName(payload.get("weapon_instance_id", "")))
			return "disparou %s" % (Loc.def_name(cat, w.definition_id) if w != null else "")
		GameCommand.REPAIR: return "reparou o núcleo"
		GameCommand.BUILD: return "construiu %s" % Loc.def_name(cat, StringName(payload.get("structure_definition_id", "")))
		GameCommand.RESEARCH: return "iniciou pesquisa: %s" % Loc.def_name(cat, StringName(payload.get("technology_id", "")))
		GameCommand.RECYCLE: return "reciclou uma estrutura"
		GameCommand.SURRENDER: return "rendeu-se"
		GameCommand.PASS: return "passou o turno"
	return String(type)


func _log_event(e: DomainEvent) -> void:
	var cat := session.catalog
	match e.event_type:
		&"projectile.impact_resolved":
			var planet := session.state.get_planet(e.target_entity_id)
			if planet != null:
				var extra := ""
				if int(e.payload.get("core_damage_prevented", 0)) > 0:
					extra = " · Bastião evitou %d" % int(e.payload["core_damage_prevented"])
				_append_log("[color=#fc6]Impacto em %s: -%d (escudo %d, núcleo %d)%s[/color]" % [Loc.def_name(cat, planet.definition_id),
					int(e.payload.get("damage", 0)), int(e.payload.get("shield_damage", 0)), int(e.payload.get("core_damage", 0)), extra])
			else:
				_append_log("Projétil destruído pela estrela")
		&"projectile.intercepted":
			_append_log("[color=#6ff]Projétil interceptado pela defesa automática[/color]")
		&"projectile.expired":
			_append_log("Projétil expirou sem impacto")
		&"projectile.out_of_bounds":
			_append_log("Projétil saiu da região")
		&"research.completed":
			_append_log("Pesquisa concluída: " + Loc.def_name(cat, StringName(e.payload["technology_id"])))
		&"construction.recycled":
			_append_log("Estrutura reciclada: %s (+%d Metal)" % [Loc.def_name(cat, StringName(e.payload["definition_id"])), int(e.payload["metal_refund"])])
		&"structure.ability_used":
			_append_log("[color=#c9f]Habilidade exclusiva usada[/color]")
		&"economy.energy_released":
			_append_log("Banco de Capacitores: +%d Energia" % int(e.payload["amount"]))
		&"dynamic_event.announced":
			var ed := cat.dynamic_event(StringName(e.payload["definition_id"]))
			_append_log("[color=#8cf]Aviso: %s na rodada %d[/color]" % [Loc.t(ed.name_key), int(e.payload["start_round"])])
			hud.toast("Aviso: %s na rodada %d" % [Loc.t(ed.name_key), int(e.payload["start_round"])])
		&"dynamic_event.started":
			var ed := cat.dynamic_event(StringName(e.payload["definition_id"]))
			_append_log("[color=#fc6]Evento: %s — %s[/color]" % [Loc.t(ed.name_key), Loc.t(ed.description_key)])
		&"dynamic_event.ended":
			_append_log("Evento encerrado: " + Loc.def_name(cat, StringName(e.payload["definition_id"])))


## Troca IDs de conteúdo no texto de diagnóstico da IA pelos nomes localizados.
func _readable(text: String) -> String:
	var re := RegEx.create_from_string("(structure|technology|weapon)\\.[a-z0-9_.]+")
	for m in re.search_all(text):
		text = text.replace(m.get_string(), Loc.def_name(session.catalog, StringName(m.get_string())))
	return text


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
		MatchResult.REASON_SURRENDER: "Rendição",
	}.get(r.reason, String(r.reason))
	hud.result_label.text = "%s\n%s\nRodada %d" % [text, reason, r.finished_round]
	hud.result_panel.visible = true
	view.preview = null
	# Partida terminada: o save do slot fica com o estado final (Continuar mostra o resultado).
	AppState.save_current()
