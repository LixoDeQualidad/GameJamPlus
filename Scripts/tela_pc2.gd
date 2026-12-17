extends CanvasLayer

@onready var dialogue_box = get_node("/root/RoomDia1/DialogueBox") # mesmo caminho do outro script

@export var dialogue_text := "Não quero abrir isso...Não mesmo..."
@export var tempo_apos_fala := 1.5  # tempo que a caixa fica visível depois da fala

var falando := false

func _ready() -> void:
	MusicManager.play_game_music()
	process_mode = Node.PROCESS_MODE_ALWAYS
	MusicManager.play_game_music()

	$Button.pressed.connect(_abrir_app.bind(1))
	
	$Button3.pressed.connect(_abrir_app.bind(3))
	$BtnFechar.pressed.connect(fechar)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		fechar()

func _abrir_app(numero: int) -> void:
	match numero:
		1:
			print("Abrindo App 1")
			var app := preload("res://Cenas/app_comida.tscn").instantiate()
			add_child(app)
		2:
			print("Abrindo App 2")
			var app := preload("res://Cenas/app_comida.tscn").instantiate()
			add_child(app)
		3:
			# Não abre o app: só ativa a dialog box
			_falar(dialogue_text)

func _falar(texto: String) -> void:
	if falando:
		return
	falando = true

	# Mesma ativação do outro script
	var layer_original: int = dialogue_box.layer
	var process_original: int = dialogue_box.process_mode
	dialogue_box.process_mode = Node.PROCESS_MODE_ALWAYS  # funciona com o jogo pausado
	dialogue_box.layer = layer + 1                        # fica na frente da tela do PC
	dialogue_box.show()
	dialogue_box.set_text(texto)

	# Espera o fim da fala
	while dialogue_box.is_typing:
		await get_tree().process_frame
		if not is_inside_tree():
			break

	# Espera um pouco e fecha
	if is_inside_tree():
		await get_tree().create_timer(tempo_apos_fala, true).timeout

	dialogue_box.hide()
	dialogue_box.layer = layer_original
	dialogue_box.process_mode = process_original
	falando = false

func fechar() -> void:
	if falando:
		dialogue_box.stop_typing()
		dialogue_box.hide()
	get_tree().paused = false
	queue_free()
