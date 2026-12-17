extends Node2D

signal item_spawned(item: Node)
signal porta_atendida

@export var knock_interval: float = 3.0
@export var dialog_lines: Array[DialogLine] = []
@export var npc_scene: PackedScene
@export var item_scene: PackedScene
@export var item_offset: Vector2 = Vector2(0, 2)
## Cena carregada quando o diálogo do olho mágico termina
@export_file("*.tscn") var proxima_cena: String = ""
@export var duracao_transicao: float = 1.0

@export_group("Desbloqueio")
## Arraste aqui o nó que tem o script do diálogo inicial
@export var intro_dialogue: Node
## Marque se quiser a porta já liberada (útil para testes)
@export var desbloqueada_no_inicio: bool = false

@export_group("Fala da porta trancada")
## Nó da DialogueBox (arraste no Inspector em vez de usar caminho fixo)
@export var dialogue_box: Node
@export var dialogue_lines: Array[String] = [
	"Eu não tenho vontade de sair..."
]

@onready var knock_sound: AudioStreamPlayer2D = $KnockSound
@onready var talk_sound: AudioStreamPlayer2D = $PeepholeUI/TalkSound
@onready var area: Area2D = $InteractionArea
@onready var knock_timer: Timer = $KnockTimer
@onready var peephole_ui: CanvasLayer = $PeepholeUI
@onready var dialog_label: Label = $PeepholeUI/Panel/Label
@onready var peephole_image: Sprite2D = $PeepholeUI/PeepHoleGirl
@onready var door_sprite: Sprite2D = $DoorSprite

var porta_atendida_emitido := false
var desbloqueada := false

# Diálogo da porta trancada
var dialogue_index := 0
var is_talking := false

# Diálogo do olho mágico
var player_in_range := false
var peeking := false
var player_ref: Node = null
var typing_id := 0
var line_index := 0
var line_finished := false
var dialog_finished := false
var door_opened := false


func _ready() -> void:
	peephole_ui.hide()

	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)

	knock_timer.wait_time = knock_interval
	knock_timer.timeout.connect(_knock)

	if intro_dialogue:
		intro_dialogue.dialogo_terminado.connect(desbloquear)
	else:
		push_warning("intro_dialogue não foi definido no Inspector da porta!")

	if desbloqueada_no_inicio:
		desbloquear()


# ---------- DESBLOQUEIO ----------

func desbloquear() -> void:
	if desbloqueada:
		return
	desbloqueada = true

	# Se estava mostrando a fala de "trancada", fecha
	if is_talking:
		_end_locked_dialogue()

	_knock()
	if not player_in_range:
		knock_timer.start()


func _knock() -> void:
	knock_sound.play()


# ---------- INPUT ----------

func _unhandled_input(event: InputEvent) -> void:
	if door_opened or not player_in_range:
		return
	# Ignora a porta enquanto o diálogo inicial está rolando
	if intro_dialogue and intro_dialogue.is_talking:
		return
	if not event.is_action_pressed("interact"):
		return

	if not desbloqueada:
		_interagir_trancada()
		return

	# Porta liberada: fluxo do olho mágico
	if not peeking:
		_open_peephole()
	elif line_finished and line_index < dialog_lines.size() - 1:
		_play_line(line_index + 1)
	else:
		_close_peephole()


# ---------- PORTA TRANCADA (antes do diálogo inicial terminar) ----------

func _interagir_trancada() -> void:
	if player_ref and player_ref.has_method("play_nop"):
		player_ref.play_nop()

	if dialogue_box == null:
		push_warning("dialogue_box não foi definida no Inspector da porta!")
		return

	if not is_talking:
		_start_locked_dialogue()
	elif dialogue_box.is_typing:
		dialogue_box.skip_typing()
	else:
		_advance_locked_dialogue()


func _start_locked_dialogue() -> void:
	is_talking = true
	dialogue_index = 0
	dialogue_box.show()
	dialogue_box.set_text(dialogue_lines[dialogue_index])


func _advance_locked_dialogue() -> void:
	dialogue_index += 1
	if dialogue_index >= dialogue_lines.size():
		_end_locked_dialogue()
	else:
		dialogue_box.set_text(dialogue_lines[dialogue_index])


func _end_locked_dialogue() -> void:
	is_talking = false
	if dialogue_box:
		dialogue_box.stop_typing()
		dialogue_box.hide()


# ---------- OLHO MÁGICO (depois de destrancada) ----------

func _open_peephole() -> void:
	if dialog_lines.is_empty():
		push_warning("dialog_lines está vazio no Inspector da porta!")
		return

	peeking = true
	dialog_finished = false

	if not porta_atendida_emitido:
		porta_atendida_emitido = true
		porta_atendida.emit()

	peephole_ui.show()
	peephole_image.modulate.a = 0.0
	peephole_image.show()
	var fade := create_tween()
	fade.tween_property(peephole_image, "modulate:a", 1.0, 0.4)

	if player_ref:
		player_ref.set_physics_process(false)

	_play_line(0)


func _play_line(index: int) -> void:
	line_index = index
	line_finished = false
	_type_text(dialog_lines[index])


func _type_text(line: DialogLine) -> void:
	typing_id += 1
	var my_id := typing_id

	talk_sound.stop()
	if line.voice_sound:
		talk_sound.stream = line.voice_sound

	dialog_label.text = line.text
	dialog_label.visible_characters = 0

	var delay := 1.0 / line.chars_per_second

	for i in line.text.length():
		if my_id != typing_id or not peeking:
			return

		dialog_label.visible_characters = i + 1

		var c := line.text[i]
		if c != " " and c != "\n" and c != "," and c != "." and c != "!" and c != "?":
			talk_sound.pitch_scale = randf_range(1.0 - line.pitch_variation, 1.0 + line.pitch_variation)
			talk_sound.play()

		await get_tree().create_timer(delay).timeout

	if my_id == typing_id:
		talk_sound.stop()
		line_finished = true
		if line_index == dialog_lines.size() - 1:
			dialog_finished = true


func _close_peephole() -> void:
	peeking = false
	typing_id += 1
	talk_sound.stop()
	peephole_ui.hide()

	# Diálogo completo e há uma próxima cena: faz a transição
	if dialog_finished and not proxima_cena.is_empty():
		door_opened = true # bloqueia novas interações
		knock_timer.stop()
		# O jogador continua parado enquanto a tela escurece
		Transicao.trocar_cena(proxima_cena, duracao_transicao)
		return

	if player_ref:
		player_ref.set_physics_process(true)

	if dialog_finished:
		_open_door()


func _open_door() -> void:
	door_opened = true
	knock_timer.stop()
	area.set_deferred("monitoring", false)

	var tween := create_tween()
	tween.tween_property(door_sprite, "modulate:a", 0.0, 0.3)
	await tween.finished
	door_sprite.hide()

	if npc_scene == null:
		push_warning("npc_scene não foi definida no Inspector da porta!")
		return

	var npc := npc_scene.instantiate()
	npc.modulate.a = 0.0
	get_parent().add_child(npc)
	npc.global_position = door_sprite.global_position

	var npc_tween := create_tween()
	npc_tween.tween_property(npc, "modulate:a", 1.0, 0.3)

	if item_scene == null:
		push_warning("item_scene não foi definida no Inspector da porta!")
		return

	var item := item_scene.instantiate()
	item.modulate.a = 0.0
	get_parent().add_child(item)
	item.global_position = door_sprite.global_position + item_offset
	item_spawned.emit(item)

	npc_tween.parallel().tween_property(item, "modulate:a", 1.0, 0.3)


# ---------- ÁREA DE INTERAÇÃO ----------

func _on_body_entered(body: Node2D) -> void:
	if door_opened:
		return
	if body.is_in_group("Player"):
		player_in_range = true
		player_ref = body
		knock_timer.stop()


func _on_body_exited(body: Node2D) -> void:
	if door_opened:
		return
	if body.is_in_group("Player"):
		player_in_range = false

		if is_talking:
			_end_locked_dialogue()
		if peeking:
			_close_peephole()
		player_ref = null

		# Só volta a bater se a porta já foi destrancada
		if desbloqueada:
			knock_timer.start()
