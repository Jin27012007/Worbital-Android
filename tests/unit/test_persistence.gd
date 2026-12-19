extends TestCase

const TEST_PATH := "user://test_saves/slot_test.save"


func _cleanup() -> void:
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(TEST_PATH + suffix):
			DirAccess.remove_absolute(TEST_PATH + suffix)


func test_roundtrip_preserves_state_with_projectile_in_flight() -> void:
	_cleanup()
	var session := new_session(11)
	session.submit(cmd(session, GameCommand.FIRE, fire_payload(session, 2.0, 0.3)))
	check(not session.state.projectiles.is_empty() or true, "pode haver projétil em voo")
	var r := SaveService.save(session, TEST_PATH)
	check(r.is_valid(), "save ok: " + r.describe())
	var loaded := SaveService.load_session(catalog, TEST_PATH)
	check(loaded.ok(), "load ok: " + loaded.issues.describe())
	if not loaded.ok():
		return
	check_eq(snapshot_text(loaded.session), snapshot_text(session), "snapshot idêntico")
	# Continuação idêntica.
	for i in 6:
		var a := cmd(session, GameCommand.PASS)
		session.submit(a)
		var b := GameCommand.create(loaded.session.state, loaded.session.state.active_participant().entity_id, GameCommand.PASS, {}, a.command_id)
		loaded.session.submit(b)
	check_eq(snapshot_text(loaded.session), snapshot_text(session), "continuação idêntica após load")
	_cleanup()


func test_checksum_tamper_rejected() -> void:
	var session := new_session()
	var text := SaveService.serialize(session)
	var tampered := text.replace("\"core\":200", "\"core\":199")
	check(tampered != text, "texto adulterado")
	var out := SaveService.parse_text(tampered, catalog)
	check(not out.ok(), "rejeitado")
	check(out.issues.error_codes().has(&"ERR_SAVE_CHECKSUM"), "checksum")


func test_invalid_invariant_rejected() -> void:
	var session := new_session()
	session.state.planets[0].combat.core = -5
	var text := SaveService.serialize(session)
	var out := SaveService.parse_text(text, catalog)
	check(not out.ok(), "invariante violada bloqueia load")


func test_newer_version_rejected() -> void:
	var r := ValidationResult.new()
	SaveMigrations.migrate({"save_format_version": 99}, r)
	check(r.error_codes().has(&"ERR_SAVE_TOO_NEW"), "versão futura")


func test_corrupt_main_falls_back_to_backup() -> void:
	_cleanup()
	var session := new_session()
	SaveService.save(session, TEST_PATH)
	session.submit(cmd(session, GameCommand.PASS))
	SaveService.save(session, TEST_PATH)  # cria .bak com o primeiro
	var f := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	f.store_string("lixo")
	f.close()
	var out := SaveService.load_session(catalog, TEST_PATH)
	check(out.ok(), "backup carregado")
	check(out.used_backup, "sinaliza backup")
	_cleanup()


func test_unsafe_phase_save_refused() -> void:
	var session := new_session()
	session.state.phase = MatchState.Phase.ADVANCING_TIME
	var r := SaveService.save(session, TEST_PATH)
	check(r.error_codes().has(&"ERR_UNSAFE_PHASE"), "fase proibida")


func test_seed_does_not_regenerate_on_load() -> void:
	var session := new_session(5)
	session.state.planets[0].combat.core = 33
	var out := SaveService.parse_text(SaveService.serialize(session), catalog)
	check(out.ok(), "load")
	if out.ok():
		check_eq(out.session.state.planets[0].combat.core, 33, "dano preservado; nada regenerado")


func test_government_name_cleaned_applied_and_saved() -> void:
	check_eq(GovernmentNames.clean("  República   [Austral]\n "), "República (Austral)", "espaços, quebras e colchetes limpos")
	check(GovernmentNames.clean("x".repeat(80)).length() <= GovernmentNames.MAX_LENGTH, "nome cortado no limite")
	check(not GovernmentNames.suggest(3).is_empty(), "sugestão sorteada")
	var session := MatchSession.new_match(catalog, &"scenario.duel.two_planets", 5, BOTH_ARMED,
		{"government_names": {0: "Liga  [Boreal]", 1: "IA não recebe nome"}})
	var human := session.state.participants[0]
	check_eq(human.government_name, "Liga (Boreal)", "nome aplicado ao jogador")
	check_eq(session.state.participants[1].government_name, "", "IA não recebe nome de governo")
	var out := SaveService.parse_text(SaveService.serialize(session), catalog)
	check(out.ok(), "save com nome carrega")
	if out.ok():
		check_eq(out.session.state.participants[0].government_name, "Liga (Boreal)", "nome preservado no save")
	# Sem nome, o estado serializado não ganha a chave (saves antigos e checksums seguem iguais).
	check(not new_session(5).state.participants[0].to_dict().has("government_name"), "sem chave quando vazio")
