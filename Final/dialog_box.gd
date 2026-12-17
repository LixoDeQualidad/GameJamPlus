extends CanvasLayer

signal dialogo_terminou

@onready var panel = $Panel
@onready var label = $Panel/Label
@onready var icone: TextureRect = $Panel/Icone
@onready var sound_player = $Panel/AudioStreamPlayer

@export var typing_speed := 0.03
@export var voice_sound: AudioStream
@export var tempo_apos_fala := 1.5  # segundos que a caixa fica visível depois da fala
@export var margem_icone := 16.0

var full_text := ""
var is_typing := false
var char_index := 0
var typing_id := 0


func _ready() -> void:
	# Funciona mesmo com o jogo pausado
	process_mode = Node.PROCESS_MODE_ALWAYS


# ---------- Fala usando FalaCena ----------

func set_line(line: FalaCena) -> void:
	_mostrar_icone(line.icon, line.lado)
	# Usa o som da fala; se estiver vazio, cai no voice_sound padrão da caixa
	var som: AudioStream = line.voice_sound if line.voice_sound else voice_sound
	var delay: float = 1.0 / maxf(line.chars_per_second, 1.0)
	_start_typing(line.text, som, line.pitch_variation, delay)


func _mostrar_icone(textura: Texture2D, lado: FalaCena.Lado) -> void:
	icone.texture = textura
	icone.visible = textura != null
	if lado == FalaCena.Lado.ESQUERDA:
		icone.position.x = margem_icone
	else:
		icone.position.x = panel.size.x - icone.size.x - margem_icone


# ---------- Fala simples (String), mantida para quem já usa ----------

func set_text(text: String):
	icone.hide()
	_start_typing(text, voice_sound, 0.05, typing_speed)


# ---------- Digitação (compartilhada) ----------

func _start_typing(text: String, som: AudioStream, pitch_var: float, delay: float) -> void:
	typing_id += 1
	var my_id := typing_id

	full_text = text
	label.text = ""
	char_index = 0
	is_typing = true

	sound_player.stop()
	sound_player.stream = som  # sem som, não repete a voz da fala anterior

	_type_text(my_id, pitch_var, delay)


func _type_text(my_id: int, pitch_var: float, delay: float):
	while char_index < full_text.length():
		if my_id != typing_id or not is_typing:
			return

		var c := full_text[char_index]
		label.text += c
		char_index += 1

		# Só toca som em caracteres "falados"
		if c != " " and c != "\n" and c != "," and c != "." and c != "!" and c != "?":
			sound_player.pitch_scale = randf_range(1.0 - pitch_var, 1.0 + pitch_var)
			sound_player.play()

		# O 2º argumento (true) faz o timer rodar mesmo com o jogo pausado
		await get_tree().create_timer(delay, true).timeout

	if my_id == typing_id:
		_finish_typing()


func skip_typing():
	typing_id += 1
	label.text = full_text
	_finish_typing()


func stop_typing():
	typing_id += 1
	_finish_typing()


# ---------- Usado pelo NPC ao encerrar o diálogo ----------

func stop_voice() -> void:
	typing_id += 1
	_finish_typing()


func _finish_typing():
	is_typing = false
	sound_player.stop()


# Mostra o texto, espera acabar e fecha sozinha
func falar_e_fechar(text: String) -> void:
	set_text(text)
	# Espera a digitação terminar
	while is_typing and is_inside_tree():
		await get_tree().process_frame
	if not is_inside_tree():
		return
	await get_tree().create_timer(tempo_apos_fala, true).timeout
	dialogo_terminou.emit()
	queue_free()
