extends CanvasLayer

signal todas_quests_concluidas  # fim da quest do telescópio

@onready var painel: PanelContainer = $Painel
@onready var label: Label = $Painel/Margem/Label

@export_file("*.tscn") var proxima_cena: String = ""
@export var atraso_troca_cena: float = 1.5

@export var texto_telescopio: String = "Usar o telescópio"

enum Quest { NENHUMA, USAR_TELESCOPIO }

var quest_atual: Quest = Quest.NENHUMA

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("painel_quests")

	# Conecta objetos que forem adicionados depois
	get_tree().node_added.connect(_conectar_no)

	# Conecta objetos que já estão na cena
	for telescopio in get_tree().get_nodes_in_group("telescopio"):
		_registrar_telescopio(telescopio)

	_iniciar_quest(Quest.USAR_TELESCOPIO)

# ---------- CONEXÕES ----------

func _conectar_no(no: Node) -> void:
	if no.is_in_group("telescopio"):
		_registrar_telescopio(no)

func _registrar_telescopio(telescopio: Node) -> void:
	if not telescopio.has_signal("minigame_concluido"):
		return
	if telescopio.minigame_concluido.is_connected(_on_telescopio_usado):
		return
	telescopio.minigame_concluido.connect(_on_telescopio_usado)

# ---------- CONTROLE DE QUESTS ----------

func _iniciar_quest(quest: Quest) -> void:
	quest_atual = quest
	match quest:
		Quest.USAR_TELESCOPIO:
			_mostrar_quest(texto_telescopio)
		Quest.NENHUMA:
			painel.hide()

func _concluir_quest_atual(texto_final: String) -> void:
	quest_atual = Quest.NENHUMA  # bloqueia sinais repetidos
	label.text = "✔ " + texto_final
	label.modulate = Color.LIME_GREEN

# ---------- QUEST: USAR O TELESCÓPIO ----------

func _on_telescopio_usado() -> void:
	if quest_atual != Quest.USAR_TELESCOPIO:
		return
	_concluir_quest_atual(texto_telescopio)


	# Espera o jogador fechar o telescópio antes do diálogo
	var telescopio := get_tree().get_first_node_in_group("telescopio")
	if telescopio:
		# Impede que "interact" reabra o telescópio durante o diálogo
		telescopio.set_process_unhandled_input(false)
		while telescopio.view != null:
			await get_tree().process_frame
	await get_tree().process_frame

	todas_quests_concluidas.emit()

# ---------- UI ----------

func _mostrar_quest(texto: String) -> void:
	label.text = texto
	label.modulate = Color.WHITE
	painel.show()
	painel.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(painel, "modulate:a", 1.0, 0.5)

func trocar_de_cena() -> void:
	if proxima_cena.is_empty():
		push_warning("proxima_cena não foi definida no Inspector do painel de quests!")
		return

	await get_tree().create_timer(atraso_troca_cena).timeout
	Transicao.trocar_cena(proxima_cena)
