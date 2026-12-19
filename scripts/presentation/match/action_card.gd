class_name ActionCard
extends Button
## Cartão de uma ação do painel (construir, pesquisar, lançar nave). Tocar abre a ficha com
## descrição, custo e motivo de bloqueio; a ação só acontece no botão de confirmar da ficha.
## O cartão nunca fica `disabled`, para que um item bloqueado ainda mostre por que está bloqueado.

## Nome do item e resumo de uma linha (custo ou estado).
var title: String = ""
var summary: String = ""
## Texto longo da ficha (descrição, obra, ETA…).
var detail: String = ""
## Motivo do bloqueio (vazio = pode confirmar).
var reason: String = ""
## Verbo do botão de confirmar da ficha.
var verb: String = "Confirmar"
## Item concluído ou já em andamento: não é ação, só informação.
var done: bool = false
var accent := Color(0.45, 0.8, 1.0)

## Chamado depois de mudar o conteúdo (a ficha aberta se atualiza).
signal changed


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(0, 78)
	add_theme_font_size_override("font_size", 14)
	clip_text = false


func enabled() -> bool:
	return reason.is_empty() and not done


func set_info(p_title: String, p_summary: String, p_detail: String, p_reason: String, p_done: bool = false) -> void:
	title = p_title
	summary = p_summary
	detail = p_detail
	reason = p_reason
	done = p_done
	var second := summary
	if done:
		second = summary
	elif not reason.is_empty():
		second = reason
	text = "%s\n%s" % [title, second]
	modulate = Color(1, 1, 1, 1.0 if enabled() else (0.8 if done else 0.62))
	add_theme_color_override("font_color", Color(0.92, 0.95, 1.0) if enabled() else (Color(0.6, 0.95, 0.65) if done else Color(0.78, 0.8, 0.88)))
	changed.emit()
