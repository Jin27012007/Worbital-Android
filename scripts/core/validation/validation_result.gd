class_name ValidationResult
extends RefCounted
## Resultado ordenado de validação. A ordem das issues é determinística
## porque os validadores percorrem coleções em ordem estável.

var issues: Array[ValidationIssue] = []


func is_valid() -> bool:
	for issue in issues:
		if issue.is_error():
			return false
	return true


func add_error(code: StringName, path: String, context: String = "") -> void:
	issues.append(ValidationIssue.new(code, path, context))


func add_warning(code: StringName, path: String, context: String = "") -> void:
	issues.append(ValidationIssue.new(code, path, context, ValidationIssue.Severity.WARNING))


func merge(other: ValidationResult) -> void:
	issues.append_array(other.issues)


func error_codes() -> Array[StringName]:
	var out: Array[StringName] = []
	for issue in issues:
		if issue.is_error():
			out.append(issue.code)
	return out


func describe() -> String:
	var lines: PackedStringArray = []
	for issue in issues:
		lines.append(issue.describe())
	return "\n".join(lines)


# --- Validadores numéricos comuns ---

func check_finite(value: float, path: String) -> bool:
	if is_nan(value) or is_inf(value):
		add_error(&"ERR_NOT_FINITE", path, str(value))
		return false
	return true


func check_positive(value: float, path: String) -> bool:
	if not check_finite(value, path):
		return false
	if value <= 0.0:
		add_error(&"ERR_OUT_OF_RANGE", path, "deve ser > 0, recebido %s" % value)
		return false
	return true


func check_non_negative(value: float, path: String) -> bool:
	if not check_finite(value, path):
		return false
	if value < 0.0:
		add_error(&"ERR_OUT_OF_RANGE", path, "deve ser >= 0, recebido %s" % value)
		return false
	return true


func check_range(value: float, min_v: float, max_v: float, path: String) -> bool:
	if not check_finite(value, path):
		return false
	if value < min_v or value > max_v:
		add_error(&"ERR_OUT_OF_RANGE", path, "fora de [%s, %s]: %s" % [min_v, max_v, value])
		return false
	return true


func check_vector(value: Vector2, path: String) -> bool:
	return check_finite(value.x, path + ".x") and check_finite(value.y, path + ".y")


func check_id(value: StringName, path: String) -> bool:
	if String(value).is_empty():
		add_error(&"ERR_MISSING_ID", path)
		return false
	return true
