extends SceneTree
## Ferramenta de verificação visual: menus (principal, campanha, briefing, escaramuça) e uma partida
## no Cinturão (modo controle) com posto, nave em trânsito, crateras e estrutura danificada.
## Uso: godot --path . --rendering-method gl_compatibility -s res://tests/tools/screenshot_match.gd -- <dir>

var _frames: int = 0
var _out: String = "user://shots"
var _controller: Node = null
var _t0: int = -1


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)


func _shot(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(_out.path_join(name + ".png"))
	print("captura: ", name)


func _app() -> Node:
	return root.get_node("AppState")


func _setup_match() -> void:
	var app := _app()
	var cat: ContentCatalog = app.catalog
	var s := MatchSession.new_match(cat, &"scenario.duel.belt", 4242,
		{0: &"faction.archetype.belligerent", 1: &"faction.archetype.fortified"}, {"mode_id": "mode.duel.control"})
	var st := s.state
	var me := st.planets[0]
	var enemy := st.planets[1]
	me.wallet.balances[EconomyRules.METAL] = 200
	ScenarioBuilder.install_structure(st, cat, s.scenario, me, cat.structure(&"structure.orbital_dock"), me.free_slot_index())
	ScenarioBuilder.install_structure(st, cat, s.scenario, me, cat.structure(&"structure.basic_mine"), me.free_slot_index())
	me.structures[0].integrity = me.structures[0].integrity_max / 3
	for a in [0.3, 1.4, 2.6, 4.0]:
		enemy.craters.append({"angle": a, "size": 3, "round": 1})
	var planetoid: MinorBodyState = null
	for b in st.minor_bodies:
		if b.kind == &"planetoid":
			planetoid = b
	var r := s.submit(GameCommand.create(st, st.active_participant().entity_id, GameCommand.LAUNCH_SHIP,
		{"planet_id": String(me.entity_id), "ship_definition_id": "ship.extractor", "target_body_id": String(planetoid.entity_id)}, &"shot_launch"))
	print("lançamento: ", r.accepted, " ", r.error_code)
	for b in st.minor_bodies:
		if b.kind == &"asteroid":
			b.owner_participant_id = st.participants[1].entity_id
			b.outpost_integrity = 15
			break
	app.session = s
	app.campaign_session = false


func _process(_delta: float) -> bool:
	_frames += 1
	match _frames:
		2:
			change_scene_to_file("res://scenes/menus/main_menu.tscn")
		10:
			_shot("00_menu")
			_app().campaign = CampaignState.create(_app().catalog.campaign(_app().DEFAULT_CAMPAIGN))
			change_scene_to_file("res://scenes/menus/campaign_menu.tscn")
		20:
			_shot("01_campanha")
			_app().pending_mission = _app().catalog.mission(&"mission.m02_iron_belt")
			change_scene_to_file("res://scenes/menus/archetype_select.tscn")
		30:
			_shot("02_briefing")
			_app().pending_mission = null
			change_scene_to_file("res://scenes/menus/archetype_select.tscn")
		40:
			_shot("03_escaramuca")
			_setup_match()
			change_scene_to_file("res://scenes/match/match.tscn")
	if _frames <= 40:
		return false
	if _controller == null or not is_instance_valid(_controller) or _controller.name != "Match":
		_controller = current_scene
		return false
	# Espera a IA e o playback terminarem (modo INPUT = 0).
	if _t0 < 0:
		if int(_controller.get("mode")) == 0:
			_t0 = _frames
		return false
	var hud: Node = _controller.get("hud")
	match _frames - _t0:
		5:
			_shot("04_partida_cinturao")
			hud.call("show_tab", 4)
		12:
			_shot("05_aba_frota")
			hud.call("show_tab", 5)
		19:
			_shot("06_aba_placar")
			hud.call("show_tab", 3)
		26:
			_shot("07_aba_planeta")
			hud.call("show_tab", 0)
			var v: Node = _controller.get("view")
			v.set("_dist", float(v.get("_dist")) * 0.5)
			v.set("_target", Vector3(2.5, 0.0, 1.5))
			v.call("_update_camera")
		33:
			_shot("08_camera_aproximada")
			_controller.call("_on_fire")
		80:
			_shot("09_disparo_em_voo")
			var st: MatchState = _controller.get("session").state
			var r := MatchResult.new()
			r.outcome = MatchResult.OUTCOME_VICTORY
			r.reason = MatchResult.REASON_CONTROL
			r.winner_participant_id = st.participants[0].entity_id
			r.finished_round = st.round_number
			st.result = r
			st.phase = MatchState.Phase.MATCH_FINISHED
			_controller.call("_skip_playback")
			_controller.call("_enter_next_mode")
		90:
			_shot("10_resultado")
			quit()
	return false
