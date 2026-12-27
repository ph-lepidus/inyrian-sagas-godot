class_name Cenario
extends Node
## Começo da partida na etapa 3: as duas bases, as minas e uma tropa rival de guarda. O rival colhe
## e se defende, mas ainda não decide nada: a IA chega na etapa 4. Os botões de teste põem tropas e
## recursos.

const GUARDA := {h_druz = 4, h_vityaz = 1, w_axe = 1, h_archer = 3, h_vedun = 1, h_volkhv = 1}
const REFORCO := {h_druz = 3, h_vityaz = 1, h_archer = 2, h_vedun = 1, h_volkhv = 1}
const ATAQUE := {h_druz = 3, w_axe = 1, h_vityaz = 1, h_archer = 2, l_scout = 1, h_porok = 1}
const VILA_RIVAL := ["b_h_barr", "b_h_house", "b_h_tower", "b_h_house"]
const LIMITE := 80 ## Tropas de cada lado.
const PRESENTE := 500

@export var tropas: Tropas

var base: Vector2
var base_rival: Vector2


func comecar() -> void:
	var s := tropas.sim
	s.por_minas()
	var casa := s.por_base(Tropas.JOGADOR, 0)
	var rival := s.por_base(Tropas.RIVAL, 1)
	base = Vector2(casa.x, casa.z)
	base_rival = Vector2(rival.x, rival.z)
	for tipo in VILA_RIVAL:
		var p := achar_lugar(tipo, Tropas.RIVAL, base_rival)
		if p != Vector2.INF:
			s.criar_construcao(tipo, Tropas.RIVAL, p.x, p.y)
	_por_tropas(GUARDA, Tropas.RIVAL, _na_frente(base_rival, base), base_rival.direction_to(base))


## Lugar livre para uma construção em volta de um ponto, longe do caminho até a mina.
func achar_lugar(tipo: String, dono: int, centro: Vector2) -> Vector2:
	var m := tropas.sim.mina_perto(centro.x, centro.y)
	var mina := Vector2(m.x, m.z)
	for r in range(7, 20):
		for i in 24:
			var p := centro + Vector2.from_angle(i / 24.0 * TAU) * r
			p = Partida.alinhar(tipo, p.x, p.y)
			if p.distance_to(mina) > 7.0 and absf(angle_difference(centro.angle_to_point(p), centro.angle_to_point(mina))) > 0.5 and _com_folga(tipo, dono, p):
				return p
	return Vector2.INF


## Deixa uma casa de passagem em volta.
func _com_folga(tipo: String, dono: int, p: Vector2) -> bool:
	var s := tropas.sim
	if not s.pode_construir(tipo, dono, p.x, p.y):
		return false
	var r := Ficha.de(tipo).raio + 0.5
	for i in 12:
		var d := Vector2.from_angle(i / 12.0 * TAU)
		d *= r / maxf(absf(d.x), absf(d.y))
		if s.caminhos.bloqueado(p.x + d.x, p.y + d.y):
			return false
	return true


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


## Uma tropa rival marcha da base dela para a sua. Sem a base, não há de onde sair.
func atacar() -> void:
	var s := tropas.sim
	if s.construcoes(Tropas.RIVAL).is_empty():
		s.avisou.emit(Tropas.JOGADOR, "RIVAL_SEM_BASE", {}, true)
		return
	var novas := _por_tropas(ATAQUE, Tropas.RIVAL, _na_frente(base_rival, base), base_rival.direction_to(base))
	s.ordenar_grupo(novas, "avancar", base.x, base.y + 4.0)
