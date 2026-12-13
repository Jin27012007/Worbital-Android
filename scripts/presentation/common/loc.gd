class_name Loc
extends RefCounted
## Tabela pt-BR mínima para chaves de conteúdo e códigos de erro (apresentação apenas).

const TABLE: Dictionary = {
	"content.star.yellow.name": "Estrela Helion",
	"content.planet.terra_nova.name": "Terra Nova",
	"content.planet.kharon.name": "Kharon",
	"content.resource.energy.name": "Energia",
	"content.resource.metal.name": "Metal",
	"content.resource.crystal.name": "Cristal",
	"content.resource.science_data.name": "Dados",
	"content.weapon.kinetic_cannon.name": "Canhão cinético",
	"content.structure.reactor.name": "Reator",
	"content.structure.mine.name": "Mina",
	"content.structure.laboratory.name": "Laboratório",
	"content.technology.kinetic_1.name": "Artilharia cinética I",
	"content.technology.shield_1.name": "Harmônicos de escudo I",
	"content.faction.terran.name": "União Terrana",
	"content.faction.kharon.name": "Diretório de Kharon",
	"ERR_MATCH_NOT_ACTIVE": "partida inativa",
	"ERR_WRONG_PHASE": "fase incorreta",
	"ERR_NOT_ACTIVE_PARTICIPANT": "não é seu turno",
	"ERR_STALE_STATE": "estado desatualizado",
	"ERR_DUPLICATE_COMMAND": "comando duplicado",
	"ERR_INVALID_PAYLOAD": "parâmetros inválidos",
	"ERR_ENTITY_NOT_FOUND": "alvo inexistente",
	"ERR_NOT_OWNER": "não pertence a você",
	"ERR_REQUIREMENT_NOT_MET": "requisito não atendido",
	"ERR_INSUFFICIENT_RESOURCE": "recursos insuficientes",
	"ERR_OUT_OF_RANGE": "fora de alcance",
	"ERR_COOLDOWN": "em recarga",
	"ERR_ACTION_BUDGET_EXHAUSTED": "ação já usada",
	"ERR_LIMIT_REACHED": "limite atingido",
	"ERR_MATCH_FINISHED": "partida encerrada",
}


static func t(key: Variant) -> String:
	return String(TABLE.get(String(key), String(key)))


static func def_name(catalog: ContentCatalog, id: StringName) -> String:
	var d := catalog.get_definition(id)
	return t(d.name_key) if d != null else String(id)
