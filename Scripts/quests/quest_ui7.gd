extends CanvasLayer

signal todas_quests_concluidas  # fim da quest da cama

@onready var painel: PanelContainer = $Painel
@onready var label: Label = $Painel/Margem/Label

@export_file("*.tscn") var proxima_cena: String = ""
@export var atraso_troca_cena: float = 1.5

@export var texto_cama: String = "Ir para a cama"

enum Quest { NENHUMA, IR_PARA_CAMA }

var quest_atual: Quest = Quest.NENHUMA

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	# Conecta camas que forem adicionadas depois
	get_tree().node_added.connect(_conectar_no)

	# Conecta camas que já estão na cena
	for cama in get_tree().get_nodes_in_group("cama"):
		_registrar_cama(cama)

	_iniciar_quest(Quest.IR_PARA_CAMA)

# ---------- CONEXÕES ----------

func _conectar_no(no: Node) -> void:
	if no.is_in_group("cama"):
		_registrar_cama(no)

func _registrar_cama(cama: Node) -> void:
	if not cama.has_signal("cama_usada"):
		return
	if cama.cama_usada.is_connected(_on_cama_usada):
		return
	cama.cama_usada.connect(_on_cama_usada)

# ---------- CONTROLE DE QUESTS ----------

func _iniciar_quest(quest: Quest) -> void:
	quest_atual = quest
	match quest:
		Quest.IR_PARA_CAMA:
			_mostrar_quest()
		Quest.NENHUMA:
			painel.hide()

func _concluir_quest_atual(texto_final: String) -> void:
	quest_atual = Quest.NENHUMA  # bloqueia sinais repetidos
	label.text = "✔ " + texto_final
	label.modulate = Color.LIME_GREEN
	todas_quests_concluidas.emit()
	_trocar_de_cena()

# ---------- QUEST: IR PARA A CAMA ----------

func _on_cama_usada() -> void:
	if quest_atual != Quest.IR_PARA_CAMA:
		return
	_concluir_quest_atual(texto_cama)

# ---------- UI ----------

func _mostrar_quest() -> void:
	label.text = texto_cama
	label.modulate = Color.WHITE
	painel.show()
	painel.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(painel, "modulate:a", 1.0, 0.5)

func _trocar_de_cena() -> void:
	if proxima_cena.is_empty():
		push_warning("proxima_cena não foi definida no Inspector do painel de quests!")
		return

	await get_tree().create_timer(atraso_troca_cena).timeout
	get_tree().change_scene_to_file(proxima_cena)
