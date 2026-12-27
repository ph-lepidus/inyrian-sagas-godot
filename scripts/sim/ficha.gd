class_name Ficha
## Números de cada tropa, lidos de dados/tropas.json. Esse arquivo sai do jogo web
## (ferramentas/exportar_do_jogo_web.js), que continua sendo a fonte do equilíbrio.

var tipo: String
var vida: float
var dano_min: float
var dano_max: float
var tipo_dano: String ## n normal, p perfurante, m mágico, s cerco
var recarga: float
var alcance: float
var alcance_min: float
var velocidade: float
var armadura: float
var tipo_armadura: String ## L leve, M média, H pesada, F fortificada
var raio: float
var mana: float
var projetil: String
var area: float ## Raio do dano em área, ou 0.
var esquiva: float
var trabalhador: bool
var maquina: bool
var habilidade: String
var estilo: int ## Animação do golpe, usada por shaders/modelo.gdshader.
var a_distancia: bool

static var _todas := {}
static var _dano := {}


static func de(qual: String) -> Ficha:
	if _todas.is_empty():
		_carregar()
	return _todas[qual]


## Tipos de tropa, na ordem do arquivo.
static func tipos() -> Array:
	if _todas.is_empty():
		_carregar()
	return _todas.keys()


static func fator_dano(dano: String, contra: String) -> float:
	return _dano[dano][contra]


static func _carregar() -> void:
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://dados/tropas.json"))
	_dano = j.dano_por_armadura
	for t in j.tropas:
		var o: Dictionary = j.tropas[t]
		var f := Ficha.new()
		f.tipo = t
		f.dano_min = o.dano[0]
		f.dano_max = o.dano[1]
		for campo in ["vida", "tipo_dano", "recarga", "alcance", "alcance_min", "velocidade", "armadura", "tipo_armadura", "raio", "mana", "projetil", "area", "esquiva", "trabalhador", "maquina", "habilidade"]:
			f.set(campo, o[campo])
		f.estilo = int(o.estilo)
		f.a_distancia = f.alcance > 2.0
		_todas[t] = f
