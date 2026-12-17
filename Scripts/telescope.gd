extends Area2D

signal interagido
signal minigame_concluido          # NOVO

var ja_interagido := false
var ja_concluido := false          # NOVO

@export var view_scene: PackedScene   # arraste TelescopeView.tscn aqui


var player: Node2D = null
var view: Node = null






func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("Player"):
		player = body



func _on_body_exited(body: Node2D) -> void:
	if body == player and view == null:
		player = null



func _unhandled_input(event: InputEvent) -> void:
	if player and view == null and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_open_view()
		if not ja_interagido:
			ja_interagido = true
			interagido.emit()


func _open_view() -> void:
	view = view_scene.instantiate()
	# (removido: view.global_position, CanvasLayer não tem posição)
	view.closed.connect(_on_view_closed)
	view.minigame_concluido.connect(_on_minigame_concluido)   # NOVO
	get_tree().current_scene.add_child(view)
	player.set_physics_process(false)
							  # NOVO


func _on_minigame_concluido() -> void:                         # NOVO
	if not ja_concluido:
		ja_concluido = true
		minigame_concluido.emit()


func _on_view_closed() -> void:
	view = null
	if player:
		player.set_physics_process(true)
							  # NOVO
		var cam := player.get_node_or_null("Camera2D") as Camera2D
		if cam:
			cam.make_current()
