class_name ValidationIssue
extends RefCounted
## Problema de validação com código estável. A lógica nunca depende do texto livre.

enum Severity { ERROR, WARNING }

var code: StringName
var severity: Severity
var path: String
var message_key: StringName
var context: String


func _init(p_code: StringName, p_path: String, p_context: String = "", p_severity: Severity = Severity.ERROR) -> void:
	code = p_code
	path = p_path
	context = p_context
	severity = p_severity
	message_key = StringName("validation." + String(p_code).to_lower())


func is_error() -> bool:
	return severity == Severity.ERROR


func describe() -> String:
	var sev := "ERROR" if is_error() else "WARNING"
	return "[%s] %s @ %s %s" % [sev, code, path, context]
