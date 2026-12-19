class_name VoxelPlanet
extends MeshInstance3D
## Planeta visual em voxels, destrutível: crosta, manto, núcleo externo e interno.
## O volume é um campo de densidade (positivo = matéria) numa grade de (2N+1)³ pontos; a superfície
## sai por Marching Cubes, suave, com normais por vértice. O estado de dano vem do domínio
## (crateras + fração do núcleo + eliminado), então a malha é reconstruída de forma determinística
## a partir do save; nada aqui altera a simulação.

const N := 16                      # pontos da grade por raio
const CRUST := 0.78                # d/R acima disto: crosta
const MANTLE := 0.42               # manto entre MANTLE e CRUST
const OUTER_CORE := 0.2            # núcleo externo entre OUTER_CORE e MANTLE; abaixo, interno
const SHADER := preload("res://shaders/voxel_planet.gdshader")

## Cantos do cubo e arestas (convenção de Bourke) e a tabela de triângulos por caso (256),
## gerada por algoritmo (contornos por face, ambiguidade resolvida separando cantos internos) e
## verificada como fechada e com orientação consistente: ver tools/gen_marching_cubes.py.
const CORNERS: Array[Vector3i] = [Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(1, 1, 0), Vector3i(0, 1, 0),
	Vector3i(0, 0, 1), Vector3i(1, 0, 1), Vector3i(1, 1, 1), Vector3i(0, 1, 1)]
const EDGES: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 3), Vector2i(3, 0), Vector2i(4, 5), Vector2i(5, 6),
	Vector2i(6, 7), Vector2i(7, 4), Vector2i(0, 4), Vector2i(1, 5), Vector2i(2, 6), Vector2i(3, 7)]
const TRI_TABLE: Array = [
	[], [3, 8, 0], [9, 1, 0], [3, 8, 9, 3, 9, 1], [1, 10, 2], [3, 8, 0, 1, 10, 2], [9, 10, 2, 9, 2, 0], [3, 8, 9, 3, 9, 10, 3, 10, 2],
	[11, 3, 2], [11, 8, 0, 11, 0, 2], [11, 3, 2, 9, 1, 0], [11, 8, 9, 11, 9, 1, 11, 1, 2], [11, 3, 1, 11, 1, 10], [11, 8, 0, 11, 0, 1, 11, 1, 10], [11, 3, 0, 11, 0, 9, 11, 9, 10], [11, 8, 9, 11, 9, 10],
	[8, 7, 4], [3, 7, 4, 3, 4, 0], [8, 7, 4, 9, 1, 0], [3, 7, 4, 3, 4, 9, 3, 9, 1], [8, 7, 4, 1, 10, 2], [3, 7, 4, 3, 4, 0, 1, 10, 2], [8, 7, 4, 9, 10, 2, 9, 2, 0], [3, 7, 4, 3, 4, 9, 3, 9, 10, 3, 10, 2],
	[11, 3, 2, 8, 7, 4], [11, 7, 4, 11, 4, 0, 11, 0, 2], [11, 3, 2, 8, 7, 4, 9, 1, 0], [11, 7, 4, 11, 4, 9, 11, 9, 1, 11, 1, 2], [11, 3, 1, 11, 1, 10, 8, 7, 4], [11, 7, 4, 11, 4, 0, 11, 0, 1, 11, 1, 10], [11, 3, 0, 11, 0, 9, 11, 9, 10, 8, 7, 4], [11, 7, 4, 11, 4, 9, 11, 9, 10],
	[5, 9, 4], [3, 8, 0, 5, 9, 4], [5, 1, 0, 5, 0, 4], [3, 8, 4, 3, 4, 5, 3, 5, 1], [1, 10, 2, 5, 9, 4], [3, 8, 0, 1, 10, 2, 5, 9, 4], [5, 10, 2, 5, 2, 0, 5, 0, 4], [3, 8, 4, 3, 4, 5, 3, 5, 10, 3, 10, 2],
	[11, 3, 2, 5, 9, 4], [11, 8, 0, 11, 0, 2, 5, 9, 4], [11, 3, 2, 5, 1, 0, 5, 0, 4], [11, 8, 4, 11, 4, 5, 11, 5, 1, 11, 1, 2], [11, 3, 1, 11, 1, 10, 5, 9, 4], [11, 8, 0, 11, 0, 1, 11, 1, 10, 5, 9, 4], [11, 3, 0, 11, 0, 4, 11, 4, 5, 11, 5, 10], [11, 8, 4, 11, 4, 5, 11, 5, 10],
	[8, 7, 5, 8, 5, 9], [3, 7, 5, 3, 5, 9, 3, 9, 0], [8, 7, 5, 8, 5, 1, 8, 1, 0], [3, 7, 5, 3, 5, 1], [8, 7, 5, 8, 5, 9, 1, 10, 2], [3, 7, 5, 3, 5, 9, 3, 9, 0, 1, 10, 2], [8, 7, 5, 8, 5, 10, 8, 10, 2, 8, 2, 0], [3, 7, 5, 3, 5, 10, 3, 10, 2],
	[11, 3, 2, 8, 7, 5, 8, 5, 9], [11, 7, 5, 11, 5, 9, 11, 9, 0, 11, 0, 2], [11, 3, 2, 8, 7, 5, 8, 5, 1, 8, 1, 0], [11, 7, 5, 11, 5, 1, 11, 1, 2], [11, 3, 1, 11, 1, 10, 8, 7, 5, 8, 5, 9], [11, 7, 5, 11, 5, 9, 11, 9, 0, 11, 0, 1, 11, 1, 10], [11, 3, 0, 11, 0, 8, 11, 8, 7, 11, 7, 5, 11, 5, 10], [11, 7, 5, 11, 5, 10],
	[10, 5, 6], [3, 8, 0, 10, 5, 6], [10, 5, 6, 9, 1, 0], [3, 8, 9, 3, 9, 1, 10, 5, 6], [1, 5, 6, 1, 6, 2], [3, 8, 0, 1, 5, 6, 1, 6, 2], [9, 5, 6, 9, 6, 2, 9, 2, 0], [3, 8, 9, 3, 9, 5, 3, 5, 6, 3, 6, 2],
	[11, 3, 2, 10, 5, 6], [11, 8, 0, 11, 0, 2, 10, 5, 6], [11, 3, 2, 10, 5, 6, 9, 1, 0], [11, 8, 9, 11, 9, 1, 11, 1, 2, 10, 5, 6], [11, 3, 1, 11, 1, 5, 11, 5, 6], [11, 8, 0, 11, 0, 1, 11, 1, 5, 11, 5, 6], [11, 3, 0, 11, 0, 9, 11, 9, 5, 11, 5, 6], [11, 8, 9, 11, 9, 5, 11, 5, 6],
	[8, 7, 4, 10, 5, 6], [3, 7, 4, 3, 4, 0, 10, 5, 6], [8, 7, 4, 10, 5, 6, 9, 1, 0], [3, 7, 4, 3, 4, 9, 3, 9, 1, 10, 5, 6], [8, 7, 4, 1, 5, 6, 1, 6, 2], [3, 7, 4, 3, 4, 0, 1, 5, 6, 1, 6, 2], [8, 7, 4, 9, 5, 6, 9, 6, 2, 9, 2, 0], [3, 7, 4, 3, 4, 9, 3, 9, 5, 3, 5, 6, 3, 6, 2],
	[11, 3, 2, 8, 7, 4, 10, 5, 6], [11, 7, 4, 11, 4, 0, 11, 0, 2, 10, 5, 6], [11, 3, 2, 8, 7, 4, 10, 5, 6, 9, 1, 0], [11, 7, 4, 11, 4, 9, 11, 9, 1, 11, 1, 2, 10, 5, 6], [11, 3, 1, 11, 1, 5, 11, 5, 6, 8, 7, 4], [11, 7, 4, 11, 4, 0, 11, 0, 1, 11, 1, 5, 11, 5, 6], [11, 3, 0, 11, 0, 9, 11, 9, 5, 11, 5, 6, 8, 7, 4], [11, 7, 4, 11, 4, 9, 11, 9, 5, 11, 5, 6],
	[10, 9, 4, 10, 4, 6], [3, 8, 0, 10, 9, 4, 10, 4, 6], [10, 1, 0, 10, 0, 4, 10, 4, 6], [3, 8, 4, 3, 4, 6, 3, 6, 10, 3, 10, 1], [1, 9, 4, 1, 4, 6, 1, 6, 2], [3, 8, 0, 1, 9, 4, 1, 4, 6, 1, 6, 2], [0, 4, 6, 0, 6, 2], [3, 8, 4, 3, 4, 6, 3, 6, 2],
	[11, 3, 2, 10, 9, 4, 10, 4, 6], [11, 8, 0, 11, 0, 2, 10, 9, 4, 10, 4, 6], [11, 3, 2, 10, 1, 0, 10, 0, 4, 10, 4, 6], [11, 8, 4, 11, 4, 6, 11, 6, 10, 11, 10, 1, 11, 1, 2], [11, 3, 1, 11, 1, 9, 11, 9, 4, 11, 4, 6], [11, 8, 0, 11, 0, 1, 11, 1, 9, 11, 9, 4, 11, 4, 6], [11, 3, 0, 11, 0, 4, 11, 4, 6], [11, 8, 4, 11, 4, 6],
	[8, 7, 6, 8, 6, 10, 8, 10, 9], [3, 7, 6, 3, 6, 10, 3, 10, 9, 3, 9, 0], [8, 7, 6, 8, 6, 10, 8, 10, 1, 8, 1, 0], [3, 7, 6, 3, 6, 10, 3, 10, 1], [8, 7, 6, 8, 6, 2, 8, 2, 1, 8, 1, 9], [3, 7, 6, 3, 6, 2, 3, 2, 1, 3, 1, 9, 3, 9, 0], [8, 7, 6, 8, 6, 2, 8, 2, 0], [3, 7, 6, 3, 6, 2],
	[11, 3, 2, 8, 7, 6, 8, 6, 10, 8, 10, 9], [11, 7, 6, 11, 6, 10, 11, 10, 9, 11, 9, 0, 11, 0, 2], [11, 3, 2, 8, 7, 6, 8, 6, 10, 8, 10, 1, 8, 1, 0], [11, 7, 6, 11, 6, 10, 11, 10, 1, 11, 1, 2], [11, 3, 1, 11, 1, 9, 11, 9, 8, 11, 8, 7, 11, 7, 6], [11, 7, 6, 1, 9, 0], [11, 3, 0, 11, 0, 8, 11, 8, 7, 11, 7, 6], [11, 7, 6],
	[7, 11, 6], [7, 11, 6, 3, 8, 0], [7, 11, 6, 9, 1, 0], [7, 11, 6, 3, 8, 9, 3, 9, 1], [7, 11, 6, 1, 10, 2], [7, 11, 6, 3, 8, 0, 1, 10, 2], [7, 11, 6, 9, 10, 2, 9, 2, 0], [7, 11, 6, 3, 8, 9, 3, 9, 10, 3, 10, 2],
	[7, 3, 2, 7, 2, 6], [7, 8, 0, 7, 0, 2, 7, 2, 6], [7, 3, 2, 7, 2, 6, 9, 1, 0], [7, 8, 9, 7, 9, 1, 7, 1, 2, 7, 2, 6], [7, 3, 1, 7, 1, 10, 7, 10, 6], [7, 8, 0, 7, 0, 1, 7, 1, 10, 7, 10, 6], [7, 3, 0, 7, 0, 9, 7, 9, 10, 7, 10, 6], [7, 8, 9, 7, 9, 10, 7, 10, 6],
	[8, 11, 6, 8, 6, 4], [3, 11, 6, 3, 6, 4, 3, 4, 0], [8, 11, 6, 8, 6, 4, 9, 1, 0], [3, 11, 6, 3, 6, 4, 3, 4, 9, 3, 9, 1], [8, 11, 6, 8, 6, 4, 1, 10, 2], [3, 11, 6, 3, 6, 4, 3, 4, 0, 1, 10, 2], [8, 11, 6, 8, 6, 4, 9, 10, 2, 9, 2, 0], [3, 11, 6, 3, 6, 4, 3, 4, 9, 3, 9, 10, 3, 10, 2],
	[8, 3, 2, 8, 2, 6, 8, 6, 4], [4, 0, 2, 4, 2, 6], [8, 3, 2, 8, 2, 6, 8, 6, 4, 9, 1, 0], [9, 1, 2, 9, 2, 6, 9, 6, 4], [8, 3, 1, 8, 1, 10, 8, 10, 6, 8, 6, 4], [1, 10, 6, 1, 6, 4, 1, 4, 0], [8, 3, 0, 8, 0, 9, 8, 9, 10, 8, 10, 6, 8, 6, 4], [9, 10, 6, 9, 6, 4],
	[7, 11, 6, 5, 9, 4], [7, 11, 6, 3, 8, 0, 5, 9, 4], [7, 11, 6, 5, 1, 0, 5, 0, 4], [7, 11, 6, 3, 8, 4, 3, 4, 5, 3, 5, 1], [7, 11, 6, 1, 10, 2, 5, 9, 4], [7, 11, 6, 3, 8, 0, 1, 10, 2, 5, 9, 4], [7, 11, 6, 5, 10, 2, 5, 2, 0, 5, 0, 4], [7, 11, 6, 3, 8, 4, 3, 4, 5, 3, 5, 10, 3, 10, 2],
	[7, 3, 2, 7, 2, 6, 5, 9, 4], [7, 8, 0, 7, 0, 2, 7, 2, 6, 5, 9, 4], [7, 3, 2, 7, 2, 6, 5, 1, 0, 5, 0, 4], [7, 8, 4, 7, 4, 5, 7, 5, 1, 7, 1, 2, 7, 2, 6], [7, 3, 1, 7, 1, 10, 7, 10, 6, 5, 9, 4], [7, 8, 0, 7, 0, 1, 7, 1, 10, 7, 10, 6, 5, 9, 4], [7, 3, 0, 7, 0, 4, 7, 4, 5, 7, 5, 10, 7, 10, 6], [7, 8, 4, 7, 4, 5, 7, 5, 10, 7, 10, 6],
	[8, 11, 6, 8, 6, 5, 8, 5, 9], [3, 11, 6, 3, 6, 5, 3, 5, 9, 3, 9, 0], [8, 11, 6, 8, 6, 5, 8, 5, 1, 8, 1, 0], [3, 11, 6, 3, 6, 5, 3, 5, 1], [8, 11, 6, 8, 6, 5, 8, 5, 9, 1, 10, 2], [3, 11, 6, 3, 6, 5, 3, 5, 9, 3, 9, 0, 1, 10, 2], [8, 11, 6, 8, 6, 5, 8, 5, 10, 8, 10, 2, 8, 2, 0], [3, 11, 6, 3, 6, 5, 3, 5, 10, 3, 10, 2],
	[8, 3, 2, 8, 2, 6, 8, 6, 5, 8, 5, 9], [5, 9, 0, 5, 0, 2, 5, 2, 6], [8, 3, 2, 8, 2, 6, 8, 6, 5, 8, 5, 1, 8, 1, 0], [5, 1, 2, 5, 2, 6], [8, 3, 1, 8, 1, 10, 8, 10, 6, 8, 6, 5, 8, 5, 9], [1, 10, 6, 1, 6, 5, 1, 5, 9, 1, 9, 0], [8, 3, 0, 5, 10, 6], [5, 10, 6],
	[7, 11, 10, 7, 10, 5], [7, 11, 10, 7, 10, 5, 3, 8, 0], [7, 11, 10, 7, 10, 5, 9, 1, 0], [7, 11, 10, 7, 10, 5, 3, 8, 9, 3, 9, 1], [7, 11, 2, 7, 2, 1, 7, 1, 5], [7, 11, 2, 7, 2, 1, 7, 1, 5, 3, 8, 0], [7, 11, 2, 7, 2, 0, 7, 0, 9, 7, 9, 5], [7, 11, 2, 7, 2, 3, 7, 3, 8, 7, 8, 9, 7, 9, 5],
	[7, 3, 2, 7, 2, 10, 7, 10, 5], [7, 8, 0, 7, 0, 2, 7, 2, 10, 7, 10, 5], [7, 3, 2, 7, 2, 10, 7, 10, 5, 9, 1, 0], [7, 8, 9, 7, 9, 1, 7, 1, 2, 7, 2, 10, 7, 10, 5], [7, 3, 1, 7, 1, 5], [7, 8, 0, 7, 0, 1, 7, 1, 5], [7, 3, 0, 7, 0, 9, 7, 9, 5], [7, 8, 9, 7, 9, 5],
	[8, 11, 10, 8, 10, 5, 8, 5, 4], [3, 11, 10, 3, 10, 5, 3, 5, 4, 3, 4, 0], [8, 11, 10, 8, 10, 5, 8, 5, 4, 9, 1, 0], [3, 11, 10, 3, 10, 5, 3, 5, 4, 3, 4, 9, 3, 9, 1], [8, 11, 2, 8, 2, 1, 8, 1, 5, 8, 5, 4], [3, 11, 2, 3, 2, 1, 3, 1, 5, 3, 5, 4, 3, 4, 0], [8, 11, 2, 8, 2, 0, 8, 0, 9, 8, 9, 5, 8, 5, 4], [3, 11, 2, 9, 5, 4],
	[8, 3, 2, 8, 2, 10, 8, 10, 5, 8, 5, 4], [10, 5, 4, 10, 4, 0, 10, 0, 2], [8, 3, 2, 8, 2, 10, 8, 10, 5, 8, 5, 4, 9, 1, 0], [10, 5, 4, 10, 4, 9, 10, 9, 1, 10, 1, 2], [8, 3, 1, 8, 1, 5, 8, 5, 4], [1, 5, 4, 1, 4, 0], [8, 3, 0, 8, 0, 9, 8, 9, 5, 8, 5, 4], [9, 5, 4],
	[7, 11, 10, 7, 10, 9, 7, 9, 4], [7, 11, 10, 7, 10, 9, 7, 9, 4, 3, 8, 0], [7, 11, 10, 7, 10, 1, 7, 1, 0, 7, 0, 4], [7, 11, 10, 7, 10, 1, 7, 1, 3, 7, 3, 8, 7, 8, 4], [7, 11, 2, 7, 2, 1, 7, 1, 9, 7, 9, 4], [7, 11, 2, 7, 2, 1, 7, 1, 9, 7, 9, 4, 3, 8, 0], [7, 11, 2, 7, 2, 0, 7, 0, 4], [7, 11, 2, 7, 2, 3, 7, 3, 8, 7, 8, 4],
	[7, 3, 2, 7, 2, 10, 7, 10, 9, 7, 9, 4], [7, 8, 0, 7, 0, 2, 7, 2, 10, 7, 10, 9, 7, 9, 4], [7, 3, 2, 7, 2, 10, 7, 10, 1, 7, 1, 0, 7, 0, 4], [7, 8, 4, 10, 1, 2], [7, 3, 1, 7, 1, 9, 7, 9, 4], [7, 8, 0, 7, 0, 1, 7, 1, 9, 7, 9, 4], [7, 3, 0, 7, 0, 4], [7, 8, 4],
	[8, 11, 10, 8, 10, 9], [3, 11, 10, 3, 10, 9, 3, 9, 0], [8, 11, 10, 8, 10, 1, 8, 1, 0], [3, 11, 10, 3, 10, 1], [8, 11, 2, 8, 2, 1, 8, 1, 9], [3, 11, 2, 3, 2, 1, 3, 1, 9, 3, 9, 0], [8, 11, 2, 8, 2, 0], [3, 11, 2],
	[8, 3, 2, 8, 2, 10, 8, 10, 9], [10, 9, 0, 10, 0, 2], [8, 3, 2, 8, 2, 10, 8, 10, 1, 8, 1, 0], [10, 1, 2], [8, 3, 1, 8, 1, 9], [1, 9, 0], [8, 3, 0], [],
]

var radius: float = 1.0
var voxel: float = 1.0
var seed_value: int = 0
var _side := 2 * N + 1
var _field := PackedFloat32Array()  # densidade atual (em unidades de grade)
var _base := PackedFloat32Array()   # densidade intacta (relevo da superfície)
var _mat: ShaderMaterial
var _sig := ""
var last_removed: PackedVector3Array = PackedVector3Array()  # pontos removidos na última reconstrução
var last_removed_layers: PackedByteArray = PackedByteArray()
## Blocos da malha (CH por eixo): uma cratera só refaz os blocos que toca.
const CH := 4
## Profundidade das crateras (antes variava com o núcleo, o que obrigava a refazer tudo).
const WOUND := 1.45
var _chunk_pos: Array[PackedVector3Array] = []
var _chunk_nrm: Array[PackedVector3Array] = []
var _dirty: Array = []
var _last_crater: Dictionary = {}
var _fissure_depth := INF
var _shattered := false


func setup(p_radius: float, pdef: PlanetDefinition, p_seed: int) -> void:
	radius = p_radius
	voxel = radius / float(N)
	seed_value = p_seed
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("radius", radius)
	_mat.set_shader_parameter("seed", float(absi(p_seed) % 997) * 0.37)
	_upload_impacts_init()
	apply_palette(_mat, pdef, p_seed)
	material_override = _mat
	# Relevo: a superfície varia ±0,8 ponto por ruído determinístico (montanhas e vales).
	var noise := FastNoiseLite.new()
	noise.seed = p_seed
	noise.frequency = 1.4
	_base.resize(_side * _side * _side)
	# O relevo só importa perto da superfície: no miolo e fora dela o sinal não muda, então o
	# ruído (caro) é calculado apenas na casca onde a superfície pode passar.
	var surf := float(N) - 1.2
	for x in _side:
		for y in _side:
			for z in _side:
				var c := Vector3(x - N, y - N, z - N)
				var d := c.length()
				var v := surf - d
				if absf(v) < 1.6:
					v += 0.8 * noise.get_noise_3dv(c / maxf(d, 0.001))
				_base[_idx(x, y, z)] = v
	_field = _base.duplicate()
	_rebuild()


## Posição da luz no shader (a estrela, em coordenadas do mundo).
## Impactos ativos na superfície (até 4), espelhados nos uniforms imp_dir/imp_col do shader.
var _imp: Array = []


## Registra um impacto: `local_dir` no referencial do planeta. `wave` descreve a onda de choque
## da arma: x = alcance em radianos pela superfície (0 = sem onda), y = velocidade (rad/s),
## z = quanto ela deforma a malha. Devolve o slot.
## `cracks` > 0: rachaduras incandescentes na superfície, com esse comprimento máximo (rad).
func add_impact(local_dir: Vector3, col: Color, strength: float, wave: Vector3 = Vector3(0.4, 1.6, 1.0), cracks: float = 0.0) -> int:
	if _imp.size() >= 4:
		_imp.pop_front()
	_imp.append({"dir": local_dir.normalized(), "col": col, "str": strength, "age": 0.0, "linked": -1.0, "wave": wave, "cracks": cracks})
	_upload_impacts()
	return _imp.size() - 1


## Avança as idades (ou usa a idade da explosão ligada, se houver) e apaga os que esfriaram.
func tick_impacts(delta: float) -> void:
	if _imp.is_empty():
		return
	for i in range(_imp.size() - 1, -1, -1):
		var d: Dictionary = _imp[i]
		if float(d["linked"]) >= 0.0:
			d["age"] = d["linked"]
			d["linked"] = -1.0
		else:
			d["age"] = float(d["age"]) + delta
		if float(d["age"]) > 3.0:
			_imp.remove_at(i)
	_upload_impacts()


func link_impact_age(dir: Vector3, age: float) -> void:
	for d in _imp:
		if (d["dir"] as Vector3).distance_to(dir) < 0.001:
			d["linked"] = maxf(age, 0.0)


func clear_impacts() -> void:
	_imp.clear()
	_upload_impacts()


func _upload_impacts_init() -> void:
	_imp = []
	_upload_impacts()


func _upload_impacts() -> void:
	var dirs: Array[Vector4] = []
	var cols: Array[Vector4] = []
	var pars: Array[Vector4] = []
	for i in 4:
		if i < _imp.size():
			var d: Dictionary = _imp[i]
			var v: Vector3 = d["dir"]
			var c: Color = d["col"]
			dirs.append(Vector4(v.x, v.y, v.z, float(d["age"])))
			cols.append(Vector4(c.r, c.g, c.b, float(d["str"])))
			var wv: Vector3 = d["wave"]
			pars.append(Vector4(wv.x, wv.y, wv.z, float(d["cracks"])))
		else:
			pars.append(Vector4(0, 1, 0, 0))
			dirs.append(Vector4(0, 1, 0, -1.0))
			cols.append(Vector4(0, 0, 0, 0))
	_mat.set_shader_parameter("imp_dir", dirs)
	_mat.set_shader_parameter("imp_col", cols)
	_mat.set_shader_parameter("imp_par", pars)


func set_light_position(p: Vector3) -> void:
	_mat.set_shader_parameter("light_pos", p)


## Aparência procedural (só textura, nada da simulação): a composição define a família visual e
## a seed sorteia, dentro dela, bioma, matizes, escala dos continentes, nível do mar, gelo,
## faixas, crateras decorativas, nuvens e as cores do manto e do núcleo. Mesma seed, mesmo planeta.
static func palette(pdef: PlanetDefinition, p_seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("planet_look:%d:%s" % [p_seed, pdef.definition_id])
	var comp := String(pdef.composition)
	var has_air := pdef.atmosphere_pressure_atm > 0.05
	# Biomas por composição: [terra baixa, terra alta, picos, água].
	# Paletas de desenho animado: cores saturadas e claras, com contraste entre os tons.
	var biomes: Dictionary = {
		"rocky": [
			[Color(0.36, 0.78, 0.3), Color(0.86, 0.66, 0.36), Color(0.98, 0.96, 0.9), Color(0.1, 0.45, 0.92)],
			[Color(0.9, 0.72, 0.3), Color(0.9, 0.45, 0.28), Color(1.0, 0.92, 0.78), Color(0.1, 0.62, 0.85)],
			[Color(0.55, 0.82, 0.3), Color(0.62, 0.44, 0.36), Color(0.92, 0.92, 0.98), Color(0.15, 0.4, 0.85)],
			[Color(0.95, 0.52, 0.3), Color(0.98, 0.78, 0.45), Color(1.0, 0.96, 0.88), Color(0.12, 0.6, 0.9)],
			[Color(0.2, 0.75, 0.58), Color(0.6, 0.78, 0.38), Color(0.95, 1.0, 0.92), Color(0.08, 0.4, 0.88)],
		],
		"volcanic": [
			[Color(0.42, 0.2, 0.32), Color(0.68, 0.26, 0.22), Color(0.55, 0.42, 0.5), Color(0.95, 0.35, 0.1)],
			[Color(0.26, 0.22, 0.36), Color(0.5, 0.4, 0.55), Color(0.78, 0.68, 0.82), Color(0.98, 0.45, 0.12)],
			[Color(0.55, 0.42, 0.18), Color(0.8, 0.55, 0.2), Color(0.98, 0.85, 0.4), Color(0.92, 0.3, 0.1)],
		],
		"metallic": [
			[Color(0.62, 0.7, 0.82), Color(0.9, 0.68, 0.38), Color(0.98, 0.96, 0.9), Color(0.35, 0.45, 0.7)],
			[Color(0.78, 0.45, 0.3), Color(0.95, 0.62, 0.38), Color(1.0, 0.85, 0.65), Color(0.45, 0.25, 0.2)],
			[Color(0.45, 0.62, 0.78), Color(0.7, 0.82, 0.88), Color(0.96, 0.98, 1.0), Color(0.2, 0.35, 0.6)],
		],
		"icy": [
			[Color(0.75, 0.92, 1.0), Color(0.45, 0.75, 0.98), Color(1.0, 1.0, 1.0), Color(0.2, 0.55, 0.95)],
			[Color(0.62, 0.95, 0.9), Color(0.35, 0.8, 0.85), Color(0.96, 1.0, 1.0), Color(0.1, 0.6, 0.8)],
			[Color(0.88, 0.8, 1.0), Color(0.65, 0.55, 0.95), Color(1.0, 0.97, 1.0), Color(0.4, 0.35, 0.9)],
		],
		"oceanic": [
			[Color(0.3, 0.85, 0.4), Color(0.98, 0.88, 0.55), Color(1.0, 1.0, 0.95), Color(0.08, 0.45, 0.95)],
			[Color(0.45, 0.8, 0.25), Color(0.85, 0.75, 0.45), Color(0.95, 0.98, 0.95), Color(0.0, 0.58, 0.88)],
			[Color(0.75, 0.88, 0.3), Color(1.0, 0.85, 0.5), Color(1.0, 0.97, 0.9), Color(0.12, 0.35, 0.95)],
		],
		"carbonaceous": [
			[Color(0.5, 0.3, 0.75), Color(0.85, 0.4, 0.82), Color(0.95, 0.7, 0.95), Color(0.2, 0.12, 0.42)],
			[Color(0.15, 0.58, 0.68), Color(0.4, 0.85, 0.7), Color(0.85, 1.0, 0.9), Color(0.08, 0.3, 0.48)],
			[Color(0.72, 0.25, 0.35), Color(0.95, 0.45, 0.42), Color(0.98, 0.72, 0.62), Color(0.3, 0.1, 0.18)],
		],
	}
	var options: Array = biomes.get(comp, biomes["rocky"])
	var bio: Array = options[rng.randi() % options.size()]
	var hue := rng.randf_range(-0.06, 0.06)
	var land_a: Color = _jitter(bio[0], hue, rng)
	var land_b: Color = _jitter(bio[1], hue, rng)
	var peak: Color = _jitter(bio[2], hue * 0.5, rng)
	var water: Color = _jitter(bio[3], hue * 0.5, rng)
	# Um toque da cor de catálogo do planeta, para a identidade continuar reconhecível.
	land_b = land_b.lerp(pdef.base_color, 0.18)
	var land_c := land_a.lerp(land_b, 0.5).lerp(pdef.accent_color, rng.randf_range(0.1, 0.35))
	var water_level := 0.0
	if pdef.water_coverage_pct > 0:
		water_level = 0.3 + clampf(float(pdef.water_coverage_pct) / 100.0, 0.0, 0.9) * 0.32 + rng.randf_range(-0.05, 0.05)
	elif comp == "icy":
		water_level = rng.randf_range(0.15, 0.3)
	elif comp == "volcanic":
		water_level = rng.randf_range(0.0, 0.32)  # mares de lava resfriada
	var ice := rng.randf_range(0.04, 0.16)
	if comp == "icy":
		ice = rng.randf_range(0.25, 0.45)
	elif comp == "volcanic" or comp == "carbonaceous":
		ice = 0.0
	if pdef.temperature_c > 60:
		ice = 0.0
	elif pdef.temperature_c < -60:
		ice = maxf(ice, 0.25)
	var bands := rng.randf_range(0.0, 0.25)
	if comp == "icy" or comp == "carbonaceous":
		bands = rng.randf_range(0.15, 0.6)
	var mantle := Color.from_hsv(rng.randf_range(0.0, 0.07), rng.randf_range(0.7, 0.9), rng.randf_range(0.55, 0.7))
	if comp == "icy":
		mantle = Color.from_hsv(rng.randf_range(0.55, 0.68), 0.6, 0.6)
	elif comp == "carbonaceous":
		mantle = Color.from_hsv(rng.randf_range(0.8, 0.95), 0.65, 0.55)
	var magma := Color.from_hsv(rng.randf_range(0.02, 0.1), 0.9, 1.0)
	var core_outer := Color.from_hsv(rng.randf_range(0.07, 0.13), rng.randf_range(0.7, 0.9), 1.0)
	return {
		"land_a": land_a, "land_b": land_b, "land_c": land_c, "peak": peak, "water": water,
		"water_level": water_level, "ice_caps": ice,
		"metallic_surface": rng.randf_range(0.5, 0.9) if comp == "metallic" else 0.0,
		"lava_surface": rng.randf_range(0.6, 1.0) if comp == "volcanic" else 0.0,
		"cont_scale": rng.randf_range(1.5, 3.4),
		"detail_scale": rng.randf_range(6.0, 12.0),
		"warp": rng.randf_range(0.0, 1.2),
		"bands": bands,
		"band_freq": rng.randf_range(5.0, 14.0),
		"impact_marks": rng.randf_range(0.5, 1.0) if not has_air else rng.randf_range(0.0, 0.3),
		"clouds": clampf(pdef.atmosphere_pressure_atm, 0.0, 1.5) * rng.randf_range(0.25, 0.55) if has_air else 0.0,
		"cloud_color": Color(1, 1, 1).lerp(pdef.accent_color, rng.randf_range(0.0, 0.35)),
		"mantle": mantle, "magma": magma, "core_outer": core_outer,
	}


static func _jitter(c: Color, hue: float, rng: RandomNumberGenerator) -> Color:
	var h := fposmod(c.h + hue + rng.randf_range(-0.02, 0.02), 1.0)
	return Color.from_hsv(h, clampf(c.s * rng.randf_range(0.85, 1.2), 0.0, 1.0), clampf(c.v * rng.randf_range(0.88, 1.12), 0.0, 1.0))


static func apply_palette(m: ShaderMaterial, pdef: PlanetDefinition, p_seed: int) -> void:
	var look := palette(pdef, p_seed)
	for k in look:
		m.set_shader_parameter(k, look[k])


func _idx(x: int, y: int, z: int) -> int:
	return (x * _side + y) * _side + z


## Direção da cratera: longitude vem do domínio (ângulo local); a latitude é decorativa e estável
## (sai do próprio registro da cratera, não da posição na lista, que muda quando a lista gira).
static func crater_dir(angle: float, key: int) -> Vector3:
	var lat := deg_to_rad(float(posmod(key * 37, 50)) - 25.0)
	return Vector3(cos(lat) * cos(angle), sin(lat), cos(lat) * sin(angle))


static func _crater_key(c: Dictionary) -> int:
	return int(round(float(c["angle"]) * 1000.0)) + int(c.get("round", 0)) * 7 + int(c.get("size", 1)) * 13


## Aplica o dano público de forma incremental: só as crateras novas são escavadas e só os blocos
## da malha que elas tocam são refeitos. Devolve true se mudou.
func apply_damage(craters: Array, core_frac: float, destroyed: bool) -> bool:
	var sig := "%d|%s|%d|%s" % [craters.size(), str(craters[-1]) if craters.size() > 0 else "", int(core_frac * 20.0), destroyed]
	if sig == _sig:
		return false
	_sig = sig
	_mat.set_shader_parameter("heat", 1.0 + 0.6 * (1.0 - clampf(core_frac, 0.0, 1.0)))
	last_removed = PackedVector3Array()
	last_removed_layers = PackedByteArray()
	_dirty.clear()
	# Crateras novas: as que vêm depois da última já escavada (a lista do domínio só cresce no fim
	# e descarta do começo; uma cratera descartada continua escavada, o que é só visual).
	var start := 0
	if not _last_crater.is_empty():
		for i in range(craters.size() - 1, -1, -1):
			if _crater_key(craters[i]) == _crater_key(_last_crater) and str(craters[i]) == str(_last_crater):
				start = i + 1
				break
	var scale := float(N) / 12.0
	for i in range(start, craters.size()):
		var c: Dictionary = craters[i]
		var dir := crater_dir(float(c["angle"]), _crater_key(c))
		var rc := (1.3 + 0.8 * float(c.get("size", 1))) * WOUND * scale
		_carve_sphere(dir * (float(N) - rc * 0.35), rc)
	if not craters.is_empty():
		_last_crater = craters[-1]
	# Núcleo muito ferido: uma fenda profunda a partir da última cratera expõe o manto e o núcleo.
	if core_frac < 0.4 and not craters.is_empty():
		var depth := lerpf(float(N) * 0.55, float(N) * 0.15, clampf((0.4 - core_frac) / 0.4, 0.0, 1.0))
		if depth < _fissure_depth - 0.5 or start < craters.size():
			_fissure_depth = minf(_fissure_depth, depth)
			var d := crater_dir(float(craters[-1]["angle"]), _crater_key(craters[-1]))
			var steps := 8
			for k in steps + 1:
				_carve_sphere(d * lerpf(float(N), depth, float(k) / float(steps)), 2.2 * scale)
	if destroyed and not _shattered:
		_shattered = true
		var before := _field.duplicate()
		_shatter()
		# A explosão muda a grade inteira: compara tudo (acontece uma vez).
		for x in _side:
			for y in _side:
				for z in _side:
					var k := _idx(x, y, z)
					if before[k] > 0.0 and _field[k] <= 0.0:
						var cc := Vector3(x - N, y - N, z - N)
						last_removed.append(cc * voxel)
						last_removed_layers.append(_layer_of(cc))
		_dirty.append([Vector3i.ZERO, Vector3i.ONE * (_side - 1)])
	if _dirty.is_empty():
		return true
	_rebuild_dirty()
	return true


## Cratera: a densidade vira o mínimo entre a atual e a distância à esfera escavada (borda suave).
## Os pontos que deixam de ter matéria viram destroços na vista.
func _carve_sphere(center: Vector3, r: float) -> void:
	var lo := Vector3i(maxi(floori(center.x - r - 1.0), -N), maxi(floori(center.y - r - 1.0), -N), maxi(floori(center.z - r - 1.0), -N))
	var hi := Vector3i(mini(ceili(center.x + r + 1.0), N), mini(ceili(center.y + r + 1.0), N), mini(ceili(center.z + r + 1.0), N))
	if lo.x > hi.x or lo.y > hi.y or lo.z > hi.z:
		return
	var changed := false
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			var row := _idx(x + N, y + N, 0) + N
			for z in range(lo.z, hi.z + 1):
				var k := row + z
				var f := Vector3(x, y, z).distance_to(center) - r
				var old := _field[k]
				if f < old:
					_field[k] = f
					changed = true
					if old > 0.0 and f <= 0.0:
						var c := Vector3(x, y, z)
						last_removed.append(c * voxel)
						last_removed_layers.append(_layer_of(c))
	if changed:
		_dirty.append([lo + Vector3i.ONE * N, hi + Vector3i.ONE * N])


## Planeta destruído: o núcleo explode e sobram fragmentos irregulares da crosta e do manto.
func _shatter() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value + 7
	noise.frequency = 0.16
	var hollow := (MANTLE + 0.05) * float(N)
	for x in _side:
		for y in _side:
			for z in _side:
				var k := _idx(x, y, z)
				var c := Vector3(x - N, y - N, z - N)
				var f := minf(_field[k], c.length() - hollow)
				f = minf(f, (-0.05 - noise.get_noise_3dv(c)) * 12.0)
				_field[k] = f


func _layer_of(c: Vector3) -> int:
	var d := c.length() / float(N)
	if d > CRUST:
		return 0
	if d > MANTLE:
		return 1
	if d > OUTER_CORE:
		return 2
	return 3


## Malha completa (montagem inicial): todos os blocos.
func _rebuild() -> void:
	_chunk_pos.resize(CH * CH * CH)
	_chunk_nrm.resize(CH * CH * CH)
	for ci in CH * CH * CH:
		_build_chunk(ci)
	_combine()


## Refaz só os blocos cujas células encostam nas regiões alteradas (pontos de grade).
func _rebuild_dirty() -> void:
	if _chunk_pos.size() != CH * CH * CH:
		_rebuild()
		return
	var cs := (2 * N) / CH
	var marked := {}
	for box in _dirty:
		var lo: Vector3i = box[0]
		var hi: Vector3i = box[1]
		# Uma célula c usa os pontos c..c+1: um ponto p afeta as células p-1 e p.
		var c0 := Vector3i(clampi((lo.x - 1) / cs, 0, CH - 1), clampi((lo.y - 1) / cs, 0, CH - 1), clampi((lo.z - 1) / cs, 0, CH - 1))
		var c1 := Vector3i(clampi(hi.x / cs, 0, CH - 1), clampi(hi.y / cs, 0, CH - 1), clampi(hi.z / cs, 0, CH - 1))
		for x in range(c0.x, c1.x + 1):
			for y in range(c0.y, c1.y + 1):
				for z in range(c0.z, c1.z + 1):
					marked[(x * CH + y) * CH + z] = true
	for ci in marked:
		_build_chunk(ci)
	_combine()


## Une os blocos numa malha só (cópia nativa dos vetores, sem índices).
func _combine() -> void:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	for ci in _chunk_pos.size():
		verts.append_array(_chunk_pos[ci])
		norms.append_array(_chunk_nrm[ci])
	var am := ArrayMesh.new()
	if verts.size() > 0:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = am


## Marching Cubes de um bloco de CS³ células. Os vértices saem já repetidos por triângulo; a
## normal vem do gradiente do campo (suave e igual dos dois lados da divisa entre blocos).
func _build_chunk(ci: int) -> void:
	var cs := (2 * N) / CH
	@warning_ignore("integer_division")
	var bx := (ci / (CH * CH)) * cs
	@warning_ignore("integer_division")
	var by := ((ci / CH) % CH) * cs
	var bz := (ci % CH) * cs
	var f := _field
	var s := _side
	var s2 := s * s
	var corner_off := PackedInt32Array()
	var corner_f: Array[Vector3] = []
	for c in CORNERS:
		corner_off.append(c.x * s2 + c.y * s + c.z)
		corner_f.append(Vector3(c))
	var e_a := PackedInt32Array()
	var e_b := PackedInt32Array()
	for ed in EDGES:
		e_a.append(ed.x)
		e_b.append(ed.y)
	var vals := PackedFloat32Array()
	vals.resize(8)
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var center_off := Vector3(N, N, N)
	var last := 2 * N - 1
	var ep := PackedVector3Array()
	var en := PackedVector3Array()
	ep.resize(12)
	en.resize(12)
	for x in range(bx, bx + cs):
		for y in range(by, by + cs):
			var row := x * s2 + y * s
			for z in range(bz, bz + cs):
				var base := row + z
				var case_i := 0
				for k in 8:
					var v := f[base + corner_off[k]]
					vals[k] = v
					if v > 0.0:
						case_i |= 1 << k
				if case_i == 0 or case_i == 255:
					continue
				var tris: Array = TRI_TABLE[case_i]
				var cellp := Vector3(x, y, z) - center_off
				# Célula na borda da grade: sem vizinhos para o gradiente, usa a normal radial.
				var edge_cell := x == 0 or y == 0 or z == 0 or x == last or y == last or z == last
				var done := 0
				for e in tris:
					if done & (1 << e):
						continue
					done |= 1 << e
					var ia := e_a[e]
					var ib := e_b[e]
					var va := vals[ia]
					var t := va / (va - vals[ib])
					ep[e] = (cellp + corner_f[ia].lerp(corner_f[ib], t)) * voxel
					# Gradiente nos dois cantos (diferenças centrais). Os pontos da borda da grade
					# nunca têm matéria, então os cantos de uma aresta com superfície são internos.
					if edge_cell:
						en[e] = ep[e].normalized()
						continue
					var pa := base + corner_off[ia]
					var pb := base + corner_off[ib]
					var ga := Vector3(f[pa + s2] - f[pa - s2], f[pa + s] - f[pa - s], f[pa + 1] - f[pa - 1])
					var gb := Vector3(f[pb + s2] - f[pb - s2], f[pb + s] - f[pb - s], f[pb + 1] - f[pb - 1])
					en[e] = -(ga.lerp(gb, t)).normalized()
				# Tabela anti-horária vista de fora; o Godot usa horário como frente: 0, 2, 1.
				var q := 0
				var n_t := tris.size()
				while q < n_t:
					var e0: int = tris[q]
					var e2: int = tris[q + 2]
					var e1: int = tris[q + 1]
					pos.append(ep[e0])
					pos.append(ep[e2])
					pos.append(ep[e1])
					nrm.append(en[e0])
					nrm.append(en[e2])
					nrm.append(en[e1])
					q += 3
	_chunk_pos[ci] = pos
	_chunk_nrm[ci] = nrm


## Pontos da grade com matéria.
func solid_count() -> int:
	var n := 0
	for v in _field:
		if v > 0.0:
			n += 1
	return n
