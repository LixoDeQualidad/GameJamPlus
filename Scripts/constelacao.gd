extends Control

signal completa(nome: String)
signal errou

@export var textura_estrela: Texture2D          # arraste estrela.png
@export var tamanho_estrela := Vector2(48, 48)
@export var mostrar_proxima := false            # true = círculo na próxima estrela (modo fácil)
@export var modo_editor := false                # true = clique para descobrir coordenadas

# "estrelas": posições em proporção da tela (0 a 1)
# "ordem": sequência de índices que o jogador deve clicar (pode repetir)
const CONSTELACOES := [
	{
		"nome": "Cassiopeia",
		"estrelas": [
			Vector2(0.25, 0.35), Vector2(0.38, 0.62), Vector2(0.50, 0.40),
			Vector2(0.62, 0.66), Vector2(0.76, 0.38),
		],
		"ordem": [0, 1, 2, 3, 4],
	},
	{
		"nome": "Ursa Maior",
		"estrelas": [
			Vector2(0.14, 0.62), Vector2(0.27, 0.54), Vector2(0.39, 0.50),
			Vector2(0.50, 0.44), Vector2(0.55, 0.64), Vector2(0.74, 0.66),
			Vector2(0.78, 0.46),
		],
		"ordem": [0, 1, 2, 3, 4, 5, 6, 3],   # volta à 3 para fechar a "caçamba"
	},
	{
	"nome": "Perseu",   # troque pelo nome que quiser
	"estrelas": [
		Vector2(0.62, 0.07), Vector2(0.55, 0.22), Vector2(0.46, 0.30),
		Vector2(0.39, 0.59), Vector2(0.40, 0.90), Vector2(0.63, 0.55),
	],
	"ordem": [4, 3, 2, 1, 0, 1, 5],
},
]

var atual: Dictionary = {}
var passo := 0
var ativo := false
var hover := -1
var cliques_editor: Array[Vector2] = []


func iniciar(indice := -1) -> void:
	if indice < 0 or indice >= CONSTELACOES.size():
		indice = randi() % CONSTELACOES.size()
	atual = CONSTELACOES[indice]
	passo = 0
	hover = -1
	ativo = true
	queue_redraw()


# Quadrado centralizado onde as proporções (0 a 1) são mapeadas, para caber
# dentro do círculo da lente (raio = 40% da altura, igual ao shader da máscara)
func _area() -> Rect2:
	var lado := size.y * 0.8
	return Rect2((size - Vector2(lado, lado)) / 2.0, Vector2(lado, lado))


func _pos(i: int) -> Vector2:
	var estrelas: Array = atual["estrelas"]
	var p: Vector2 = estrelas[i]
	var area := _area()
	return area.position + p * area.size


func _estrela_em(p: Vector2) -> int:
	var estrelas: Array = atual["estrelas"]
	var raio := tamanho_estrela.x * 0.6
	for i in estrelas.size():
		if p.distance_to(_pos(i)) <= raio:
			return i
	return -1


func _gui_input(event: InputEvent) -> void:
	if not ativo:
		return

	# Modo editor: cada clique imprime a coordenada no painel Output
	if modo_editor:
		if event is InputEventMouseButton and event.pressed \
				and event.button_index == MOUSE_BUTTON_LEFT:
			var clique := event as InputEventMouseButton
			var area := _area()
			var p: Vector2 = ((clique.position - area.position) / area.size).snapped(Vector2(0.01, 0.01))
			cliques_editor.append(p)
			print("Vector2(%.2f, %.2f)," % [p.x, p.y])
			queue_redraw()
		return

	if event is InputEventMouseMotion:
		var h := _estrela_em(event.position)
		if h != hover:
			hover = h
			queue_redraw()

	elif event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		var i := _estrela_em(event.position)
		if i == -1:
			return
		var ordem: Array = atual["ordem"]
		if i == ordem[passo]:
			passo += 1
			queue_redraw()
			if passo >= ordem.size():
				ativo = false
				completa.emit(atual["nome"])
		else:
			passo = 0
			queue_redraw()
			errou.emit()


func _draw() -> void:
	var fonte := ThemeDB.fallback_font
	var dourado := Color(1.0, 0.9, 0.5)
	var apagada := Color(0.7, 0.8, 1.0)

	# --- Modo editor: só mostra os pontos clicados ---
	if modo_editor:
		for k in cliques_editor.size():
			var p := _area().position + cliques_editor[k] * _area().size
			draw_circle(p, 6.0, Color.RED)
			draw_string(fonte, p + Vector2(10, -10), str(k),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
		return

	if atual.is_empty():
		return

	var estrelas: Array = atual["estrelas"]
	var ordem: Array = atual["ordem"]

	# Linhas já ligadas
	for k in range(passo - 1):
		draw_line(_pos(ordem[k]), _pos(ordem[k + 1]), dourado, 3.0, true)

	# Quais estrelas já foram clicadas e qual o número de cada uma
	var acesas := {}
	for k in passo:
		acesas[ordem[k]] = true

	var numero := {}
	for k in ordem.size():
		if not numero.has(ordem[k]):
			numero[ordem[k]] = k + 1

	# Estrelas
	for i in estrelas.size():
		var cor := dourado if acesas.has(i) else apagada
		var tam := tamanho_estrela * (1.25 if i == hover else 1.0)
		var centro := _pos(i)

		if textura_estrela:
			draw_texture_rect(textura_estrela, Rect2(centro - tam / 2.0, tam), false, cor)
		else:
			draw_circle(centro, tam.x * 0.2, cor)

		if mostrar_proxima and passo < ordem.size() and i == ordem[passo]:
			draw_arc(centro, tam.x * 0.75, 0.0, TAU, 32, Color.WHITE, 2.0, true)

		draw_string(fonte, centro + Vector2(tam.x * 0.5, -tam.y * 0.5),
			str(numero[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.85))
