class_name FalaCena
extends Resource

enum Lado { ESQUERDA, DIREITA }

@export_multiline var text: String = ""
@export var icon: Texture2D          # sprite/ícone de quem está falando
@export var lado: Lado = Lado.ESQUERDA
@export var voice_sound: AudioStream
@export var pitch_variation: float = 0.1
@export var chars_per_second: float = 30.0
