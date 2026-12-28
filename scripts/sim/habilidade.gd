class_name Habilidade
## Números de uma habilidade de herói, lidos de dados/habilidades.json, que sai do jogo web. O que
## cada uma faz está em Herois.

var nome: String
var modo: String ## alvo, ponto, propria (em volta de quem usa) ou aura, que vale sempre.
var mana: float
var recarga: float
var alcance: float
var raio: float
var suprema: bool ## Só no nível 6, e com um nível só.
var valores: Array ## Dano, cura ou porcentagem em cada nível.
var uso: String ## Quando a IA usa: inimigo, em_volta, luta, aliados, area ou fuga.
var aura: Array ## Até dois efeitos: [tipo, valor em cada nível].

static var _todas := {}
static var _experiencia: Array


static func de(qual: String) -> Habilidade:
	_carregar()
	return _todas[qual]


static func todas() -> Array:
	_carregar()
	return _todas.keys()


## Dano, cura ou porcentagem da habilidade no nível, ou zero se não tem.
static func valor_de(qual: String, nivel: int) -> float:
	_carregar()
	return _todas[qual].valores[nivel - 1] if _todas.has(qual) and _todas[qual].valores else 0.0


## Experiência total que leva ao nível seguinte.
static func experiencia(nivel: int) -> float:
	_carregar()
	return _experiencia[nivel]


static func _carregar() -> void:
	if _todas:
		return
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://dados/habilidades.json"))
	_experiencia = j.experiencia
	for k in j.habilidades:
		var h := Habilidade.new()
		h.nome = k
		for campo in j.habilidades[k]:
			h.set(campo, j.habilidades[k][campo])
		_todas[k] = h


func niveis() -> int:
	return 1 if suprema else 3
