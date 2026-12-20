extends SceneTree
## Mede o custo por quadro de uma partida: parada (vez do jogador) e durante a animação do
## turno da IA. Imprime média e pior quadro (CPU), chamadas de desenho e objetos.
## DISPLAY=:99 godot --path . --rendering-method gl_compatibility --resolution 1280x720 -s res://tests/tools/perf_probe.gd [-- participantes]

var _frames := 0
var _ctrl: Node = null
var _phase := ""
var _samples: Array[float] = []
var _draws: Array[float] = []
var _proc: Array[float] = []
var _last_us := 0
var _n_part := 3
var _phase_frames := 0


var _opts: PackedStringArray = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.is_valid_int():
			_n_part = int(a)
		else:
			_opts.append(a)


## Liga/desliga partes da cena para medir o custo de cada uma.
func _apply_opts() -> void:
	var view: Node = _ctrl.get("view")
	var hud: Node = _ctrl.get("hud")
	for o in _opts:
		if o == "noglow":
			(view.get("_env") as Environment).glow_enabled = false
		elif o == "nocorona":
			(view.get("_star_glow") as Node3D).visible = false
		elif o == "nostar":
			(view.get("_star_node") as Node3D).visible = false
		elif o == "nominimap":
			(hud.get("minimap") as Node).process_mode = Node.PROCESS_MODE_DISABLED
		elif o == "nosky":
			(view.get("_sky_rect") as CanvasItem).visible = false
		elif o == "nomsaa":
			root.msaa_3d = Viewport.MSAA_DISABLED
		elif o == "msaa2":
			root.msaa_3d = Viewport.MSAA_2X
		elif o.begins_with("lvl="):
			var g: Node = root.get_node("Graphics")
			g.set("level", int(o.substr(4)))
			g.call("apply")
			g.emit_signal("changed")
		elif o == "nohud":
			(hud.get_parent() as CanvasLayer).visible = false
		elif o.begins_with("scale="):
			root.scaling_3d_scale = float(o.substr(6))
	print("opções: ", _opts)


func _process(_delta: float) -> bool:
	_frames += 1
	var now := Time.get_ticks_usec()
	var dt := float(now - _last_us) / 1000.0
	_last_us = now
	if _frames == 2:
		var app := root.get_node("AppState")
		var arch := {}
		for i in _n_part:
			arch[i] = [&"faction.archetype.belligerent", &"faction.archetype.energetic", &"faction.archetype.industrial"][i % 3]
		var s := MatchSession.new_match(app.catalog, &"scenario.arena.procedural", 915, arch,
			{"participants": _n_part, "arena_seed": 915})
		app.session = s
		app.campaign_session = false
		change_scene_to_file("res://scenes/match/match.tscn")
		return false
	if _ctrl == null:
		if current_scene != null and current_scene.name == "Match" and int(current_scene.get("mode")) == 0:
			_ctrl = current_scene
			_apply_opts()
			_begin("parado")
		return false
	_phase_frames += 1
	if _phase_frames > 20:  # descarta o aquecimento
		_samples.append(dt)
		_draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		_proc.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	if _phase == "parado" and _phase_frames >= 260:
		_report()
		for o in _opts:
			if o.begins_with("shot="):
				root.get_viewport().get_texture().get_image().save_png(o.substr(5))
		var hud: Node = _ctrl.get("hud")
		hud.emit_signal("pass_requested")
		_begin("turno_ia")
	elif _phase == "turno_ia" and (_phase_frames >= 900 or (int(_ctrl.get("mode")) == 0 and _phase_frames > 120)):
		_report()
		print("objetos: %d nós, %d recursos" % [Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)])
		quit()
	return false


func _begin(p: String) -> void:
	_phase = p
	_phase_frames = 0
	_samples.clear()
	_draws.clear()
	_proc.clear()


func _report() -> void:
	if _samples.is_empty():
		print("%s: sem amostras" % _phase)
		return
	var sorted := _samples.duplicate()
	sorted.sort()
	var avg := 0.0
	for v in _samples:
		avg += v
	avg /= float(_samples.size())
	var dc := 0.0
	for v in _draws:
		dc += v
	dc /= float(_draws.size())
	var pr := 0.0
	for v in _proc:
		pr += v
	pr /= float(_proc.size())
	print("%s: %d quadros · média %.1f ms · p95 %.1f ms · pior %.1f ms · %.0f draw calls · scripts %.1f ms" % [_phase, _samples.size(), avg,
		sorted[int(sorted.size() * 0.95)], sorted[-1], dc, pr])
