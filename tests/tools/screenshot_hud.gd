extends SceneTree
## Capturas do HUD da partida: as seis abas do painel, a proposta diplomática recebida, o turno de
## ataque (botões de animação) e o resultado. Para conferir posição e layout das janelas.
## DISPLAY=:99 godot --path . --rendering-method gl_compatibility --resolution 1280x720 -s res://tests/tools/screenshot_hud.gd -- <dir>

var _out := "res://docs/img"
var _frames := 0
var _controller: Node = null
var _t0 := -1
const STEPS := ["inicial", "setor_livre", "setor_arma", "pesquisa", "frota", "placar", "planeta", "menu", "proposta", "animacao", "resultado"]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)


func _shot(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("captura: ", name)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 2:
		var app := root.get_node("AppState")
		var s := MatchSession.new_match(app.catalog, &"scenario.arena.procedural", 915,
			{0: &"faction.archetype.belligerent", 1: &"faction.archetype.energetic", 2: &"faction.archetype.industrial"},
			{"participants": 3, "arena_seed": 915})
		app.session = s
		app.campaign_session = false
		change_scene_to_file("res://scenes/match/match.tscn")
		return false
	if _t0 < 0:
		if current_scene != null and current_scene.name == "Match" and int(current_scene.get("mode")) == 0:
			_controller = current_scene
			_t0 = _frames
		return false
	var hud: Node = _controller.get("hud")
	var k := _frames - _t0
	var step := k / 6
	var phase := k % 6
	if phase == 1:
		_prepare(hud, step)
	elif phase == 5:
		_capture(hud, step)
	return false


func _free_slot(ctrl: Node) -> int:
	var s: MatchSession = ctrl.get("session")
	var me := s.state.home_planet(ctrl.get("_human_id"))
	return me.free_slot_index()


func _prepare(hud: Node, step: int) -> void:
	var mm: Control = hud.get("minimap")
	match STEPS[step]:
		"setor_livre":
			mm.emit_signal("sector_selected", _free_slot(_controller))
			var cards: Dictionary = hud.get("build_buttons")
			hud.call("open_sheet", cards.values()[0])
		"setor_arma":
			mm.emit_signal("sector_selected", 0)
			if not bool(hud.get("context_open")):
				hud.call("open_context")
		"pesquisa":
			hud.call("close_context")
			hud.call("show_overlay", "research")
			var rc: Dictionary = hud.get("research_buttons")
			hud.call("open_sheet", rc.values()[1])
		"frota":
			hud.call("show_overlay", "fleet")
		"placar":
			hud.call("show_overlay", "score")
		"planeta":
			hud.call("show_overlay", "planet")
		"menu":
			hud.call("show_overlay", "menu")
		"proposta":
			hud.call("close_overlay")
			(hud.get("proposal_label") as Label).text = "Umbra propõe uma aliança: vocês param de se atacar e, se só restarem aliados, vencem juntos. Responder não gasta seu turno."
			(hud.get("proposal_panel") as Control).visible = true
		"animacao":
			(hud.get("proposal_panel") as Control).visible = false
			(hud.get("skip_btn") as Control).visible = true
			(hud.get("speed_btn") as Control).visible = true
			(hud.get("thinking_label") as Label).text = "Umbra está mirando…"
			(hud.get("thinking_label") as Control).visible = true
		"resultado":
			(hud.get("skip_btn") as Control).visible = false
			(hud.get("speed_btn") as Control).visible = false
			(hud.get("thinking_label") as Control).visible = false
			(hud.get("result_label") as Label).text = "Vitória!"
			(hud.get("result_detail") as RichTextLabel).text = "Núcleo inimigo destruído na rodada 14.\n[b]Placar[/b]\nTerra Nova 340 · Umbra 210 · Thalassa 120\nDisparos: 12 · acertos: 7\nEstruturas perdidas: 2"
			(hud.get("result_panel") as Control).visible = true


func _capture(_hud: Node, step: int) -> void:
	_shot("h_" + STEPS[step])
	if step == STEPS.size() - 1:
		quit()
