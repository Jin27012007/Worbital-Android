extends SceneTree
## Capturas de fragata em cerco, interceptador em patrulha, lente gravitacional, poço de
## singularidade e alianças (3 participantes).
## DISPLAY=:99 godot --path . --rendering-method gl_compatibility --resolution 1280x720 -s res://tests/tools/screenshot_turn12.gd -- <dir>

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


func _setup() -> void:
	var app := _app()
	var cat: ContentCatalog = app.catalog
	var s := MatchSession.new_match(cat, &"scenario.arena.procedural", 912,
		{0: &"faction.archetype.belligerent", 1: &"faction.archetype.energetic", 2: &"faction.archetype.industrial"},
		{"participants": 3, "arena_seed": 912})
	var st := s.state
	var me := st.home_planet(st.participants[0].entity_id)
	var foe := st.home_planet(st.participants[2].entity_id)
	for p in [me, foe]:
		p.wallet.capacity = 999
		for k in EconomyRules.SLICE_RESOURCES:
			p.wallet.balances[k] = 220
	for t in [&"technology.defense.interceptor_wing_1", &"technology.defense.gravity_lens_1", &"technology.energy.singularity_1"]:
		me.research.completed.append(t)
	foe.research.completed.append(&"technology.industry.frigate_hull_1")
	ScenarioBuilder.install_structure(st, cat, s.scenario, me, cat.structure(&"structure.orbital_dock"), me.free_slot_index())
	ScenarioBuilder.install_structure(st, cat, s.scenario, me, cat.structure(&"structure.gravity_lens"), me.free_slot_index())
	ScenarioBuilder.install_structure(st, cat, s.scenario, me, cat.structure(&"structure.weapon.singularity_projector"), me.free_slot_index())
	ScenarioBuilder.install_structure(st, cat, s.scenario, foe, cat.structure(&"structure.orbital_dock"), foe.free_slot_index())
	# Fragata inimiga em cerco e interceptador próprio em patrulha.
	var frigate := s._make_ship(foe, cat.ship(&"ship.frigate"), me.entity_id, st.participants[2].entity_id)
	frigate.stationed_until_round = st.round_number + 2
	frigate.hull = 3
	st.ships.append(frigate)
	var guard := s._make_ship(me, cat.ship(&"ship.interceptor"), me.entity_id, st.participants[0].entity_id)
	guard.stationed_until_round = st.round_number + 3
	st.ships.append(guard)
	# Aliança com o segundo participante e um poço gravitacional aberto entre os planetas.
	st.diplomacy.add_alliance(st.participants[0].entity_id, st.participants[1].entity_id)
	var mid := (st.planet_position(me.entity_id, st.simulation_tick) + st.planet_position(foe.entity_id, st.simulation_tick)) * 0.5
	st.gravity_wells.append({"position": CanonicalJson.vec_to_array(mid), "mass_um": 45000.0, "owner": String(st.participants[0].entity_id),
		"start_round": st.round_number, "end_round": st.round_number + 1})
	s.sync_event_masses()
	app.session = s
	app.campaign_session = false


func _process(_delta: float) -> bool:
	_frames += 1
	match _stage:
		0:
			if _frames == 2:
				_setup()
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
				4:
					hud.call("show_tab", 4)
				10:
					_shot("19_cerco_patrulha_lente_poco")
					hud.call("show_tab", 5)
				12:
					var lbl: Control = hud.get("diplomacy_label")
					var sc: Node = lbl.get_parent()
					while sc != null and not (sc is ScrollContainer):
						sc = sc.get_parent()
					if sc != null:
						(sc as ScrollContainer).scroll_vertical = int(lbl.position.y) - 20
				16:
					_shot("20_aliancas")
					var st: MatchState = _controller.get("session").state
					st.diplomacy.remove_alliance(st.participants[0].entity_id, st.participants[1].entity_id)
					st.diplomacy.pending_kind = DiplomacyState.PROPOSAL_ALLIANCE
					st.diplomacy.pending_from = st.participants[1].entity_id
					st.diplomacy.pending_to = st.participants[0].entity_id
					_controller.call("_refresh_hud")
				24:
					_shot("21_proposta_alianca")
					quit()
	return false
