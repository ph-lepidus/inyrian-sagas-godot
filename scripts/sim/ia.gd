class_name IA
## Joga por um lado, com qualquer povo: economia, ordem de construção, recrutamento, caça às criaturas neutras e ondas de ataque. Segue ai.js, do
## jogo web.
## testes/comparar_partidas.gd confere uma com a outra.

## Perfil de cada dificuldade.
class Nivel:
	var renda: float ## Quanto rende cada carga de ouro ou madeira.
	var passos: int ## Passos entre uma decisão e outra.
	var atraso: float ## Atraso das construções.
	var trabalhadores: int ## Com uma fortaleza só.
	var teto: Array ## Poder máximo das tropas: o do começo e o que ganha por minuto.
	var primeiro: float ## Segundos até o primeiro ataque.
	var tregua: float ## Segundos entre um ataque que recuou e o próximo.
	var poder: Array ## Poder que cada onda exige para marchar.
	var recuam: int ## Quantas das primeiras ondas voltam sozinhas depois de um tempo.
	var torres: int
	var expandir: float ## Segundos até querer outra base; antes, só se a mina estiver acabando.
	var herois: int
	var distracao: float ## Chance de deixar passar a hora de usar uma habilidade.
	var recua_ferido: bool ## Herói quase sem vida volta para casa.
	var descanso: float ## Segundos entre um acampamento neutro e outro.

	func _init(a: Array) -> void:
		renda = a[0]
		passos = a[1]
		atraso = a[2]
		trabalhadores = a[3]
		teto = a[4]
		primeiro = a[5]
		tregua = a[6]
		poder = a[7]
		recuam = a[8]
		torres = a[9]
		expandir = a[10]
		herois = a[11]
		distracao = a[12]
		recua_ferido = a[13]
		descanso = a[14]

## Fácil, Normal e Difícil.
static var NIVEIS: Array[Nivel] = [
	Nivel.new([0.55, 60, 1.7, 8, [250.0, 50.0], 660.0, 210.0, [700.0, 950.0, 1300.0, 1700.0], 9, 1, 1e9, 1, 0.6, false, 90.0]),
	Nivel.new([1.0, 36, 1.3, 10, [400.0, 85.0], 510.0, 150.0, [900.0, 1300.0, 1800.0, 2400.0], 5, 2, 960.0, 2, 0.3, true, 40.0]),
	Nivel.new([1.3, 14, 1.0, 10, [1e9, 0.0], 250.0, 25.0, [1250.0, 2500.0, 3900.0, 5200.0], 2, 4, 380.0, 3, 0.1, true, 8.0]),
]

## O jeito de cada povo.
class Jeito:
	var mistura: Dictionary ## Proporção de cada tropa no exército.
	var teto: Array ## Multiplica o poder máximo das tropas em cada dificuldade.
	var paciencia: float ## Multiplica o exército que junta antes de marchar.
	var renda: float ## Compensação no Fácil.
	var nucleo: float ## Com muitos tipos de tropa, insiste nos da linha de frente.
	var poupa: bool ## Guarda ouro para os heróis antes de treinar mais tropas.

	func _init(m: Dictionary, t: Array, p: float, r := 1.0, n := 0.0, h := false) -> void:
		mistura = m
		teto = t
		paciencia = p
		renda = r
		nucleo = n
		poupa = h

static var JEITOS := {
	h = Jeito.new({h_druz = 4.0, h_archer = 3.5, h_vityaz = 2.0, h_porok = 0.7, h_volkhv = 1.8, h_vedun = 1.5, w_axe = 2.0, w_gun = 2.0, l_scout = 1.5, l_witch = 1.2}, [1.12, 1.1, 1.0], 1.0),
	a = Jeito.new({a_archer = 4.0, a_blade = 3.0, a_mage = 2.5, a_priest = 1.0, a_elk = 1.2, a_serpe = 2.0, g_raider = 2.5, g_bomber = 1.0, n_necro = 1.4, n_knight = 2.0}, [1.0, 0.83, 1.0], 1.35),
	o = Jeito.new({o_grunt = 4.5, o_berserk = 2.5, o_boar = 1.4, o_cata = 0.7, o_warlock = 2.2, o_shaman = 1.0, t_spear = 3.5, t_healer = 1.2, y_hill = 1.0, y_war = 1.8}, [0.88, 1.17, 1.0], 1.0),
	v = Jeito.new({v_pike = 5.0, v_strel = 4.5, v_strad = 0.8, v_carab = 1.1, v_gren = 1.8, v_cannon = 0.8, v_organ = 1.1, v_duel = 1.2, v_guard = 1.8, v_alch = 1.8, v_surg = 1.5}, [1.4, 1.7, 1.0], 1.15, 1.08, 0.5, true),
}
const PODER_INVOCADA := 90.0
const PASSOS_DO_HEROI := 8 ## Entre uma decisão dos heróis e outra, em qualquer dificuldade.
const PODER_PARA_CACAR := [380.0, 620.0, 950.0, 1700.0, 2900.0] ## Exército que cada tipo de acampamento pede.
const LONGE_PARA_CACAR := 48.0 ## Distância de casa até onde a IA procura acampamentos e itens.
const PERTO_PARA_PEGAR := 14.0 ## Um item a esta distância do herói vale o desvio até no meio de uma marcha.
const NUNCA := -1e9
const N := GeradorMapa.N

## O que ela tem no momento da decisão.
class Retrato:
	var trabalhadores: Array[Unidade] = []
	var tropas: Array[Unidade] = []
	var predios: Array[Construcao] = []
	var por_papel := {} ## Papel -> construções, prontas ou não.
	var conta := {} ## Tipo -> tropas, contando as que estão em treino.
	var pedidas := {} ## Papel -> obras que alguém já foi começar.

	func do_papel(p: String) -> Array:
		return por_papel.get(p, [])

	func quantas(p: String) -> int:
		return do_papel(p).size() + pedidas.get(p, 0)

var s: Partida
var dono: int
var nivel: Nivel
var jeito: Jeito
var _teto: float ## O do jeito, na dificuldade desta IA.
var estado := "reunir" ## Ou "cacar", ou "atacar".
var onda := 0
var _j: Jogador
var _casa: Vector2
var _espera_ate := 0.0 ## Não ataca antes disto.
var _guardar := Vector2.ZERO ## Ouro e madeira reservados para a próxima construção.
var _atacada_em := NUNCA ## Última vez que a base apanhou, e de onde veio o golpe.
var _agressor_x := 0.0 # floats soltos: os de Vector2 têm só 32 bits
var _agressor_z := 0.0
var _alvo := Vector2.ZERO
var _caca: Simulacao.Acampamento
var _cacando_desde := 0.0
var _cacar_em := 0.0 ## Antes disto, não procura outro acampamento.
var _poder_ao_sair := 0.0
var _saiu_em := 0.0


func _init(partida: Partida, qual: int, dificuldade: int) -> void:
	s = partida
	dono = qual
	nivel = NIVEIS[dificuldade]
	_j = s.jogadores[dono]
	jeito = JEITOS[_j.povo]
	_teto = jeito.teto[dificuldade]
	_j.renda = nivel.renda * (jeito.renda if dificuldade == 0 else 1.0) # no Normal, a mesma do jogador
	_casa = _j.casa


## Alguém bateu em algo deste lado: conta como ataque à base se foi numa construção ou perto dela.
func apanhou(t: Unidade, de: Unidade) -> void:
	if t.f.predio or Vector2(t.x, t.z).distance_to(_casa) < 20.0:
		_atacada_em = s.tempo
		_agressor_x = de.x
		_agressor_z = de.z


func passo() -> void:
	if (s.passo_n + dono * 7) % PASSOS_DO_HEROI == 0:
		_guiar_herois()
	if (s.passo_n + dono * 5) % nivel.passos:
		return
	var r := _olhar()
	_economia(r)
	_construir(r)
	_recrutar(r)
	_exercito(r)


func _olhar() -> Retrato:
	var r := Retrato.new()
	for e: Unidade in s.unidades.values():
		if e.dono != dono:
			continue
		if not e.f.predio:
			r.conta[e.tipo] = r.conta.get(e.tipo, 0) + 1
			(r.trabalhadores if e.f.trabalhador else r.tropas).append(e)
			continue
		var b := e as Construcao
		r.predios.append(b)
		if not r.por_papel.has(b.f.papel):
			r.por_papel[b.f.papel] = []
		r.por_papel[b.f.papel].append(b)
		for p in b.producao:
			if p.k == "tropa":
				r.conta[p.o_que] = r.conta.get(p.o_que, 0) + 1
	for w in r.trabalhadores:
		for o: Dictionary in [w.ordem] + w.fila:
			if o.get("t") == "construir":
				var papel := Ficha.de(o.tipo).papel
				r.pedidas[papel] = r.pedidas.get(papel, 0) + 1
	return r


## Poder de um grupo: o preço de cada tropa, menos quando está ferida e mais para heróis experientes.
func poder(us: Array[Unidade]) -> float:
	var p := 0.0
	for u in us:
		if u.f.invocada:
			p += PODER_INVOCADA
			continue
		p += (u.f.ouro + u.f.madeira) * (u.vida / u.vida_max * 0.7 + 0.3) * (0.6 + (u as Heroi).nivel * 0.22 if u.f.heroi else 1.0)
	return p


# ---- economia ----

func _economia(r: Retrato) -> void:
	var casas := r.do_papel("hall").filter(func(b: Construcao) -> bool: return b.pronta())
	if casas.is_empty():
		return
	var minas: Array[Mina] = []
	for h: Construcao in casas:
		for m: Mina in s.minas.values():
			if s._dist(m.x, m.z, h.x, h.z) < 15.0:
				minas.append(m)
	var na_mina := {}
	var lenhadores := 0
	var parados: Array[Unidade] = []
	for w in r.trabalhadores:
		if (w.ordem.is_empty() and w.ultima_coleta.is_empty()) or w.ordem.get("t") == "mover":
			parados.append(w)
			continue
		var g: Dictionary = w.ordem if w.ordem.get("t") == "coletar" else w.ultima_coleta
		if g.get("id", 0):
			na_mina[g.id] = na_mina.get(g.id, 0) + 1
		elif g:
			lenhadores += 1

	var na_madeira := clampi(r.trabalhadores.size() - 5, 1, 5)
	for w in parados:
		var m: Mina = null
		for x in minas:
			if na_mina.get(x.id, 0) < 5:
				m = x
				break
		if m and (lenhadores >= na_madeira * 0.45 or r.trabalhadores.size() < 6 or not na_mina.get(m.id, 0)):
			s.ordenar(w, {t = "coletar", id = m.id})
			na_mina[m.id] = na_mina.get(m.id, 0) + 1
		else:
			_cortar(w, casas[0].x, casas[0].z, casas[0])
			lenhadores += 1
	for m in minas:
		if na_mina.get(m.id, 0) < 4 and lenhadores > 3:
			var w := _achar(r.trabalhadores, func(u: Unidade) -> bool: return u.ordem.get("t") == "coletar" and not u.ordem.id and not u.carga)
			if w:
				s.ordenar(w, {t = "coletar", id = m.id})
				lenhadores -= 1
				na_mina[m.id] = na_mina.get(m.id, 0) + 1
		while na_mina.get(m.id, 0) > 5:
			var w := _achar(r.trabalhadores, func(u: Unidade) -> bool: return u.ordem.get("t") == "coletar" and u.ordem.id == m.id and not u.escondida)
			if not w:
				break
			_cortar(w, w.x, w.z, casas[0])
			na_mina[m.id] -= 1
			lenhadores += 1
	if _j.madeira < 60.0 and _j.ouro > 400.0 and lenhadores < 5:
		var w := _achar(r.trabalhadores, func(u: Unidade) -> bool: return u.ordem.get("t") == "coletar" and u.ordem.id and not u.escondida and not u.carga)
		if w:
			_cortar(w, w.x, w.z, casas[0])

	var quer := mini(22, nivel.trabalhadores + (casas.size() - 1) * 5 + (1 if _j.madeira < 150.0 else 0))
	if r.trabalhadores.size() < quer and _j.suprimento < _j.limite:
		for h: Construcao in casas:
			if h.producao.is_empty():
				s.produzir(h, "tropa", _j.povo + "_worker")
				break
	for b in r.predios:
		var largada := not b.pronta() and s.tempo - _atacada_em >= 6.0 \
			and not r.trabalhadores.any(func(w: Unidade) -> bool: return w.ordem.get("t") == "reparar" and w.ordem.id == b.id)
		var ferida := b.pronta() and b.vida < b.vida_max * 0.75 and s.tempo - b.ultimo_combate > 5.0 \
			and not r.trabalhadores.any(func(w: Unidade) -> bool: return w.ordem.get("id", 0) == b.id)
		if largada or ferida:
			var w := _operario(r, b.x, b.z)
			if w:
				s.ordenar(w, {t = "reparar", id = b.id})


func _achar(us: Array[Unidade], serve: Callable) -> Unidade:
	for u in us:
		if serve.call(u):
			return u
	return null


func _cortar(w: Unidade, x: float, z: float, casa: Construcao) -> void:
	s.ordenar(w, {t = "coletar", id = 0, casa = s.caminhos.arvore_perto(x, z, 22, casa)})


## Trabalhador mais à mão para uma obra, de preferência um lenhador de mãos vazias.
func _operario(r: Retrato, x: float, z: float) -> Unidade:
	var melhor: Unidade = null
	var menor := 1e9
	for w in r.trabalhadores:
		if w.escondida or (w.ordem and w.ordem.t != "coletar"):
			continue
		var d := s._dist(w.x, w.z, x, z) + (4.0 if w.carga else 0.0) + (3.0 if w.ordem.get("id", 0) else 0.0)
		if d < menor:
			menor = d
			melhor = w
	return melhor


# ---- construções ----

## Lugar para uma construção em volta de um ponto: do lado do centro do mapa, com passagem em volta
## e fora do caminho das minas.
func _lugar(tipo: String, perto_de: Vector2) -> Vector2:
	var f := Ficha.de(tipo)
	var base := atan2(N / 2.0 - perto_de.x, N / 2.0 - perto_de.y)
	var meia := 0.5 if f.lado % 2 else 0.0
	var raio := 7.0 if f.papel == "hall" else 5.5 + f.lado / 2.0
	while raio < 21.0:
		for i in 16:
			var a := base + (1 if i % 2 else -1) * ceilf(i / 2.0) * 0.39 + (1.9 if f.papel == "house" else 0.0)
			var x := floorf(perto_de.x + sin(a) * raio) + meia
			var z := floorf(perto_de.y + cos(a) * raio) + meia
			if s.mapa.alcance[Caminhos.casa(clampf(x, 1, N - 2), clampf(z, 1, N - 2))] and s.pode_construir(tipo, dono, x, z) \
				and _com_passagem(x, z, f.lado) and _fora_do_caminho(x, z, f.lado, perto_de):
				return Vector2(x, z)
		raio += 1.5
	return Vector2.INF


func _com_passagem(x: float, z: float, lado: int) -> bool:
	for j in lado + 2:
		for i in lado + 2:
			if s.mapa.bloqueio[int(roundf(z - lado / 2.0 - 1.0 + j)) * N + int(roundf(x - lado / 2.0 - 1.0 + i))] > 0:
				return false
	return true


func _fora_do_caminho(x: float, z: float, lado: int, casa: Vector2) -> bool:
	for m: Mina in s.minas.values():
		var dx := m.x - casa.x
		var dz := m.z - casa.y
		var q := dx * dx + dz * dz
		if sqrt(q) >= 14.0:
			continue
		var t := clampf(((x - casa.x) * dx + (z - casa.y) * dz) / q, 0.0, 1.0)
		if s._dist(x - casa.x, z - casa.y, dx * t, dz * t) < lado / 2.0 + 2.2:
			return false
	return true


## A construção do povo que cumpre um papel.
func _tipo(papel: String) -> String:
	return "b_%s_%s" % [_j.povo, papel]


## Manda erguer. Devolve "ok", "esperar" se falta recurso ou "pular" se não dá agora.
func _erguer(r: Retrato, papel: String, perto_de := _casa) -> String:
	var tipo := _tipo(papel)
	var f := Ficha.de(tipo)
	if s.falta(dono, f):
		return "pular"
	if _j.ouro < f.ouro or _j.madeira < f.madeira:
		return "esperar"
	var p := _lugar(tipo, perto_de)
	var w := _operario(r, p.x, p.y) if p != Vector2.INF else null
	if not w:
		return "pular"
	s.ordenar(w, {t = "construir", tipo = tipo, x = p.x, z = p.y})
	r.pedidas[papel] = 1
	return "ok"


func _construir(r: Retrato) -> void:
	_guardar = Vector2.ZERO
	if r.do_papel("hall").is_empty():
		if r.trabalhadores and _j.ouro >= 380.0 and not r.pedidas.has("hall"):
			_erguer(r, "hall")
		return
	if r.pedidas.size() >= 2 or (s.tempo - _atacada_em < 8.0 and r.tropas.size() < 4):
		return
	var casas_vindo: int = r.do_papel("house").filter(func(b: Construcao) -> bool: return not b.pronta()).size() + r.pedidas.get("house", 0)
	if _j.limite < Jogador.LIMITE_MAXIMO and _j.suprimento + 4 + _j.nivel * 2 > _j.limite + casas_vindo * 10:
		if _erguer(r, "house") == "esperar":
			_guardar = Vector2(80, 25)
			return

	var t := s.tempo / nivel.atraso
	var seca := not _rica(r)
	var evoluindo := s.na_producao(dono, "nivel")
	var lista: Array[String] = []
	var querer := func(papel: String, quantas: int, desde: float) -> void:
		if r.quantas(papel) < quantas and t > desde:
			lista.append(papel)
	querer.call("altar", 1, 5.0)
	querer.call("barr", 1, 20.0)
	if _j.povo == "a": # a força dos dorchai é a magia
		querer.call("magic", 1, 130.0)
	querer.call("ally1", 1, 170.0 if _j.povo == "a" else 105.0)
	querer.call("forge", 1, 200.0)
	if _j.nivel == 1 and t > 150.0 and r.quantas("barr") and r.tropas.size() > 3 and not evoluindo:
		lista.append("nivel")
	if _j.nivel > 1:
		querer.call("magic", 1, 200.0)
		querer.call("ally2", 1, 260.0)
		querer.call("barr", 2, 330.0)
		querer.call("tower", 2, 240.0)
	if _j.nivel == 2 and t > 380.0 and r.quantas("forge") and r.quantas("magic") and not evoluindo:
		lista.push_front("nivel")
	querer.call("tower", nivel.torres, 620.0)
	if (s.tempo > nivel.expandir or seca) and r.quantas("hall") < (3 if t > 900.0 else 2) and r.tropas.size() > (0 if seca else 7) and estado != "atacar":
		lista.push_front("expandir")
	if _j.ouro > 600.0 and t > 60.0 and r.quantas("barr") == 1:
		lista.push_front("barr")

	for q in lista.slice(0, 2):
		if q == "nivel":
			var preco := Ficha.preco("niveis", _j.nivel - 1)
			var h: Construcao = null
			for x: Construcao in r.do_papel("hall"):
				if not h and x.pronta() and x.producao.size() < 2:
					h = x
			if h and _j.ouro >= preco.ouro and _j.madeira >= preco.madeira:
				if h.producao and h.producao[0].k == "tropa":
					continue
				s.produzir(h, "nivel")
			else:
				_guardar = Vector2(preco.ouro, preco.madeira)
			return
		if q == "expandir":
			var m := _mina_livre()
			if not m:
				continue
			var f := Ficha.de(_tipo("hall"))
			if _j.ouro < f.ouro or _j.madeira < f.madeira:
				if seca or r.tropas.size() > 8:
					_guardar = Vector2(f.ouro, f.madeira)
					return
			elif _erguer(r, "hall", Vector2(m.x, m.z)) == "ok":
				return
			continue
		match _erguer(r, q):
			"ok":
				return
			"esperar":
				var f := Ficha.de(_tipo(q))
				_guardar = Vector2(f.ouro, f.madeira)
				return


## Ainda há bastante ouro perto de alguma fortaleza?
func _rica(r: Retrato) -> bool:
	var ouro := 0
	for m: Mina in s.minas.values():
		if r.do_papel("hall").any(func(h: Construcao) -> bool: return s._dist(m.x, m.z, h.x, h.z) < 15.0):
			ouro += m.ouro
	return ouro > 3500


## Sem ouro por perto nem para outra fortaleza, o exército não cresce mais, e esperar só daria em empate.
## O jogo web não tem esta regra; com três lados, uma em cada cinco partidas da IA parava assim.
func _sem_saida(r: Retrato) -> bool:
	return _j.ouro < Ficha.de(_tipo("hall")).ouro and not s.minas.values().any(func(m: Mina) -> bool:
		return r.do_papel("hall").any(func(h: Construcao) -> bool: return s._dist(m.x, m.z, h.x, h.z) < 15.0))


## Mina mais próxima de casa que ninguém está usando.
func _mina_livre() -> Mina:
	var melhor: Mina = null
	var menor := 60.0
	for m: Mina in s.minas.values():
		var d := s._dist(m.x, m.z, _casa.x, _casa.y)
		if m.ouro >= 2000 and d < menor and not s.perto(m.x, m.z, 13.0).any(func(e: Unidade) -> bool: return e.dono != dono or e.f.papel == "hall"):
			menor = d
			melhor = m
	return melhor


# ---- tropas ----

func _recrutar(r: Retrato) -> void:
	if _convocar(r):
		return
	# Espaço até o teto de poder, que não vale para heróis, contando as tropas em treino.
	var tropas: Array[Unidade] = r.tropas.filter(func(u: Unidade) -> bool: return not u.f.heroi)
	var espaco: float = (nivel.teto[0] + nivel.teto[1] * s.tempo / 60.0) * _teto - poder(tropas)
	for b in r.predios:
		for p in b.producao:
			if p.k == "tropa" and jeito.mistura.has(p.o_que):
				espaco -= p.ouro + p.madeira
	if _j.suprimento >= _j.limite or espaco <= 0.0:
		return
	var urgente := s.tempo - _atacada_em < 10.0 or r.tropas.size() < 5
	var guardar := Vector2.ZERO if urgente else _guardar
	var opcoes := []
	var mais_em_falta := 1e9
	for b in r.predios:
		if not b.pronta() or b.f.papel in ["hall", "altar"]:
			continue
		for t: String in b.f.treina:
			var f := Ficha.de(t)
			if not jeito.mistura.has(t) or s.falta(dono, f):
				continue
			var parte: float = r.conta.get(t, 0) / jeito.mistura[t]
			mais_em_falta = minf(mais_em_falta, parte)
			if b.producao.size() < (3 if _j.ouro > 700.0 else 1) and _j.suprimento + f.suprimento <= _j.limite:
				opcoes.append([b, f, parte, (r.conta.get(t, 0) + jeito.nucleo) / jeito.mistura[t] + s.sorteio.prox() * 0.25])
	opcoes.sort_custom(func(a: Array, b: Array) -> bool: return a[3] < b[3])
	var usadas := {}
	for o in opcoes:
		var b: Construcao = o[0]
		var f: Ficha = o[1]
		if espaco <= 0.0:
			break
		# Não gasta com o que já sobra: guarda ouro para as tropas em falta.
		if usadas.has(b.id) or (not urgente and _j.ouro < 500.0 and o[2] > mais_em_falta + 0.6):
			continue
		if _j.ouro - f.ouro >= guardar.x and _j.madeira - f.madeira >= guardar.y and s.produzir(b, "tropa", f.tipo):
			usadas[b.id] = true
			espaco -= f.ouro + f.madeira

	for forja: Construcao in r.do_papel("forge"):
		if not forja.pronta():
			continue
		if forja.producao.is_empty() and r.tropas.size() > 7:
			for i in 3:
				if s.falta_para_melhoria(dono, i) in ["", "PESQUISANDO"]:
					var c := s.preco_da_melhoria(dono, i)
					if _j.ouro - c.ouro > _guardar.x * 0.5 + 60.0 and _j.madeira - c.madeira > _guardar.y * 0.5:
						s.produzir(forja, "melhoria", i)
						break
		break


## Traz de volta o herói caído há mais tempo ou convoca outro. Verdadeiro se um renasce agora.
func _convocar(r: Retrato) -> bool:
	var altar: Construcao = null
	for b: Construcao in r.do_papel("altar"):
		if not altar and b.pronta():
			altar = b
	if not altar or altar.producao:
		return false
	var quantos := s.herois_de(dono)
	var cabe := quantos < mini(2, mini(_j.nivel, nivel.herois))
	if _j.caidos:
		if s.produzir(altar, "renascer", _j.caidos[0].tipo):
			return true
	elif cabe:
		var l := altar.f.treina.filter(func(t: String) -> bool: return not r.conta.has(t))
		if l:
			var t: String = l[0] if quantos else l[(s.mapa.semente + dono) % l.size()]
			var f := Ficha.de(t)
			if not quantos or (_j.ouro >= f.ouro and _j.madeira >= f.madeira):
				s.produzir(altar, "tropa", t)
	if jeito.poupa and altar.producao.is_empty():
		if _j.caidos:
			_guardar.x += s.preco_para_renascer(_j.caidos[0])
		elif quantos and cabe:
			_guardar.x += Ficha.de(altar.f.treina[0]).ouro
	return false


func _exercito(r: Retrato) -> void:
	var us: Array[Unidade] = r.tropas.filter(func(u: Unidade) -> bool: return not u.f.invocada or u.some_em > 5.0)
	if us.is_empty():
		return
	var herois: Array[Unidade] = r.tropas.filter(func(u: Unidade) -> bool: return u.f.heroi)
	for h: Heroi in herois:
		_buscar_item(h, herois)
		_ensinar(h)
	var t := s.tempo
	var dx := N / 2.0 - _casa.x
	var dz := N / 2.0 - _casa.y
	var dist := sqrt(dx * dx + dz * dz)
	var rx := _casa.x + dx / dist * 9.0
	var rz := _casa.y + dz / dist * 9.0
	var meio := Vector2.ZERO
	for u in us:
		meio += Vector2(u.x, u.z) / us.size()
	var forca := poder(us)

	if estado != "atacar" and t - _atacada_em < 7.0:
		if s._dist(_agressor_x, _agressor_z, meio.x, meio.y) > 4.0:
			_mandar(us, _agressor_x, _agressor_z)
		estado = "reunir"
		return
	if estado == "reunir":
		var juntos := us.filter(func(u: Unidade) -> bool: return s._dist(u.x, u.z, rx, rz) < 14.0).size() > us.size() * 0.7
		if (forca > nivel.poder[mini(3, onda)] * jeito.paciencia or _j.suprimento > 88 or _sem_saida(r)) and t > nivel.primeiro and t > _espera_ate and juntos:
			var b := _alvo_perto(_casa)
			if b:
				_marchar(us, b)
				return
		if herois and t > 90.0 and t > _cacar_em and herois[0].vida > herois[0].vida_max * 0.6:
			_caca = _acampamento_fraco(forca)
			if _caca:
				estado = "cacar"
				_cacando_desde = t
				_mandar(us, _caca.x, _caca.z, "avancar", true)
				return
			_cacar_em = t + 20.0
		if not juntos:
			_mandar(us, rx, rz)
		return
	if estado == "cacar":
		var acabou := not s.perto(_caca.x, _caca.z, 9.0).any(func(e: Unidade) -> bool: return e.dono == Simulacao.NEUTRO)
		var demorou := t - _cacando_desde > 75.0
		var unidos: Array[Unidade] = us.filter(func(u: Unidade) -> bool: return s._dist(u.x, u.z, meio.x, meio.y) < 15.0)
		if not (acabou and s._dist(meio.x, meio.y, _caca.x, _caca.z) < 9.0) and not demorou and poder(unidos) >= 260.0:
			_mandar(us, _caca.x, _caca.z)
			return
		estado = "reunir"
		_cacar_em = t + nivel.descanso
		if demorou:
			_mandar(us, rx, rz, "mover", true)
		return

	if t - _atacada_em < 5.0 and meio.distance_to(_casa) < 45.0 and forca > 0.0:
		estado = "reunir"
		_mandar(us, _agressor_x, _agressor_z, "avancar", true)
		return
	var inimigos := s.perto(meio.x, meio.y, 14.0).filter(func(e: Unidade) -> bool: return e.time != _j.time and e.dono != Simulacao.NEUTRO and not e.f.predio and not e.f.trabalhador)
	if forca < _poder_ao_sair * 0.33 or (poder(inimigos) > forca * 2.1 and forca < _poder_ao_sair * 0.7) or (onda <= nivel.recuam and t - _saiu_em > 80.0 + onda * 45.0):
		estado = "reunir"
		_espera_ate = t + nivel.tregua
		_mandar(us, rx, rz, "mover", true)
		return
	var b := _alvo_perto(meio)
	if not b:
		return
	if _alvo.distance_to(Vector2(b.x, b.z)) > 3.0:
		_alvo = Vector2(b.x, b.z)
	_mandar(us, _alvo.x, _alvo.y)


func _marchar(us: Array[Unidade], b: Construcao) -> void:
	estado = "atacar"
	onda += 1
	_alvo = Vector2(b.x, b.z)
	_poder_ao_sair = poder(us)
	_saiu_em = s.tempo
	_mandar(us, _alvo.x, _alvo.y, "avancar", true)


## Marcha sem esperar a hora nem o tamanho do exército.
func atacar_ja() -> void:
	var us := _olhar().tropas
	var b := _alvo_perto(_casa)
	if us and b:
		_marchar(us, b)


## Acampamento mais próximo de casa que o exército consegue vencer.
func _acampamento_fraco(forca: float) -> Simulacao.Acampamento:
	var melhor: Simulacao.Acampamento = null
	var menor := LONGE_PARA_CACAR
	for a in s.acampamentos:
		var d := s._dist(a.x, a.z, _casa.x, _casa.y)
		if a.restam > 0 and forca >= PODER_PARA_CACAR[a.tipo] and d < menor:
			menor = d
			melhor = a
	return melhor


## Manda ao ponto quem ainda não está indo para lá; "todos" refaz até as ordens iguais. Um herói que foi
## pegar um item termina isso antes de seguir com os outros, a não ser para lutar, defender a base ou recuar.
func _mandar(us: Array[Unidade], x: float, z: float, o_que := "avancar", todos := false) -> void:
	var quem: Array[Unidade] = us.filter(func(u: Unidade) -> bool:
		if u.ordem.get("t") == "recolher" and o_que == "avancar" and not s.em_combate(u) and s.tempo - _atacada_em > 7.0:
			return false
		return todos or u.ordem.get("t") != o_que or s._dist(u.ordem.x, u.ordem.z, x, z) > 7.0)
	if quem:
		s.ordenar_grupo(quem, o_que, x, z)


## Construção inimiga mais próxima de um ponto. As casas valem menos.
func _alvo_perto(p: Vector2) -> Construcao:
	var melhor: Construcao = null
	var menor := 1e9
	for e: Unidade in s.unidades.values():
		if not e.f.predio or e.time == _j.time:
			continue
		var d := s._dist(e.x, e.z, p.x, p.y) + (6.0 if e.f.papel == "house" else 0.0)
		if d < menor:
			menor = d
			melhor = e
	return melhor


# ---- heróis ----

## Manda o herói pegar um item do chão, se não está lutando: um que esteja perto ou, com o exército
## reunido em casa, qualquer um à distância em que a IA caça. Cada item é de um herói só.
func _buscar_item(h: Heroi, herois: Array[Unidade]) -> void:
	if h.itens.size() >= Item.VAGAS or h.ordem.get("t") == "recolher" or s.em_combate(h):
		return
	var longe := estado == "reunir" and s.tempo - _atacada_em > 10.0 and h.vida > h.vida_max * 0.5
	var melhor: Simulacao.ItemNoChao = null
	var menor := 1e9
	for i in s.itens:
		var d := s._dist(i.x, i.z, h.x, h.z)
		if d >= menor or (d >= PERTO_PARA_PEGAR and not (longe and s._dist(i.x, i.z, _casa.x, _casa.y) < LONGE_PARA_CACAR)):
			continue
		if herois.any(func(o: Unidade) -> bool: return o.ordem.get("t") == "recolher" and o.ordem.id == i.id):
			continue
		if s.perto(i.x, i.z, 10.0).any(func(e: Unidade) -> bool: return e.time != _j.time and e.dono != Simulacao.NEUTRO and not e.f.trabalhador):
			continue
		menor = d
		melhor = i
	if melhor:
		s.ordenar(h, {t = "recolher", id = melhor.id, x = melhor.x, z = melhor.z})


## Usa os itens de cura na hora do aperto. O pergaminho também serve às tropas em volta.
func _usar_itens(h: Heroi) -> void:
	if h.itens.is_empty() or h.item_volta_em > s.tempo:
		return
	var luta := s.em_combate(h)
	for n in h.itens.size():
		var i := Item.de(h.itens[n].tipo)
		var serve := false
		if i.cura_em_volta:
			serve = luta and (h.vida < h.vida_max * 0.6 or _feridos(h, Item.RAIO_DA_CURA) >= 4)
		elif i.cura:
			serve = h.vida < h.vida_max * 0.4
		elif i.da_mana:
			serve = luta and h.mana < h.mana_max * 0.25
		if serve and s.usar_item(h, n):
			return


## Tropas deste time em volta do herói, contando ele, que já perderam bastante vida.
func _feridos(h: Heroi, r: float) -> int:
	return s.perto(h.x, h.z, r).filter(func(e: Unidade) -> bool: return e.time == _j.time and not e.f.predio and e.vida < e.vida_max * 0.7).size()


## Gasta os pontos: a suprema assim que pode e, das outras, a de menor nível.
func _ensinar(h: Heroi) -> void:
	while h.pontos > 0:
		var qual := ""
		if h.pode_aprender(h.f.habilidades[3]):
			qual = h.f.habilidades[3]
		else:
			for k: String in h.f.habilidades.slice(0, 3):
				if h.pode_aprender(k) and (not qual or h.nivel_de(k) < h.nivel_de(qual)):
					qual = k
		if not qual:
			return
		h.aprender(qual)


func _guiar_herois() -> void:
	for u: Unidade in s.unidades.values():
		if u.dono != dono or not u.f.heroi or u.vida <= 0.0 or u.atordoada():
			continue
		var h := u as Heroi
		if h.vida < h.vida_max * 0.25 and s.em_combate(h) and nivel.recua_ferido:
			_usar_itens(h)
			if h.nivel_de("blink") and not h.recarga_de("blink", s.tempo):
				var a := atan2(_casa.x - h.x, _casa.y - h.z)
				s.usar_habilidade(h, "blink", h.x + sin(a) * 12.0, h.z + cos(a) * 12.0)
			s.ordenar(h, {t = "mover", x = _casa.x + 4.0, z = _casa.y + 4.0})
			continue
		if s.sorteio.prox() < nivel.distracao:
			continue
		_usar_itens(h)
		for k: String in h.f.habilidades:
			var q := Habilidade.de(k)
			if h.nivel_de(k) and q.uso and h.mana >= q.mana and not h.recarga_de(k, s.tempo) and _aproveitar(h, k, q):
				break


## Usa a habilidade se a hora é boa.
func _aproveitar(h: Heroi, k: String, q: Habilidade) -> bool:
	match q.uso:
		"inimigo":
			var t := s._melhor(h, q.alcance + 1.0, _visa.bind(h),
				func(e: Unidade) -> float: return (-50.0 if e.f.heroi else 0.0) + e.vida * 0.02 + s.vao(h, e))
			if not t or t.vida <= 80.0:
				return false
			s.ordenar(h, {t = "usar", habilidade = k, id = t.id, x = t.x, z = t.z})
			h.fila = [{t = "avancar", x = t.x, z = t.z}]
			return true
		"em_volta":
			if _contar(h.x, h.z, q.raio * 0.85, h) < (6 if q.suprema else 3):
				return false
		"luta":
			if not s.em_combate(h) or not s._inimigo_perto(h, 9.0):
				return false
			if s.perto(h.x, h.z, 10.0).filter(_visa.bind(h)).size() < (5 if q.suprema else 1):
				return false
		"aliados":
			if _feridos(h, 8.0) < 3 and not (h.vida < h.vida_max * 0.5 and s.em_combate(h)):
				return false
		"area":
			var melhor: Unidade = null
			var mais := 0
			for e in s.perto(h.x, h.z, q.alcance + 1.0):
				if _visa(e, h):
					var n := _contar(e.x, e.z, q.raio * 0.8)
					if n > mais:
						mais = n
						melhor = e
			if mais < (5 if q.suprema else 3):
				return false
			s.usar_habilidade(h, k, melhor.x, melhor.z)
			return true
		_:
			return false
	s.usar_habilidade(h, k, h.x, h.z)
	return true


## Tropa que vale uma habilidade. Criaturas neutras, só depois de provocadas.
func _visa(e: Unidade, h: Heroi) -> bool:
	return e.time != _j.time and not e.f.predio and not s.pacifica(h, e)


## Tropas inimigas em volta de um ponto. Herói vale por duas. Com "h", só as que ele visaria.
func _contar(x: float, z: float, r: float, h: Heroi = null) -> int:
	var n := 0
	for e in s.perto(x, z, r):
		if _visa(e, h) if h else e.time != _j.time and not e.f.predio:
			n += 2 if e.f.heroi else 1
	return n
