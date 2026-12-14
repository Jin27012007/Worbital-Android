class_name TurnPlayback
extends RefCounted
## Amostras do intervalo simulado para a apresentação animar. Não é estado autoritativo.

var start_tick: int
var end_tick: int
var sample_every: int = 2
## Cada frame: {"tick": int, "bodies": {id: Vector2}, "projectiles": {id: Vector2}}
var frames: Array[Dictionary] = []
## Cada impacto: {"tick", "position", "body_id", "projectile_id", "damage", "kind": "impact"|"intercept"}
var impacts: Array[Dictionary] = []
## projectile_id -> weapon_definition_id (para a apresentação escolher o visual).
var projectile_weapons: Dictionary = {}
