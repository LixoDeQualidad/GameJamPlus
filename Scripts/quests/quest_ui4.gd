extends CanvasLayer

@onready var painel: PanelContainer = $Painel
@onready var label: Label = $Painel/Margem/Label


@export var texto_emails: String = "Leia os e-mails"   # NOVO


@export_file("*.tscn") var proxima_cena: String = ""

enum Quest { NENHUMA, LER_EMAILS }   # NOVO

@export var quest_inicial: Quest = Quest.LER_EMAILS

var quest_atual: Quest = Quest.NENHUMA

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


	get_tree().node_added.connect(_conectar_emails)   # NOVO

	quest_atual = quest_inicial
	match quest_inicial:

		Quest.LER_EMAILS:                              # NOVO
			_mostrar_quest(texto_emails)
		Quest.NENHUMA:
			painel.hide()

# ---------- QUEST DOS EMAILS ---------- (NOVO)

func _conectar_emails(no: Node) -> void:
	if not no.has_signal("todos_emails_lidos"):
		return
	var callback := _on_todos_emails_lidos.bind(no)
	if not no.is_connected("todos_emails_lidos", callback):
		no.connect("todos_emails_lidos", callback)

func _on_todos_emails_lidos(emails_node: Node) -> void:
	if quest_atual != Quest.LER_EMAILS:
		return
	quest_atual = Quest.NENHUMA

	# Deixa o jogador terminar de ler o último email antes de fechar
	await get_tree().create_timer(2.0).timeout
	if is_instance_valid(emails_node):
		emails_node.fechar()

	_completar_ultima_quest(texto_emails)



# ---------- TROCA DE CENA ----------

func _completar_ultima_quest(texto: String) -> void:
	quest_atual = Quest.NENHUMA
	label.text = "✔ " + texto
	label.modulate = Color.LIME_GREEN
	var tween := create_tween()
	tween.tween_callback(_trocar_cena)

func _trocar_cena() -> void:
	painel.hide()
	if proxima_cena.is_empty():
		push_warning("proxima_cena não foi definida no Inspector.")
		return
	Transicao.trocar_cena(proxima_cena)

# ---------- UI ----------

func _mostrar_quest(texto: String) -> void:
	label.text = texto
	label.modulate = Color.WHITE
	painel.show()
	painel.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(painel, "modulate:a", 1.0, 0.5)
