extends SceneTree
## Capturas da explosão planetária: o golpe final zera o núcleo do planeta inimigo e a vista toca a
## sequência inteira (inchaço e brilho, detonação, blocos voando). Usa o caminho real de add_flash.
## DISPLAY=:99 godot --path . --rendering-method gl_compatibility --resolution 1280x720 -s res://tests/tools/screenshot_blast.gd -- <dir>

var _out := "user://shots"
var _frames := 0
var _stage := 0
var _t0 := 0
var _view: Node = null
var _shots := 0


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
				_kill()
				_t0 = _frames
				_stage = 3
		3:
			var k := _frames - _t0
			if k % 4 == 0:
				root.get_viewport().get_texture().get_image().save_png(_out.path_join("blast_%02d.png" % _shots))
				print("captura: blast_%02d" % _shots)
				_shots += 1
				if _shots >= 36:
					return true
	return false


func _kill() -> void:
	var session: MatchSession = current_scene.get("session")
	var enemy := session.state.home_planet(session.state.participants[1].entity_id)
	var cv: Vector2 = (_view.get("_body_pos") as Dictionary)[enemy.entity_id]
	var c: Vector2 = (_view.get("_body_dom") as Dictionary)[enemy.entity_id]
	_view.set("_target", Vector3(cv.x * 0.01, 0, cv.y * 0.01))
	_view.set("_dist", float(_view.get("_home_dist")) * 0.3)
	_view.call("_update_camera")
	_view.set("aim_enabled", false)
	# Estado do golpe final: núcleo zerado e uma cratera nova ainda não mostrada.
	enemy.combat.core = 0
	enemy.combat.shield = 0
	enemy.craters.append({"angle": 0.8, "size": 3, "round": session.state.round_number})
	(_view.get("_crater_pending") as Dictionary)[enemy.entity_id] = 1
	(_view.get("playback_weapons") as Dictionary)[&"fx_kill"] = &"weapon.heavy_cannon"
	var hit := c + Vector2.from_angle(-PI * 0.25) * enemy.radius_uw
	_view.call("add_flash", hit, 60, "impact", enemy.entity_id, &"fx_kill")
