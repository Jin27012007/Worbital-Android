extends SceneTree
## Perfil de desempenho da partida: tempo de script por quadro, chamadas de desenho, objetos e
## primitivas, na mira (ocioso), durante a IA pensando e na animação do turno.
## DISPLAY=:99 godot --path . --rendering-method gl_compatibility --resolution 1280x720 -s res://tests/tools/profile_match.gd -- [participantes] [neutros]

var _frames := 0
var _stage := 0
var _t0 := 0
var _parts := 2
var _neutrals := 0
var _acc := {}
var _label := ""
var _last_usec := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_parts = int(args[0])
	if args.size() > 1:
		_neutrals = int(args[1])


func _begin(label: String) -> void:
	_label = label
	_acc = {"n": 0, "proc": 0.0, "proc_max": 0.0, "frame": 0.0, "draws": 0.0, "objs": 0.0, "prims": 0.0}


func _sample() -> void:
	var now := Time.get_ticks_usec()
	var frame_ms := float(now - _last_usec) / 1000.0
	_last_usec = now
	var p := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	_acc["n"] += 1
	_acc["proc"] += p
	_acc["proc_max"] = maxf(_acc["proc_max"], p)
	_acc["frame"] += frame_ms
	_acc["draws"] += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	_acc["objs"] += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	_acc["prims"] += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)


func _report() -> void:
	var n := maxf(1.0, float(_acc["n"]))
	print("PERF %-14s quadros=%d  script=%.2f ms (máx %.1f)  quadro=%.1f ms  draws=%.0f  objetos=%.0f  primitivas=%.0f" % [_label, _acc["n"],
		_acc["proc"] / n, _acc["proc_max"], _acc["frame"] / n, _acc["draws"] / n, _acc["objs"] / n, _acc["prims"] / n])


const EXPS := ["base", "sem minimapa", "sem céu", "sem glow", "tudo"]
var _exp_i := 0


func _apply_exp(i: int) -> void:
	var view: Node = current_scene.get("view")
	var mm: Node = current_scene.get("hud").get("minimap")
	var env: Environment = view.get("_env")
	var name: String = EXPS[i] if i >= 0 else "base"
	var all := name == "tudo"
	(mm as CanvasItem).visible = not (name == "sem minimapa" or all)
	(view.get("_sky_rect") as CanvasItem).visible = not (name == "sem céu" or all)
	env.glow_enabled = not (name == "sem glow" or all)

	var pn: Dictionary = view.get("_planet_nodes")
	for id in pn:
		(pn[id]["root"] as Node3D).visible = not (name == "sem planetas")


## Liga e desliga o _process de cada nó grande e mede o custo de script de cada um.
func _isolate() -> void:
	var nodes := {}
	_collect(current_scene, nodes)
	for path in nodes:
		var n: Node = nodes[path]
		n.set_process(false)
	var base := _measure_frames(0)
	print("PERF sem _process de nenhum nó: %.2f ms" % base)
	for path in nodes:
		var n: Node = nodes[path]
		var t0 := Time.get_ticks_usec()
		for i in 3:
			n._process(1.0 / 60.0)
		print("PERF   %-50s %.2f ms" % [path, float(Time.get_ticks_usec() - t0) / 3000.0])
	for path in nodes:
		(nodes[path] as Node).set_process(true)


func _count_types(n: Node, out: Dictionary) -> void:
	if n is VisualInstance3D and (n as Node3D).is_visible_in_tree():
		var k := n.get_class()
		if n is Light3D:
			k += " sombra=%s" % (n as Light3D).shadow_enabled
		out[k] = int(out.get(k, 0)) + 1
	for c in n.get_children():
		_count_types(c, out)


func _dump_meshes() -> void:
	var types := {}
	_count_types(current_scene, types)
	print("PERF tipos visíveis: %s" % str(types))
	var rows := []
	_mesh_rows(current_scene, rows)
	rows.sort_custom(func(a, b): return a[1] > b[1])
	var total := 0
	for r in rows:
		total += int(r[1])
	print("PERF malhas visíveis: %d, triângulos ~%d" % [rows.size(), total])
	for i in mini(14, rows.size()):
		print("PERF   tri=%6d  %s" % [rows[i][1], rows[i][0]])


func _mesh_rows(n: Node, rows: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).is_visible_in_tree() and (n as MeshInstance3D).mesh != null:
		var m: Mesh = (n as MeshInstance3D).mesh
		var tri := 0
		for si in m.get_surface_count():
			var arr := m.surface_get_arrays(si)
			var idx = arr[Mesh.ARRAY_INDEX]
			tri += int(idx.size() if idx != null and idx.size() > 0 else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
		rows.append([str(n.get_parent().name) + "/" + str(n.name) + " " + m.get_class(), tri])
	elif n is MultiMeshInstance3D and n.is_visible_in_tree():
		var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
		if mm != null and mm.mesh != null:
			var a := mm.mesh.surface_get_arrays(0)
			var idx = a[Mesh.ARRAY_INDEX]
			var t: int = (idx.size() if idx != null and idx.size() > 0 else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
			rows.append(["MultiMesh x%d %s" % [mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count, mm.mesh.get_class()], t * (mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count)])
	for c in n.get_children():
		_mesh_rows(c, rows)


func _measure_frames(_n: int) -> float:
	return Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0


func _collect(n: Node, out: Dictionary) -> void:
	if n.has_method("_process") and n.is_processing():
		out[str(current_scene.get_path_to(n))] = n
	for c in n.get_children():
		_collect(c, out)


func _process(_delta: float) -> bool:
	_frames += 1
	match _stage:
		0:
			if _frames == 2:
				var app := root.get_node("AppState")
				var s := MatchSession.new_match(app.catalog, &"scenario.arena.procedural", 777,
					{0: &"faction.archetype.belligerent"}, {"participants": _parts, "neutral_planets": _neutrals, "arena_seed": 777})
				for p in s.state.participants:
					if p.entity_id != s.state.participants[0].entity_id:
						p.ai_profile_id = &"ai.profile.standard"
				app.session = s
				app.campaign_session = false
				change_scene_to_file("res://scenes/match/match.tscn")
				_stage = 1
		1:
			if current_scene != null and current_scene.name == "Match" and int(current_scene.get("mode")) == 0:
				_t0 = _frames
				_stage = 2
				_last_usec = Time.get_ticks_usec()
				_begin("ocioso")
		2:
			if _frames - _t0 > 5:
				_sample()
			if _frames - _t0 == 45:
				_report()
				var tt := Time.get_ticks_usec()
				for i in 10:
					current_scene.call("_refresh_hud")
				print("PERF _refresh_hud = %.2f ms" % ((Time.get_ticks_usec() - tt) / 10000.0))
				tt = Time.get_ticks_usec()
				for i in 10:
					current_scene.call("_refresh_preview")
				print("PERF _refresh_preview (com hud) = %.2f ms" % ((Time.get_ticks_usec() - tt) / 10000.0))
				_dump_meshes()
				_isolate()
				_exp_i = 0
				_t0 = _frames
				_stage = 10
		10:
			# Experimentos: cada um liga uma economia por 16 quadros e mede o tempo do quadro.
			var k := _frames - _t0
			if k == 1:
				_apply_exp(_exp_i)
				_begin("exp:" + EXPS[_exp_i])
				_last_usec = Time.get_ticks_usec()
			elif k > 3:
				_sample()
			if k == 19:
				_report()
				_exp_i += 1
				_t0 = _frames
				if _exp_i >= EXPS.size():
					_apply_exp(-1)
					current_scene.call("_set_aiming", true)
					_begin("mirando")
					_stage = 3
		3:
			_sample()
			if _frames - _t0 == 40:
				_report()
				current_scene.call("_set_aiming", false)
				# Passa o turno: a IA pensa e depois vem a animação.
				current_scene.call("_submit", GameCommand.PASS, {})
				_begin("turno IA/anim")
				_t0 = _frames
				_stage = 4
		4:
			_sample()
			if _frames - _t0 == 160:
				_report()
				return true
	return false
