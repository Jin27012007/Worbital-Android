extends SceneTree
## Capturas da rodada de câmera lenta, pesquisa pausável, comércio, eventos de massa, minas,
## multijogador local e campanha com escolha.
## DISPLAY=:99 godot --path . --rendering-method gl_compatibility --resolution 1280x720 -s res://tests/tools/screenshot_turn11.gd -- <dir>

var _out := "res://docs/img"
var _frames := 0
var _controller: Node = null
var _stage := 0
var _t0 := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)


func _shot(name: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(_out.path_join(name + ".png"))
	print("captura: ", name)


func _app() -> Node:
	return root.get_node("AppState")


func _match_a() -> void:
	var app := _app()
	var cat: ContentCatalog = app.catalog
	var s := MatchSession.new_match(cat, &"scenario.duel.belt", 777,
		{0: &"faction.archetype.scientific", 1: &"faction.archetype.industrial"}, {"mode_id": "mode.duel.classic"})
	var st := s.state
	var me := st.planets[0]
	me.wallet.capacity = 999
	for k in EconomyRules.SLICE_RESOURCES:
		me.wallet.balances[k] = 220
	ScenarioBuilder.install_structure(st, cat, s.scenario, me, cat.structure(&"structure.weapon.kinetic_battery"), me.free_slot_index())
	ScenarioBuilder.install_structure(st, cat, s.scenario, me, cat.structure(&"structure.decoy_launcher"), me.free_slot_index())
	ScenarioBuilder.install_structure(st, cat, s.scenario, me, cat.structure(&"structure.reactive_armor"), me.free_slot_index())
	me.research.completed.append(&"technology.defense.tracking_1")
	me.research.active_technology_id = &"technology.defense.interception_1"
	me.research.progress = 12
	me.research.paused = true
	me.research.shelved["technology.industry.precision_metallurgy_1"] = 9
	# Anomalia gravitacional ativa e um cometa cruzando.
	for spec in [[&"event.orbital.gravity_anomaly", Vector2(520, -360), Vector2.ZERO], [&"event.orbital.comet", Vector2(-900, 520), Vector2(60, -25)]]:
		var ev := DynamicEventState.new()
		ev.entity_id = st.allocate_entity_id()
		ev.definition_id = spec[0]
		ev.announced_round = 1
		ev.start_round = 1
		ev.end_round = 3
		ev.mass_um = 70000.0 if spec[0] == &"event.orbital.gravity_anomaly" else 25000.0
		ev.position_uw = spec[1]
		ev.velocity_uw_s = spec[2]
		ev.start_tick = st.simulation_tick
		st.dynamic_events.append(ev)
	s.sync_event_masses()
	for b in st.minor_bodies:
		if b.kind == &"asteroid":
			b.mine_owner_id = st.participants[0].entity_id
			break
	# Proposta de comércio da IA esperando resposta.
	var d := st.diplomacy
	d.pending_kind = DiplomacyState.PROPOSAL_TRADE
	d.pending_from = st.participants[1].entity_id
	d.pending_to = st.participants[0].entity_id
	d.pending_terms = {"give_resource": "resource.metal", "give_amount": 40, "get_resource": "resource.crystal", "get_amount": 10}
	app.session = s
	app.campaign_session = false


func _match_hotseat() -> void:
	var app := _app()
	var s := MatchSession.new_match(app.catalog, &"scenario.duel.two_planets", 88,
		{0: &"faction.archetype.belligerent", 1: &"faction.archetype.energetic"}, {"humans": 2})
	app.session = s
	app.campaign_session = false


func _process(_delta: float) -> bool:
	_frames += 1
	match _stage:
		0:
			if _frames == 2:
				_match_a()
				change_scene_to_file("res://scenes/match/match.tscn")
				_stage = 1
		1:
			if current_scene != null and current_scene.name == "Match" and int(current_scene.get("mode")) == 0:
				_controller = current_scene
				_t0 = _frames
				_stage = 2
		2:
			var hud: Node = _controller.get("hud")
			match _frames - _t0:
				6:
					_shot("11_anomalia_cometa_mina_e_troca")
					(hud.get("proposal_panel") as Control).visible = false
					hud.call("show_tab", 2)
				12:
					_shot("12_pesquisa_pausada")
					hud.call("show_tab", 5)
				18:
					_shot("13_comercio")
					hud.call("show_tab", 0)
					_controller.get("session").state.diplomacy.pending_kind = &""
					_controller.call("_on_fire")
				60:
					_shot("14_camera_lenta")
				130:
					_shot("15_ia_planejando")
					_match_hotseat()
					change_scene_to_file("res://scenes/match/match.tscn")
					_stage = 3
		3:
			if current_scene != null and current_scene.name == "Match" and int(current_scene.get("mode")) == 0:
				_controller = current_scene
				_controller.call("_submit", GameCommand.PASS, {})
				_t0 = _frames
				_stage = 4
		4:
			if _frames - _t0 > 10 and int(_controller.get("mode")) == 0:
				_shot("16_hotseat_troca")
				var cs := CampaignState.create(_app().catalog.campaign(_app().DEFAULT_CAMPAIGN))
				for mid in ["mission.m01_first_contact", "mission.m02_iron_belt", "mission.m03_sentinel_moon"]:
					cs.completed[mid] = {"outcome": "victory", "reason": "core_destroyed", "round": 9, "secondary": 1, "archetype": "faction.archetype.belligerent"}
				_app().campaign = cs
				change_scene_to_file("res://scenes/menus/campaign_menu.tscn")
				_t0 = _frames
				_stage = 5
		5:
			if _frames - _t0 == 10:
				_shot("17_campanha_escolha")
				_app().pending_mission = null
				change_scene_to_file("res://scenes/menus/archetype_select.tscn")
			if _frames - _t0 == 20:
				_shot("18_setup_jogadores_modos")
				quit()
	return false
