extends Control
## Minigame de pedir comida no PC (Godot 4.x)
## Cena: apenas um nó Control (raiz) com este script. A interface é montada por código.
## Fluxo: Cardápio -> Captcha -> Pagamento (barra de precisão) -> Pedido concluído

signal pedido_finalizado(itens: Dictionary, total: float)
signal fechado

enum Etapa { LOJA, CAPTCHA, PAGAMENTO }

const CARDAPIO := [
	{"nome": "Pizza", "preco": 40.0},
	{"nome": "Hambúrguer", "preco": 28.0},
	{"nome": "Sushi", "preco": 55.0},
	{"nome": "Refrigerante", "preco": 8.0},
	{"nome": "Sorvete", "preco": 15.0},
]

# --- Captcha ---
const CAPTCHA_ALVO := "🍔"
const CAPTCHA_OUTROS := ["🍕", "🍣", "🍦", "🥤", "🌭", "🍟", "🍩"]
const CAPTCHA_CELULAS := 9

# --- Barra de precisão ---
const BARRA_W := 500.0
const BARRA_H := 36.0
const ZONA_W := 80.0
const PONTEIRO_W := 8.0
const VELOCIDADE_INICIAL := 350.0
const AUMENTO_VELOCIDADE := 1.25
const MAX_TENTATIVAS := 3

var carrinho: Dictionary = {}  # nome -> quantidade
var _etapa: Etapa = Etapa.LOJA
var _fechando := false

# UI - loja
var _loja: HBoxContainer
var _lista_carrinho: VBoxContainer
var _label_total: Label
var _botao_pedir: Button
var _status: Label

# UI - captcha
var _captcha_box: VBoxContainer
var _captcha_instrucao: Label
var _captcha_grid: GridContainer
var _captcha_botoes: Array[Button] = []
var _captcha_eh_alvo: Array[bool] = []

# UI - pagamento
var _pagamento_box: VBoxContainer
var _pag_total: Label
var _pag_tentativas: Label
var _zona: ColorRect
var _ponteiro: ColorRect
var _velocidade := VELOCIDADE_INICIAL
var _direcao := 1
var _pag_ativo := false
var _tentativas_restantes := MAX_TENTATIVAS


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	_montar_ui()
	_atualizar_carrinho()
	_mostrar_etapa(Etapa.LOJA)


# ---------------------------------------------------------------------------
# MONTAGEM DA UI
# ---------------------------------------------------------------------------
func _montar_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	# Fundo escuro (também bloqueia cliques no jogo atrás)
	var fundo := ColorRect.new()
	fundo.color = Color(0.03, 0.05, 0.08, 0.92)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fundo)

	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centro)

	# "Janela" do site/app
	var janela := PanelContainer.new()
	janela.custom_minimum_size = Vector2(720, 420)
	centro.add_child(janela)

	var margem := MarginContainer.new()
	for lado in ["left", "right", "top", "bottom"]:
		margem.add_theme_constant_override("margin_" + lado, 12)
	janela.add_child(margem)

	var raiz := VBoxContainer.new()
	raiz.add_theme_constant_override("separation", 10)
	margem.add_child(raiz)

	# Barra de título
	var barra := HBoxContainer.new()
	raiz.add_child(barra)
	var titulo := Label.new()
	titulo.text = "🍔 PedeAí - Delivery"
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barra.add_child(titulo)
	var btn_fechar := Button.new()
	btn_fechar.text = "X"
	btn_fechar.pressed.connect(fechar)
	barra.add_child(btn_fechar)

	raiz.add_child(HSeparator.new())

	_montar_loja(raiz)
	_montar_captcha(raiz)
	_montar_pagamento(raiz)

	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	raiz.add_child(_status)


func _montar_loja(raiz: VBoxContainer) -> void:
	# Conteúdo: cardápio (esquerda) | carrinho (direita)
	_loja = HBoxContainer.new()
	_loja.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_loja.add_theme_constant_override("separation", 20)
	raiz.add_child(_loja)

	# --- Cardápio ---
	var col_menu := VBoxContainer.new()
	col_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_loja.add_child(col_menu)
	var lbl_menu := Label.new()
	lbl_menu.text = "Cardápio"
	col_menu.add_child(lbl_menu)

	for item in CARDAPIO:
		var linha := HBoxContainer.new()
		var nome := Label.new()
		nome.text = "%s - R$ %.2f" % [item.nome, item.preco]
		nome.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		linha.add_child(nome)
		var btn := Button.new()
		btn.text = "+"
		btn.pressed.connect(_adicionar.bind(item.nome))
		linha.add_child(btn)
		col_menu.add_child(linha)

	# --- Carrinho ---
	var col_carrinho := VBoxContainer.new()
	col_carrinho.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_loja.add_child(col_carrinho)
	var lbl_carrinho := Label.new()
	lbl_carrinho.text = "Seu pedido"
	col_carrinho.add_child(lbl_carrinho)

	_lista_carrinho = VBoxContainer.new()
	_lista_carrinho.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col_carrinho.add_child(_lista_carrinho)

	_label_total = Label.new()
	col_carrinho.add_child(_label_total)

	_botao_pedir = Button.new()
	_botao_pedir.text = "Finalizar pedido"
	_botao_pedir.pressed.connect(_finalizar)
	col_carrinho.add_child(_botao_pedir)


func _montar_captcha(raiz: VBoxContainer) -> void:
	_captcha_box = VBoxContainer.new()
	_captcha_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_captcha_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_captcha_box.add_theme_constant_override("separation", 8)
	raiz.add_child(_captcha_box)

	var titulo := Label.new()
	titulo.text = "🔒 Verificação de segurança"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_captcha_box.add_child(titulo)

	_captcha_instrucao = Label.new()
	_captcha_instrucao.text = "Selecione todas as imagens com %s" % CAPTCHA_ALVO
	_captcha_instrucao.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_captcha_box.add_child(_captcha_instrucao)

	_captcha_grid = GridContainer.new()
	_captcha_grid.columns = 3
	_captcha_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_captcha_grid.add_theme_constant_override("h_separation", 6)
	_captcha_grid.add_theme_constant_override("v_separation", 6)
	_captcha_box.add_child(_captcha_grid)

	var botoes := HBoxContainer.new()
	botoes.alignment = BoxContainer.ALIGNMENT_CENTER
	botoes.add_theme_constant_override("separation", 10)
	_captcha_box.add_child(botoes)

	var btn_voltar := Button.new()
	btn_voltar.text = "Voltar"
	btn_voltar.pressed.connect(_mostrar_etapa.bind(Etapa.LOJA))
	botoes.add_child(btn_voltar)

	var btn_verificar := Button.new()
	btn_verificar.text = "Verificar"
	btn_verificar.pressed.connect(_verificar_captcha)
	botoes.add_child(btn_verificar)


func _montar_pagamento(raiz: VBoxContainer) -> void:
	_pagamento_box = VBoxContainer.new()
	_pagamento_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pagamento_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_pagamento_box.add_theme_constant_override("separation", 14)
	raiz.add_child(_pagamento_box)

	var titulo := Label.new()
	titulo.text = "💳 Pagamento"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pagamento_box.add_child(titulo)

	_pag_total = Label.new()
	_pag_total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pagamento_box.add_child(_pag_total)

	var dica := Label.new()
	dica.text = "Aperte o botão (ou a tecla de interação) quando o ponteiro estiver na zona verde!"
	dica.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pagamento_box.add_child(dica)

	# Barra de precisão (Control "solto": filhos posicionados manualmente)
	var barra := Control.new()
	barra.custom_minimum_size = Vector2(BARRA_W, BARRA_H)
	barra.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_pagamento_box.add_child(barra)

	var barra_fundo := ColorRect.new()
	barra_fundo.color = Color(0.25, 0.25, 0.3)
	barra_fundo.size = Vector2(BARRA_W, BARRA_H)
	barra_fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barra.add_child(barra_fundo)

	_zona = ColorRect.new()
	_zona.color = Color(0.2, 0.8, 0.3)
	_zona.size = Vector2(ZONA_W, BARRA_H)
	_zona.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barra.add_child(_zona)

	_ponteiro = ColorRect.new()
	_ponteiro.color = Color(1, 1, 1)
	_ponteiro.size = Vector2(PONTEIRO_W, BARRA_H)
	_ponteiro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barra.add_child(_ponteiro)

	_pag_tentativas = Label.new()
	_pag_tentativas.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pagamento_box.add_child(_pag_tentativas)

	var btn_pagar := Button.new()
	btn_pagar.text = "Autorizar pagamento"
	btn_pagar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_pagar.focus_mode = Control.FOCUS_NONE
	btn_pagar.pressed.connect(_tentar_pagar)
	_pagamento_box.add_child(btn_pagar)


# ---------------------------------------------------------------------------
# CONTROLE DE ETAPAS
# ---------------------------------------------------------------------------
func _mostrar_etapa(etapa: Etapa) -> void:
	_etapa = etapa
	_loja.visible = etapa == Etapa.LOJA
	_captcha_box.visible = etapa == Etapa.CAPTCHA
	_pagamento_box.visible = etapa == Etapa.PAGAMENTO
	_pag_ativo = false
	_status.text = ""

	match etapa:
		Etapa.LOJA:
			_botao_pedir.disabled = false
		Etapa.CAPTCHA:
			_gerar_captcha()
		Etapa.PAGAMENTO:
			_iniciar_pagamento()


# ---------------------------------------------------------------------------
# CARRINHO
# ---------------------------------------------------------------------------
func _adicionar(nome: String) -> void:
	carrinho[nome] = carrinho.get(nome, 0) + 1
	_atualizar_carrinho()


func _remover(nome: String) -> void:
	carrinho[nome] -= 1
	if carrinho[nome] <= 0:
		carrinho.erase(nome)
	_atualizar_carrinho()


func _preco(nome: String) -> float:
	for item in CARDAPIO:
		if item.nome == nome:
			return item.preco
	return 0.0


func _total() -> float:
	var t := 0.0
	for nome in carrinho:
		t += _preco(nome) * carrinho[nome]
	return t


func _atualizar_carrinho() -> void:
	for filho in _lista_carrinho.get_children():
		filho.queue_free()

	for nome in carrinho:
		var linha := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = "%dx %s" % [carrinho[nome], nome]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		linha.add_child(lbl)
		var btn := Button.new()
		btn.text = "-"
		btn.pressed.connect(_remover.bind(nome))
		linha.add_child(btn)
		_lista_carrinho.add_child(linha)

	_label_total.text = "Total: R$ %.2f" % _total()


func _finalizar() -> void:
	if carrinho.is_empty():
		_status.text = "Seu carrinho está vazio!"
		return
	# Em vez de finalizar direto, agora passa pelo captcha
	_mostrar_etapa(Etapa.CAPTCHA)


# ---------------------------------------------------------------------------
# CAPTCHA
# ---------------------------------------------------------------------------
func _gerar_captcha() -> void:
	for filho in _captcha_grid.get_children():
		filho.queue_free()
	_captcha_botoes.clear()
	_captcha_eh_alvo.clear()

	# Sorteia quais células serão o alvo (2 a 4 hambúrgueres)
	var indices := range(CAPTCHA_CELULAS)
	indices.shuffle()
	var qtd_alvos := randi_range(2, 4)
	var alvos := indices.slice(0, qtd_alvos)

	for i in CAPTCHA_CELULAS:
		var eh_alvo := i in alvos
		_captcha_eh_alvo.append(eh_alvo)

		var btn := Button.new()
		btn.toggle_mode = true
		btn.custom_minimum_size = Vector2(72, 72)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 32)
		btn.text = CAPTCHA_ALVO if eh_alvo else CAPTCHA_OUTROS.pick_random()
		_captcha_grid.add_child(btn)
		_captcha_botoes.append(btn)


func _verificar_captcha() -> void:
	for i in CAPTCHA_CELULAS:
		if _captcha_botoes[i].button_pressed != _captcha_eh_alvo[i]:
			_gerar_captcha()  # novo desafio
			_status.text = "Captcha incorreto. Tente novamente!"
			return
	_mostrar_etapa(Etapa.PAGAMENTO)


# ---------------------------------------------------------------------------
# PAGAMENTO (BARRA DE PRECISÃO)
# ---------------------------------------------------------------------------
func _iniciar_pagamento() -> void:
	_tentativas_restantes = MAX_TENTATIVAS
	_velocidade = VELOCIDADE_INICIAL
	_direcao = 1
	_pag_total.text = "Total a pagar: R$ %.2f" % _total()
	_sortear_zona()
	_ponteiro.position.x = 0.0
	_atualizar_label_tentativas()
	_pag_ativo = true


func _sortear_zona() -> void:
	_zona.position.x = randf_range(40.0, BARRA_W - ZONA_W - 40.0)


func _atualizar_label_tentativas() -> void:
	_pag_tentativas.text = "Tentativas restantes: %d" % _tentativas_restantes


func _process(delta: float) -> void:
	if _etapa != Etapa.PAGAMENTO or not _pag_ativo:
		return

	_ponteiro.position.x += _velocidade * _direcao * delta
	var limite := BARRA_W - PONTEIRO_W
	if _ponteiro.position.x >= limite:
		_ponteiro.position.x = limite
		_direcao = -1
	elif _ponteiro.position.x <= 0.0:
		_ponteiro.position.x = 0.0
		_direcao = 1


func _unhandled_input(event: InputEvent) -> void:
	if _etapa != Etapa.PAGAMENTO or not _pag_ativo:
		return
	if InputMap.has_action("interact") and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_tentar_pagar()


func _tentar_pagar() -> void:
	if not _pag_ativo:
		return
	_pag_ativo = false

	var centro := _ponteiro.position.x + PONTEIRO_W / 2.0
	var acertou := centro >= _zona.position.x and centro <= _zona.position.x + ZONA_W

	if acertou:
		_status.text = "✅ Pagamento aprovado! Pedido enviado, chega em ~30 min."
		pedido_finalizado.emit(carrinho.duplicate(), _total())
		await get_tree().create_timer(1.5).timeout
		fechar()
		return

	_tentativas_restantes -= 1
	_atualizar_label_tentativas()

	if _tentativas_restantes <= 0:
		_status.text = "❌ Cartão recusado! Pagamento cancelado."
		await get_tree().create_timer(1.5).timeout
		if _fechando:
			return
		_mostrar_etapa(Etapa.LOJA)
		_status.text = "Pagamento cancelado. Tente de novo."
		return

	# Errou, mas ainda tem tentativas: fica mais rápido e a zona muda de lugar
	_status.text = "❌ Cartão recusado! Tente de novo."
	_velocidade *= AUMENTO_VELOCIDADE
	_sortear_zona()
	await get_tree().create_timer(0.6).timeout
	if _fechando:
		return
	_status.text = ""
	_pag_ativo = true


# ---------------------------------------------------------------------------
func fechar() -> void:
	if _fechando:
		return
	_fechando = true
	fechado.emit()
	queue_free()
