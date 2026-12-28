class_name Item
## O que cada item de herói dá, lido de dados/itens.json, que sai do jogo web. O mesmo arquivo diz
## quais criaturas há em cada tipo de acampamento e o que cada um pode deixar cair.

const VAGAS := 6 ## Quantos um herói carrega.
const RECARGA := 3.0 ## Segundos entre usar um item e outro.
const RAIO_DA_CURA := 8.0

var tipo: String
var cargas := 0 ## Dos que se gastam ao usar; 0 para os que valem só por estar na bolsa.
var cura := 0.0
var cura_em_volta := false ## Cura também as tropas aliadas por perto.
var da_mana := 0.0
var dano := 0.0
var armadura := 0.0
var vida := 0.0
var mana := 0.0
var regenera_mana := 0.0 ## Por segundo.
var velocidade := 0.0 ## 0,15 é 15% mais rápido.

static var _acampamentos: Array ## Tipo de acampamento -> criaturas.
static var _quedas: Array
static var _todos := {}


static func de(qual: String) -> Item:
	_carregar()
	return _todos[qual]


static func todos() -> Array:
	_carregar()
	return _todos.keys()


static func criaturas(acampamento: int) -> Array:
	_carregar()
	return _acampamentos[acampamento]


## O que pode cair de um acampamento. Os dois do meio têm os mesmos itens.
static func quedas(acampamento: int) -> Array:
	_carregar()
	return _quedas[clampi(acampamento - (1 if acampamento > 1 else 0), 0, 3)]


static func _carregar() -> void:
	if _todos:
		return
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://dados/itens.json"))
	_acampamentos = j.acampamentos
	_quedas = j.quedas
	for k in j.itens:
		var i := Item.new()
		i.tipo = k
		for campo in j.itens[k]:
			i.set(campo, j.itens[k][campo])
		_todos[k] = i
