class_name Ficha
## Números de cada tropa e construção, lidos de dados/tropas.json e dados/construcoes.json. Esses
## arquivos saem do jogo web (ferramentas/exportar_do_jogo_web.js), que continua sendo a fonte do
## equilíbrio.

var tipo: String
var povo: String ## h Varograd, a Dorchaion, o Nogoons, v Velachia; vazio para criaturas neutras.
var vida: float
var dano_min: float
var dano_max: float
var tipo_dano: String ## n normal, p perfurante, m mágico, s cerco, h heroico
var recarga: float
var alcance: float
var alcance_min: float
var velocidade: float
var armadura: float
var tipo_armadura: String ## L leve, M média, H pesada, F fortificada, U heroica
var raio: float
var mana: float
var projetil: String
var area: float ## Raio do dano em área, ou 0.
var esquiva: float
var trabalhador: bool
var maquina: bool
var habilidade: String
var voa: bool ## Só atiradores, conjuradores e torres alcançam.
var invocada: bool ## Dura pouco, não deixa corpo e não conta nas perdas.
var polvora: bool ## Melhora com a Pólvora Granulada.
var furia: bool ## Ataca mais rápido quanto mais ferida.
var regenera := 0.35 ## Vida por segundo.
var roubo_de_vida: float ## Parte do dano que vira vida.
var heroi: bool
var habilidades: Array ## Dos heróis, a suprema por último.
var nivel_de_criatura: int ## Das neutras, de 1 a 9: quanto valem em ouro e experiência.
var saque: int ## Ouro por inimigo derrubado.
var atordoa: float ## Chance de atordoar a cada golpe.
var cabeca := 1.7 ## Altura da cabeça, para o retrato.
var estilo: int ## Animação do golpe, usada por shaders/modelo.gdshader.
var a_distancia: bool
var ouro: int ## Custo.
var madeira: int
var tempo: float ## Segundos para treinar ou erguer.
var suprimento: int ## O que a tropa ocupa, ou o que a construção fornece.
var nivel: int ## Nível da fortaleza exigido.

var predio := false
var papel: String ## hall, house, barr, altar, forge, tower, magic, ally1 ou ally2.
var lado: int ## Casas que a construção ocupa, de cada lado.
var requer: Array ## Construções que precisam existir antes.
var treina: Array ## Tropas que saem dela.
var visao: float ## Até onde a construção enxerga, em casas.

static var _todas := {}
static var _dano := {}
static var _precos := {}


static func de(qual: String) -> Ficha:
	if _todas.is_empty():
		_carregar()
	return _todas[qual]


## Construções de um povo, na ordem do arquivo.
static func construcoes(de_povo: String) -> Array:
	if _todas.is_empty():
		_carregar()
	return _todas.keys().filter(func(t: String) -> bool: return _todas[t].predio and _todas[t].povo == de_povo)


## O que o nível da fortaleza libera para um povo: tropas e construções.
static func liberadas(de_povo: String, no_nivel: int) -> Array:
	if _todas.is_empty():
		_carregar()
	return _todas.keys().filter(func(t: String) -> bool: return _todas[t].povo == de_povo and _todas[t].nivel == no_nivel)


## Preço de um nível da fortaleza ("niveis", 0 é o segundo nível), de uma melhoria da forja
## ("forja") ou da melhoria própria de cada povo ("propria"). Traz ouro, madeira e tempo.
static func preco(de_que: String, i := 0) -> Dictionary:
	if _todas.is_empty():
		_carregar()
	return _precos[de_que][i]


static func fator_dano(dano: String, contra: String) -> float:
	return _dano[dano][contra]


static func _carregar() -> void:
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://dados/tropas.json"))
	_dano = j.dano_por_armadura
	for t in j.tropas:
		_ler(t, j.tropas[t])
	j = JSON.parse_string(FileAccess.get_file_as_string("res://dados/construcoes.json"))
	for t in j.construcoes:
		var f := _ler(t, j.construcoes[t])
		f.predio = true
		f.raio = f.lado / 2.0
	_precos = {niveis = j.niveis, forja = j.forja, propria = [j.propria]}


static func _ler(t: String, o: Dictionary) -> Ficha:
	var f := Ficha.new()
	f.tipo = t
	for campo in o:
		if campo == "dano":
			f.dano_min = o.dano[0]
			f.dano_max = o.dano[1]
		else:
			f.set(campo, o[campo])
	f.a_distancia = f.alcance > 2.0
	_todas[t] = f
	return f
