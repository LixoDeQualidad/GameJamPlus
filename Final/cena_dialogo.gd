extends Control

@export var falas: Array[FalaCena] = []
@export_file("*.tscn") var proxima_cena: String

@onready var caixa = $DialogBox

var indice := 0


func _ready() -> void:
	if falas.is_empty():
		caixa.set_text("Adicione as falas no Inspetor da CenaDialogo.")
	else:
		caixa.set_line(falas[0])


func _input(event: InputEvent) -> void:
	var clicou: bool = event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT
	if not (clicou or event.is_action_pressed("interact",)):
		return
	get_viewport().set_input_as_handled()

	# 1º toque completa o texto; o próximo avança
	if caixa.is_typing:
		caixa.skip_typing()
	else:
		_avancar()


func _avancar() -> void:
	if indice >= falas.size():
		return
	indice += 1
	if indice < falas.size():
		caixa.set_line(falas[indice])
		return

	caixa.stop_voice()
	caixa.hide()
	caixa.dialogo_terminou.emit()
	if proxima_cena:
		get_tree().change_scene_to_file(proxima_cena)
