class_name SaveMigrations
extends RefCounted
## Migrações sequenciais e explícitas (uma versão por vez). Nunca alteram o arquivo original.


static func migrate(data: Dictionary, result: ValidationResult) -> Dictionary:
	var version := int(data.get("save_format_version", -1))
	if version < 1:
		result.add_error(&"ERR_SAVE_VERSION", "save_format_version", str(version))
		return data
	if version > SnapshotCodec.SAVE_FORMAT_VERSION:
		result.add_error(&"ERR_SAVE_TOO_NEW", "save_format_version", str(version))
		return data
	var current := data.duplicate(true)
	while version < SnapshotCodec.SAVE_FORMAT_VERSION:
		# Ponto de extensão: adicionar _migrate_vN_to_vN1 aqui quando o formato mudar.
		result.add_error(&"ERR_MIGRATION_MISSING", "save_format_version", str(version))
		return data
	return current
