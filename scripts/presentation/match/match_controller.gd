extends Node
## Composição da cena de partida: liga sessão, vista 3D ¾, HUD e IA.
## Converte intenções da interface em comandos; nunca altera o estado diretamente.

enum Mode { INPUT, PLAYBACK, AI_THINKING, FINISHED }

const SystemView := preload("res://scripts/presentation/match/system_view_3d.gd")
const Hud := preload("res://scripts/presentation/match/hud.gd")
## Velocidades do turno de ataque: câmera lenta (padrão) e normal. A decisão da IA é calculada
## aos poucos, por quadro, então a animação nunca congela.
const PLAYBACK_SPEEDS: Array[float] = [0.35, 1.0]
const SPEED_NAMES: Array[String] = ["Velocidade: lenta", "Velocidade: normal"]
## Orçamento de CPU por quadro para a IA (µs): ~8 ms deixa a animação fluida a 60 fps.
const AI_BUDGET_PLAYBACK_USEC: int = 6000
const AI_BUDGET_THINKING_USEC: int = 12000
static var speed_index: int = 0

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
var _ammo_id: StringName = &""
var _result_shown: bool = false
var _surrender_armed_until: float = -1.0
var _clock: float = 0.0
var _match_ms_frac: float = 0.0
var _planner: AIPlanner = null
## Multijogador local: o "humano" da interface troca a cada turno de pessoa.
var _hotseat: bool = false
var _planner_free_done: bool = false
var _think_time: float = 0.0
## Mira ligada pelo botão MIRAR (arrastar aponta, toque duplo na vista dispara).
var _aiming: bool = false
## Setor (slot) selecionado no minimapa; a arma do disparo é a desse setor.
var _selected_slot: int = -1


func _ready() -> void:
	Sfx.music("ambient")
	session = AppState.session
	if session == null:
		session = MatchSession.new_match(AppState.catalog, AppState.DEFAULT_SCENARIO, 1)
		AppState.session = session
	var humans := 0
	for p in session.state.participants:
		if not p.is_ai():
			humans += 1
			if String(_human_id).is_empty():
				_human_id = p.entity_id
	_hotseat = humans > 1
	view = SystemView.new()
	add_child(view)
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	hud = Hud.new()
	layer.add_child(hud)
	var my_planet := session.state.home_planet(_human_id)
	hud.build(session.catalog, Hud.ALL_ARCHETYPES if _hotseat else session.state.archetype_id_of_planet(my_planet.entity_id))
	hud.handoff_confirmed.connect(func(): _refresh_hud(); _refresh_preview())
	view.hud_blocker = hud.blocks_point
	view.aim_planet_id = my_planet.entity_id
	view.set_session(session)
	hud.minimap.bind(view, my_planet.entity_id)
	hud.sector_selected.connect(_on_sector_selected)
	hud.aim_toggle_requested.connect(_toggle_aim)
	view.fire_gesture.connect(func(): if _aiming: _on_fire())

	view.aim_changed.connect(_on_aim_from_view)
	hud.aim_slider_changed.connect(_on_aim_from_slider)
	hud.fire_requested.connect(_on_fire)
	hud.repair_requested.connect(func(): _submit(GameCommand.REPAIR, {"planet_id": String(view.aim_planet_id)}))
	hud.build_requested.connect(_on_build)
	hud.research_requested.connect(func(tid): _submit(GameCommand.RESEARCH, {"planet_id": String(view.aim_planet_id), "technology_id": String(tid)}))
	hud.recycle_requested.connect(func(sid): _submit(GameCommand.RECYCLE, {"planet_id": String(view.aim_planet_id), "structure_id": String(sid)}))
	hud.surrender_requested.connect(_on_surrender)
	hud.pass_requested.connect(func(): _submit(GameCommand.PASS, {}))
	hud.menu_requested.connect(_on_menu)
	hud.skip_requested.connect(_skip_playback)
	hud.new_match_requested.connect(func(): AppState.go_to_archetype_select())
	hud.campaign_requested.connect(func(): AppState.go_to_campaign())
	hud.ammo_selected.connect(func(aid): _ammo_id = aid; _refresh_preview())
	hud.launch_requested.connect(_on_launch)
	hud.structure_repair_requested.connect(func(sid): _submit(GameCommand.REPAIR, {"planet_id": String(view.aim_planet_id), "structure_id": String(sid)}))
	hud.diplomacy_requested.connect(_on_diplomacy)
	hud.fleet_target_changed_signal.connect(_refresh_hud)
	hud.camera_reset_requested.connect(func(): view.reset_camera())
	hud.speed_toggle_requested.connect(_toggle_speed)
	hud.research_pause_requested.connect(func(): _submit(GameCommand.RESEARCH_PAUSE, {"planet_id": String(view.aim_planet_id)}))
	hud.speed_btn.text = SPEED_NAMES[speed_index]

	# Mira inicial apontando para o adversário.
	var enemy := session.state.get_planet(session.nearest_enemy_planet(_human_id))
	var s := session.state
	view.aim_angle = (s.planet_position(enemy.entity_id, s.simulation_tick) - s.planet_position(my_planet.entity_id, s.simulation_tick)).angle()
	view.aim_power = 0.6
	hud.set_aim(view.aim_angle, view.aim_power)
	if not AppState.last_message.is_empty():
		hud.toast(AppState.last_message)
		AppState.last_message = ""
	var arch := session.catalog.faction(s.archetype_id_of_planet(my_planet.entity_id))
	var foes: PackedStringArray = []
	for e in s.enemies_of(_human_id):
		foes.append("%s (%s)" % [Loc.def_name(session.catalog, s.home_planet(e.entity_id).definition_id),
			Loc.t(session.catalog.faction(s.archetype_id_of_planet(e.home_planet_id)).name_key)])
	_append_log("[color=#8cf]Partida %s · seed %d[/color]" % [s.match_id, s.root_seed])
	_append_log("Você: [b]%s[/b] · %s: [b]%s[/b]" % [Loc.t(arch.name_key), "IA" if foes.size() == 1 else "%d IAs, todos contra todos" % foes.size(), ", ".join(foes)])
	var neutral := s.planets.size() - s.participants.size()
	if neutral > 0:
		_append_log("%d planeta(s) neutro(s): obstáculos com gravidade, não sofrem dano." % neutral)
	_append_log("Modo: [b]%s[/b] — %s" % [Loc.t(session.mode.name_key), Loc.t(session.mode.description_key)])
	if s.arena_seed >= 0:
		_append_log("Arena procedural · seed %d" % s.arena_seed)
	var mission := AppState.active_mission()
	if mission != null:
		_append_log("[color=#c9f]Missão: %s[/color]" % Loc.t(mission.name_key))
	if s.weapons_of_planet(my_planet.entity_id).is_empty():
		_append_log("[color=#fc6]Seu planeta começa sem arma: construa uma na aba Construir.[/color]")
	_enter_next_mode()


# ---------------------------------------------------------------- Fluxo

func _enter_next_mode() -> void:
	view.sync_from_state()
	view.aim_enabled = false
	_set_aiming(false)
	_ensure_weapon_selection()
	if session.state.is_finished():
		mode = Mode.FINISHED
		# Choque planetário: o resultado espera a explosão aparecer.
		if _result_wait > 0.0:
			get_tree().create_timer(_result_wait).timeout.connect(_show_result)
			_result_wait = 0.0
		else:
			_show_result()
	elif session.state.active_participant().is_ai():
		mode = Mode.AI_THINKING
		_ai_delay = 0.2
		_think_time = 0.0
	else:
		if mode != Mode.INPUT:
			Sfx.play("turn_start", -6.0, 1.0, 0.0)
		mode = Mode.INPUT
		if _hotseat and session.state.active_participant().entity_id != _human_id:
			_switch_human(session.state.active_participant())
		_autosave()
		_refresh_preview()
	_refresh_hud()


var _result_wait: float = 0.0


func _process(delta: float) -> void:
	_clock += delta
	# Relógio de 20 min: conta o tempo real de partida (mira, animação e turno da IA).
	if session != null and mode != Mode.FINISHED:
		_match_ms_frac += delta * 1000.0
		var whole := int(_match_ms_frac)
		if whole > 0:
			_match_ms_frac -= float(whole)
			session.advance_clock(whole)
		hud.set_clock(session.state.clock_remaining_ms(), session.state.is_solar_fury(), int(_clock * 2.0) % 2 == 0)
		Sfx.music("fury" if session.state.is_solar_fury() else "ambient")
	if _surrender_armed_until > 0.0 and _clock > _surrender_armed_until:
		_surrender_armed_until = -1.0
		hud.surrender_btn.text = "Render-se"
	_flush_preview()
	match mode:
		Mode.PLAYBACK:
			_advance_playback(delta)
			# A próxima jogada da IA já é calculada durante a animação (mesmo estado final do turno).
			if mode == Mode.PLAYBACK:
				_prefetch_ai(AI_BUDGET_PLAYBACK_USEC)
		Mode.AI_THINKING:
			_ai_delay -= delta
			_think_time += delta
			hud.thinking_label.visible = _think_time > 0.4
			hud.thinking_label.text = "IA planejando o disparo" + ".".repeat(1 + int(_clock * 3.0) % 3)
			if _ai_delay <= 0.0:
				_run_ai()


func _ensure_planner() -> bool:
	var s := session.state
	if s.is_finished() or not s.active_participant().is_ai():
		return false
	var pid := s.active_participant().entity_id
	if _planner == null or _planner.participant_id != pid or _planner.session != session:
		_planner = AIPlanner.new(session, pid)
		_planner_free_done = false
	return true


func _prefetch_ai(budget_usec: int) -> void:
	if _ensure_planner() and not _planner.done:
		_planner.step(budget_usec)


## Turno da IA sem congelar: a ação livre (diplomacia) é imediata; a busca de mira avança por
## fatias de tempo a cada quadro até a decisão ficar pronta.
func _run_ai() -> void:
	if not _ensure_planner():
		_enter_next_mode()
		return
	var actor := session.state.active_participant()
	if not _planner_free_done:
		_planner_free_done = true
		var f := SimpleAI.decide_free(session, actor.entity_id)
		if not f.is_empty():
			var fres := session.submit(GameCommand.create(session.state, actor.entity_id, f["command_type"], f["payload"],
				StringName("ai_free_t%d" % session.state.turn_number)))
			if fres.accepted:
				_append_log("[color=#f98]IA:[/color] " + _command_label(f["command_type"], f["payload"]))
				for e in fres.events:
					_log_event(e)
				_planner.done = false  # o estado mudou: revalida a decisão (as buscas em cache continuam valendo)
			if session.state.is_finished():
				_planner = null
				_enter_next_mode()
				return
	if not _planner.done and not _planner.step(AI_BUDGET_THINKING_USEC):
		return
	var d := _planner.result
	_planner = null
	hud.thinking_label.visible = false
	var cmd := GameCommand.create(session.state, actor.entity_id, d["command_type"], d["payload"],
		StringName("ai_t%d" % session.state.turn_number))
	actor.ai_state = {"last_reason": d["reason"]}
	var label := _command_label(d["command_type"], d["payload"])
	var res := session.submit(cmd)
	print("[IA] %s (%s) em %.1f s -> %s" % [d["command_type"], d["reason"], _think_time, "ok" if res.accepted else res.error_code])
	_append_log("[color=#f98]IA:[/color] %s — %s" % [label, _readable(String(d["reason"]))])
	_after_result(res)


## Hotseat: a interface passa a mostrar o planeta e as opções da pessoa da vez.
func _switch_human(part: ParticipantState) -> void:
	_human_id = part.entity_id
	var planet := session.state.home_planet(_human_id)
	view.aim_planet_id = planet.entity_id
	hud.minimap.bind(view, planet.entity_id)
	var s := session.state
	_weapon_id = &""
	_ammo_id = &""
	_selected_slot = -1
	_ensure_weapon_selection()
	var enemy := s.get_planet(session.nearest_enemy_planet(_human_id))
	if enemy != null:
		view.aim_angle = (s.planet_position(enemy.entity_id, s.simulation_tick) - s.planet_position(planet.entity_id, s.simulation_tick)).angle()
		hud.set_aim(view.aim_angle, view.aim_power)
	hud.handoff_label.text = "Vez de %s\n%s\n\nPasse o aparelho e toque quando estiver pronto." % [_player_name(part),
		Loc.def_name(session.catalog, planet.definition_id)]
	hud.handoff_panel.visible = true
	_append_log("[color=#9cf]— Vez de %s —[/color]" % _player_name(part))


func _player_name(part: ParticipantState) -> String:
	if not part.government_name.is_empty():
		return part.government_name
	return "Jogador %d" % (part.turn_order_index + 1)


func _toggle_speed() -> void:
	speed_index = (speed_index + 1) % PLAYBACK_SPEEDS.size()
	hud.speed_btn.text = SPEED_NAMES[speed_index]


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
	if GameCommand.FREE_TYPES.has(type):
		for e in res.events:
			_log_event(e)
		_refresh_hud()
		return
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
	_play_fire_sounds(res.events)
	view.begin_playback(_playback.impacts)
	_pb_time = 0.0
	_pb_impacts_shown = 0
	mode = Mode.PLAYBACK
	_set_aiming(false)
	hud.skip_btn.visible = true
	hud.speed_btn.visible = true
	hud.thinking_label.visible = false
	_refresh_hud()


func _advance_playback(delta: float) -> void:
	_pb_time += delta * PLAYBACK_SPEEDS[speed_index]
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
	var pid := StringName(imp.get("projectile_id", ""))
	Sfx.play_impact(String(imp.get("kind", "impact")), String(view.playback_weapons.get(pid, &"")), int(imp.get("damage", 0)))
	if String(imp.get("kind", "")) == "collision":
		_result_wait = 4.6
	view.add_flash(imp["position"], int(imp["damage"]), String(imp.get("kind", "impact")), StringName(imp.get("body_id", "")), StringName(imp.get("projectile_id", "")))


func _finish_playback() -> void:
	while _pb_impacts_shown < _playback.impacts.size():
		_show_impact(_playback.impacts[_pb_impacts_shown])
		_pb_impacts_shown += 1
	_playback = null
	view.end_playback()
	hud.skip_btn.visible = false
	hud.speed_btn.visible = false
	_enter_next_mode()


func _skip_playback() -> void:
	if mode == Mode.PLAYBACK:
		_finish_playback()


# ---------------------------------------------------------------- Mira e armas

## Arma do setor selecionado. Sem setor escolhido (início ou troca de jogador), seleciona o setor
## da primeira arma pronta; um setor sem arma deixa o disparo indisponível até escolher outro.
func _ensure_weapon_selection() -> void:
	var me := session.state.get_planet(view.aim_planet_id)
	if me == null:
		_weapon_id = &""
		return
	if _selected_slot < 0 or _selected_slot >= me.build_slots:
		var weapons := session.state.weapons_of_planet(me.entity_id)
		var pick: WeaponState = null
		for w in weapons:
			if pick == null or (session.state.round_number >= w.ready_round and session.state.round_number < pick.ready_round):
				pick = w
		_selected_slot = _slot_of_weapon(me, pick) if pick != null else 0
	var w_at := _weapon_at_slot(me, _selected_slot)
	var new_id: StringName = w_at.entity_id if w_at != null else &""
	# Setor sem arma (livre ou outra estrutura): a mira continua com a última arma escolhida.
	if new_id == &"" and not String(_weapon_id).is_empty() and session.state.get_weapon(_weapon_id) != null \
			and session.state.get_weapon(_weapon_id).planet_id == me.entity_id:
		return
	if new_id == &"" and String(_weapon_id).is_empty():
		var any := session.state.weapons_of_planet(me.entity_id)
		if not any.is_empty():
			new_id = any[0].entity_id
	if new_id != _weapon_id:
		_ammo_id = &""
	_weapon_id = new_id


func _slot_of_weapon(me: PlanetState, w: WeaponState) -> int:
	var host := me.get_structure(w.structure_id)
	return host.slot_index if host != null else -1


func _weapon_at_slot(me: PlanetState, slot: int) -> WeaponState:
	for w in session.state.weapons_of_planet(me.entity_id):
		if _slot_of_weapon(me, w) == slot:
			return w
	return null


func _structure_at_slot(me: PlanetState, slot: int) -> StructureState:
	for st in me.structures:
		if st.slot_index == slot:
			return st
	return null


func _on_sector_selected(index: int) -> void:
	_selected_slot = index
	_ensure_weapon_selection()
	if _weapon_id.is_empty() and _aiming:
		_set_aiming(false)
	_refresh_hud()
	_refresh_preview()


func _set_aiming(on: bool) -> void:
	var was := _aiming
	_aiming = on and mode == Mode.INPUT and not _weapon_id.is_empty()
	if _aiming != was:
		Sfx.play("aim_on" if _aiming else "aim_off", -5.0)
	view.aim_enabled = _aiming
	hud.set_aim_mode(_aiming)


func _toggle_aim() -> void:
	if not _aiming and _weapon_id.is_empty():
		hud.toast("Toque num setor com arma no minimapa")
		return
	_set_aiming(not _aiming)
	if _aiming:
		hud.toast("Arraste para mirar · toque duplo na vista para disparar")
	_refresh_preview()


func _valid_ammo() -> StringName:
	if _weapon_id.is_empty() or String(_ammo_id).is_empty():
		return &""
	return _ammo_id if session.available_ammo(_weapon_id).has(_ammo_id) else &""


func _on_aim_from_view(angle: float, power: float) -> void:
	hud.set_aim(angle, power)
	_refresh_aim_preview()


func _on_aim_from_slider(angle: float, power: float) -> void:
	view.aim_angle = angle
	view.aim_power = power
	_refresh_aim_preview()


## Alvo de referência da mira: o planeta inimigo ativo mais próximo.
func _enemy_planet_id() -> StringName:
	return session.nearest_enemy_planet(_human_id)


## Nome curto de um participante para HUD e placar.
func _who(pid: StringName) -> String:
	var s := session.state
	var part := s.get_participant(pid)
	if part != null and not part.government_name.is_empty():
		return part.government_name
	if pid == _human_id:
		return "Você"
	var home := s.home_planet(pid)
	return Loc.def_name(session.catalog, home.definition_id) if home != null else "IA"


## Participantes na ordem: você primeiro, depois os adversários.
func _ordered_participants() -> Array[ParticipantState]:
	var out: Array[ParticipantState] = [session.state.get_participant(_human_id)]
	for p in session.state.participants:
		if p.entity_id != _human_id:
			out.append(p)
	return out


## A prévia é pedida por vários eventos (arrastar a mira gera dezenas por segundo): só marca e
## calcula no máximo uma vez por quadro, e durante o arraste no máximo a cada PREVIEW_MIN_MS.
const PREVIEW_MIN_MS := 45
var _preview_dirty := false
var _preview_full := false
var _preview_last_ms := -100000


func _refresh_preview() -> void:
	_preview_dirty = true
	_preview_full = true


## Só a mira mudou: recalcula a prévia sem refazer o resto do painel.
func _refresh_aim_preview() -> void:
	_preview_dirty = true


func _flush_preview() -> void:
	if not _preview_dirty:
		return
	var now := Time.get_ticks_msec()
	if not _preview_full and now - _preview_last_ms < PREVIEW_MIN_MS:
		return
	var full := _preview_full
	_preview_dirty = false
	_preview_full = false
	_preview_last_ms = now
	_compute_preview(full)


func _compute_preview(full: bool) -> void:
	if mode != Mode.INPUT or _weapon_id.is_empty():
		view.preview = null
		hud.preview_label.text = "Setor sem arma — escolha outro no minimapa." if _weapon_id.is_empty() else ""
		_refresh_hud()
		return
	view.aim_weapon_definition_id = session.state.get_weapon(_weapon_id).definition_id
	view.preview = session.preview_fire(view.aim_planet_id, view.aim_angle, view.aim_power, _enemy_planet_id(), false, _weapon_id, _valid_ammo())
	var p := view.preview
	var txt := ""
	match p.outcome:
		TrajectoryResult.Outcome.HIT:
			var planet := session.state.get_planet(p.hit_body_id)
			var body := session.state.get_minor_body(p.hit_body_id)
			if planet != null:
				var name := Loc.def_name(session.catalog, planet.definition_id)
				txt = "Impacto previsto: %s em %.1fs" % [name, p.flight_seconds()]
				if planet.entity_id == view.aim_planet_id:
					txt += "  (CUIDADO: seu planeta!)"
			elif body != null:
				txt = "Impacto em %s em %.1fs%s" % [Loc.def_name(session.catalog, body.definition_id), p.flight_seconds(),
					" (posto inimigo)" if body.is_claimed() and body.owner_participant_id != _human_id else ""]
			else:
				txt = "Impacto na estrela em %.1fs" % p.flight_seconds()
		TrajectoryResult.Outcome.HORIZON:
			txt = "Prévia até %.1fs · aproximação mínima do alvo: %d UW" % [p.flight_seconds(), int(p.closest_target_distance_uw)]
		TrajectoryResult.Outcome.OUT_OF_BOUNDS:
			txt = "Sai da região de combate em %.1fs" % p.flight_seconds()
		_:
			txt = "Expira sem impacto em %.1fs" % p.flight_seconds()
	var wdef := session.catalog.weapon(view.aim_weapon_definition_id)
	var me_planet := session.state.get_planet(view.aim_planet_id)
	# Cone = dispersão (munição e EMP inclusos) + metade do leque da salva.
	view.aim_dispersion_rad = session.dispersion_rad(me_planet, wdef, session.catalog.ammo(_valid_ammo())) - wdef.salvo_offset_rad(0)
	if view.aim_dispersion_rad > 0.0:
		txt += " · dispersão ±%s°" % String.num(rad_to_deg(view.aim_dispersion_rad), 1).replace(".", ",")
	if wdef.projectiles_per_shot > 1:
		txt += " · salva de %d" % wdef.projectiles_per_shot
	if wdef.proximity_fuse_uw > 0.0:
		txt += " · espoleta de proximidade"
	if session.is_emp_active(me_planet):
		txt += " · SOB EMP"
	if wdef.interceptable:
		txt += " · interceptável"
	if wdef.drag_factor > 0.0:
		txt += " · sofre arrasto atmosférico"
	hud.preview_label.text = txt
	if full:
		_refresh_hud()


func _fire_payload() -> Dictionary:
	var d := {"weapon_instance_id": String(_weapon_id), "origin_entity_id": String(view.aim_planet_id),
		"angle_rad": view.aim_angle, "power": view.aim_power, "target_hint_id": String(_enemy_planet_id())}
	var ammo := _valid_ammo()
	if not String(ammo).is_empty():
		d["ammo_id"] = String(ammo)
	return d


func _on_fire() -> void:
	if _weapon_id.is_empty():
		hud.toast("Nenhuma arma instalada")
		return
	_submit(GameCommand.FIRE, _fire_payload())


func _on_build(sid: StringName) -> void:
	var planet := session.state.get_planet(view.aim_planet_id)
	# Constrói no setor selecionado no minimapa, se estiver livre; senão no primeiro livre.
	var slot := planet.free_slot_index()
	if _selected_slot >= 0 and _selected_slot < planet.build_slots and _structure_at_slot(planet, _selected_slot) == null:
		slot = _selected_slot
	_submit(GameCommand.BUILD, {"planet_id": String(planet.entity_id), "structure_definition_id": String(sid),
		"slot_id": slot})


func _on_launch(shid: StringName, target: StringName) -> void:
	if String(target).is_empty():
		hud.toast("Escolha um destino")
		return
	_submit(GameCommand.LAUNCH_SHIP, {"planet_id": String(view.aim_planet_id), "ship_definition_id": String(shid),
		"target_body_id": String(target)})


func _on_diplomacy(type: StringName, payload: Dictionary) -> void:
	_submit(type, _with_trade_partner(type, payload))


## Com vários adversários, a oferta de comércio vai para o mais próximo.
func _with_trade_partner(type: StringName, payload: Dictionary) -> Dictionary:
	var p := payload.duplicate()
	if type == GameCommand.DIPLO_PROPOSE and String(p.get("kind", "")) == "trade" and session.state.is_multi():
		var enemy := session.state.owner_participant_of_planet(session.nearest_enemy_planet(_human_id))
		if enemy != null:
			p["to_participant_id"] = String(enemy.entity_id)
	return p


func _trade_text(t: Dictionary) -> String:
	return "%d %s por %d %s" % [int(t["give_amount"]), Loc.def_name(session.catalog, StringName(t["give_resource"])),
		int(t["get_amount"]), Loc.def_name(session.catalog, StringName(t["get_resource"]))]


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


## Custo na moeda única (Metal e Cristal das regras viram Energia).
func _cost_text(costs: Dictionary) -> String:
	var parts: PackedStringArray = []
	var folded := ResourceWalletState.fold(costs)
	for k in folded:
		if int(folded[k]) > 0:
			parts.append("%d %s" % [folded[k], Loc.def_name(session.catalog, k)])
	return ", ".join(parts) if parts.size() > 0 else "grátis"


func _set_btn(b: Button, title: String, detail: String, code: StringName) -> void:
	b.disabled = code != &""
	b.text = "%s\n%s" % [title, detail if code == &"" or code == &"ERR_WRONG_PHASE" else Loc.t(code)]


func _refresh_hud() -> void:
	var s := session.state
	var cat := session.catalog
	var me := s.home_planet(_human_id)
	var who := "Seu turno" if s.active_participant().entity_id == _human_id else (
		"Turno da IA" if not s.is_multi() else "Turno de %s" % _who(s.active_participant().entity_id))
	if mode == Mode.PLAYBACK:
		who = "Simulando…"
	elif mode == Mode.FINISHED:
		who = "Partida encerrada"
	var limit := "" if session.max_rounds() >= MatchModeDefinition.UNLIMITED_ROUNDS else "/%d" % session.max_rounds()
	hud.top_label.text = "Rodada %d%s · %s" % [s.round_number, limit, who]
	var prod := ResourceWalletState.fold(EconomyRules.production_for(cat, s, me, session.scenario))
	hud.res_label.text = "[color=#ffd75e][b]ENERGIA %d[/b][/color][color=#889]/%d[/color]  [color=#8e8]+%d/rodada[/color]" % [
		me.wallet.get_balance(EconomyRules.ENERGY), me.wallet.capacity, int(prod.get(EconomyRules.ENERGY, 0))]
	var status: PackedStringArray = [_planet_status(me, "#" + UiTheme.PLAYER_COLOR.to_html(false))]
	var my_part := s.get_participant(_human_id)
	if my_part != null and not my_part.government_name.is_empty():
		status[0] = "[font_size=15][color=#9cf]%s[/color][/font_size]\n%s" % [my_part.government_name.replace("[", "("), status[0]]
	var foes: PackedStringArray = []
	# Muitos adversários (até 10 IAs): fichas curtas (nome e núcleo), três por linha.
	var compact := s.participants.size() > 5
	for e in s.participants:
		if e.entity_id == _human_id:
			continue
		var col := "#" + UiTheme.participant_color(s, e.entity_id, _human_id).to_html(false)
		var hp := s.home_planet(e.entity_id)
		if compact:
			var tag := "[color=#889]x[/color]" if e.is_eliminated else "[color=#f98]%d[/color]" % hp.combat.core
			foes.append("[color=%s][b]%s[/b][/color] %s%s" % [col, Loc.def_name(session.catalog, hp.definition_id), tag,
				" [color=#6ff]+[/color]" if s.diplomacy.are_allied(_human_id, e.entity_id) else ""])
		else:
			foes.append(_planet_status(hp, col) + (" · [color=#889]eliminado[/color]" if e.is_eliminated else "")
				+ (" · [color=#6ff]aliado[/color]" if s.diplomacy.are_allied(_human_id, e.entity_id) else ""))
	var per_line := 3 if compact else 1
	for i in range(0, foes.size(), per_line):
		status.append("  ".join(foes.slice(i, i + per_line)))
	var inc_line := _incursion_status()
	if not inc_line.is_empty():
		status.insert(0, inc_line)
	var star_line := _star_status(me)
	if not star_line.is_empty():
		status.insert(0, star_line)
	hud.status_label.text = "\n".join(status)
	_refresh_actions(me)
	_refresh_build(me)
	_refresh_research(me)
	_refresh_planet_tab(me, s.get_planet(_enemy_planet_id()))
	_refresh_fleet(me)
	_refresh_score(me)


func _refresh_actions(me: PlanetState) -> void:
	var s := session.state
	var cat := session.catalog
	_refresh_minimap(me)
	for c in hud.ammo_box.get_children():
		c.queue_free()
	var ammo_shown := 0
	if not _weapon_id.is_empty():
		var wdef_sel := cat.weapon(s.get_weapon(_weapon_id).definition_id)
		var available := session.available_ammo(_weapon_id)
		# Só as munições liberadas (as demais aparecem na pesquisa que as libera); com só a padrão, nada.
		if available.size() > 1:
			for aid_s in wdef_sel.ammo_ids:
				var aid := StringName(aid_s)
				if not available.has(aid):
					continue
				ammo_shown += 1
				var adef := cat.ammo(aid)
				var ab := UiTheme.big_button(Loc.t(adef.name_key), 52)
				ab.add_theme_font_size_override("font_size", 15)
				ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				ab.toggle_mode = true
				var current := _valid_ammo()
				ab.button_pressed = aid == current or (String(current).is_empty() and aid_s == wdef_sel.ammo_ids[0])
				ab.disabled = not available.has(aid)
				ab.tooltip_text = Loc.t(adef.description_key) + ("" if available.has(aid) else "\nexige " + Loc.def_name(cat, adef.required_technology_id))
				var captured := aid
				ab.pressed.connect(func(): hud.ammo_selected.emit(captured))
				hud.ammo_box.add_child(ab)
	hud.ammo_section.visible = ammo_shown > 0
	if _weapon_id.is_empty():
		hud.fire_btn.disabled = true
		hud.fire_btn.text = "MIRAR\nsetor sem arma" if not s.weapons_of_planet(me.entity_id).is_empty() else "MIRAR\nsem arma"
	elif _aiming:
		hud.fire_btn.disabled = false
		hud.fire_btn.text = "CANCELAR MIRA\ntoque duplo na vista dispara"
	else:
		var wname := Loc.def_name(cat, s.get_weapon(_weapon_id).definition_id)
		_set_btn(hud.fire_btn, "MIRAR · " + wname, _cost_text(session.fire_costs(me.entity_id, _weapon_id, _valid_ammo())), _probe(GameCommand.FIRE, _fire_payload()))
	var rep_code := _probe(GameCommand.REPAIR, {"planet_id": String(me.entity_id)})
	var rep_detail := "+%d núcleo · %s" % [EconomyRules.repair_amount_for(cat, s, me, session.scenario), _cost_text(CombatRules.repair_costs(session.scenario))]
	if rep_code == &"ERR_REQUIREMENT_NOT_MET" and me.combat.core >= me.combat.core_max:
		hud.repair_btn.disabled = true
		hud.repair_btn.text = "Reparar núcleo\nnúcleo intacto"
	elif rep_code == &"ERR_COOLDOWN":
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


## Setores do minimapa (um por slot) e a ficha do setor selecionado.
func _refresh_minimap(me: PlanetState) -> void:
	var s := session.state
	var cat := session.catalog
	var sectors: Array = []
	for i in me.build_slots:
		var st := _structure_at_slot(me, i)
		if st == null:
			sectors.append({"kind": "empty"})
			continue
		var sdef := cat.structure(st.definition_id)
		var kind := "ok"
		match st.condition():
			StructureState.CONDITION_BUILDING: kind = "building"
			StructureState.CONDITION_DAMAGED: kind = "damaged"
			StructureState.CONDITION_CRITICAL: kind = "critical"
			StructureState.CONDITION_DESTROYED: kind = "destroyed"
		var w := _weapon_at_slot(me, i)
		sectors.append({"kind": kind,
			"color": hud.minimap.CATEGORY_COLORS.get(sdef.category, Color(0.6, 0.65, 0.75)),
			"weapon": w != null, "ready": w != null and s.round_number >= w.ready_round})
	hud.minimap.sectors = sectors
	hud.minimap.selected = _selected_slot
	var txt := ""
	var st_sel := _structure_at_slot(me, _selected_slot)
	hud.set_sector_mode(st_sel == null)
	_refresh_sector_actions(me, st_sel)
	if st_sel == null:
		txt = "[b]Setor %d · livre[/b]  [color=#9ab]escolha o que construir aqui[/color]" % (_selected_slot + 1)
	else:
		var sdef := cat.structure(st_sel.definition_id)
		txt = "[b]Setor %d · %s[/b] · %s" % [_selected_slot + 1, Loc.def_name(cat, st_sel.definition_id), Loc.t("condition." + String(st_sel.condition()))]
		var w := _weapon_at_slot(me, _selected_slot)
		if w != null:
			var wdef := cat.weapon(w.definition_id)
			var dmg := CombatRules.projectile_damage(wdef, me.research, cat)
			var dmg_txt := ("%d×%d" % [wdef.projectiles_per_shot, dmg]) if wdef.projectiles_per_shot > 1 else str(dmg)
			var ready := s.round_number >= w.ready_round
			txt += "  ·  %s dano · %s" % [dmg_txt, "[color=#9f9]pronta[/color]" if ready else "[color=#fc6]recarga até rodada %d[/color]" % w.ready_round]
		else:
			txt += "\n[color=#9ab]%s[/color]" % Loc.t(sdef.description_key)
	hud.slot_info.text = txt


## Botões da estrutura do setor aberto: reparar (se danificada) e reciclar/cancelar/limpar.
func _refresh_sector_actions(me: PlanetState, st: StructureState) -> void:
	for c in hud.sector_actions.get_children():
		c.queue_free()
	if st == null:
		return
	var s := session.state
	var cat := session.catalog
	var sdef := cat.structure(st.definition_id)
	var id := st.entity_id
	if st.is_complete() and not st.is_destroyed() and st.integrity < st.integrity_max:
		var rb := UiTheme.big_button("", 58)
		rb.add_theme_font_size_override("font_size", 15)
		rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_set_btn(rb, "Reparar %d/%d" % [st.integrity, st.integrity_max], _cost_text(EconomyRules.structure_repair_costs(sdef)),
			_probe(GameCommand.REPAIR, {"planet_id": String(me.entity_id), "structure_id": String(id)}))
		rb.pressed.connect(func(): hud.structure_repair_requested.emit(id))
		hud.sector_actions.add_child(rb)
	var refund := EconomyRules.recycle_refund(cat, s, me, sdef, st)
	var b := UiTheme.big_button("", 58)
	b.add_theme_font_size_override("font_size", 15)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var verb := "Limpar destroços" if st.is_destroyed() else ("Cancelar obra" if not st.is_complete() else "Reciclar")
	_set_btn(b, verb, "devolve " + _cost_text(refund), _probe(GameCommand.RECYCLE, {"planet_id": String(me.entity_id), "structure_id": String(id)}))
	b.pressed.connect(func(): hud.recycle_requested.emit(id))
	hud.sector_actions.add_child(b)


func _refresh_build(me: PlanetState) -> void:
	var cat := session.catalog
	var slot := me.free_slot_index()
	if _selected_slot >= 0 and _selected_slot < me.build_slots and _structure_at_slot(me, _selected_slot) == null:
		slot = _selected_slot
	var arch := session.state.archetype_id_of_planet(me.entity_id)
	for sid in hud.build_buttons:
		var sdef := cat.structure(sid)
		if _hotseat:
			hud.build_buttons[sid].visible = String(sdef.exclusive_archetype_id).is_empty() or sdef.exclusive_archetype_id == arch
		var code := &"ERR_LIMIT_REACHED" if slot < 0 else _probe(GameCommand.BUILD, {"planet_id": String(me.entity_id), "structure_definition_id": String(sid), "slot_id": slot})
		var built := 0
		for st in me.structures:
			if st.definition_id == sid and not st.is_destroyed():
				built += 1
		var title := Loc.def_name(cat, sid) + (" (x%d)" % built if built > 0 else "")
		var cost := _cost_text(session.build_costs(me.entity_id, sid))
		var gain := ""
		if not String(sdef.produces_resource_id).is_empty() and sdef.production_per_round > 0:
			var g := ResourceWalletState.fold({sdef.produces_resource_id: sdef.production_per_round})
			gain = ("+%d Energia por rodada.\n" % int(g[EconomyRules.ENERGY])) if g.has(EconomyRules.ENERGY) \
				else "+%d de pesquisa por rodada.\n" % sdef.production_per_round
		var detail := gain + "%s%s" % [Loc.t(sdef.description_key),
			"\nObra: %d rodada(s)." % sdef.build_rounds if sdef.build_rounds > 0 else ""]
		var reason := ""
		if code == &"ERR_REQUIREMENT_NOT_MET":
			reason = _requirement_text(sdef)
		elif code == &"ERR_LIMIT_REACHED" and slot < 0:
			reason = "sem setor livre (recicle uma estrutura)"
		elif code != &"" and code != &"ERR_WRONG_PHASE":
			reason = Loc.t(code)
		elif code == &"ERR_WRONG_PHASE":
			reason = "espere o seu turno"
		(hud.build_buttons[sid] as ActionCard).set_info(title, cost, detail, reason)


func _requirement_text(sdef: StructureDefinition) -> String:
	var req: PackedStringArray = []
	if not String(sdef.required_structure_id).is_empty():
		req.append(Loc.def_name(session.catalog, sdef.required_structure_id))
	if not String(sdef.required_technology_id).is_empty():
		req.append(Loc.def_name(session.catalog, sdef.required_technology_id))
	return "exige: " + ", ".join(req)


## Pontos de pesquisa por rodada (laboratórios, postos e sondas).
func _research_rate(me: PlanetState) -> int:
	return int(EconomyRules.production_for(session.catalog, session.state, me, session.scenario).get(EconomyRules.SCIENCE, 0))


func _refresh_research(me: PlanetState) -> void:
	var cat := session.catalog
	var s := session.state
	var r := me.research
	if String(r.active_technology_id).is_empty():
		hud.research_status_label.text = "[color=#889]Nenhuma pesquisa ativa.[/color] Ritmo: [b]+%d[/b]/rodada (laboratórios)" % _research_rate(me)
		hud.research_pause_btn.visible = false
	else:
		var tech := cat.technology(r.active_technology_id)
		hud.research_status_label.text = "%s: [b]%s[/b] %d/%d · +%d/rodada%s" % ["Pausada" if r.paused else "Pesquisando",
			Loc.def_name(cat, r.active_technology_id), r.progress, EconomyRules.research_data_cost(cat, s, me, tech), _research_rate(me),
			"\n[color=#889]Pausada guarda o progresso; você pode começar outra e retomar esta depois sem novo custo.[/color]" if r.paused else ""]
		hud.research_pause_btn.visible = true
		_set_btn(hud.research_pause_btn, "Retomar pesquisa" if r.paused else "Pausar pesquisa", "ação livre",
			_probe(GameCommand.RESEARCH_PAUSE, {"planet_id": String(me.entity_id)}))
	for tid in hud.research_buttons:
		var tech := cat.technology(tid)
		var btn: Button = hud.research_buttons[tid]
		var card := btn as ActionCard
		var title := "%s · nível %d" % [Loc.def_name(cat, tid), tech.tier]
		var cost := EconomyRules.research_data_cost(cat, s, me, tech)
		var desc := Loc.t(tech.description_key)
		if me.research.has_completed(tid):
			card.set_info(title, "concluída", desc, "", true)
			continue
		if me.research.active_technology_id == tid:
			card.set_info(title, "%s %d/%d" % ["pausada" if me.research.paused else "em andamento", me.research.progress, cost], desc, "", true)
			continue
		var rate := _research_rate(me)
		@warning_ignore("integer_division")
		var summary := ("%s · ~%d rodada(s)" % [_cost_text(EconomyRules.research_start_costs(tech)), (cost + rate - 1) / rate]) if rate > 0 \
			else "%s · precisa de Laboratório" % _cost_text(EconomyRules.research_start_costs(tech))
		if me.research.shelved.has(String(tid)):
			summary = "guardada %d/%d" % [int(me.research.shelved[String(tid)]), cost]
		var code := _probe(GameCommand.RESEARCH, {"planet_id": String(me.entity_id), "technology_id": String(tid)})
		var reason := ""
		if code == &"ERR_REQUIREMENT_NOT_MET":
			var req: PackedStringArray = []
			if not me.has_structure(tech.required_structure_id):
				req.append(Loc.def_name(cat, tech.required_structure_id))
			for pre in tech.prerequisites:
				if not me.research.has_completed(StringName(pre)):
					req.append(Loc.def_name(cat, StringName(pre)))
			reason = "exige: " + ", ".join(req)
		elif code == &"ERR_WRONG_PHASE":
			reason = "espere o seu turno"
		elif code != &"":
			reason = Loc.t(code)
		card.set_info(title, summary, desc + "\nCusta Energia para começar; os laboratórios avançam a pesquisa a cada rodada (%d pontos). Pausar guarda o progresso." % cost, reason)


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
	hud.planet_sheet_label.text = _planet_sheet(me)
	for c in hud.structures_box.get_children():
		c.queue_free()
	for st in me.structures:
		var sdef := cat.structure(st.definition_id)
		var refund := EconomyRules.recycle_refund(cat, s, me, sdef, st)
		var cond := st.condition()
		var head := Label.new()
		var cond_txt := Loc.t("condition." + String(cond))
		if cond == StructureState.CONDITION_BUILDING:
			cond_txt += " (pronta na rodada %d)" % st.complete_round
		elif cond != StructureState.CONDITION_DESTROYED:
			cond_txt += " · %d/%d" % [st.integrity, st.integrity_max]
		head.text = "Slot %d · %s — %s" % [st.slot_index + 1, Loc.t(sdef.name_key), cond_txt]
		head.add_theme_font_size_override("font_size", 14)
		head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		head.add_theme_color_override("font_color", _condition_color(cond))
		hud.structures_box.add_child(head)
		var row := HBoxContainer.new()
		hud.structures_box.add_child(row)
		var id := st.entity_id
		if st.is_complete() and not st.is_destroyed() and st.integrity < st.integrity_max:
			var rb := UiTheme.big_button("", 54)
			rb.add_theme_font_size_override("font_size", 15)
			rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_set_btn(rb, "Reparar", _cost_text(EconomyRules.structure_repair_costs(sdef)),
				_probe(GameCommand.REPAIR, {"planet_id": String(me.entity_id), "structure_id": String(id)}))
			rb.pressed.connect(func(): hud.structure_repair_requested.emit(id))
			row.add_child(rb)
		var b := UiTheme.big_button("", 54)
		b.add_theme_font_size_override("font_size", 15)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var verb := "Limpar destroços" if st.is_destroyed() else ("Cancelar obra" if not st.is_complete() else "Reciclar")
		var code := _probe(GameCommand.RECYCLE, {"planet_id": String(me.entity_id), "structure_id": String(id)})
		_set_btn(b, verb, "devolve " + _cost_text(refund), code)
		b.pressed.connect(func(): hud.recycle_requested.emit(id))
		row.add_child(b)
	var free_slots := me.build_slots - me.structures.size()
	if free_slots > 0:
		var l := Label.new()
		l.text = "%d slot(s) livre(s)" % free_slots
		l.add_theme_font_size_override("font_size", 14)
		hud.structures_box.add_child(l)
	# Adversário: arsenal instalado é visível (estruturas na superfície); o resto exige Observatório.
	if enemy == null:
		return
	var earch := cat.faction(s.archetype_id_of_planet(enemy.entity_id))
	var el: PackedStringArray = []
	el.append("[b]%s[/b] — %s" % [Loc.t(earch.name_key), Loc.t(earch.counterplay_key)])
	var ew: PackedStringArray = []
	for w in s.weapons_of_planet(enemy.entity_id):
		ew.append(Loc.def_name(cat, w.definition_id))
	el.append("Armas visíveis: " + (", ".join(ew) if ew.size() > 0 else "nenhuma"))
	var me_part := s.get_participant(_human_id)
	var probe_intel := me_part.intel_until_round >= s.round_number
	if probe_intel:
		el.append("[color=#6ff]Sonda ativa até a rodada %d[/color]" % me_part.intel_until_round)
		var est: PackedStringArray = []
		for st in enemy.structures:
			est.append("%s (%s)" % [Loc.def_name(cat, st.definition_id), Loc.t("condition." + String(st.condition()))])
		el.append("Estruturas: " + (", ".join(est) if est.size() > 0 else "nenhuma"))
		el.append("Núcleo %d/%d · Escudo %d/%d" % [enemy.combat.core, enemy.combat.core_max, enemy.combat.shield, enemy.combat.shield_max])
	if probe_intel or EconomyRules.has_ability(cat, me, StructureDefinition.ABILITY_INTEL):
		el.append("[color=#c9f]Observatório:[/color] Energia %d" % enemy.wallet.get_balance(EconomyRules.ENERGY))
		var r := enemy.research
		el.append("Pesquisa: " + (Loc.def_name(cat, r.active_technology_id) if not String(r.active_technology_id).is_empty() else "nenhuma"))
	hud.intel_label.text = "\n".join(el)


func _condition_color(cond: StringName) -> Color:
	match cond:
		StructureState.CONDITION_DAMAGED: return Color(1.0, 0.75, 0.4)
		StructureState.CONDITION_CRITICAL: return Color(1.0, 0.45, 0.35)
		StructureState.CONDITION_DESTROYED: return Color(0.6, 0.6, 0.6)
		StructureState.CONDITION_BUILDING: return Color(0.6, 0.85, 1.0)
	return Color(0.85, 0.95, 0.85)


## Ficha física (FISICA_PLANETARIA §3): valores derivados e seus efeitos de jogo.
func _planet_sheet(p: PlanetState) -> String:
	var cat := session.catalog
	var d := cat.planet(p.definition_id)
	var l: PackedStringArray = []
	var comp := Loc.t("composition." + String(d.composition))
	if not String(d.secondary_composition).is_empty():
		comp += " / " + Loc.t("composition." + String(d.secondary_composition))
	l.append("[b]%s[/b] · %s" % [Loc.t(d.name_key), comp])
	l.append("Gravidade %.2f g · densidade %.2f · raio %d UW" % [d.surface_gravity_rel(), d.density_rel(), int(p.radius_uw)])
	l.append("Atmosfera: %s (%.1f atm)%s" % [Loc.t("atmosphere." + String(PlanetDefinition.atmosphere_category(d.atmosphere_pressure_atm))),
		d.atmosphere_pressure_atm, " — freia projéteis rasantes" if d.atmosphere_pressure_atm > 0.0 else ""])
	l.append("Ambiente: %s (%d °C) · água %d%%" % [Loc.t("environment." + String(PlanetDefinition.environment_category(d.temperature_c))), d.temperature_c, d.water_coverage_pct])
	l.append("Campo magnético: %s (protege %d%% contra eventos iônicos)" % [Loc.t("magnetic." + String(d.magnetic_field)), PlanetDefinition.magnetic_protection_pct(d.magnetic_field)])
	l.append("Rotação: %.0f s por volta · inclinação %d°" % [SimConstants.ticks_to_seconds(float(d.rotation_period_ticks)), int(d.axial_tilt_deg)])
	var fx: PackedStringArray = []
	if d.mine_bonus != 0: fx.append("Minas %+d" % d.mine_bonus)
	if d.reactor_bonus != 0: fx.append("Reatores %+d" % d.reactor_bonus)
	if d.laboratory_bonus != 0: fx.append("Laboratórios %+d" % d.laboratory_bonus)
	if d.core_resistance_pct != 0: fx.append("Núcleo %+d%% resistência" % d.core_resistance_pct)
	if fx.size() > 0:
		l.append("[color=#9cf]Composição:[/color] " + ", ".join(fx))
	if p.craters.size() > 0:
		l.append("[color=#889]%d cratera(s) de impacto[/color]" % p.craters.size())
	return "\n".join(l)


func _refresh_fleet(me: PlanetState) -> void:
	var s := session.state
	var cat := session.catalog
	var ids: Array[StringName] = []
	var labels: PackedStringArray = []
	for b in s.minor_bodies:
		ids.append(b.entity_id)
		var owner := ""
		if b.is_claimed():
			owner = " · seu posto" if b.owner_participant_id == _human_id else " · posto inimigo"
		labels.append("%s%s" % [Loc.def_name(cat, b.definition_id), owner])
	for e in s.enemies_of(_human_id):
		var enemy := s.home_planet(e.entity_id)
		ids.append(enemy.entity_id)
		labels.append("%s (planeta inimigo)" % Loc.def_name(cat, enemy.definition_id))
	# Destinos de patrulha (interceptador): o próprio planeta e os dos aliados.
	ids.append(me.entity_id)
	labels.append("%s (seu planeta: patrulha)" % Loc.def_name(cat, me.definition_id))
	for aid in s.diplomacy.allies_of(_human_id):
		var ally_part := s.get_participant(aid)
		if ally_part != null and not ally_part.is_eliminated:
			var ap := s.home_planet(aid)
			ids.append(ap.entity_id)
			labels.append("%s (aliado: patrulha)" % Loc.def_name(cat, ap.definition_id))
	hud.set_targets(ids, labels)
	var target := hud.selected_target()
	for shid in hud.launch_buttons:
		var sdef := cat.ship(shid)
		var card := hud.launch_buttons[shid] as ActionCard
		var title := Loc.t(sdef.name_key)
		var desc := Loc.t(sdef.description_key)
		if mode != Mode.INPUT:
			card.set_info(title, "", desc, "espere o seu turno")
			continue
		var code := session.launch_block_reason(me.entity_id, shid, target)
		if code == &"":
			code = _probe(GameCommand.LAUNCH_SHIP, {"planet_id": String(me.entity_id), "ship_definition_id": String(shid), "target_body_id": String(target)})
		var summary := "%s · %d rodada(s)" % [_cost_text(EconomyRules.ship_costs(sdef, session.catalog, session.state, me)), session.ship_eta(me.entity_id, shid, target)]
		var detail := "%s\nDestino: %s (escolha acima)." % [desc, _body_name(target) if not String(target).is_empty() else "nenhum"]
		var reason := ""
		if code == &"ERR_REQUIREMENT_NOT_MET":
			var need := sdef.required_structure_id if not me.has_structure(sdef.required_structure_id) else sdef.required_technology_id
			reason = "exige " + Loc.def_name(cat, need)
		elif code == &"ERR_WRONG_PHASE":
			reason = "espere o seu turno"
		elif code != &"":
			reason = Loc.t(code)
		card.set_info(title, summary, detail, reason)
	var tl: PackedStringArray = []
	for ship in s.ships:
		var mine := ship.owner_participant_id == _human_id
		var eta := ship.eta_rounds(s.round_number)
		var when := "chega no fim desta rodada" if eta <= 1 else "chega em %d rodadas" % eta
		if ship.is_stationed():
			var siege := cat.ship(ship.definition_id).role == ShipDefinition.ROLE_FRIGATE
			when = ("em cerco até a rodada %d · casco %d" % [ship.stationed_until_round, ship.hull]) if siege \
				else "em patrulha até a rodada %d" % ship.stationed_until_round
		tl.append("[color=%s]%s[/color] %s → %s · %s" % ["#9f9" if mine else "#f98", "Você" if mine else _who(ship.owner_participant_id),
			Loc.def_name(cat, ship.definition_id), _body_name(ship.target_body_id), when])
	hud.transit_label.text = "\n".join(tl) if tl.size() > 0 else "[color=#889]Nenhuma nave em trânsito.[/color]"
	var bl: PackedStringArray = []
	for b in s.minor_bodies:
		var bdef := cat.minor_body(b.definition_id)
		var info := "%s (%s)" % [Loc.def_name(cat, b.definition_id), Loc.t("body_kind." + String(b.kind))]
		var yields: PackedStringArray = []
		if bdef.yield_per_round > 0:
			yields.append("+%d %s" % [bdef.yield_per_round + b.bonus_yield, Loc.def_name(cat, bdef.yield_resource_id)])
		if bdef.control_points_per_round > 0:
			yields.append("%d ponto(s) de controle" % bdef.control_points_per_round)
		info += " · " + (", ".join(yields) if yields.size() > 0 else "sem rendimento")
		if b.is_claimed():
			info += " · [color=%s]%s[/color] (posto %d, %d rodadas)" % ["#9f9" if b.owner_participant_id == _human_id else "#f98",
				"seu" if b.owner_participant_id == _human_id else "IA", b.outpost_integrity, b.control_streak]
		bl.append(info)
	hud.bodies_label.text = "\n".join(bl) if bl.size() > 0 else "[color=#889]Este sistema não tem corpos menores.[/color]"


func _body_name(id: StringName) -> String:
	var s := session.state
	var b := s.get_minor_body(id)
	if b != null:
		return Loc.def_name(session.catalog, b.definition_id)
	var p := s.get_planet(id)
	return Loc.def_name(session.catalog, p.definition_id) if p != null else String(id)


func _refresh_score(me: PlanetState) -> void:
	var s := session.state
	var cat := session.catalog
	var m := session.mode
	var mode_txt := "[b]%s[/b] — %s" % [Loc.t(m.name_key), Loc.t(m.description_key)]
	if m.victory_kind == MatchModeDefinition.VICTORY_CONTROL:
		for b in s.minor_bodies:
			if b.kind == MinorBodyDefinition.KIND_PLANETOID and b.is_claimed():
				mode_txt += "\n[color=%s]%s segura há %d rodada(s)[/color]" % ["#9f9" if b.owner_participant_id == _human_id else "#f98",
					_who(b.owner_participant_id), b.control_streak]
	hud.mode_label.text = mode_txt
	var rows: PackedStringArray = []
	hud.score_label.text = _score_table([])
	var ol: PackedStringArray = []
	for oid in m.objective_ids:
		var od := cat.objective(StringName(oid))
		var who := String(s.objectives_done.get(String(oid), ""))
		var status := "[color=#889]aberto[/color]"
		if who == String(_human_id):
			status = "[color=#9f9]cumprido por você[/color]"
		elif not who.is_empty():
			status = "[color=#f98]cumprido por %s[/color]" % _who(StringName(who))
		var reward := "+%d pts" % od.reward_score
		if od.reward_amount > 0:
			reward += ", +%d %s" % [od.reward_amount, Loc.def_name(cat, od.reward_resource_id)]
		ol.append("• [b]%s[/b] — %s (%s) · %s" % [Loc.t(od.name_key), Loc.t(od.description_key), reward, status])
	hud.objectives_label.text = "\n".join(ol) if ol.size() > 0 else "[color=#889]Sem objetivos secundários neste modo.[/color]"
	var d := s.diplomacy
	var dl := ""
	if d.truce_active(s.round_number):
		dl = "[color=#6ff]Trégua ativa até a rodada %d[/color]: disparos proibidos; economia, obras e naves continuam." % d.truce_end_round
	else:
		dl = "Em guerra. Trégua dura %d rodadas; nova proposta a partir da rodada %d." % [DiplomacyState.TRUCE_ROUNDS, maxi(d.next_proposal_round, s.round_number)]
	if d.has_pending():
		dl += "\n[color=#fc6]Proposta pendente de %s[/color]" % ("você" if d.pending_from == _human_id else "IA")
	hud.diplomacy_label.text = dl + "\n[color=#889]Ações diplomáticas não gastam o turno.[/color]"
	hud.truce_btn.visible = not s.is_multi()
	if s.is_multi():
		hud.diplomacy_label.text = "[color=#889]%s[/color]" % ("Sobrevivência: as IAs estão aliadas contra você; sem trégua nem alianças." if s.ai_coalition
			else "A trégua só existe no duelo; aqui valem alianças: aliados não se atacam e, se só restarem aliados, vencem juntos.")
	_set_btn(hud.truce_btn, "Propor trégua", "%d rodadas sem disparos" % DiplomacyState.TRUCE_ROUNDS, _probe(GameCommand.DIPLO_PROPOSE, {"kind": "truce"}))
	hud.war_btn.visible = d.truce_active(s.round_number)
	_set_btn(hud.war_btn, "Romper trégua", "a guerra volta na próxima rodada", _probe(GameCommand.DIPLO_DECLARE_WAR, {}))
	for i in hud.trade_buttons.size():
		var preset: Dictionary = _with_trade_partner(GameCommand.DIPLO_PROPOSE, Hud.TRADE_PRESETS[i])
		_set_btn(hud.trade_buttons[i], "Oferecer " + _trade_text(preset), "a IA aceita se valer a pena", _probe(GameCommand.DIPLO_PROPOSE, preset))
	if s.is_multi():
		pass
	_refresh_alliances()
	var incoming := d.has_pending() and d.pending_from != _human_id and mode == Mode.INPUT \
		and (String(d.pending_to).is_empty() or d.pending_to == _human_id)
	hud.proposal_panel.visible = incoming
	if incoming:
		if d.pending_kind == DiplomacyState.PROPOSAL_ALLIANCE:
			hud.proposal_label.text = "%s propõe uma aliança: vocês param de se atacar e, se só restarem aliados, vencem juntos. Responder não gasta seu turno." % _who(d.pending_from)
			hud.proposal_accept_btn.text = "Aceitar aliança"
		elif d.pending_kind == DiplomacyState.PROPOSAL_TRADE:
			var t := d.pending_terms
			hud.proposal_label.text = "%s oferece %d %s em troca de %d %s seus. Responder não gasta seu turno." % [_who(d.pending_from),
				int(t["give_amount"]), Loc.def_name(session.catalog, StringName(t["give_resource"])),
				int(t["get_amount"]), Loc.def_name(session.catalog, StringName(t["get_resource"]))]
			hud.proposal_accept_btn.text = "Aceitar troca"
		else:
			hud.proposal_label.text = "A IA propõe uma trégua de %d rodadas (sem disparos de nenhum lado). Responder não gasta seu turno." % DiplomacyState.TRUCE_ROUNDS
			hud.proposal_accept_btn.text = "Aceitar trégua"


## Alianças (3+ participantes, fora da coalizão): escolha do participante, propor e romper.
func _refresh_alliances() -> void:
	var s := session.state
	var d := s.diplomacy
	var allowed := s.is_multi() and not s.ai_coalition
	hud.ally_option.visible = allowed
	hud.ally_btn.visible = allowed
	hud.break_ally_btn.visible = allowed
	if not allowed:
		return
	var ids: Array[StringName] = []
	var labels: PackedStringArray = []
	for other in s.others_alive(_human_id):
		ids.append(other.entity_id)
		labels.append("%s%s" % [_who(other.entity_id), " · aliado" if d.are_allied(_human_id, other.entity_id) else ""])
	hud.set_ally_choices(ids, labels)
	var who := hud.selected_ally()
	var allied := d.are_allied(_human_id, who)
	hud.ally_btn.visible = not allied
	hud.break_ally_btn.visible = allied
	_set_btn(hud.ally_btn, "Propor aliança a %s" % _who(who), "não se atacam; só aliados de pé = vitória conjunta",
		_probe(GameCommand.DIPLO_PROPOSE, {"kind": "alliance", "to_participant_id": String(who)}))
	_set_btn(hud.break_ally_btn, "Romper aliança com %s" % _who(who), "imediato; nova aliança só daqui a %d rodadas" % DiplomacyState.ALLIANCE_COOLDOWN_ROUNDS,
		_probe(GameCommand.DIPLO_DECLARE_WAR, {"to_participant_id": String(who)}))
	var mine := d.allies_of(_human_id)
	if not mine.is_empty():
		var names: PackedStringArray = []
		for a in mine:
			names.append(_who(a))
		hud.diplomacy_label.text += "\n[color=#6ff]Aliados: %s[/color]" % ", ".join(names)


## Tabela de pontuação com uma coluna por participante (você primeiro) e estatísticas opcionais.
func _score_table(stats: Array) -> String:
	var s := session.state
	var parts := _ordered_participants()
	if parts.size() > 2:
		return _score_table_compact(parts, stats)
	var rows: PackedStringArray = ["[table=%d][cell][b]Pontuação[/b]   [/cell]" % (parts.size() + 1)]
	for p in parts:
		rows.append("[cell][b][color=%s]%s[/color][/b]   [/cell]" % ["#9f9" if p.entity_id == _human_id else "#f98", _who(p.entity_id)])
	for k in ScoreRules.CATEGORIES:
		rows.append("[cell]%s[/cell]" % Loc.t("score." + k))
		for p in parts:
			rows.append("[cell]%d[/cell]" % int(p.score.get(k, 0)))
	rows.append("[cell][b]Total[/b][/cell]")
	for p in parts:
		rows.append("[cell][b]%d[/b][/cell]" % p.score_total())
	for spec in stats:
		rows.append("[cell]%s[/cell]" % spec[1])
		for p in parts:
			rows.append("[cell]%d[/cell]" % ScoreRules.stat(s, p.entity_id, spec[0]))
	rows.append("[/table]")
	return "".join(rows)


## Vários participantes: uma linha por participante (Total e categorias abreviadas), legenda embaixo.
func _score_table_compact(parts: Array[ParticipantState], stats: Array) -> String:
	var s := session.state
	var cols := 2 + ScoreRules.CATEGORIES.size() + stats.size()
	var rows: PackedStringArray = ["[font_size=14][table=%d][cell expand=5][b] [/b][/cell][cell expand=3][b]Total[/b][/cell]" % cols]
	var legend: PackedStringArray = []
	for k in ScoreRules.CATEGORIES:
		var name := Loc.t("score." + k)
		rows.append("[cell expand=2][b]%s[/b][/cell]" % name.substr(0, 3))
		legend.append("%s = %s" % [name.substr(0, 3), name])
	for spec in stats:
		rows.append("[cell expand=2][b]%s[/b][/cell]" % String(spec[1]).substr(0, 4))
		legend.append("%s = %s" % [String(spec[1]).substr(0, 4), spec[1]])
	for p in parts:
		rows.append("[cell expand=5][color=%s]%s[/color]  [/cell][cell expand=3][b]%d[/b][/cell]" % ["#9f9" if p.entity_id == _human_id else "#f98",
			_who(p.entity_id) + (" (elim.)" if p.is_eliminated else "") + (" [color=#6ff]◆[/color]" if s.diplomacy.are_allied(_human_id, p.entity_id) else ""), p.score_total()])
		for k in ScoreRules.CATEGORIES:
			rows.append("[cell expand=2]%d[/cell]" % int(p.score.get(k, 0)))
		for spec in stats:
			rows.append("[cell expand=2]%d[/cell]" % ScoreRules.stat(s, p.entity_id, spec[0]))
	rows.append("[/table][/font_size]\n[color=#889][font_size=13]%s[/font_size][/color]" % " · ".join(legend))
	return "".join(rows)


func _planet_status(p: PlanetState, color: String) -> String:
	var c := p.combat
	var arch := session.catalog.faction(session.state.archetype_id_of_planet(p.entity_id))
	if session.state.is_multi():
		return "[color=%s][b]%s[/b][/color]   [color=#f98]Núcleo %d[/color] · [color=#7cf]Escudo %d[/color]" % [color,
			Loc.def_name(session.catalog, p.definition_id), c.core, c.shield]
	return "[color=%s][b]%s[/b][/color] [color=#889]%s[/color]\n   [color=#f98]Núcleo %d/%d[/color]  ·  [color=#7cf]Escudo %d/%d[/color]" % [color,
		Loc.def_name(session.catalog, p.definition_id), Loc.t(arch.name_key), c.core, c.core_max, c.shield, c.shield_max]


func _command_label(type: StringName, payload: Dictionary) -> String:
	var cat := session.catalog
	match type:
		GameCommand.FIRE:
			var w := session.state.get_weapon(StringName(payload.get("weapon_instance_id", "")))
			return "disparou %s" % (Loc.def_name(cat, w.definition_id) if w != null else "")
		GameCommand.REPAIR:
			if payload.has("structure_id"):
				var rst := session.state.get_planet(StringName(payload.get("planet_id", ""))).get_structure(StringName(payload["structure_id"]))
				return "reparou %s" % (Loc.def_name(cat, rst.definition_id) if rst != null else "uma estrutura")
			return "reparou o núcleo"
		GameCommand.BUILD:
			var bdef := cat.structure(StringName(payload.get("structure_definition_id", "")))
			return ("iniciou a obra de %s" if bdef != null and bdef.build_rounds > 0 else "construiu %s") % Loc.def_name(cat, StringName(payload.get("structure_definition_id", "")))
		GameCommand.RESEARCH: return "iniciou pesquisa: %s" % Loc.def_name(cat, StringName(payload.get("technology_id", "")))
		GameCommand.RECYCLE: return "reciclou uma estrutura"
		GameCommand.SURRENDER: return "rendeu-se"
		GameCommand.LAUNCH_SHIP: return "lançou %s para %s" % [Loc.def_name(cat, StringName(payload.get("ship_definition_id", ""))), _body_name(StringName(payload.get("target_body_id", "")))]
		GameCommand.DIPLO_PROPOSE: return "propôs uma trégua"
		GameCommand.DIPLO_RESPOND: return "aceitou a trégua" if bool(payload.get("accept", false)) else "recusou a trégua"
		GameCommand.DIPLO_DECLARE_WAR: return "rompeu a trégua"
		GameCommand.PASS: return "passou o turno"
	return String(type)


## Sons dos eventos do domínio (os do disparo tocam na reprodução, junto com o visual).
const EVENT_SOUNDS: Dictionary = {
	&"construction.started": ["build_start", -6.0], &"construction.completed": ["build_done", -6.0],
	&"research.completed": ["research_done", -5.0], &"research.started": ["ui_confirm", -8.0],
	&"construction.recycled": ["coins", -6.0], &"economy.metal_released": ["coins", -6.0],
	&"economy.energy_released": ["energy_up", -6.0], &"planet.shield_burst": ["shield_up", -6.0],
	&"planet.core_repaired": ["shield_up", -6.0], &"structure.repaired": ["build_done", -8.0],
	&"fleet.launched": ["ship_launch", -5.0], &"fleet.ship_destroyed": ["hit_medium", -6.0],
	&"dynamic_event.announced": ["alert", -6.0], &"dynamic_event.started": ["alert", -4.0],
	&"star.solar_fury_started": ["solar_fury", -1.0], &"incursion.rift_opened": ["rift_open", -3.0],
	&"diplomacy.proposed": ["alert", -8.0], &"diplomacy.alliance_formed": ["research_done", -6.0],
	&"diplomacy.truce_accepted": ["build_done", -6.0], &"diplomacy.war_declared": ["ui_error", -4.0],
	&"objective.completed": ["research_done", -5.0], &"body.claimed": ["build_done", -7.0],
}


func _event_sound(e: DomainEvent) -> void:
	var snd: Array = EVENT_SOUNDS.get(e.event_type, [])
	if not snd.is_empty():
		Sfx.play(String(snd[0]), float(snd[1]))


## Disparo: o som da arma (com salva) no início da reprodução.
func _play_fire_sounds(events: Array) -> void:
	var by_weapon: Dictionary = {}
	for e in events:
		if (e as DomainEvent).event_type == &"projectile.spawned":
			var wid := String((e as DomainEvent).payload.get("weapon_definition_id", ""))
			by_weapon[wid] = int(by_weapon.get(wid, 0)) + 1
	var i := 0
	for wid in by_weapon:
		Sfx.play_later(Sfx.fire_sound(wid), 0.12 * float(i), -2.0)
		for k in range(1, mini(int(by_weapon[wid]), 4)):
			Sfx.play_later(Sfx.fire_sound(wid), 0.12 * float(i) + 0.07 * float(k), -7.0, 1.0 + 0.05 * float(k))
		i += 1


func _log_event(e: DomainEvent) -> void:
	_event_sound(e)
	var cat := session.catalog
	match e.event_type:
		&"projectile.impact_resolved":
			var planet := session.state.get_planet(e.target_entity_id)
			var mbody := session.state.get_minor_body(e.target_entity_id)
			if mbody != null:
				_append_log("[color=#fc6]Impacto em %s[/color]" % Loc.def_name(cat, mbody.definition_id))
			elif planet != null:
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
			_append_log("Estrutura reciclada: %s (+%d Energia)" % [Loc.def_name(cat, StringName(e.payload["definition_id"])), int(e.payload["metal_refund"])])
		&"structure.ability_used":
			_append_log("[color=#c9f]Habilidade exclusiva usada[/color]")
		&"economy.metal_released":
			_append_log("Doca de pilhagem: +%d Energia" % int(e.payload["amount"]))
		&"planet.shield_burst":
			_append_log("[color=#6ff]Ressonador cristalino: +%d de escudo[/color]" % int(e.payload["amount"]))
		&"economy.energy_released":
			_append_log("Banco de Capacitores: +%d Energia" % int(e.payload["amount"]))
		&"dynamic_event.announced":
			var ed := cat.dynamic_event(StringName(e.payload["definition_id"]))
			_append_log("[color=#8cf]Aviso: %s na rodada %d[/color]" % [Loc.t(ed.name_key), int(e.payload["start_round"])])
		&"dynamic_event.started":
			var ed := cat.dynamic_event(StringName(e.payload["definition_id"]))
			_append_log("[color=#fc6]Evento: %s — %s[/color]" % [Loc.t(ed.name_key), Loc.t(ed.description_key)])
		&"dynamic_event.ended":
			_append_log("Evento encerrado: " + Loc.def_name(cat, StringName(e.payload["definition_id"])))
		&"structure.destroyed":
			_append_log("[color=#f66]Estrutura destruída: %s (slot %d)[/color]" % [Loc.def_name(cat, StringName(e.payload["definition_id"])), int(e.payload["slot_id"]) + 1])
		&"construction.started":
			pass
		&"construction.completed":
			_append_log("Obra concluída: " + Loc.def_name(cat, StringName(e.payload.get("definition_id", ""))))
		&"fleet.ship_destroyed":
			var by: String = {"orbital_mine": "por uma mina orbital", "interceptor": "por interceptadores",
				"dogfight": "em combate com uma nave inimiga"}.get(String(e.payload.get("by", "")), "pela defesa de ponto")
			_append_log("[color=#6ff]%s abatida %s[/color]" % [Loc.def_name(cat, StringName(e.payload["definition_id"])), by])
		&"fleet.intel_gathered":
			_append_log("Sonda: informações do adversário até a rodada %d" % int(e.payload["until_round"]))
		&"fleet.body_surveyed":
			_append_log("Sonda: %s pesquisado (+%d de pesquisa)" % [_body_name(e.target_entity_id), int(e.payload["science"])])
		&"fleet.ship_lost":
			_append_log("Nave perdida: alvo já ocupado")
		&"fleet.ship_delayed":
			_append_log("[color=#fc6]Rota perturbada: nave atrasada até a rodada %d[/color]" % int(e.payload["arrival_round"]))
		&"body.claimed":
			var owner := "Você ocupou" if e.source_entity_id == _human_id else "A IA ocupou"
			_append_log("[color=%s]%s %s[/color]" % ["#9f9" if e.source_entity_id == _human_id else "#f98", owner, _body_name(e.target_entity_id)])
		&"body.outpost_reinforced":
			_append_log("Posto reforçado em " + _body_name(e.target_entity_id))
		&"body.outpost_destroyed":
			_append_log("[color=#f66]Posto destruído em %s[/color]" % _body_name(e.target_entity_id))
		&"objective.completed":
			var od := cat.objective(StringName(e.payload["objective_id"]))
			var mine := e.source_entity_id == _human_id
			_append_log("[color=%s]Objetivo: %s — %s[/color]" % ["#9f9" if mine else "#f98", Loc.t(od.name_key), "você" if mine else "IA"])
		&"diplomacy.proposed":
			if String(e.payload.get("kind", "")) == "trade":
				_append_log("Proposta de comércio: " + _trade_text(e.payload["terms"]))
				if e.source_entity_id != _human_id:
					hud.toast("A IA propõe uma troca")
			elif String(e.payload.get("kind", "")) == "alliance":
				_append_log("%s propõe aliança a %s" % [_who(e.source_entity_id), _who(e.target_entity_id)])
				if e.target_entity_id == _human_id:
					hud.toast("%s propõe uma aliança" % _who(e.source_entity_id))
			elif e.source_entity_id != _human_id:
				hud.toast("A IA propõe uma trégua")
		&"diplomacy.trade_completed":
			_append_log("[color=#6ff]Troca concluída: %s[/color]" % _trade_text(e.payload["terms"]))
		&"research.paused":
			_append_log("Pesquisa pausada: " + Loc.def_name(cat, StringName(e.payload["technology_id"])))
		&"research.resumed":
			_append_log("Pesquisa retomada: " + Loc.def_name(cat, StringName(e.payload["technology_id"])))
		&"projectile.decoyed":
			_append_log("[color=#6ff]Isca desviou um míssil[/color]")
		&"structure.auto_repaired":
			_append_log("Reparador automático: +%d de integridade" % int(e.payload["amount"]))
		&"fleet.corvette_attack":
			_append_log("[color=#fc6]%s atacou" % Loc.def_name(cat, StringName(e.payload.get("definition_id", "ship.corvette"))) + " %s: escudo -%d, núcleo -%d[/color]" % [_body_name(e.target_entity_id),
				int(e.payload["shield_damage"]), int(e.payload["core_damage"])])
		&"fleet.siege_started":
			_append_log("[color=#fc6]%s: fragata em cerco sobre %s até a rodada %d[/color]" % [_who(e.source_entity_id), _body_name(e.target_entity_id), int(e.payload["until_round"])])
			if e.target_entity_id == session.state.get_participant(_human_id).home_planet_id:
				hud.toast("Fragata inimiga em cerco: interceptadores e antiaéreo desgastam o casco")
		&"fleet.siege_ended":
			_append_log("Cerco encerrado sobre " + _body_name(e.target_entity_id))
		&"fleet.patrol_started":
			_append_log("%s: interceptador em patrulha sobre %s" % [_who(e.source_entity_id), _body_name(e.target_entity_id)])
		&"fleet.patrol_ended":
			_append_log("Patrulha encerrada sobre " + _body_name(e.target_entity_id))
		&"fleet.ship_damaged":
			_append_log("Nave avariada: casco %d" % int(e.payload["hull"]))
		&"combat.gravity_well_opened":
			_append_log("[color=#c9f]Poço gravitacional aberto: ativo nas rodadas %d–%d[/color]" % [int(e.payload["start_round"]), int(e.payload["end_round"])])
		&"star.damaged":
			if int(e.payload.get("integrity", 1)) > 0:
				_append_log("[color=#fb6]Estrela atingida: -%d (integridade %d/%d)[/color]" % [int(e.payload["damage"]), int(e.payload["integrity"]), StarState.INTEGRITY_MAX])
		&"star.collapsed":
			_append_log("[color=#c9f][b]A ESTRELA COLAPSOU[/b]: virou um buraco negro. As órbitas viram espirais e os planetas começam a cair.[/color]")
			hud.toast("A estrela virou um BURACO NEGRO!")
		&"body.consumed":
			_append_log("[color=#c9f]%s foi engolido pelo buraco negro[/color]" % _body_name(e.target_entity_id))
			if session.state.get_planet(e.target_entity_id) != null:
				hud.toast("%s engolido pelo buraco negro" % _body_name(e.target_entity_id))
		&"star.solar_fury_started":
			var broke := int(e.payload.get("alliances_broken", 0))
			_append_log("[color=#f84][b]FÚRIA SOLAR[/b]: o relógio acabou. Escudos, antiaéreo, iscas e reparo de núcleo desligados; disparos mais baratos, +%d de Energia por rodada e dano ×1,5 e +0,5 a cada rodada (até ×4)%s[/color]"
				% [MatchSession.SOLAR_FURY_ENERGY_PER_ROUND, (" · %d aliança(s) desfeita(s)" % broke) if broke > 0 else ""])
			hud.toast("FÚRIA SOLAR! Defesas desligadas: mata-mata")
		&"diplomacy.alliance_formed":
			_append_log("[color=#6ff]Aliança: %s e %s[/color]" % [_who(e.source_entity_id), _who(e.target_entity_id)])
			hud.toast("Aliança formada: %s e %s" % [_who(e.source_entity_id), _who(e.target_entity_id)])
		&"diplomacy.alliance_broken":
			_append_log("[color=#f66]%s rompeu a aliança com %s[/color]" % [_who(e.source_entity_id), _who(e.target_entity_id)])
			hud.toast("%s rompeu a aliança com %s" % [_who(e.source_entity_id), _who(e.target_entity_id)])
		&"fleet.cargo_delivered":
			_append_log("Cargueiro entregou %d %s" % [int(e.payload["amount"]), Loc.def_name(cat, StringName(e.payload["resource_id"]))])
		&"body.mine_laid":
			_append_log("Mina orbital instalada em " + _body_name(e.target_entity_id))
		&"incursion.rift_opened":
			var tgt := s_owner_name(e.target_entity_id)
			_append_log("[color=#c9f]Fenda cósmica: um planeta errante surgiu rumo a %s[/color]" % tgt)
			hud.toast("Fenda cósmica: errante rumo a %s!" % tgt)
		&"incursion.thrust":
			_append_log("[color=#f9a]Propulsores do errante corrigiram a rota (%.1f UW/s)[/color]" % CanonicalJson.array_to_vec(e.payload["dv"]).length())
		&"incursion.fragmented":
			_append_log("[color=#fc6]Errante estilhaçado: %d pedaços seguem a rota[/color]" % (e.payload.get("fragments", []) as Array).size())
			hud.toast("Errante estilhaçado!")
		&"incursion.captured":
			var rw: Dictionary = e.payload.get("reward", {})
			_append_log("[color=#8ef]Errante capturado como lua: +%d Energia[/color]" % (int(rw.get("metal", 0)) + int(rw.get("crystal", 0)) * 3))
			hud.toast("Errante capturado!")
		&"incursion.collision":
			if bool(e.payload.get("partial", false)):
				_append_log("[color=#f66]Choque de errante em %s: -%d de núcleo[/color]" % [s_owner_name(e.target_entity_id), int(e.payload.get("core_loss", 0))])
		&"incursion.repelled":
			if String(e.payload.get("kind", "main")) != IncursionRules.KIND_MAIN:
				_append_log("[color=#7f9]Errante repelido[/color]")
		&"dynamic_event.mass_appeared":
			hud.toast(Loc.def_name(cat, StringName(e.payload["definition_id"])) + ": a prévia de trajetória já mostra o desvio")
		&"diplomacy.truce_accepted":
			_append_log("[color=#6ff]Trégua até a rodada %d[/color]" % int(e.payload["truce_end_round"]))
		&"diplomacy.proposal_rejected":
			_append_log("Proposta de %s recusada" % {"trade": "comércio", "alliance": "aliança"}.get(String(e.payload.get("kind", "")), "trégua"))
		&"diplomacy.proposal_expired":
			_append_log("Proposta de trégua expirou")
		&"diplomacy.war_declared":
			_append_log("[color=#f66]Trégua rompida: guerra a partir da rodada %d[/color]" % int(e.payload["effective_round"]))
		&"diplomacy.truce_ended":
			_append_log("Trégua encerrada")
		&"planet.meteoroid_impact":
			_append_log("[color=#fc6]Chuva de meteoroides em %s (slot %d)[/color]" % [_body_name(e.target_entity_id), int(e.payload["slot"]) + 1])
		&"planet.shield_drained":
			_append_log("[color=#fc6]Escudo drenado em %s[/color]" % _body_name(e.target_entity_id))


## Troca IDs de conteúdo no texto de diagnóstico da IA pelos nomes localizados.
func _readable(text: String) -> String:
	var re := RegEx.create_from_string("(structure|technology|weapon)\\.[a-z0-9_.]+")
	for m in re.search_all(text):
		text = text.replace(m.get_string(), Loc.def_name(session.catalog, StringName(m.get_string())))
	return text


func _append_log(text: String) -> void:
	hud.log_label.append_text(text + "\n")


func _show_result() -> void:
	if _result_shown:
		return
	_result_shown = true
	var r := session.state.result
	Sfx.music("")
	Sfx.play("victory" if (r.is_winner(_human_id) or _hotseat) and r.outcome != MatchResult.OUTCOME_DRAW else "defeat", -2.0, 1.0, 0.0)
	var text := ""
	if r.outcome == MatchResult.OUTCOME_DRAW:
		text = "EMPATE"
	elif _hotseat:
		var w := session.state.get_participant(r.winner_participant_id)
		text = "VITÓRIA — %s" % (_player_name(w) if w != null and not w.is_ai() else "IA")
	elif r.is_winner(_human_id):
		text = "VITÓRIA"
	else:
		text = "DERROTA"
	var reason: String = {
		MatchResult.REASON_CORE_DESTROYED: "Núcleo planetário destruído",
		MatchResult.REASON_SIMULTANEOUS: "Destruição simultânea dos núcleos",
		MatchResult.REASON_ROUND_LIMIT_TIEBREAK: "Limite de rodadas (desempate por núcleo/escudo)",
		MatchResult.REASON_ROUND_LIMIT_DRAW: "Limite de rodadas sem desempate",
		MatchResult.REASON_SURRENDER: "Rendição",
		MatchResult.REASON_CONTROL: "Controle do planetoide",
		MatchResult.REASON_POINTS: "Maior pontuação no limite de rodadas",
		MatchResult.REASON_SURVIVED: "Resistiu à coalizão até o fim",
		MatchResult.REASON_ECONOMY: "Domínio econômico",
		MatchResult.REASON_ALLIANCE: "Vitória da aliança: só restaram aliados",
		MatchResult.REASON_REPELLED: "Planeta errante repelido",
		MatchResult.REASON_INCURSION_IMPACT: "O planeta errante colidiu com o seu",
		MatchResult.REASON_BLACK_HOLE: "Planetas engolidos pelo buraco negro",
	}.get(r.reason, String(r.reason))
	if r.reason == MatchResult.REASON_ALLIANCE and r.is_winner(_human_id) and not _hotseat:
		text = "VITÓRIA DA ALIANÇA"
	hud.result_label.text = "%s\n%s · rodada %d" % [text, reason, r.finished_round]
	var s := session.state
	var table := _score_table([[ScoreRules.STAT_CORE_DAMAGE, "Dano ao núcleo"], [ScoreRules.STAT_STRUCTURES_DESTROYED, "Estruturas destruídas"],
		[ScoreRules.STAT_MAX_BODIES, "Máx. corpos ocupados"]])
	var lines := PackedStringArray()
	var report := AppState.record_campaign_result(session)
	if not report.is_empty():
		var mission := session.catalog.mission(StringName(report["mission"]))
		lines.append("\n[b][color=#c9f]Relatório da missão: %s[/color][/b]" % Loc.t(mission.name_key))
		lines.append("Objetivos secundários cumpridos: %d" % int(report["secondary"]))
		for rw in report["rewards"]:
			match String(rw["kind"]):
				"metal": lines.append("[color=#9f9]+%d Energia inicial nas próximas missões[/color]" % int(rw["amount"]))
				"crystal": lines.append("[color=#9f9]+%d Energia inicial nas próximas missões[/color]" % (int(rw["amount"]) * 3))
				"technology": lines.append("[color=#9f9]Tecnologia mantida: %s[/color]" % Loc.def_name(session.catalog, StringName(rw["id"])))
				"capped": lines.append("[color=#889]Bônus da campanha no limite máximo.[/color]")
		if report["outcome"] != "victory":
			lines.append("[color=#fc6]Missão não concluída: tente de novo (sem perder o progresso anterior).[/color]")
	hud.result_detail.text = table + "\n".join(lines)
	var in_campaign := AppState.campaign_session
	hud.result_campaign_btn.visible = in_campaign
	hud.result_again_btn.visible = not in_campaign
	hud.result_panel.visible = true
	view.preview = null
	# Partida terminada: o save do slot fica com o estado final (Continuar mostra o resultado).
	AppState.save_current()


## Linha da incursão no painel: rodadas até o impacto e quanto falta desviar (ou rota já livre).
## Estrela bombardeada (integridade) ou buraco negro (quando o seu planeta cai no horizonte).
func _star_status(me: PlanetState) -> String:
	var st := session.state.star
	if st.is_black_hole():
		var o := session.state.orbit_of_body(me.entity_id)
		var left := StarCollapseRules.rounds_left(session.state, o, me.radius_uw) if o != null else -1.0
		if st.is_consumed(me.entity_id):
			return "[color=#c9f][b]BURACO NEGRO[/b]: seu planeta foi engolido.[/color]"
		if left >= 0.0:
			return "[color=#c9f][b]BURACO NEGRO[/b]: o redemoinho puxa os planetas · o seu cai em ~%d rodada%s[/color]" % [ceili(left), "" if ceili(left) == 1 else "s"]
		return "[color=#c9f][b]BURACO NEGRO[/b]: o redemoinho puxa os planetas[/color]"
	if st.integrity < StarState.INTEGRITY_MAX:
		var pct := 100.0 * float(st.integrity) / float(StarState.INTEGRITY_MAX)
		return "[color=#fb6][b]ESTRELA[/b] bombardeada: integridade %d%% · a zero vira buraco negro[/color]" % int(ceil(pct))
	return ""


func _incursion_status() -> String:
	var s := session.state
	if s.incursions.is_empty():
		return ""
	var lines: Array[String] = []
	var main := s.incursion
	if not main.is_empty():
		lines.append(_rogue_line(main, true))
	var extra := 0
	for e in s.incursions:
		if e == main:
			continue
		# Errantes menores: só os que ainda vêm (e os recém-resolvidos nesta rodada).
		if not IncursionRules.entry_active(e) and int(e.get("end_round", -1)) < s.round_number:
			continue
		if extra >= 3:
			break
		var ln := _rogue_line(e, false)
		if not ln.is_empty():
			lines.append(ln)
			extra += 1
	return "\n".join(lines)


func _rogue_name(e: Dictionary) -> String:
	var s := session.state
	match String(e.get("kind", "main")):
		IncursionRules.KIND_FRAGMENT:
			return "Estilhaço"
		IncursionRules.KIND_ESCORT:
			return "Errante"
		IncursionRules.KIND_EVENT:
			return "Errante da fenda"
	var p := s.get_planet(StringName(e["planet"]))
	return Loc.def_name(session.catalog, p.definition_id) if p != null else "Intruso"


## Uma linha por corpo errante: situação, prazo, quanto falta desviar, melhor direção de
## empurrão (lateral × frenagem), propulsores e captura.
func _rogue_line(e: Dictionary, main: bool) -> String:
	var s := session.state
	var name := _rogue_name(e)
	var tp := s.get_planet(StringName(e.get("target", "")))
	var to := ""
	if not main and tp != null:
		to = " → " + s_owner_name(tp.entity_id)
	match String(e["status"]):
		IncursionRules.STATUS_REPELLED:
			return "[color=#7f9][b]%s repelido[/b]%s: passou longe e segue para fora do sistema.[/color]" % [name, to]
		IncursionRules.STATUS_DESTROYED:
			var n := (e.get("fragments", []) as Array).size()
			return "[color=#7f9][b]%s destruído[/b]%s[/color]" % [name, (" · %d estilhaços seguem a rota" % n) if n > 0 else ""]
		IncursionRules.STATUS_CRASHED:
			return "[color=#7f9][b]%s desviado[/b]: caiu longe do alvo.[/color]" % name
		IncursionRules.STATUS_IMPACT:
			return "[color=#f66][b]%s colidiu[/b]%s[/color]" % [name, to]
		IncursionRules.STATUS_TARGET_LOST:
			return "[color=#fd6][b]%s parou[/b]: o alvo caiu antes do choque.[/color]" % name
		IncursionRules.STATUS_CAPTURED:
			return "[color=#8ef][b]%s capturado[/b]: agora é lua do alvo.[/color]" % name
		IncursionRules.STATUS_LOST:
			return "[color=#889]%s saiu do sistema[/color]" % name
	var f := view.forecast_for(e)
	if f.is_empty():
		return ""
	var tail := ""
	var push: Dictionary = f.get("push", {})
	var p := s.get_planet(StringName(e["planet"]))
	var thr := 0
	for st in p.operational_structures():
		if st.definition_id == IncursionRules.THRUSTER_ID:
			thr += 1
	if bool(f["collision"]):
		var need := maxf(0.0, -float(f["clearance_uw"]))
		var when := maxi(1, int(f["rounds_left"]))
		if main and not push.is_empty():
			var ratio := float(push["ratio"])
			tail += (" · empurrão lateral rende %.1f× a frenagem" % ratio) if ratio >= 1.0 else (" · frear rende %.1f× o empurrão lateral" % (1.0 / maxf(ratio, 0.01)))
		if thr > 0:
			tail += " · %d propulsor%s (correção na rodada %d)" % [thr, "" if thr == 1 else "es", int(e.get("thrust_next_round", 0))]
		var cap := IncursionRules.capture_speed(e)
		if main and cap > 0.0:
			tail += " · captura abaixo de %.0f UW/s (agora %.0f)" % [cap, float(f["rel_speed_uw_s"])]
		if not main:
			return "[color=#f9a]%s%s · choque em %d rodada%s · falta desviar %.0f UW%s[/color]" % [name, to, when, "" if when == 1 else "s", need, tail]
		return "[color=#f77][b]FENDA: %s em rota de colisão[/b] · impacto em %d rodada%s · falta desviar %.0f UW%s[/color]" % [
			name, when, "" if when == 1 else "s", need, tail]
	if thr > 0:
		tail = " · %d propulsor%s ainda pode%s corrigir a rota" % [thr, "" if thr == 1 else "es", "" if thr == 1 else "m"]
	return "[color=#fd6][b]%s desviado[/b]%s · passa a %.0f UW do contato%s[/color]" % [name, to, float(f["clearance_uw"]), tail]


## Nome de quem governa um planeta (ou o nome do planeta, se for neutro).
func s_owner_name(planet_id: StringName) -> String:
	var owner := session.state.owner_participant_of_planet(planet_id)
	if owner != null:
		return _who(owner.entity_id)
	var p := session.state.get_planet(planet_id)
	return Loc.def_name(session.catalog, p.definition_id) if p != null else "?"
