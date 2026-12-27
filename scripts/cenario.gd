class_name Cenario
extends Node3D
## Campo de provas da etapa 2: a vila de Varograd com um exército e, na mina do meio mais
## próxima, uma tropa rival. As construções são só cenário e obstáculo; ganham função na etapa 3.

const CONSTRUCOES := {b_h_forge = 3, b_h_tower = 2, b_h_barr = 4, b_h_ally1 = 4, b_h_house = 3, b_h_altar = 3, b_h_ally2 = 4, b_h_magic = 4}
const EXERCITO := {h_worker = 2, h_druz = 4, w_axe = 2, h_vityaz = 2, h_archer = 4, l_scout = 2, w_gun = 2, h_volkhv = 2, h_vedun = 2, l_witch = 2, h_porok = 1}
const GUARDA := {h_druz = 4, h_vityaz = 1, w_axe = 1, h_archer = 3, w_gun = 1, h_vedun = 1, h_volkhv = 1}
const REFORCO := {h_druz = 3, h_vityaz = 1, h_archer = 2, h_vedun = 1, h_volkhv = 1}
const ATAQUE := {h_druz = 3, w_axe = 1, h_vityaz = 1, h_archer = 2, l_scout = 1, h_volkhv = 1}
const LIMITE := 80 ## Tropas de cada lado.

@export var mapa: MapaVisual
@export var tropas: Tropas

var nomes_visiveis := false:
	set(v):
		nomes_visiveis = v
		for r: Label3D in _nomes:
			r.visible = v
var base: Vector2
var acampamento: Vector2
var reuniao: Vector2 ## Onde o exército começa e os reforços chegam.
var _frente: Vector2
var _nomes: Array[Label3D] = []
var _ocupadas := 0


## Marca minas e construções no mapa e põe os exércitos.
func comecar() -> void:
	var d := mapa.dados
	_ocupadas = 0
	for m in mapa.lugares_das_minas():
		_ocupar(m[0], m[1], 4)
	var b: Array = d.bases[0]
	base = Vector2(floorf(b[0]) + 0.5, floorf(b[1]) + 0.5)
	for c in _lugares():
		_ocupar(c[1], c[2], c[3])
	for m in d.meios:
		var p := Vector2(m[0], m[1])
		if m == d.meios[0] or p.distance_to(base) < acampamento.distance_to(base):
			acampamento = p
	acampamento -= (acampamento - base).normalized() * 5.0 # entre a mina e a base
	_achar_reuniao()
	_por_tropas(EXERCITO, Tropas.JOGADOR, reuniao, _frente)
	_por_tropas(GUARDA, Tropas.RIVAL, acampamento, (reuniao - acampamento).normalized())


## Fora do anel de construções, no caminho de quem sai para o acampamento rival. Entre 13 e 21 de
## distância da base, fica com o trecho mais limpo de árvores.
func _achar_reuniao() -> void:
	var c := tropas.sim.caminhos
	var saida := c.livre_perto(base.x, base.y + 4.0)
	var alvo := c.livre_perto(acampamento.x, acampamento.y)
	var rota := c.achar(saida[0], saida[1], alvo[0], alvo[1])
	var p := Vector2(saida[0], saida[1])
	var menos := INF
	reuniao = p
	_frente = Vector2.DOWN
	for i in rota.size() / 2:
		var q := Vector2(rota[i * 2], rota[i * 2 + 1])
		var rumo := p.direction_to(q)
		while p.distance_to(q) > 0.5:
			p += rumo * 0.5
			var longe := p.distance_to(base)
			if longe > 21.0:
				return
			if longe > 13.0:
				var n := _arvores_em_volta(p)
				if n < menos:
					menos = n
					reuniao = p
					_frente = rumo


## Conta até mais longe ao sul, porque as árvores de lá ficam na frente da câmera.
func _arvores_em_volta(p: Vector2) -> float:
	const N := GeradorMapa.N
	var n := 0.0
	for z in range(maxi(0, int(p.y) - 4), mini(N, int(p.y) + 9)):
		for x in range(maxi(0, int(p.x) - 5), mini(N, int(p.x) + 6)):
			if mapa.dados.arvores[z * N + x]:
				n += 1.0
	return n


func _ocupar(x: float, z: float, lado: int) -> void:
	_ocupadas += 1
	# Número próprio: quem está dentro de uma pode sair, mas ninguém passa de uma para outra.
	tropas.sim.caminhos.ocupar(x, z, lado, 100 + _ocupadas)


## [modelo, x, z, lado] de cada construção. A mina fica na direção a0 e há um bosque a 1,35 rad de
## cada lado dela: duas construções pequenas cabem entre a mina e os bosques, as outras ocupam o
## lado livre.
func _lugares() -> Array:
	var mina: Array = mapa.dados.minas[0]
	var a0 := atan2(mina[1] - base.y, mina[0] - base.x)
	var l := [["b_h_hall", base.x, base.y, 5]]
	var i := 0
	for nome in CONSTRUCOES:
		var a: float = a0 + ([-0.68, 0.68][i] if i < 2 else 1.78 + (TAU - 3.56) * (i - 2) / 5.0)
		# Alinha às casas do mapa: lado ímpar tem o centro no meio de uma casa.
		var meia := 0.5 if CONSTRUCOES[nome] % 2 else 0.0
		l.append([nome, roundf(base.x + cos(a) * 9.6 - meia) + meia, roundf(base.y + sin(a) * 9.6 - meia) + meia, CONSTRUCOES[nome]])
		i += 1
	return l


## Refaz os modelos das construções, também quando só a paisagem muda.
func montar() -> void:
	_nomes.clear()
	for f in get_children():
		remove_child(f)
		f.queue_free()
	for c in _lugares():
		var raio: float = c[3] / 2.0
		var peca := Modelos.criar(c[0], Vector3(c[1], mapa.assento(c[1], c[2], raio), c[2]), 0.0, Tropas.CORES[Tropas.JOGADOR])
		add_child(peca)
		var r := Label3D.new()
		r.text = c[0] # a chave de tradução; o Label3D traduz sozinho
		r.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		r.no_depth_test = true
		r.fixed_size = true
		r.pixel_size = 0.0011
		r.font_size = 26
		r.outline_size = 10
		r.position.y = peca.mesh.get_aabb().end.y + 0.25
		r.visible = nomes_visiveis
		peca.add_child(r)
		_nomes.append(r)


## Põe as tropas em fileiras de 6, em volta do ponto e viradas para "frente".
func _por_tropas(quais: Dictionary, dono: int, centro: Vector2, frente: Vector2) -> Array[Unidade]:
	var novas: Array[Unidade] = []
	var vagas := LIMITE - tropas.contar(dono)
	var lado := frente.orthogonal()
	for tipo in quais:
		for k in quais[tipo]:
			if novas.size() >= vagas:
				return novas
			var i := novas.size()
			var p := centro + lado * ((i % 6 - 2.5) * 1.5) - frente * (floorf(i / 6.0) * 1.5 - 2.0)
			var livre := tropas.sim.caminhos.livre_perto(p.x, p.y)
			var u := tropas.sim.criar(tipo, dono, livre[0], livre[1])
			u.giro = atan2(frente.x, frente.y)
			novas.append(u)
	return novas


func reforcar() -> void:
	_por_tropas(REFORCO, Tropas.JOGADOR, reuniao, _frente)


## Mais uma tropa rival, que sai do acampamento para a base.
func atacar() -> void:
	var novas := _por_tropas(ATAQUE, Tropas.RIVAL, acampamento, (reuniao - acampamento).normalized())
	tropas.sim.ordenar_grupo(novas, "avancar", reuniao.x, reuniao.y)
