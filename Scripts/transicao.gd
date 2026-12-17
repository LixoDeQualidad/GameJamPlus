extends CanvasLayer

var fundo := ColorRect.new()
var em_transicao := false

func _ready() -> void:
	layer = 100 # fica acima de toda a interface
	process_mode = Node.PROCESS_MODE_ALWAYS # funciona mesmo com o jogo pausado
	fundo.color = Color.BLACK
	fundo.modulate.a = 0.0
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fundo)
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func trocar_cena(caminho: String, duracao := 1.0) -> void:
	if em_transicao:
		return
	em_transicao = true
	fundo.mouse_filter = Control.MOUSE_FILTER_STOP # bloqueia cliques

	await _fade(1.0, duracao) # escurece
	get_tree().paused = false
	get_tree().change_scene_to_file(caminho)
	await get_tree().process_frame
	await get_tree().process_frame
	await _fade(0.0, duracao) # volta ao normal

	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	em_transicao = false

func _fade(alfa: float, duracao: float) -> void:
	var tween := create_tween()
	tween.tween_property(fundo, "modulate:a", alfa, duracao)
	await tween.finished
