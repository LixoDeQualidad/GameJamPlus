extends Node2D

signal dialogo_terminado

@export var start_on_ready := false
static var intro_played := false

var dialogue_index := 0
var is_talking := false

@onready var dialogue_box = get_node("/root/RoomDia1/DialogueBox")

@export var dialogue_lines: Array[String] = [
	"Ela não veio...",
	"será que está tudo bem?",
	" ",
	"a chuva de meteoros é hoje",
	"ela prometeu que veria comigo..."
	]

func _ready():
	MusicManager.play_game_music()
	if not intro_played:
		intro_played = true
		_start_dialogue.call_deferred()
	else:
		# A intro já passou (cena recarregada): libera a porta mesmo assim
		dialogo_terminado.emit.call_deferred()

func _process(_delta):
	if not Input.is_action_just_pressed("interact"):
		return

	if is_talking:
		if dialogue_box.is_typing:
			dialogue_box.skip_typing()
		else:
			_advance_dialogue()


func _start_dialogue():
	is_talking = true
	dialogue_index = 0
	dialogue_box.show()
	dialogue_box.set_text(dialogue_lines[dialogue_index])

func _advance_dialogue():
	dialogue_index += 1
	if dialogue_index >= dialogue_lines.size():
		_end_dialogue()
	else:
		dialogue_box.set_text(dialogue_lines[dialogue_index])

func _end_dialogue():
	is_talking = false
	dialogue_box.hide()
	dialogo_terminado.emit()
