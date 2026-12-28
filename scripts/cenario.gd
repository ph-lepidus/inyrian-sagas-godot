class_name Cenario
extends Node
## Começo da partida: as minas, as duas bases e a IA. Também atende aos botões do modo de teste.

const REFORCO := {h_druz = 3, h_vityaz = 1, h_archer = 2, h_vedun = 1, h_volkhv = 1}
const ATAQUE := {h_druz = 3, w_axe = 1, h_vityaz = 1, h_archer = 2, l_scout = 1, h_porok = 1}
const LIMITE := 80 ## Tropas de cada lado que os botões de teste respeitam.
const PRESENTE := 500

@export var tropas: Tropas

var fortaleza: Construcao ## A primeira do jogador.
var base: Vector2
var base_rival: Vector2


func comecar(dificuldade: int) -> void:
	_por_bases()
	var s := tropas.sim
	var mina := s.mina_perto(base.x, base.y)
	fortaleza.reuniao = {x = mina.x, z = mina.z, id = mina.id}
	s.por_ia(Tropas.RIVAL, dificuldade)
	s.em_disputa = true


## Partida que a IA joga sozinha atrás do menu, já com alguns minutos andados.
func demonstrar() -> void:
	_por_bases()
	for lado in 2:
		tropas.sim.por_ia(lado, 2)
	for i in 110 * 20:
		tropas.sim.passo()
	tropas.efeitos.limpar()


func _por_bases() -> void:
	var s := tropas.sim
	s.por_minas()
	var bases := Partida.sortear_bases(s.mapa.semente)
	fortaleza = s.por_base(Tropas.JOGADOR, bases[0])
	s.por_base(Tropas.RIVAL, bases[1])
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
	_por_tropas(REFORCO, Tropas.JOGADOR, _na_frente(base, base + Vector2(0, 1)), Vector2.DOWN)


func dar_recursos() -> void:
	tropas.sim.jogadores[Tropas.JOGADOR].ouro += PRESENTE
	tropas.sim.jogadores[Tropas.JOGADOR].madeira += PRESENTE


## Põe uma tropa na base rival e manda a IA atacar já, com tudo o que tiver.
func atacar() -> void:
	var rival := tropas.sim.jogadores[Tropas.RIVAL]
	if rival.vivo:
		_por_tropas(ATAQUE, Tropas.RIVAL, _na_frente(base_rival, base), base_rival.direction_to(base))
		rival.ia.atacar_ja()
