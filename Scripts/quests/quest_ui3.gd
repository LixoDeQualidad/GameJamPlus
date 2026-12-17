extends CanvasLayer

@onready var painel: PanelContainer = $Painel
@onready var label: Label = $Painel/Margem/Label




# Textos das quests (edite no Inspector)

@export var texto_teclado: String = "Toque uma música no teclado"

# Precisão mínima para completar a quest do teclado (0.8 = 80%)
@export_range(0.0, 1.0, 0.01) var precisao_necessaria := 0.8

# Cena para a qual trocar ao completar a última quest
@export_file("*.tscn") var proxima_cena: String = ""

enum Quest {  NENHUMA, TOCAR_TECLADO }

# Quest com que esta cena começa
@export var quest_inicial: Quest = Quest.TOCAR_TECLADO

var quest_atual: Quest = Quest.NENHUMA

func _ready() -> void:
	# Continua rodando mesmo com o jogo pausado
	process_mode = Node.PROCESS_MODE_ALWAYS

	# O teclado é criado durante o jogo, então observamos os nós que entram na árvore
	get_tree().node_added.connect(_conectar_teclado)



	quest_atual = quest_inicial
	match quest_inicial:

		Quest.TOCAR_TECLADO:
			_mostrar_quest(texto_teclado)
		Quest.NENHUMA:
			painel.hide()





# ---------- QUEST DO TECLADO ----------

func _conectar_teclado(no: Node) -> void:
	if not no.has_signal("ritmo_terminou"):
		return
	var callback := _on_ritmo_terminou.bind(no)
	if not no.is_connected("ritmo_terminou", callback):
		no.connect("ritmo_terminou", callback)

func _on_ritmo_terminou(_pontos: int, precisao: float, teclado: Node) -> void:
	if quest_atual != Quest.TOCAR_TECLADO or precisao < precisao_necessaria:
		return
	quest_atual = Quest.NENHUMA

	# Deixa o jogador ver o resultado antes de fechar o teclado
	await get_tree().create_timer(2.0).timeout
	if is_instance_valid(teclado):
		teclado.fechar()   # também despausa o jogo

	_completar_ultima_quest(texto_teclado)

# ---------- TROCA DE CENA ----------

func _completar_ultima_quest(texto: String) -> void:
	quest_atual = Quest.NENHUMA
	label.text = "✔ " + texto
	label.modulate = Color.LIME_GREEN
	var tween := create_tween()
	tween.tween_interval(1.0)
	tween.tween_property(painel, "modulate:a", 0.0, 0.8)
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
