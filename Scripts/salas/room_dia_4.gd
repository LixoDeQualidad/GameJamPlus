extends Node2D

@export var start_on_ready := false
static var intro_played := false

var dialogue_index := 0
var is_talking := false
var falas_atuais: Array[String] = []
var tocando_segundo := false
var painel_quests: Node = null

@onready var dialogue_box = get_node("/root/RoomDia1/DialogueBox")

@export var dialogue_lines: Array[String] = [
	"Nossa, acordei tarde hoje",
	"Já está escuro lá fora",
	"...",
	"Ela não está aqui",
	"...",
	"Eu lembro dela aqui ontem...",
	"não lembro?",
	" ",
	"Não importa",
	"amanhã a chuva de meteoros vai acontecer…",
	"Só preciso chegar até amanhã."
	]

# Troque pelas suas falas (aqui ou no Inspector)
@export var segundo_dialogo: Array[String] = [
	"A Lola ainda não chegou",
	"Está tão tarde...",
	"Acho que ela não vem hoje",
	" ",
	"mas talvez venha... né?",
	"vou esperar...",
	"só um pouco"
	]

func _ready():
	MusicManager.play_game_music()
	_conectar_painel.call_deferred()
	if not intro_played:
		intro_played = true
		_start_dialogue.call_deferred(dialogue_lines)

func _conectar_painel():
	painel_quests = get_tree().get_first_node_in_group("painel_quests")
	if painel_quests == null:
		push_warning("Painel de quests não encontrado!")
		return
	painel_quests.todas_quests_concluidas.connect(_on_quests_concluidas)

func _on_quests_concluidas():
	tocando_segundo = true
	_start_dialogue(segundo_dialogo)

func _process(_delta):
	if not Input.is_action_just_pressed("interact"):
		return

	if is_talking:
		if dialogue_box.is_typing:
			dialogue_box.skip_typing()
		else:
			_advance_dialogue()

func _start_dialogue(falas: Array[String]):
	if falas.is_empty():
		_end_dialogue()
		return
	falas_atuais = falas
	is_talking = true
	dialogue_index = 0
	dialogue_box.show()
	dialogue_box.set_text(falas_atuais[dialogue_index])

func _advance_dialogue():
	dialogue_index += 1
	if dialogue_index >= falas_atuais.size():
		_end_dialogue()
	else:
		dialogue_box.set_text(falas_atuais[dialogue_index])

func _end_dialogue():
	is_talking = false
	dialogue_box.hide()
	if tocando_segundo and painel_quests:
		tocando_segundo = false
		painel_quests.trocar_de_cena()
