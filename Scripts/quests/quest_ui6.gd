extends CanvasLayer

signal quest_concluida          # fim da quest de limpar o quarto (mantido)
signal todas_quests_concluidas  # fim da última quest (falar com a namorada)

@onready var painel: PanelContainer = $Painel
@onready var label: Label = $Painel/Margem/Label

@export_file("*.tscn") var proxima_cena: String = ""
@export var atraso_troca_cena: float = 1.5

@export var texto_quest: String = "Limpar o quarto"
@export var texto_namorada: String = "Falar com a namorada"
@export var atraso_entre_quests: float = 1.5

enum Quest { NENHUMA, LIMPAR_QUARTO, FALAR_NAMORADA }

@export var quest_inicial: Quest = Quest.LIMPAR_QUARTO

var quest_atual: Quest = Quest.NENHUMA
var total_itens: int = 0
var itens_coletados: int = 0
var dialogo_namorada_feito: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	# Conecta nós que forem adicionados depois
	get_tree().node_added.connect(_conectar_no)

	# Conecta nós que já estão na cena
	for item in get_tree().get_nodes_in_group("item_limpeza"):
		_registrar_item(item)
	_varrer_arvore(get_tree().root)

	_iniciar_quest(quest_inicial)

# ---------- CONEXÕES ----------

func _varrer_arvore(no: Node) -> void:
	_registrar_namorada(no)
	for filho in no.get_children():
		_varrer_arvore(filho)

func _conectar_no(no: Node) -> void:
	if no.is_in_group("item_limpeza"):
		_registrar_item(no)
	_registrar_namorada(no)  # sem grupo: basta ter o sinal

func _registrar_item(item: Node) -> void:
	if not item.has_signal("item_coletado"):
		return
	if item.item_coletado.is_connected(_on_item_coletado):
		return
	item.item_coletado.connect(_on_item_coletado)
	total_itens += 1
	if quest_atual == Quest.LIMPAR_QUARTO:
		_atualizar_texto()

func _registrar_namorada(npc: Node) -> void:
	if not npc.has_signal("dialogo_terminado"):
		return
	if npc.dialogo_terminado.is_connected(_on_dialogo_namorada_terminado):
		return
	npc.dialogo_terminado.connect(_on_dialogo_namorada_terminado)

# ---------- CONTROLE DE QUESTS ----------

func _iniciar_quest(quest: Quest) -> void:
	quest_atual = quest
	match quest:
		Quest.LIMPAR_QUARTO, Quest.FALAR_NAMORADA:
			_mostrar_quest()
			# Se o diálogo já aconteceu antes da quest ficar ativa, conclui na hora
			if quest == Quest.FALAR_NAMORADA and dialogo_namorada_feito:
				_concluir_quest_atual(texto_namorada)
		Quest.NENHUMA:
			painel.hide()

func _concluir_quest_atual(texto_final: String) -> void:
	var concluida := quest_atual
	quest_atual = Quest.NENHUMA  # bloqueia sinais enquanto espera
	label.text = "✔ " + texto_final
	label.modulate = Color.LIME_GREEN

	match concluida:
		Quest.LIMPAR_QUARTO:
			quest_concluida.emit()
			_proxima_quest_apos_atraso(Quest.FALAR_NAMORADA)
		Quest.FALAR_NAMORADA:
			todas_quests_concluidas.emit()
			_trocar_de_cena()

func _proxima_quest_apos_atraso(proxima: Quest) -> void:
	await get_tree().create_timer(atraso_entre_quests).timeout
	_iniciar_quest(proxima)

# ---------- QUEST 1: LIMPAR O QUARTO ----------

func _on_item_coletado(_item: Node) -> void:
	if quest_atual != Quest.LIMPAR_QUARTO:
		return

	itens_coletados += 1
	_atualizar_texto()

	if itens_coletados >= total_itens:
		_concluir_quest_atual("%s (%d/%d)" % [texto_quest, itens_coletados, total_itens])

# ---------- QUEST 2: FALAR COM A NAMORADA ----------

# Aceita o sinal com ou sem argumentos
func _on_dialogo_namorada_terminado(_a = null, _b = null) -> void:
	dialogo_namorada_feito = true
	if quest_atual == Quest.FALAR_NAMORADA:
		_concluir_quest_atual(texto_namorada)

# ---------- UI ----------

func _texto_da_quest_atual() -> String:
	match quest_atual:
		Quest.LIMPAR_QUARTO:
			return "%s (%d/%d)" % [texto_quest, itens_coletados, total_itens]
		Quest.FALAR_NAMORADA:
			return texto_namorada
	return ""

func _atualizar_texto() -> void:
	label.text = _texto_da_quest_atual()

func _mostrar_quest() -> void:
	_atualizar_texto()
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
