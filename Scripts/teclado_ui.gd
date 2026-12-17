extends CanvasLayer

signal tecla_pressionada(indice: int)
signal fechado
signal ritmo_terminou(pontos: int, precisao: float)
signal ritmo_venceu

@export var semitom_inicial := -24.0
@export var semitons_por_tecla := 1.0
@export var pausar_jogo := true

@export_group("Ritmo")
@export var modo_ritmo := true
@export var atraso_inicial := 2.5          # segundos até a 1ª nota chegar na tecla
@export var velocidade_queda := 380.0      # pixels por segundo
@export var janela_perfeito := 0.08
@export var janela_bom := 0.18
@export var precisao_minima := 0.6         # % de acertos para "vencer"

# Guarda qual música toca na próxima vez que o teclado abrir (vale para o jogo todo)
static var proxima_musica := 0

# Notas: [nome, duração em batidas de semínima]. "R" = pausa.
# base = nota que fica na Tecla01 (as outras vêm em semitons acima).
const MUSICAS := [
	{
		
		"bpm": 80.0,
		"base": "C4",
		"notas": [
			["G4", 0.75], ["F#4", 0.75], ["G4", 2.5],
			["G4", 0.75], ["F#4", 0.75], ["G4", 2.5],
			["G4", 0.75], ["F#4", 0.75], ["E4", 1.5], ["D4", 0.5], ["D4", 0.5],
			["R", 2.0], ["R", 0.5], ["C4", 1.0], ["D4", 0.5],
			["E4", 2.0], ["R", 0.5], ["E4", 1.0], ["G4", 0.5],
			["A4", 2.0], ["R", 0.5], ["G4", 1.0], ["A4", 0.5],
			["B4", 4.0],   
		],
	},
	{
		
		"bpm": 40.0,
		"base": "Bb3",
		"notas": [
			# Compasso 1 (D)
			["D4", 0.25], ["D4", 0.25], ["D5", 0.5], ["A4", 0.5], ["R", 0.25], ["Ab4", 0.25],
			["R", 0.25], ["G4", 0.5], ["F4", 0.5], ["D4", 0.25], ["F4", 0.25], ["G4", 0.25],
			# Compasso 2 (C)
			["C4", 0.25], ["C4", 0.25], ["D5", 0.5], ["A4", 0.5], ["R", 0.25], ["Ab4", 0.25],
			["R", 0.25], ["G4", 0.5], ["F4", 0.5], ["D4", 0.25], ["F4", 0.25], ["G4", 0.25],
			# Compasso 3 (B natural)
			["B3", 0.25], ["B3", 0.25], ["D5", 0.5], ["A4", 0.5], ["R", 0.25], ["Ab4", 0.25],
			["R", 0.25], ["G4", 0.5], ["F4", 0.5], ["D4", 0.25], ["F4", 0.25], ["G4", 0.25],
			# Compasso 4 (Bb)
			["Bb3", 0.25], ["Bb3", 0.25], ["D5", 0.5], ["A4", 0.5], ["R", 0.25], ["Ab4", 0.25],
			["R", 0.25], ["G4", 0.5], ["F4", 0.5], ["D4", 0.25], ["F4", 0.25], ["G4", 0.25],
		],
	},
]

# Layout de piano no teclado do PC: Z=C, S=C#, X=D, D=D#, C=E, V=F, G=F#, B=G, H=G#, N=A, J=A#, M=B
const TECLAS_PC := [KEY_Z, KEY_S, KEY_X, KEY_D, KEY_C, KEY_V, KEY_G, KEY_B, KEY_H, KEY_N, KEY_J, KEY_M]

@onready var teclas: Control = $Teclado/Teclas
@onready var som: AudioStreamPlayer = $Som

var botoes: Array[Button] = []
var musica_atual := 0

# --- estado do ritmo ---
var notas: Array[Dictionary] = []
var camada: Control
var label_pontos: Label
var label_feedback: Label
var tween_fb: Tween
var y_alvo := 0.0
var tempo_musica := 0.0
var ultima_nota := 0.0
var rodando := false
var finalizado := false
var pontos := 0
var combo := 0
var perfeitos := 0
var bons := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if pausar_jogo:
		get_tree().paused = true

	var indice := 0
	for botao in teclas.get_children():
		if botao is Button:
			botoes.append(botao)
			botao.pressed.connect(_on_tecla.bind(indice))
			indice += 1

	# Escolhe a música desta abertura e já deixa a próxima preparada
	musica_atual = proxima_musica % MUSICAS.size()
	proxima_musica = (musica_atual + 1) % MUSICAS.size()

	if modo_ritmo:
		_iniciar_ritmo()


# ---------------------------------------------------------------- NOTAS

# "C4" -> 0, "D4" -> 2, "Bb3" -> -2, "F#4" -> 6 (semitons a partir de C4)
func _semitom(nome: String) -> int:
	var letras := {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
	var s: int = letras[nome[0]]
	var i := 1
	if nome[i] == "#":
		s += 1
		i += 1
	elif nome[i] == "b":
		s -= 1
		i += 1
	var oitava := int(nome.substr(i))
	return s + (oitava - 4) * 12


# Se a nota não cabe no teclado, move de oitava até caber
func _ajustar_ao_teclado(indice: int) -> int:
	var n := botoes.size()
	if n <= 0:
		return 0
	while indice < 0:
		indice += 12
	while indice >= n and indice - 12 >= 0:
		indice -= 12
	return clampi(indice, 0, n - 1)


# ---------------------------------------------------------------- RITMO

func _iniciar_ritmo() -> void:
	await get_tree().process_frame   # espera o layout dos botões ficar pronto
	_limpar_ritmo()

	camada = Control.new()
	camada.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(camada)
	y_alvo = botoes[0].global_position.y
	_criar_hud()

	var musica: Dictionary = MUSICAS[musica_atual]
	var melodia: Array = musica["notas"]
	var bpm: float = musica["bpm"]
	var base: int = _semitom(musica["base"])
	var duracao_batida := 60.0 / bpm

	var t := 0.0
	for item in melodia:
		var nome: String = item[0]
		var dur: float = float(item[1]) * duracao_batida
		if nome != "R":
			var indice := _ajustar_ao_teclado(_semitom(nome) - base)
			notas.append(_criar_nota(indice, t))
			ultima_nota = t
		t += dur

	tempo_musica = -atraso_inicial
	pontos = 0
	combo = 0
	perfeitos = 0
	bons = 0
	finalizado = false
	rodando = true
	_atualizar_hud()
	_feedback("Prepare-se!" , Color.WHITE)


func _limpar_ritmo() -> void:
	if tween_fb:
		tween_fb.kill()
	if camada:
		camada.queue_free()
		camada = null
	notas.clear()


func _criar_nota(indice: int, tempo: float) -> Dictionary:
	var botao := botoes[indice]
	var r := ColorRect.new()
	r.color = Color(0.3, 0.8, 1.0)
	r.size = Vector2(botao.size.x * 0.8, 24)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.visible = false
	camada.add_child(r)
	r.global_position = Vector2(botao.global_position.x + botao.size.x * 0.1, -100)
	return {"tempo": tempo, "indice": indice, "no": r, "estado": 0}   # 0 pendente, 1 acertou, 2 errou


func _criar_hud() -> void:
	label_pontos = Label.new()
	label_pontos.position = Vector2(20, 20)
	label_pontos.add_theme_font_size_override("font_size", 28)
	camada.add_child(label_pontos)

	label_feedback = Label.new()
	label_feedback.size = Vector2(get_viewport().get_visible_rect().size.x, 80)
	label_feedback.position = Vector2(0, 70)
	label_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_feedback.add_theme_font_size_override("font_size", 36)
	camada.add_child(label_feedback)


func _atualizar_hud() -> void:
	label_pontos.text = "Pontos: %d   Combo: %d" % [pontos, combo]


func _feedback(texto: String, cor: Color) -> void:
	label_feedback.text = texto
	label_feedback.modulate = cor
	if tween_fb:
		tween_fb.kill()
	tween_fb = create_tween()
	tween_fb.tween_property(label_feedback, "modulate:a", 0.0, 0.6)


func _process(delta: float) -> void:
	if not rodando:
		return
	tempo_musica += delta

	for n in notas:
		if n.estado != 0:
			continue
		var no: ColorRect = n.no
		var tempo_nota: float = n.tempo
		var y: float = y_alvo - (tempo_nota - tempo_musica) * velocidade_queda - no.size.y * 0.5
		no.global_position.y = y
		no.visible = y > -no.size.y
		if tempo_musica > tempo_nota + janela_bom:
			_nota_perdida(n)

	if tempo_musica > ultima_nota + 1.0:
		_terminar()


func _tentar_acertar(indice: int) -> void:
	var melhor: Dictionary = {}
	var melhor_dif := INF
	for n in notas:
		if n.estado != 0 or n.indice != indice:
			continue
		var dif: float = absf(float(n.tempo) - tempo_musica)
		if dif <= janela_bom and dif < melhor_dif:
			melhor = n
			melhor_dif = dif

	if melhor.is_empty():
		if tempo_musica > -janela_bom:   # tecla sem nota por perto
			combo = 0
			_feedback("Errou!", Color.INDIAN_RED)
			_atualizar_hud()
		return

	melhor.estado = 1
	var perfeito := melhor_dif <= janela_perfeito
	combo += 1
	if perfeito:
		perfeitos += 1
	else:
		bons += 1
	pontos += (100 if perfeito else 50) * (1 + int(combo / 10.0))
	_feedback("Perfeito!" if perfeito else "Bom!", Color.LIME_GREEN if perfeito else Color.YELLOW)
	_atualizar_hud()
	_apagar_nota(melhor, Color.LIME_GREEN if perfeito else Color.YELLOW)


func _nota_perdida(n: Dictionary) -> void:
	n.estado = 2
	combo = 0
	_feedback("Perdeu!", Color.INDIAN_RED)
	_atualizar_hud()
	_apagar_nota(n, Color.INDIAN_RED)


func _apagar_nota(n: Dictionary, cor: Color) -> void:
	var no: ColorRect = n.no
	no.color = cor
	var tw := create_tween()
	tw.tween_property(no, "modulate:a", 0.0, 0.25)
	tw.tween_callback(no.queue_free)


func _terminar() -> void:
	rodando = false
	finalizado = true
	var precisao := float(perfeitos + bons) / maxi(notas.size(), 1)
	var venceu := precisao >= precisao_minima
	if tween_fb:
		tween_fb.kill()
	label_feedback.modulate = Color.WHITE
	label_feedback.text = "%s\nPrecisão: %d%%  |  Pontos: %d\nR = recomeçar   ESC = sair" % [
		"Muito bem!" if venceu else "Tente de novo!", int(precisao * 100.0), pontos]
	ritmo_terminou.emit(pontos, precisao)
	if venceu:
		ritmo_venceu.emit()


# ---------------------------------------------------------------- TECLAS / SOM

func _on_tecla(indice: int) -> void:
	_tocar_nota(indice)
	_piscar_tecla(indice)
	tecla_pressionada.emit(indice)
	if rodando:
		_tentar_acertar(indice)


func _tocar_nota(indice: int) -> void:
	if som.stream:
		var nota := AudioStreamPlayer.new()
		nota.stream = som.stream
		nota.volume_db = som.volume_db
		nota.bus = som.bus
		nota.pitch_scale = pow(2.0, (semitom_inicial + indice * semitons_por_tecla) / 12.0)
		nota.finished.connect(nota.queue_free)
		add_child(nota)
		nota.play()


func _piscar_tecla(indice: int) -> void:
	var botao := botoes[indice]
	var tw := create_tween()
	tw.tween_property(botao, "modulate", Color(1.4, 1.4, 0.6), 0.05)
	tw.tween_property(botao, "modulate", Color.WHITE, 0.15)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var i := TECLAS_PC.find(event.physical_keycode)
		if i != -1 and i < botoes.size():
			_on_tecla(i)
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode == KEY_R and finalizado:
			_iniciar_ritmo()
			get_viewport().set_input_as_handled()
			return

	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):   # ESC
		fechar()
		get_viewport().set_input_as_handled()


func fechar() -> void:
	if pausar_jogo:
		get_tree().paused = false
	fechado.emit()
	queue_free()
