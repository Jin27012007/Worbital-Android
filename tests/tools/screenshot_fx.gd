extends SceneTree
## Capturas dos efeitos cartoon: projéteis (bala e míssil com rastro) e explosões congeladas em
## várias fases, perto do planeta do jogador.
## DISPLAY=:99 godot --path . --rendering-method gl_compatibility --resolution 1280x720 -s res://tests/tools/screenshot_fx.gd -- <dir>

var _out := "res://docs/img"
var _frames := 0
var _stage := 0
var _t0 := 0
var _view: Node = null


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)


func _process(_delta: float) -> bool:
	_frames += 1
	match _stage:
		0:
			if _frames == 2:
				var app := root.get_node("AppState")
				var s := MatchSession.new_match(app.catalog, &"scenario.arena.procedural", 915,
					{0: &"faction.archetype.belligerent", 1: &"faction.archetype.energetic"}, {"participants": 2, "arena_seed": 915})
				app.session = s
				app.campaign_session = false
				change_scene_to_file("res://scenes/match/match.tscn")
				_stage = 1
		1:
			if current_scene != null and current_scene.name == "Match" and int(current_scene.get("mode")) == 0:
				_view = current_scene.get("view")
				_t0 = _frames
				_stage = 2
		2:
			if _frames - _t0 == 20:
				_stage_fx()
				_t0 = _frames
				_stage = 3
		3:
			if _frames - _t0 == 3:
				var img := root.get_viewport().get_texture().get_image()
				img.save_png(_out.path_join("fx.png"))
				print("captura: fx")
				return true
	return false


func _stage_fx() -> void:
	var session: MatchSession = current_scene.get("session")
	var me := session.state.home_planet(session.state.participants[0].entity_id)
	var bp: Dictionary = _view.get("_body_pos")
	var c: Vector2 = bp[me.entity_id]
	_view.set("_target", Vector3(c.x * 0.01, 0, c.y * 0.01))
	_view.set("_dist", float(_view.get("_home_dist")) * 0.55)
	_view.call("_update_camera")
	_view.set("aim_enabled", false)
	# Projéteis com rastro: bala (canhão), míssil e plasma.
	var pp: Dictionary = _view.get("_proj_pos")
	var tr: Dictionary = _view.get("_trails")
	var pw: Dictionary = _view.get("playback_weapons")
	var specs := [[&"p1", &"weapon.kinetic_cannon", Vector2(260, -160), Vector2(-1, 0.35)],
		[&"p2", &"weapon.guided_missile", Vector2(240, 40), Vector2(-1, -0.2)],
		[&"p3", &"weapon.plasma_cannon", Vector2(330, 200), Vector2(-0.7, -1)]]
	for sp in specs:
		var head: Vector2 = c + sp[2]
		var dir: Vector2 = (sp[3] as Vector2).normalized()
		var t := PackedVector2Array()
		for i in 30:
			t.append(head - dir * float(29 - i) * 9.0 + Vector2(0, 0.06 * float(29 - i) * float(29 - i)))
		pp[sp[0]] = head
		tr[sp[0]] = t
		pw[sp[0]] = sp[1]
	# Explosões em fases diferentes (idade em segundos).
	var ages := [0.06, 0.2, 0.45, 0.8, 1.1]
	for i in ages.size():
		_view.call("add_flash", c + Vector2(-380 + 165 * i, -175), 30 + 10 * i)
		var fl: Array = _view.get("_flashes")
		fl[-1]["age"] = ages[i]
		fl[-1]["frozen"] = true
	_view.call("add_flash", c + Vector2(-330, 170), 0, "intercept")
	(_view.get("_flashes") as Array)[-1]["age"] = 0.25
	(_view.get("_flashes") as Array)[-1]["frozen"] = true
