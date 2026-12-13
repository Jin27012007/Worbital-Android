class_name TurnPlayback
extends RefCounted
## Amostras do intervalo simulado para a apresentação animar. Não é estado autoritativo.

var start_tick: int
var end_tick: int
var sample_every: int = 2
## Cada frame: {"tick": int, "bodies": {id: Vector2}, "projectiles": {id: Vector2}}
var frames: Array[Dictionary] = []
## Cada impacto: {"tick": int, "position": Vector2, "body_id": StringName, "projectile_id": StringName, "damage": int}
var impacts: Array[Dictionary] = []
