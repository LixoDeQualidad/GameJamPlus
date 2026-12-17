extends CanvasLayer

@onready var painel: PanelContainer = $Painel
@onready var label: Label = $Painel/Margem/Label

@export var texto_porta: String = "Atenda a porta"
@export var texto_cama: String = "Vá para a cama"

@export_file("*.tscn") var proxima_cena: String = ""

enum Quest { NENHUMA, ATENDER_PORTA, AGUARDANDO_DIALOGO, IR_PARA_CAMA }

@export var quest_inicial: Quest = Quest.ATENDER_PORTA

var quest_atual: Quest = Quest.NENHUMA


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	get_tree().node_added.connect(_conectar_nos)

	quest_atual = quest_inicial
	match quest_inicial:
		Quest.ATENDER_PORTA:
			_mostrar_quest(texto_porta)
		Quest.IR_PARA_CAMA:
			_mostrar_quest(texto_cama)
		_:
			painel.hide()
	_conectar_nos_existentes(get_tree().root) 

func _conectar_nos_existentes(no: Node) -> void:
	_conectar_nos(no)
	for filho in no.get_children():
		_conectar_nos_existentes(filho)


# ---------- CONEXÃO DE SINAIS ----------

func _conectar_nos(no: Node) -> void:
	_conectar_sinal(no, "porta_atendida", _on_porta_atendida)
	_conectar_sinal(no, "dialogo_terminado", _on_dialogo_terminado)
	_conectar_sinal(no, "cama_usada", _on_cama_usada)


func _conectar_sinal(no: Node, sinal: String, metodo: Callable) -> void:
	if not no.has_signal(sinal):
		return
	var callback := metodo.bind(no)
	if not no.is_connected(sinal, callback):
		no.connect(sinal, callback)


# ---------- QUEST DA PORTA ----------

func _on_porta_atendida(_porta: Node) -> void:
	if quest_atual != Quest.ATENDER_PORTA:
		return
	quest_atual = Quest.AGUARDANDO_DIALOGO   # bloqueia outros gatilhos enquanto completa

	await _completar_quest(texto_porta)
	# Fica esperando o diálogo com o NPC terminar


# ---------- QUEST DO NPC ----------

func _on_dialogo_terminado(_npc: Node) -> void:
	if quest_atual != Quest.AGUARDANDO_DIALOGO:
		return
	quest_atual = Quest.IR_PARA_CAMA
	_mostrar_quest(texto_cama)


# ---------- QUEST DA CAMA (troca de cena) ----------

func _on_cama_usada(_cama: Node) -> void:
	if quest_atual != Quest.IR_PARA_CAMA:
		return
	quest_atual = Quest.NENHUMA

	label.text = "✔ " + texto_cama
	label.modulate = Color.LIME_GREEN
	await get_tree().create_timer(1.5).timeout
	_trocar_cena()


func _trocar_cena() -> void:
	painel.hide()
	if proxima_cena.is_empty():
		push_warning("proxima_cena não foi definida no Inspector.")
		return
	Transicao.trocar_cena(proxima_cena)


# ---------- COMPLETAR QUEST ----------

func _completar_quest(texto: String) -> void:
	label.text = "✔ " + texto
	label.modulate = Color.LIME_GREEN
	await get_tree().create_timer(1.5).timeout
	painel.hide()


# ---------- UI ----------

func _mostrar_quest(texto: String) -> void:
	label.text = texto
	label.modulate = Color.WHITE
	painel.show()
	painel.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(painel, "modulate:a", 1.0, 0.5)
