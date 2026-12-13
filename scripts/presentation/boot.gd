extends Node
## Cena de boot: verifica o conteúdo e abre o menu.


func _ready() -> void:
	if not AppState.is_content_valid():
		var label := Label.new()
		label.text = "Erro de conteúdo. Veja o log.\n" + AppState.catalog_issues.describe()
		add_child(label)
		return
	AppState.go_to_menu.call_deferred()
