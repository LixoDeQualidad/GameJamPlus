extends Node2D

@export var start_on_ready := false
static var intro_played := false

var dialogue_index := 0
var is_talking := false
var current_lines: Array[String] = []
var is_first_dialogue := true

@onready var dialogue_box = get_node("/root/RoomDia1/DialogueBox")
@onready var end_sound: AudioStreamPlayer2D = $AudioStreamPlayer2D

@export var dialogue_lines: Array[String] = [
	"Ela ama essa música...",
	"e ainda não chegou",
	"Será que ela está bem?"
]

# Falas que aparecem depois do som
@export var after_sound_lines: Array[String] = [
	"chegou menssagens?...",
	"não sei se eu quero ver...",
	"mas eu deveria"
]

func _ready():
	MusicManager.play_game_music()
	if not intro_played:
		intro_played = true
		_start_dialogue.call_deferred(dialogue_lines)

func _process(_delta):
	if not Input.is_action_just_pressed("interact"):
		return

	if is_talking:
		if dialogue_box.is_typing:
			dialogue_box.skip_typing()
		else:
			_advance_dialogue()

func _start_dialogue(lines: Array[String]):
	current_lines = lines
	is_talking = true
	dialogue_index = 0
	dialogue_box.show()
	dialogue_box.set_text(current_lines[dialogue_index])

func _advance_dialogue():
	dialogue_index += 1
	if dialogue_index >= current_lines.size():
		_end_dialogue()
	else:
		dialogue_box.set_text(current_lines[dialogue_index])

func _end_dialogue():
	is_talking = false
	dialogue_box.hide()

	if is_first_dialogue:
		is_first_dialogue = false
		end_sound.play()
		await end_sound.finished
		_start_dialogue(after_sound_lines)
