class_name GovernmentNames
extends RefCounted
## Nome do governo do jogador: limpeza do texto digitado e sugestões sorteadas.

const MAX_LENGTH := 28
const DEFAULT_NAME := "Diretório Orbital"
const TITLES: PackedStringArray = ["República", "Império", "Diretório", "Federação", "Consórcio", "Hegemonia",
	"Aliança", "Protetorado", "Comuna", "Domínio", "Conselho", "Liga"]
const EPITHETS: PackedStringArray = ["Solar", "de Kharon", "Orbital", "Estelar", "do Vácuo", "Austral",
	"de Órion", "Celeste", "da Fronteira", "do Cinturão", "Boreal", "da Aurora"]


## Remove espaços duplicados, quebras e colchetes, corta no limite; vazio continua vazio.
static func clean(text: String) -> String:
	# Colchetes viram parênteses: o nome entra em textos com BBCode na HUD.
	var t := text.replace("\n", " ").replace("\t", " ").replace("[", "(").replace("]", ")").strip_edges()
	while t.contains("  "):
		t = t.replace("  ", " ")
	return t.substr(0, MAX_LENGTH).strip_edges()


static func suggest(rng_seed: int) -> String:
	var a := posmod(hash("gov_title:%d" % rng_seed), TITLES.size())
	var b := posmod(hash("gov_epithet:%d" % rng_seed), EPITHETS.size())
	return "%s %s" % [TITLES[a], EPITHETS[b]]
