extends Area2D

signal item_coletado(item: Node)

## Sprite do item (muda direto no Inspector)
@export var textura: Texture2D:
	set(valor):
		textura = valor
		if is_node_ready():
			$Sprite2D.texture = textura

## Quantos segundos o jogador precisa segurar "interact"
@export var tempo_coleta: float = 1.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var barra: ProgressBar = get_node_or_null("ProgressBar")

var jogador_perto: bool = false
var progresso: float = 0.0
var coletado: bool = false

func _ready() -> void:
	if textura:
		sprite.texture = textura
	if barra:
		barra.max_value = tempo_coleta
		barra.value = 0.0
		barra.hide()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _process(delta: float) -> void:
	if coletado:
		return

	if jogador_perto and Input.is_action_pressed("interact"):
		progresso += delta
		_atualizar_barra()
		if progresso >= tempo_coleta:
			_coletar()
	elif progresso > 0.0:
		# Soltou a tecla ou saiu de perto: zera o progresso
		progresso = 0.0
		_atualizar_barra()

func _atualizar_barra() -> void:
	if barra == null:
		return
	barra.value = progresso
	barra.visible = progresso > 0.0

func _coletar() -> void:
	coletado = true
	if barra:
		barra.hide()
	item_coletado.emit(self)

	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.2)
	tween.tween_callback(queue_free)

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("Player"):
		jogador_perto = true

func _on_body_exited(body: Node) -> void:
	if body.is_in_group("Player"):
		jogador_perto = false
		progresso = 0.0
		_atualizar_barra()
