class_name ContentManifest
extends Resource
## Catálogo de conteúdo: lista explícita dos arquivos de definição (sem varredura de diretório).

@export var manifest_id: StringName = &"content.base"
@export var content_version: int = 1
@export var definition_paths: PackedStringArray = PackedStringArray()
