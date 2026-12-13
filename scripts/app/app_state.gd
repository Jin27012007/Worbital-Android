extends Node
## Autoload de ciclo de vida da aplicação: catálogo de conteúdo, navegação e sessão atual.
## A sessão é criada/destruída explicitamente; módulos de domínio não são autoloads.

const MANIFEST_PATH: String = "res://data/catalogs/content_manifest.tres"
const DEFAULT_SCENARIO: StringName = &"scenario.duel.two_planets"
const MENU_SCENE: String = "res://scenes/menus/main_menu.tscn"
const MATCH_SCENE: String = "res://scenes/match/match.tscn"

var catalog: ContentCatalog
var catalog_issues: ValidationResult
var session: MatchSession = null
var last_message: String = ""


func _ready() -> void:
	catalog = ContentCatalog.new()
	catalog_issues = catalog.load_manifest(MANIFEST_PATH)
	if not catalog_issues.is_valid():
		push_error("Conteúdo inválido:\n" + catalog_issues.describe())


func is_content_valid() -> bool:
	return catalog_issues != null and catalog_issues.is_valid()


func start_new_match(root_seed: int = -1) -> void:
	if root_seed < 0:
		root_seed = int(Time.get_unix_time_from_system()) % 1000000
	session = MatchSession.new_match(catalog, DEFAULT_SCENARIO, root_seed)
	get_tree().change_scene_to_file(MATCH_SCENE)


func continue_match() -> bool:
	var outcome := SaveService.load_session(catalog)
	if not outcome.ok():
		last_message = "Não foi possível carregar: " + ", ".join(outcome.issues.error_codes())
		return false
	session = outcome.session
	last_message = "Save principal inválido; backup carregado." if outcome.used_backup else ""
	get_tree().change_scene_to_file(MATCH_SCENE)
	return true


func save_current() -> ValidationResult:
	if session == null:
		var r := ValidationResult.new()
		r.add_error(&"ERR_NO_SESSION", "session")
		return r
	return SaveService.save(session)


func go_to_menu() -> void:
	get_tree().change_scene_to_file(MENU_SCENE)
