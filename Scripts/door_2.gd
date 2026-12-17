extends Node2D

signal item_spawned(item: Node)

@export var knock_interval: float = 3.0
@export var dialog_lines: Array[DialogLine] = []
@export var npc_scene: PackedScene
@export var item_scene: PackedScene
@export var item_offset: Vector2 = Vector2(0, 2)

@onready var knock_sound: AudioStreamPlayer2D = $KnockSound
@onready var talk_sound: AudioStreamPlayer2D = $PeepholeUI/TalkSound
@onready var area: Area2D = $InteractionArea
@onready var knock_timer: Timer = $KnockTimer
@onready var peephole_ui: CanvasLayer = $PeepholeUI
@onready var dialog_label: Label = $PeepholeUI/Panel/Label
@onready var peephole_image: Sprite2D = $PeepholeUI/PeepHoleGirl
@onready var door_sprite: Sprite2D = $DoorSprite

signal porta_atendida   # NOVO

var porta_atendida_emitido := false   # NOVO

var player_in_range := false
var peeking := false
var player_ref: Node = null
var typing_id := 0
var line_index := 0
var line_finished := false   # a fala atual terminou de ser digitada
var dialog_finished := false # TODAS as falas terminaram
var door_opened := false


func _ready() -> void:
	peephole_ui.hide()

	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)

	knock_timer.wait_time = knock_interval
	knock_timer.timeout.connect(_knock)

	_knock()
	knock_timer.start()


func _knock() -> void:
	knock_sound.play()


func _unhandled_input(event: InputEvent) -> void:
	if door_opened:
		return
	if event.is_action_pressed("interact") and player_in_range:
		if not peeking:
			_open_peephole()
		elif line_finished and line_index < dialog_lines.size() - 1:
			# Fala atual acabou e ainda tem outra: avança
			_play_line(line_index + 1)
		else:
			_close_peephole()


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

	# Troca o som conforme a fala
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
		# Só conta como "terminou" se for a última fala
		if line_index == dialog_lines.size() - 1:
			dialog_finished = true


func _close_peephole() -> void:
	peeking = false
	typing_id += 1
	talk_sound.stop()
	peephole_ui.hide()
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
		if peeking:
			_close_peephole()
		player_ref = null

		if door_opened:
			return

		knock_timer.start()
