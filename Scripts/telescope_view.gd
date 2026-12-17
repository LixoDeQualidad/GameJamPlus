extends CanvasLayer

signal closed
signal minigame_concluido

enum Fase { FOCO, CONSTELACAO, FIM }

const TEMPO_NECESSARIO := 1.5   # segundos segurando o foco
const TOLERANCIA := 0.03        # quão perto do foco ideal precisa estar
const VELOCIDADE_FOCO := 0.5    # setas esquerda/direita

@export var constelacao_indice := -1     # -1 = sorteia uma
@export var pular_foco := false          # true = vai direto para as estrelas (para testar)

@onready var foco_ui: Control = $Foco
@onready var planeta: TextureRect = $Foco/Planeta
@onready var barra: ProgressBar = $Foco/Barra
@onready var constelacao: Control = $Constelacao
@onready var instrucao: Label = $Instrucao

var fase := Fase.FOCO
var foco := 0.0
var alvo := 0.5
var tempo_focado := 0.0


func _ready() -> void:
	alvo = randf_range(0.2, 0.8)
	foco = 0.0 if alvo > 0.5 else 1.0   # começa longe do alvo
	instrucao.text = "Gire a roda do mouse ou use ← → para focar a lente"
	constelacao.completa.connect(_on_constelacao_completa)
	constelacao.errou.connect(_on_constelacao_errou)
	_atualizar_blur()

	if pular_foco:
		_iniciar_constelacao()


func _process(delta: float) -> void:
	if fase != Fase.FOCO:
		return

	var dir := Input.get_axis("ui_left", "ui_right")
	if dir != 0.0:
		foco = clampf(foco + dir * VELOCIDADE_FOCO * delta, 0.0, 1.0)
		_atualizar_blur()

	if absf(foco - alvo) <= TOLERANCIA:
		tempo_focado += delta
	else:
		tempo_focado = maxf(0.0, tempo_focado - delta * 2.0)

	barra.value = tempo_focado / TEMPO_NECESSARIO * 100.0

	if tempo_focado >= TEMPO_NECESSARIO:
		_iniciar_constelacao()


func _atualizar_blur() -> void:
	var blur := clampf(absf(foco - alvo) / 0.35, 0.0, 1.0)
	(planeta.material as ShaderMaterial).set_shader_parameter("blur", blur)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_fechar()


# A roda do mouse fica em _input para que nenhum Control da sala consuma o evento antes
func _input(event: InputEvent) -> void:
	if fase == Fase.FOCO and event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			foco = clampf(foco + 0.02, 0.0, 1.0)
			_atualizar_blur()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			foco = clampf(foco - 0.02, 0.0, 1.0)
			_atualizar_blur()


func _iniciar_constelacao() -> void:
	if fase == Fase.CONSTELACAO:
		return
	fase = Fase.CONSTELACAO
	instrucao.text = "Ligue as estrelas na ordem: 1, 2, 3..."

	if not pular_foco:
		var tw := create_tween()
		tw.tween_property(foco_ui, "modulate:a", 0.0, 0.6)
		await tw.finished

	foco_ui.visible = false
	constelacao.visible = true
	constelacao.iniciar(constelacao_indice)


func _on_constelacao_errou() -> void:
	instrucao.text = "Ordem errada! Recomece pela estrela 1"
	constelacao.modulate = Color(1.0, 0.4, 0.4)
	var tw := create_tween()
	tw.tween_property(constelacao, "modulate", Color.WHITE, 0.4)


func _on_constelacao_completa(nome: String) -> void:
	fase = Fase.FIM
	instrucao.text = "Constelação revelada: %s!" % nome
	minigame_concluido.emit()
	await get_tree().create_timer(2.5).timeout
	_fechar()


func _fechar() -> void:
	closed.emit()
	queue_free()
