class_name Cenario
extends Node
## Começo da partida: as minas, as duas bases e a IA. Também atende aos botões do modo de teste.

## Tropas dos botões de teste: 8 de reforço e 9 no ataque.
const REFORCO := {
	h = {h_druz = 3, h_vityaz = 1, h_archer = 2, h_vedun = 1, h_volkhv = 1},
	a = {a_blade = 2, a_elk = 1, a_archer = 2, a_serpe = 1, a_priest = 1, a_mage = 1},
	o = {o_grunt = 3, o_boar = 1, t_spear = 2, o_shaman = 1, o_warlock = 1},
	v = {v_pike = 3, v_carab = 1, v_strel = 2, v_surg = 1, v_alch = 1},
}
const ATAQUE := {
	h = {h_druz = 3, w_axe = 1, h_vityaz = 1, h_archer = 2, l_scout = 1, h_porok = 1},
	a = {a_blade = 2, g_raider = 2, n_knight = 1, a_archer = 2, n_necro = 1, g_bomber = 1},
	o = {o_grunt = 3, o_berserk = 1, y_war = 1, t_spear = 2, o_warlock = 1, o_cata = 1},
	v = {v_pike = 3, v_guard = 1, v_strad = 1, v_strel = 2, v_organ = 1, v_cannon = 1},
}
const PASSOS_DA_DEMONSTRACAO := 110 * 20
const LIMITE := 80 ## Tropas de cada lado que os botões de teste respeitam.
const PRESENTE := 500

@export var tropas: Tropas

var fortaleza: Construcao ## A primeira do jogador, ou nula se ele já perdeu todas.
var base: Vector2
var base_rival: Vector2
var _proximo_item := 0 ## Do botão de teste.


func comecar(dificuldade: int) -> void:
	_achar_bases()
	var s := tropas.sim
	var mina := s.mina_perto(base.x, base.y)
	fortaleza.reuniao = {x = mina.x, z = mina.z, id = mina.id}
	s.por_ia(Tropas.RIVAL, dificuldade)
	s.em_disputa = true


## Partida que veio do arquivo: a IA e tudo o mais já estão nela.
func retomar() -> void:
	_achar_bases()


## Partida que a IA joga sozinha atrás do menu.
func demonstrar() -> void:
	_achar_bases()
	tropas.efeitos.limpar()


## Monta uma partida entre dois povos. A do menu já vem com alguns minutos jogados pela IA. Não toca
## na cena, para poder rodar em outra thread.
static func preparar(dados: GeradorMapa.Mapa, povos: Array[String], para_jogar: bool) -> Partida:
	var s := Partida.new(dados, dados.semente)
	s.por_minas()
	var bases := Partida.sortear_bases(dados.semente)
	for lado in 2:
		s.jogadores[lado].povo = povos[lado]
		s.por_base(lado, bases[lado])
	s.por_acampamentos()
	if not para_jogar:
		for lado in 2:
			s.por_ia(lado, 2)
		for i in PASSOS_DA_DEMONSTRACAO:
			s.passo()
	return s


func _achar_bases() -> void:
	var s := tropas.sim
	var minhas := s.construcoes(Tropas.JOGADOR, "hall")
	fortaleza = minhas[0] if minhas else null
	base = s.jogadores[Tropas.JOGADOR].casa
	base_rival = s.jogadores[Tropas.RIVAL].casa


func _na_frente(de: Vector2, para: Vector2) -> Vector2:
	var p := de + de.direction_to(para) * 7.0
	var livre := tropas.sim.caminhos.livre_perto(p.x, p.y)
	return Vector2(livre[0], livre[1])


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
			var p := centro + lado * ((i % 6 - 2.5) * 1.5) - frente * (floorf(i / 6.0) * 1.5)
			var livre := tropas.sim.caminhos.livre_perto(p.x, p.y)
			var u := tropas.sim.criar(tipo, dono, livre[0], livre[1])
			u.giro = atan2(frente.x, frente.y)
			novas.append(u)
	return novas


func reforcar() -> void:
	_por_tropas(REFORCO[tropas.sim.jogadores[Tropas.JOGADOR].povo], Tropas.JOGADOR, _na_frente(base, base + Vector2(0, 1)), Vector2.DOWN)


func dar_recursos() -> void:
	tropas.sim.jogadores[Tropas.JOGADOR].ouro += PRESENTE
	tropas.sim.jogadores[Tropas.JOGADOR].madeira += PRESENTE


## Um nível a mais para cada herói em campo.
func dar_experiencia() -> void:
	for h in tropas.sim.unidades.values().filter(func(u: Unidade) -> bool: return u.dono == Tropas.JOGADOR and u.f.heroi):
		if h.nivel < Heroi.NIVEL_MAXIMO:
			tropas.sim.ganhar_experiencia(h, Habilidade.experiencia(h.nivel) - h.experiencia)


## Deixa cair na frente da base um item de cada vez, em ordem, para experimentar todos.
func dar_item() -> void:
	var p := _na_frente(base, base + Vector2(randf_range(-0.6, 0.6), 1))
	tropas.sim.por_item(Item.todos()[_proximo_item], p.x, p.y)
	_proximo_item = (_proximo_item + 1) % Item.todos().size()


## Põe uma tropa na base rival e manda a IA atacar já, com tudo o que tiver.
func atacar() -> void:
	var rival := tropas.sim.jogadores[Tropas.RIVAL]
	if rival.vivo:
		_por_tropas(ATAQUE[rival.povo], Tropas.RIVAL, _na_frente(base_rival, base), base_rival.direction_to(base))
		rival.ia.atacar_ja()
