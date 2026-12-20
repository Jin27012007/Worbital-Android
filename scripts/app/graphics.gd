extends Node
## Qualidade gráfica (autoload "Graphics"). O jogo é limitado pela GPU (custo por pixel), e no
## celular a tela tem muito mais pixels que o desenho de 1280×720: o 3D é desenhado numa
## resolução-alvo e ampliado, com o MSAA e o brilho ajustados ao nível. A HUD continua nítida.
## A escolha fica em user://settings.cfg; o padrão é Equilibrada no celular e na web.

enum Level { HIGH, BALANCED, LOW }
const SETTINGS := "user://settings.cfg"
const NAMES: PackedStringArray = ["Gráficos: alta", "Gráficos: equilibrada", "Gráficos: leve"]
## Altura máxima, em pixels, em que o 3D é desenhado (a tela pode ser maior).
const TARGET_H: Array[int] = [1080, 720, 540]
const MSAA: Array[int] = [Viewport.MSAA_4X, Viewport.MSAA_2X, Viewport.MSAA_DISABLED]
## O minimapa redesenha o planeta a cada N quadros e com esta textura.
const MINIMAP_EVERY: Array[int] = [2, 3, 4]
const MINIMAP_SIZE: Array[int] = [320, 256, 200]
const MAX_FPS: int = 60

var level: int = Level.HIGH
signal changed


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	level = Level.BALANCED if (OS.has_feature("mobile") or OS.has_feature("web")) else Level.HIGH
	var cf := ConfigFile.new()
	if cf.load(SETTINGS) == OK:
		level = clampi(int(cf.get_value("graphics", "level", level)), 0, 2)
	Engine.max_fps = MAX_FPS
	get_viewport().size_changed.connect(apply)
	apply()


func glow_enabled() -> bool:
	return level == Level.HIGH


func minimap_every() -> int:
	return MINIMAP_EVERY[level]


func minimap_size() -> int:
	return MINIMAP_SIZE[level]


func level_name() -> String:
	return NAMES[level]


func cycle() -> int:
	set_level((level + 1) % 3)
	return level


func set_level(l: int) -> void:
	level = clampi(l, 0, 2)
	var cf := ConfigFile.new()
	cf.load(SETTINGS)
	cf.set_value("graphics", "level", level)
	cf.save(SETTINGS)
	apply()
	changed.emit()


## Aplica ao viewport principal: escala do 3D pela altura real da janela, MSAA e brilho.
func apply() -> void:
	var vp := get_viewport()
	var h := float(maxi(1, vp.get_visible_rect().size.y))
	var real_h := float(DisplayServer.window_get_size().y) if DisplayServer.get_name() != "headless" else h
	real_h = maxf(real_h, 1.0)
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = clampf(float(TARGET_H[level]) / real_h, 0.4, 1.0)
	vp.msaa_3d = MSAA[level] as Viewport.MSAA
