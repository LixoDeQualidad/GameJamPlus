extends Control
signal fechado
var _fechando := false
signal todos_emails_lidos   # NOVO
var _sinal_emitido := false

var emails = [
	{
		"de": "Clínica Vida Plena",
		"assunto": "Sua consulta de quinta-feira",
		"corpo": "Olá, Dante. Notamos que esta é a terceira sessão não comparecida. Entendemos que cada pessoa tem seu tempo. Seu horário continua reservado. Responda este e-mail com 'sim' para confirmar.",
		"lido": false
	},
	{
		"de": "Marcos (RH)",
		"assunto": "Retorno gradual",
		"corpo": "Dante, seu afastamento termina dia 20. Se precisar de mais tempo, basta apresentar um novo laudo. Não há pressa da nossa parte. A equipe mandou um abraço, e deixamos sua mesa do jeito que estava.",
		"lido": false
	},
	{
		"de": "Calendário",
		"assunto": "Lembrete",
		"corpo": "Seu evento 'Aniversário da Lola' está chegando",
		"lido": false
	}
	# 👉 ADICIONE SEUS EMAILS AQUI, seguindo o mesmo formato
]

func _ready():
	%Lista.item_selected.connect(_ao_selecionar_email)
	_atualizar_lista()
	$BtnFechar.pressed.connect(fechar)

func _atualizar_lista():
	%Lista.clear()
	for e in emails:
		var prefixo = "" if e["lido"] else "● "
		%Lista.add_item(prefixo + e["assunto"])

func _ao_selecionar_email(indice: int):
	var e = emails[indice]
	%Assunto.text = e["assunto"]
	%Remetente.text = "De: " + e["de"]
	%Corpo.text = e["corpo"]
	e["lido"] = true
	_atualizar_lista()
	_verificar_todos_lidos()   # NOVO

func _verificar_todos_lidos() -> void:
	if _sinal_emitido:
		return
	for e in emails:
		if not e["lido"]:
			return
	_sinal_emitido = true
	todos_emails_lidos.emit()

func fechar() -> void:
	if _fechando:
		return
	_fechando = true
	fechado.emit()
	queue_free()
