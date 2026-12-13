class_name SaveService
extends RefCounted
## Save local versionado: cabeçalho + payload JSON canônico com SHA-256.
## Gravação segura: temporário -> revalidação -> backup do anterior -> substituição.

const MAGIC: String = "ASTRAL_FRONT_SAVE"
const DEFAULT_SLOT_PATH: String = "user://saves/slot_1.save"


class LoadOutcome:
	var session: MatchSession = null
	var issues: ValidationResult = ValidationResult.new()
	var used_backup: bool = false

	func ok() -> bool:
		return session != null and issues.is_valid()


static func serialize(session: MatchSession) -> String:
	var payload := CanonicalJson.stringify(CanonicalJson.encode_floats(SnapshotCodec.encode(session.state, session.catalog)))
	var header := CanonicalJson.stringify({"magic": MAGIC, "save_format_version": SnapshotCodec.SAVE_FORMAT_VERSION,
		"payload_sha256": CanonicalJson.sha256_text(payload)})
	return header + "\n" + payload


static func save(session: MatchSession, path: String = DEFAULT_SLOT_PATH) -> ValidationResult:
	var r := ValidationResult.new()
	if not session.is_safe_save_point():
		r.add_error(&"ERR_UNSAFE_PHASE", "phase")
		return r
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var text := serialize(session)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		r.add_error(&"ERR_SAVE_WRITE", tmp, str(FileAccess.get_open_error()))
		return r
	f.store_string(text)
	f.close()
	# Reabrir e validar o temporário antes de tocar no save existente.
	var check := parse_text(FileAccess.get_file_as_string(tmp), session.catalog)
	if not check.ok():
		r.merge(check.issues)
		r.add_error(&"ERR_SAVE_VERIFY", tmp)
		DirAccess.remove_absolute(tmp)
		return r
	if FileAccess.file_exists(path):
		var bak := path + ".bak"
		if DirAccess.copy_absolute(path, bak) != OK:
			r.add_error(&"ERR_SAVE_BACKUP", bak)
			DirAccess.remove_absolute(tmp)
			return r
	if DirAccess.rename_absolute(tmp, path) != OK:
		# Algumas plataformas não substituem no rename; o backup já existe.
		DirAccess.remove_absolute(path)
		if DirAccess.rename_absolute(tmp, path) != OK:
			r.add_error(&"ERR_SAVE_REPLACE", path)
	return r


static func has_save(path: String = DEFAULT_SLOT_PATH) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")


static func load_session(catalog: ContentCatalog, path: String = DEFAULT_SLOT_PATH) -> LoadOutcome:
	var out := LoadOutcome.new()
	if FileAccess.file_exists(path):
		out = parse_text(FileAccess.get_file_as_string(path), catalog)
		if out.ok():
			return out
	var bak := path + ".bak"
	if FileAccess.file_exists(bak):
		var backup := parse_text(FileAccess.get_file_as_string(bak), catalog)
		if backup.ok():
			backup.used_backup = true
			return backup
	if out.issues.is_valid():
		out.issues.add_error(&"ERR_SAVE_NOT_FOUND", path)
	return out


static func parse_text(text: String, catalog: ContentCatalog) -> LoadOutcome:
	var out := LoadOutcome.new()
	var nl := text.find("\n")
	if nl < 0:
		out.issues.add_error(&"ERR_SAVE_CORRUPT", "header")
		return out
	var header: Variant = JSON.parse_string(text.substr(0, nl))
	var payload_text := text.substr(nl + 1)
	if typeof(header) != TYPE_DICTIONARY or header.get("magic") != MAGIC:
		out.issues.add_error(&"ERR_SAVE_CORRUPT", "header.magic")
		return out
	if CanonicalJson.sha256_text(payload_text) != String(header.get("payload_sha256", "")):
		out.issues.add_error(&"ERR_SAVE_CHECKSUM", "header.payload_sha256")
		return out
	var data: Variant = JSON.parse_string(payload_text)
	if typeof(data) != TYPE_DICTIONARY:
		out.issues.add_error(&"ERR_SAVE_CORRUPT", "payload")
		return out
	data = CanonicalJson.decode_floats(data)
	var migrated := SaveMigrations.migrate(data, out.issues)
	if not out.issues.is_valid():
		return out
	if String(migrated.get("content_manifest_id", "")) != String(catalog.manifest_id):
		out.issues.add_error(&"ERR_CONTENT_MISMATCH", "content_manifest_id")
	if String(migrated.get("content_manifest_hash", "")) != catalog.content_hash:
		out.issues.add_warning(&"WARN_CONTENT_HASH_CHANGED", "content_manifest_hash")
	if int(migrated.get("simulation_version", -1)) != SimConstants.SIMULATION_VERSION:
		out.issues.add_error(&"ERR_SIMULATION_VERSION", "simulation_version")
	if not out.issues.is_valid():
		return out
	var state := SnapshotCodec.decode(migrated, out.issues)
	if state == null:
		return out
	out.issues.merge(MatchStateValidator.validate(state, catalog))
	if out.issues.is_valid():
		out.session = MatchSession.new(state, catalog)
	return out
