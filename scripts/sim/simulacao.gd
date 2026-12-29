class_name Simulacao
extends RefCounted
## Movimento e combate, com a base das construções. A economia fica em Partida, que estende esta
## classe. Anda em passos fixos de 50 ms, seguindo sim.js, do jogo web. Não depende da
## cena: avisa o que acontece por sinais. As contas são em float de 64 bits e na mesma ordem do
## jogo web, para que testes/comparar_lutas.gd possa conferir uma com a outra passo a passo.

signal nasceu(u: Unidade)
signal morreu(u: Unidade)
signal terminou_construcao(u: Construcao)
signal golpeou(u: Unidade, alvo: Unidade)
signal esquivou(u: Unidade)
signal atirou(p: Projetil)
signal acertou(p: Projetil)
signal lancou(u: Unidade, alvo: Unidade, habilidade: String)
signal saltou(de: Unidade, para: Unidade, habilidade: String) ## Um raio que passa de um alvo a outro.
signal invocou(u: Unidade, quem: Unidade, cadaver: int) ## cadaver é o id do morto usado, ou 0.
signal usou(u: Heroi, habilidade: String, de: Vector2, x: float, z: float, alvo: Unidade) ## "de" é onde o herói estava.
signal abriu_zona(q: Zona)
signal explodiu(q: Zona, x: float, z: float)
signal subiu_de_nivel(h: Heroi)
signal saqueou(u: Unidade, vitima: Unidade, ouro: int) ## Ouro de quem saqueia ou por uma criatura neutra.
signal caiu_item(i: ItemNoChao)
signal recolheu(h: Heroi, i: ItemNoChao)
signal bolsa_cheia(h: Heroi)
signal usou_item(h: Heroi, tipo: String)

const DT := 0.05
const N := GeradorMapa.N
const NEUTRO := 9 ## Dono das criaturas neutras, depois dos nove lados possíveis: o jogador, quatro aliados e quatro inimigos.
const LADO := 32 ## Casas da grade de vizinhança, com 4 unidades de lado cada.

class Projetil:
	var tipo: String
	var x0: float
	var z0: float
	var y0: float
	var x: float
	var y: float
	var z: float
	var ax: float ## Posição no passo anterior.
	var ay: float
	var az: float
	var tx: float
	var tz: float
	var ty: float
	var alvo: int
	var origem: int
	var dono: int
	var parte := 0.0 ## Quanto do voo já passou, de 0 a 1.
	var tempo: float
	var arco: float
	var dano: float
	var tipo_dano: String
	var area: float
	var efeito := {} ## O que deixa em quem acerta: nome, tipo, tempo e valor.

## Morto que um necromante pode erguer.
class Cadaver:
	var id: int
	var x: float
	var z: float
	var quando: float

## Pedaço de chão que fere ou atrapalha quem pisa.
class Zona:
	var habilidade: String
	var nivel := 1
	var x: float
	var z: float
	var raio: float
	var dono: int
	var origem: int
	var resta: float ## Segundos.
	var intervalo: float
	var proximo: float ## Segundos até o próximo pulso.

## Criaturas que guardam um lugar do mapa.
class Acampamento:
	var x: float
	var z: float
	var tipo: int ## De 0, lobos, a 4, a serpente do centro.
	var restam: int ## Criaturas vivas.

class ItemNoChao:
	var id: int
	var tipo: String
	var x: float
	var z: float
	var cargas: int

## Velocidade e altura do arco de cada projétil.
const VOO := {arrow = [22.0, 1.1], bullet = [40.0, 0.0], star = [14.0, 0.0], ice = [15.0, 0.0], wisp = [12.0, 0.5], rock = [12.0, 5.0],
	spear = [17.0, 1.2], moon = [15.0, 0.0], fire = [13.0, 0.3], skull = [13.0, 0.0], bomb = [11.0, 3.0], ball = [24.0, 2.0],
	marrow = [26.0, 0.6], umbral = [24.0, 0.0]}
## Custo em mana, recarga e alcance das habilidades automáticas.
const MAGIAS := {heal = [14.0, 1.6, 7.0], frost = [45.0, 7.0, 7.0], wisp = [60.0, 11.0, 7.5], starchain = [70.0, 9.0, 7.5],
	raise = [65.0, 7.0, 8.0], frenzy = [35.0, 3.0, 7.5], imp = [80.0, 12.0, 0.0], alch = [60.0, 9.0, 7.0]}
const ALTURA_DO_VOO := 2.2
const ALCANCE_DA_EXPERIENCIA := 16.0
const NIVEL_SEM_EXPERIENCIA := 6 ## A partir dele, criaturas neutras não ensinam mais nada.

var mapa: GeradorMapa.Mapa
var caminhos: Caminhos
var sorteio: GeradorMapa.Sorteio
var unidades := {} ## id -> Unidade ou Construcao, na ordem em que nasceram.
var jogadores: Array[Jogador] = [] ## Os lados, até nove, e o das criaturas neutras, que não joga.
var acampamentos: Array[Acampamento] = []
var itens: Array[ItemNoChao] = []
var projeteis: Array[Projetil] = []
var cadaveres: Array[Cadaver] = []
var zonas: Array[Zona] = []
var tempo := 0.0
var passo_n := 0
var _prox_id := 1
var _buscas := 0
var _grade: Array[Array] = []


func _init(m: GeradorMapa.Mapa, semente := 1) -> void:
	mapa = m
	caminhos = Caminhos.new(m)
	sorteio = GeradorMapa.Sorteio.new(semente)
	for i in LADO * LADO:
		_grade.append([])
	for i in NEUTRO + 1:
		jogadores.append(Jogador.new())
		jogadores[i].time = i # sem times escolhidos, é cada um por si


func criar(tipo: String, dono: int, x: float, z: float) -> Unidade:
	var u: Unidade = Heroi.new() if Ficha.de(tipo).heroi else Unidade.new()
	u.id = _prox_id
	_prox_id += 1
	u.tipo = tipo
	u.f = Ficha.de(tipo)
	u.dono = dono
	u.time = jogadores[dono].time
	u.x = x
	u.z = z
	u.ax = x
	u.az = z
	u.posto_x = x
	u.posto_z = z
	u.giro = sorteio.prox() * 6.0
	u.vida_max = u.f.vida
	if jogadores[dono].melhorias[2]:
		melhoria_propria(u)
	u.vida = u.vida_max
	u.mana_max = u.f.mana
	u.mana = floorf(u.mana_max * 0.6)
	unidades[u.id] = u
	nasceu.emit(u)
	return u


## A terceira melhoria da forja, diferente para cada povo. Não toca na vida atual.
func melhoria_propria(u: Unidade) -> void:
	match jogadores[u.dono].povo:
		"h": # Celeiros Cheios
			if not u.f.heroi and not u.f.invocada:
				u.vida_max = roundf(u.f.vida * 1.15)
		"a": u.alcance_extra = 2.0 if u.tipo in ["a_archer", "H_naevys"] else 0.0 # Arcos Longos
		"v": # Pólvora Granulada
			if u.f.polvora:
				u.alcance_extra = 1.0
				u.ritmo_extra = 0.12
	# O Pacto Abissal dos nogoons muda só o que os bruxos invocam: ver _invocar_demonio.


## As criaturas ficam em roda, viradas para fora.
func por_acampamento(x: float, z: float, tipo: int) -> void:
	var a := Acampamento.new()
	a.x = x
	a.z = z
	a.tipo = tipo
	var quais := Item.criaturas(tipo)
	a.restam = quais.size()
	var r := 3.6 if tipo > 2 else 3.2
	for i in quais.size():
		var an := float(i) / quais.size() * TAU
		var p := caminhos.livre_perto(x + cos(an) * r, z + sin(an) * r)
		var u := criar(quais[i], NEUTRO, p[0], p[1])
		u.acampamento = acampamentos.size()
		u.giro = PI / 2.0 - an
	acampamentos.append(a)


## Põe em campo uma tropa que some depois de um tempo.
func invocar(tipo: String, u: Unidade, x: float, z: float, duracao: float, cadaver := 0) -> Unidade:
	var p := caminhos.livre_perto(x, z)
	var e := criar(tipo, u.dono, p[0], p[1])
	e.some_em = duracao
	e.giro = u.giro
	if u.ordem.get("t") == "avancar":
		e.ordem = u.ordem.duplicate()
	invocou.emit(u, e, cadaver)
	return e


func pegar(id: int) -> Unidade:
	return unidades.get(id)


func passo() -> void:
	tempo += DT
	passo_n += 1
	_buscas = 0
	_arrumar_grade()
	for u: Unidade in unidades.values():
		if u.vida <= 0.0:
			continue
		if u.f.predio:
			_passo_construcao(u)
		else:
			_passo_unidade(u)
	_separar()
	_passo_projeteis()
	_passo_zonas()
	if passo_n % 100 == 0:
		cadaveres = cadaveres.filter(func(c: Cadaver) -> bool: return tempo - c.quando < 32.0)


# ---- consultas ----

func _arrumar_grade() -> void:
	for c in _grade:
		c.clear()
	for u: Unidade in unidades.values():
		if not u.escondida:
			_grade[clampi(int(u.z / 4.0), 0, 31) * LADO + clampi(int(u.x / 4.0), 0, 31)].append(u)


## Tropas e construções com a borda a até r do ponto.
func perto(x: float, z: float, r: float) -> Array[Unidade]:
	var l: Array[Unidade] = []
	var q := r + 2.6
	for j in range(clampi(int((z - q) / 4.0), 0, 31), clampi(int((z + q) / 4.0), 0, 31) + 1):
		for i in range(clampi(int((x - q) / 4.0), 0, 31), clampi(int((x + q) / 4.0), 0, 31) + 1):
			for e: Unidade in _grade[j * LADO + i]:
				if e.vida > 0.0 and borda(x, z, e) <= r:
					l.append(e)
	return l


func _dist(ax: float, az: float, bx: float, bz: float) -> float:
	return sqrt((ax - bx) * (ax - bx) + (az - bz) * (az - bz))


## Distância de um ponto até a borda: círculo para tropa, quadrado para construção.
func borda(x: float, z: float, e: Unidade) -> float:
	return ate_quadrado(x, z, e.x, e.z, e.f.raio) if e.f.predio else _dist(e.x, e.z, x, z) - e.f.raio


func ate_quadrado(x: float, z: float, qx: float, qz: float, meio: float) -> float:
	var dx := maxf(0.0, absf(qx - x) - meio)
	var dz := maxf(0.0, absf(qz - z) - meio)
	return sqrt(dx * dx + dz * dz)


## Distância entre as bordas de uma tropa e de um alvo.
func vao(u: Unidade, t: Unidade) -> float:
	return borda(u.x, u.z, t) - u.f.raio


## Armadura com as melhorias da forja, que só valem para tropas, os efeitos e o nível do herói.
func armadura(e: Unidade) -> float:
	if e.f.predio:
		return e.f.armadura
	var a: float = e.f.armadura + jogadores[e.dono].melhorias[1] * 2.0 + e.soma("armadura")
	return a + ((e as Heroi).nivel - 1) * 0.5 + e.dos_itens("armadura") if e.f.heroi else a


func fator_ataque(u: Unidade) -> float:
	if u.f.predio:
		return 1.0
	return (1.0 + jogadores[u.dono].melhorias[0] * 0.12) * (1.0 + u.soma("dano") + (u.soma("dano_de_tiro") if u.f.a_distancia else 0.0)) * u.forca


## Dano que o nível e os itens somam ao dos golpes de um herói.
func dano_a_mais(u: Unidade) -> float:
	return ((u as Heroi).nivel - 1) * Heroi.DANO_POR_NIVEL + u.dos_itens("dano") if u.f.heroi else 0.0


func _inimigo(u: Unidade, t: Unidade) -> bool:
	return t != null and t.vida > 0.0 and t.time != u.time and not t.escondida


## Criatura neutra que u deve deixar em paz: ninguém do lado de u bateu nela, nem u está avançando
## até o acampamento dela.
func pacifica(u: Unidade, e: Unidade) -> bool:
	if e.acampamento < 0 or e.provocada >> u.dono & 1:
		return false
	var a := acampamentos[e.acampamento]
	return u.ordem.get("t") != "avancar" or _dist(u.ordem.x, u.ordem.z, a.x, a.z) >= 11.0


## Quem luta corpo a corpo e quem atira pedra não alcança quem voa.
func alcanca(u: Unidade, t: Unidade) -> bool:
	return not t.f.voa or (u.f.a_distancia and u.f.tipo_dano != "s")


func em_combate(u: Unidade) -> bool:
	return tempo - u.ultimo_combate < 2.5


# ---- dano ----

## "aos_poucos" é o dano que se repete e só acende a tropa de leve.
func ferir(t: Unidade, a: float, tipo_dano: String, de: Unidade, aos_poucos := false) -> float:
	if t.vida <= 0.0:
		return 0.0
	a *= Ficha.fator_dano(tipo_dano, t.f.tipo_armadura)
	if tipo_dano != "m": # a armadura não segura magia
		var r := armadura(t)
		a *= 1.0 - r * 0.05 / (1.0 + r * 0.05)
	elif de and not de.f.predio:
		a *= 1.0 + de.soma("dano_magico")
	if t.f.predio and not (t as Construcao).pronta():
		a *= 1.2
	t.vida -= a
	t.ultimo_combate = tempo
	t.clarao = 0.25 if aos_poucos else 0.5
	if de:
		de.ultimo_combate = tempo
		if de.vida > 0.0 and de.time != t.time and not t.f.predio:
			if t.acampamento >= 0:
				_provocar(t, de)
			elif t.ordem.is_empty() and not t.alvo and not t.f.trabalhador and alcanca(t, de):
				t.alvo = de.id
	if t.vida <= 0.0:
		matar(t, de)
	return a


## O acampamento todo passa a brigar com quem bateu.
func _provocar(t: Unidade, de: Unidade) -> void:
	for e: Unidade in [t] + perto(t.x, t.z, 9.0):
		if e.acampamento == t.acampamento:
			e.provocada |= 1 << de.dono
			if not e.alvo and not e.voltando:
				e.alvo = de.id


func matar(t: Unidade, de: Unidade = null) -> void:
	t.vida = 0.0
	if de and de.time != t.time and de.dono != NEUTRO:
		var ouro := de.f.saque + (6 + t.f.nivel_de_criatura * 9 if t.dono == NEUTRO else 0)
		if ouro:
			jogadores[de.dono].ouro += ouro
			saqueou.emit(de, t, ouro)
	if de and de.time != t.time:
		_dar_experiencia(t, de.dono)
	if t.f.heroi:
		jogadores[t.dono].caidos.append(t as Heroi)
	if not (t.f.predio or t.f.maquina or t.f.voa or t.f.invocada or t.f.heroi):
		var c := Cadaver.new()
		c.id = t.id
		c.x = t.x
		c.z = t.z
		c.quando = tempo
		cadaveres.append(c)
	if t.acampamento >= 0:
		var a := acampamentos[t.acampamento]
		a.restam -= 1
		if a.restam <= 0 and de and de.dono != NEUTRO:
			var l := Item.quedas(a.tipo)
			por_item(l[int(sorteio.prox() * l.size())], t.x, t.z)
	unidades.erase(t.id)
	morreu.emit(t)


func por_item(tipo: String, x: float, z: float) -> void:
	var i := ItemNoChao.new()
	i.id = _prox_id
	_prox_id += 1
	i.tipo = tipo
	i.x = x
	i.z = z
	i.cargas = Item.de(tipo).cargas
	itens.append(i)
	caiu_item.emit(i)


## Os heróis inimigos em volta de quem caiu dividem a experiência.
func _dar_experiencia(t: Unidade, dono: int) -> void:
	var herois := perto(t.x, t.z, ALCANCE_DA_EXPERIENCIA).filter(func(e: Unidade) -> bool: return e.dono == dono and e.f.heroi)
	if herois.is_empty():
		return
	var quanto := t.f.nivel_de_criatura * 24.0 if t.dono == NEUTRO else 60.0 if t.f.predio else 12.0 if t.f.invocada else 80.0 + (t as Heroi).nivel * 40.0 if t.f.heroi else 14.0 + t.f.suprimento * 16.0
	for h: Heroi in herois:
		if t.dono != NEUTRO or h.nivel < NIVEL_SEM_EXPERIENCIA:
			ganhar_experiencia(h, quanto / sqrt(herois.size()))


func ganhar_experiencia(h: Heroi, quanto: float) -> void:
	h.experiencia += quanto
	while h.nivel < Heroi.NIVEL_MAXIMO and h.experiencia >= Habilidade.experiencia(h.nivel):
		h.nivel += 1
		h.pontos += 1
		h.vida_max += Heroi.VIDA_POR_NIVEL
		h.vida += Heroi.VIDA_POR_NIVEL
		h.mana_max += Heroi.MANA_POR_NIVEL
		h.mana += Heroi.MANA_POR_NIVEL
		subiu_de_nivel.emit(h)


func curar(t: Unidade, a: float) -> void:
	if t.vida > 0.0:
		t.vida = minf(t.vida_max, t.vida + a)


func aplicar(t: Unidade, nome: String, tipo: String, duracao: float, valor: float) -> void:
	if t.vida <= 0.0 or t.f.predio or (tipo in ["atordoado", "lento"] and t.f.heroi and t.tem_efeito("fury")):
		return
	for e in t.efeitos:
		if e.nome == nome:
			e.tempo = maxf(e.tempo, duracao)
			e.valor = valor
			return
	t.efeitos.append({nome = nome, tipo = tipo, tempo = duracao, valor = valor})


func _bater(u: Unidade, t: Unidade) -> void:
	var f := u.f
	var k := fator_ataque(u)
	var a := dano_a_mais(u)
	var dano := (f.dano_min + a) * k + sorteio.prox() * ((f.dano_max + a) * k - (f.dano_min + a) * k)
	u.ultimo_combate = tempo
	if f.a_distancia:
		atirar(u, t, dano, f.tipo_dano, f.projetil)
		return
	if t.f.esquiva and sorteio.prox() < t.f.esquiva:
		esquivou.emit(t)
		return
	golpeou.emit(u, t)
	var causado := ferir(t, dano, f.tipo_dano, u)
	if f.area: # golpe largo: metade do dano em quem está em volta
		for e in perto(t.x, t.z, f.area):
			if e.time != u.time and e != t and not e.f.voa:
				ferir(e, dano * 0.5, f.tipo_dano, u)
	if t.f.predio:
		return
	if f.atordoa and sorteio.prox() < f.atordoa:
		aplicar(t, "pancada", "atordoado", 0.5 if t.f.heroi else 1.1, 1.0)
	var rouba := f.roubo_de_vida + u.soma("vampiro")
	if rouba:
		curar(u, causado * rouba)


func atirar(u: Unidade, t: Unidade, dano: float, tipo_dano: String, projetil: String, efeito := {}) -> void:
	var p := Projetil.new()
	p.tipo = projetil
	p.efeito = efeito
	p.x0 = u.x + sin(u.giro) * 0.5
	p.z0 = u.z + cos(u.giro) * 0.5
	p.y0 = mapa.altura(p.x0, p.z0) + (3.4 if u.f.predio else 3.0 if u.f.voa else 1.7 if u.f.heroi else 1.35)
	p.x = p.x0
	p.y = p.y0
	p.z = p.z0
	p.ax = p.x0
	p.ay = p.y0
	p.az = p.z0
	p.alvo = t.id
	p.tx = t.x
	p.tz = t.z
	p.ty = _altura_do_alvo(t)
	p.origem = u.id
	p.dono = u.dono
	var d := _dist(t.x, t.z, p.x0, p.z0)
	p.tempo = maxf(0.08, d / VOO[p.tipo][0])
	p.arco = VOO[p.tipo][1] * minf(1.0, d / 9.0)
	p.dano = dano
	p.tipo_dano = tipo_dano
	p.area = u.f.area
	projeteis.append(p)
	atirou.emit(p)


func _altura_do_alvo(t: Unidade) -> float:
	return mapa.altura(t.x, t.z) + (0.7 + ALTURA_DO_VOO if t.f.voa else 1.6 if t.f.predio else 0.95)


func _passo_projeteis() -> void:
	var restam: Array[Projetil] = []
	for p in projeteis:
		var t := pegar(p.alvo)
		if t:
			p.tx = t.x
			p.tz = t.z
			p.ty = _altura_do_alvo(t)
		p.ax = p.x
		p.ay = p.y
		p.az = p.z
		p.parte = minf(1.0, p.parte + DT / p.tempo)
		p.x = lerpf(p.x0, p.tx, p.parte)
		p.z = lerpf(p.z0, p.tz, p.parte)
		p.y = lerpf(p.y0, p.ty, p.parte) + sin(p.parte * PI) * p.arco
		if p.parte < 1.0:
			restam.append(p)
			continue
		acertou.emit(p)
		var de := pegar(p.origem)
		if p.area:
			var time := jogadores[p.dono].time
			for e in perto(p.tx, p.tz, p.area):
				if e.time != time and not (e.f.voa and p.tipo_dano == "s"):
					ferir(e, p.dano * (1.0 if e.id == p.alvo else 0.55), p.tipo_dano, de)
		elif t:
			if t.f.esquiva and p.tipo_dano != "m" and sorteio.prox() < t.f.esquiva:
				esquivou.emit(t)
			else:
				ferir(t, p.dano, p.tipo_dano, de)
				if p.efeito:
					aplicar(t, p.efeito.nome, p.efeito.tipo, p.efeito.tempo, p.efeito.valor)
	projeteis = restam


func _passo_zonas() -> void:
	for q in zonas:
		q.resta -= DT
		q.proximo -= DT
		if q.proximo > 0.0:
			continue
		q.proximo += q.intervalo
		Herois.pulsar(self, q, pegar(q.origem))
	if zonas:
		zonas = zonas.filter(func(q: Zona) -> bool: return q.resta > 0.0)


# ---- movimento ----

## Anda até o ponto. Devolve verdadeiro quando chegou ou desistiu. "dentro" e "arvore" são o
## destino que também é obstáculo, como em Caminhos.linha_livre.
func _ir(u: Unidade, x: float, z: float, folga: float, dentro := 0, arvore := -1) -> bool:
	var d := _dist(x, z, u.x, u.z)
	if d <= folga:
		u.tem_caminho = false
		return true
	if u.f.voa:
		_guiar(u, x, z)
		return false
	if not u.tem_caminho or _dist(u.destino_x, u.destino_z, x, z) > (3.0 if d > 12.0 else 1.1):
		if u.recalcular > tempo:
			if not u.tem_caminho:
				return false
		elif caminhos.linha_livre(u.x, u.z, x, z, dentro, arvore):
			_novo_caminho(u, PackedFloat64Array([x, z]), x, z, 0.15)
		elif _buscas < 14:
			_buscas += 1
			_novo_caminho(u, caminhos.achar(u.x, u.z, x, z, dentro, arvore), x, z, 0.4 + sorteio.prox() * 0.3)
		elif not u.tem_caminho:
			return false
	var n := u.caminho.size() / 2
	if u.ponto >= n:
		u.tem_caminho = false
		if _dist(x, z, u.x, u.z) < folga + 2.0:
			return true
		u.vezes_preso += 1.0
		if u.vezes_preso > 5.0:
			u.vezes_preso = 0.0
			return true
		return false
	var px := u.caminho[u.ponto * 2]
	var pz := u.caminho[u.ponto * 2 + 1]
	var dp := _dist(px, pz, u.x, u.z)
	if dp < (0.45 if u.ponto < n - 1 else 0.2):
		u.ponto += 1
		return false
	if u.dist_ponto >= 0.0 and u.ultimo_ponto == u.ponto and dp > u.dist_ponto - u.velocidade() * DT * 0.3:
		# Não está avançando: tenta outro caminho e, por fim, dá um passo para o lado.
		u.preso += DT
		if u.preso > 0.7:
			u.preso = 0.0
			u.tem_caminho = false
			u.vezes_preso += 1.0
			u.recalcular = 0.0
			if u.vezes_preso > 4.0:
				u.vezes_preso = 0.0
				if d < folga + 3.5 or u.ordem.get("t") == "mover":
					return true
				var q := caminhos.livre_perto(u.x + (sorteio.prox() - 0.5) * 2.0, u.z + (sorteio.prox() - 0.5) * 2.0, 3.0)
				u.x = q[0]
				u.z = q[1]
	else:
		u.preso = maxf(0.0, u.preso - DT * 0.5)
		if u.dist_ponto >= 0.0 and dp < u.dist_ponto:
			u.vezes_preso = maxf(0.0, u.vezes_preso - 0.02)
	u.dist_ponto = dp
	u.ultimo_ponto = u.ponto
	_guiar(u, px, pz)
	return false


func _novo_caminho(u: Unidade, c: PackedFloat64Array, x: float, z: float, espera: float) -> void:
	u.caminho = c
	u.tem_caminho = true
	u.ponto = 0
	u.destino_x = x
	u.destino_z = z
	u.recalcular = tempo + espera


func _guiar(u: Unidade, x: float, z: float) -> void:
	if u.golpe > 0.0 and u.golpe < 0.55:
		return
	var a := atan2(x - u.x, z - u.z)
	_virar(u, a, 11.0)
	var s := u.velocidade() * DT
	var k := minf(1.0, _dist(x, z, u.x, u.z) / s) * s
	_deslocar(u, sin(a) * k, cos(a) * k)
	u.andou = true


func _deslocar(u: Unidade, dx: float, dz: float) -> void:
	if u.f.voa:
		u.x = clampf(u.x + dx, 3.0, N - 3.0)
		u.z = clampf(u.z + dz, 3.0, N - 3.0)
		return
	var aqui := mapa.bloqueio[Caminhos.casa(u.x, u.z)]
	if _cabe(u.x + dx, u.z + dz, aqui):
		u.x += dx
		u.z += dz
	elif _cabe(u.x + dx, u.z, aqui):
		u.x += dx
	elif _cabe(u.x, u.z + dz, aqui):
		u.z += dz


func _cabe(x: float, z: float, aqui: int) -> bool:
	var b := mapa.bloqueio[Caminhos.casa(x, z)]
	return b == 0 or b == aqui


func _virar(u: Unidade, a: float, rapidez: float) -> bool:
	var d := fposmod(a - u.giro + PI, TAU) - PI
	var m := rapidez * DT
	u.giro += clampf(d, -m, m)
	return absf(d) < 0.5


## Empurra tropas que ficaram uma em cima da outra.
func _separar() -> void:
	for u: Unidade in unidades.values():
		if u.f.predio or u.escondida or u.trabalhando:
			continue
		var px := 0.0
		var pz := 0.0
		var raio := u.f.raio
		var cx := int(u.x / 4.0)
		var cz := int(u.z / 4.0)
		for j in range(maxi(0, cz - 1), mini(31, cz + 1) + 1):
			for i in range(maxi(0, cx - 1), mini(31, cx + 1) + 1):
				for e: Unidade in _grade[j * LADO + i]:
					var dx := u.x - e.x
					var dz := u.z - e.z
					var r := (raio + e.f.raio) * 0.96
					var q := dx * dx + dz * dz
					if q >= r * r or e == u or e.vida <= 0.0 or e.f.predio or e.trabalhando or e.f.voa != u.f.voa:
						continue
					var d := sqrt(q)
					if d == 0.0:
						d = 0.01
					var peso := 0.3 if u.golpe > 0.0 else 0.8 if e.golpe > 0.0 else 0.7 if raio < e.f.raio else 0.45
					var k := (r - d) / d * peso * 0.8
					px += dx * k
					pz += dz * k
					if q < 0.001: # no mesmo ponto não há direção: cada uma vai para um lado
						px += (u.id % 3 - 1) * 0.05
						pz += 0.03
					if u.andou and not e.andou:
						px += dz / d * 0.015
						pz -= dx / d * 0.015
		var l := sqrt(px * px + pz * pz)
		if l > 0.2:
			px *= 0.2 / l
			pz *= 0.2 / l
		if l > 0.001:
			_deslocar(u, px, pz)


# ---- comportamento ----

func _lutar(u: Unidade, t: Unidade, parada := false) -> void:
	var f := u.f
	var g := vao(u, t)
	if g <= u.alcance() + (0.8 if u.golpe > 0.0 else 0.0) and g >= f.alcance_min - 0.6:
		u.tem_caminho = false
		var de_frente := _virar(u, atan2(t.x - u.x, t.z - u.z), 13.0)
		if de_frente and u.recarga <= 0.0 and u.golpe == 0.0:
			u.golpe = 0.001
			u.alvo_golpe = t.id
			u.recarga = f.recarga / u.ritmo_ataque()
			u.duracao_golpe = minf(u.recarga * 0.8, 0.85)
		return
	if parada:
		return
	if g < f.alcance_min: # perto demais para um engenho de cerco: recua
		var a := atan2(u.x - t.x, u.z - t.z)
		_ir(u, u.x + sin(a) * 3.0, u.z + cos(a) * 3.0, 0.3)
		return
	_ir(u, t.x, t.z, 0.1, t.id if t.f.predio else 0)


func _escolher_alvo(u: Unidade, r: float) -> Unidade:
	var melhor: Unidade = null
	var nota := 1e9
	for e in perto(u.x, u.z, r):
		if e.time == u.time or not alcanca(u, e):
			continue
		if (e.f.predio or not u.provocada >> e.dono & 1) if u.dono == NEUTRO else pacifica(u, e):
			continue
		var s := vao(u, e)
		if s < u.f.alcance_min:
			continue
		if e.f.predio: # construção só se não houver outra coisa; cerco faz o contrário
			s += -6.0 if u.f.tipo_dano == "s" else 1.0 if e.f.dano_max and (e as Construcao).pronta() else 9.0
		elif e.f.trabalhador:
			s += 3.0
		elif e.f.mana and not e.f.heroi:
			s -= 0.7
		if u.alvo == e.id:
			s -= 1.5
		if s < nota:
			nota = s
			melhor = e
	return melhor


## Procura inimigos e combate. "coleira" é o quanto pode se afastar do ponto que guarda.
func _engajar(u: Unidade, lx := 0.0, lz := 0.0, coleira := 0.0) -> bool:
	var t := pegar(u.alvo)
	if not _inimigo(u, t) or not alcanca(u, t):
		t = null
	if t and coleira and _dist(u.x, u.z, lx, lz) > coleira and vao(u, t) > u.alcance() + 1.0:
		u.alvo = 0
		u.sem_mirar = tempo + 1.2
		return false
	var vez := passo_n + u.id
	if (not t or vez % 14 == 0) and u.sem_mirar <= tempo and vez % 5 == 0:
		var n := _escolher_alvo(u, maxf(7.5, u.alcance() + 1.5))
		if n and (not t or (t.f.predio and not n.f.predio) or vao(u, t) > u.alcance() + 0.5):
			t = n
	u.alvo = t.id if t else 0
	if not t:
		return false
	if vao(u, t) > 18.0:
		u.alvo = 0
		return false
	_lutar(u, t)
	return true


func _proxima_ordem(u: Unidade) -> void:
	u.ordem = {} if u.fila.is_empty() else u.fila.pop_front()
	u.tem_caminho = false
	u.preso = 0.0
	u.vezes_preso = 0.0
	u.entregando = false
	u.alvo = 0
	u.posto_x = u.x
	u.posto_z = u.z


func _passo_unidade(u: Unidade) -> void:
	u.ax = u.x
	u.az = u.z
	u.andou = false
	u.trabalhando = false
	if u.clarao > 0.0:
		u.clarao -= DT * 3.0
	if u.recarga > 0.0:
		u.recarga -= DT
	if u.some_em > 0.0:
		u.some_em -= DT
		if u.some_em <= 0.0:
			matar(u)
			return
	if u.efeitos:
		_passo_efeitos(u)
	var h := u as Heroi
	curar(u, (u.f.regenera + (0.0 if em_combate(u) else 0.7) + (0.7 + h.nivel * 0.1 if h else 0.0)) * DT)
	if u.mana_max:
		u.mana = minf(u.mana_max, u.mana + (1.0 + h.nivel * 0.1 + h.dos_itens("regenera_mana") if h else 0.85) * DT)
	if u.escondida:
		_ordem_de_trabalho(u)
		return
	if u.efeitos and u.atordoada():
		u.golpe = 0.0
		return
	if u.golpe > 0.0:
		var antes := u.golpe
		u.golpe += DT / u.duracao_golpe
		if antes < 0.5 and u.golpe >= 0.5 and u.alvo_golpe:
			var t := pegar(u.alvo_golpe)
			if t and vao(u, t) < u.alcance() + 2.2:
				_bater(u, t)
			u.alvo_golpe = 0
		if u.golpe >= 1.0:
			u.golpe = 0.0
	if u.f.habilidade and u.magia_ligada and (passo_n + u.id) % 9 == 0 and u.ordem.get("t") != "mover":
		_usar_magia(u)
	if h and h.aprendidas and (passo_n + u.id) % 10 == 0:
		_espalhar_auras(h)

	var o := u.ordem
	if o.is_empty():
		if u.f.trabalhador:
			_ocioso(u)
			return
		if u.acampamento >= 0:
			_guardar_acampamento(u)
			return
		if not _engajar(u, u.posto_x, u.posto_z, 13.0) and _dist(u.x, u.z, u.posto_x, u.posto_z) > 5.0:
			_ir(u, u.posto_x, u.posto_z, 1.0)
		return
	u.ociosa_desde = 0.0
	match o.t:
		"mover":
			if _ir(u, o.x, o.z, 0.3):
				_proxima_ordem(u)
		"avancar":
			if not _engajar(u) and _ir(u, o.x, o.z, 0.5):
				_proxima_ordem(u)
		"patrulhar":
			if not _engajar(u) and _ir(u, o.x, o.z, 0.5):
				u.ordem = {t = "patrulhar", x = o.x2, z = o.z2, x2 = o.x, z2 = o.z}
				u.tem_caminho = false
		"atacar":
			var t := pegar(o.id)
			if _inimigo(u, t) and alcanca(u, t):
				_lutar(u, t)
			else:
				_proxima_ordem(u)
		"manter":
			var t := pegar(u.alvo)
			if not _inimigo(u, t) or vao(u, t) > u.alcance():
				t = _escolher_alvo(u, u.alcance() + u.f.raio) if (passo_n + u.id) % 4 == 0 else null
			u.alvo = t.id if t else 0
			if t:
				_lutar(u, t, true)
		"seguir":
			var t := pegar(o.id)
			if t:
				_ir(u, t.x, t.z, t.f.raio + u.f.raio + 1.0)
			else:
				_proxima_ordem(u)
		"usar":
			_ordem_de_habilidade(h)
		"recolher":
			_ordem_de_recolher(h)
		_:
			_ordem_de_trabalho(u)


## Criatura neutra: persegue quem a provocou, mas não vai longe, e esquece a briga quando ela acaba.
func _guardar_acampamento(u: Unidade) -> void:
	var longe := _dist(u.x, u.z, u.posto_x, u.posto_z)
	if u.voltando:
		if _ir(u, u.posto_x, u.posto_z, 0.6):
			u.voltando = false
		curar(u, u.vida_max * 0.05 * DT)
	elif longe > 15.0:
		u.voltando = true
		u.alvo = 0
		u.provocada = 0
	elif not u.provocada:
		u.alvo = 0
		if longe > 1.0:
			_ir(u, u.posto_x, u.posto_z, 1.0)
	elif not _engajar(u, u.posto_x, u.posto_z, 14.0):
		if not em_combate(u):
			u.provocada = 0
		_ir(u, u.posto_x, u.posto_z, 1.0)


## Passa o tempo dos efeitos e aplica os que curam ou ferem aos poucos.
func _passo_efeitos(u: Unidade) -> void:
	var vida := 0.0
	var mana := 0.0
	var giro := 0.0
	for e in u.efeitos:
		e.tempo -= DT
		match e.tipo:
			"vida": vida += e.valor
			"mana": mana += e.valor
			"gira": giro = e.valor
	if vida:
		curar(u, vida * DT)
	if mana and u.mana_max:
		u.mana = minf(u.mana_max, u.mana + mana * DT)
	if giro and (passo_n + u.id) % 5 == 0: # machados que ferem quem está em volta
		for e in perto(u.x, u.z, 3.0):
			if e.time != u.time:
				ferir(e, giro * DT * 5.0 * (0.4 if e.f.predio else 1.0), "m", u, true)
	u.efeitos = u.efeitos.filter(func(e: Dictionary) -> bool: return e.tempo > 0.0)
	var h := u as Heroi
	if h and h.vida_da_furia and not h.tem_efeito("fury"):
		h.vida_max -= h.vida_da_furia
		h.vida = minf(h.vida, h.vida_max)
		h.vida_da_furia = 0.0


## As auras duram pouco e são renovadas a cada meio segundo em quem estiver por perto.
func _espalhar_auras(h: Heroi) -> void:
	for k: String in h.aprendidas:
		var q := Habilidade.de(k)
		if q.modo != "aura":
			continue
		for e in perto(h.x, h.z, q.raio):
			if e.time == h.time and not e.f.predio:
				for i in q.aura.size():
					aplicar(e, "aura_%s_%d" % [k, i], q.aura[i][0], 0.8, q.aura[i][1][h.nivel_de(k) - 1])


## Chega perto o bastante e usa a habilidade da ordem.
func _ordem_de_habilidade(u: Heroi) -> void:
	var o := u.ordem
	var id: int = o.get("id", 0)
	var t := pegar(id)
	if id and not t:
		_proxima_ordem(u)
		return
	if t:
		o.x = t.x
		o.z = t.z
	var q := Habilidade.de(o.habilidade)
	if q.alcance and q.modo != "propria" and o.habilidade != "blink" and (vao(u, t) if t else _dist(o.x, o.z, u.x, u.z)) > q.alcance:
		_ir(u, o.x, o.z, 0.5, t.id if t and t.f.predio else 0)
		return
	usar_habilidade(u, o.habilidade, o.x, o.z, t)
	_proxima_ordem(u)


## Vai até o item do chão e o põe na bolsa.
func _ordem_de_recolher(u: Heroi) -> void:
	var item: ItemNoChao = null
	for i in itens:
		if i.id == u.ordem.id:
			item = i
	if item and not _ir(u, item.x, item.z, 0.9):
		return
	if item and u.itens.size() >= Item.VAGAS:
		bolsa_cheia.emit(u)
	elif item:
		itens.erase(item)
		u.guardar(item.tipo, item.cargas)
		recolheu.emit(u, item)
	_proxima_ordem(u)


## Gasta uma carga de um item da bolsa. Falso se ele não é de usar ou se ainda é cedo.
func usar_item(u: Heroi, vaga: int) -> bool:
	if vaga >= u.itens.size() or u.vida <= 0.0 or u.item_volta_em > tempo:
		return false
	var meu := u.itens[vaga]
	var i := Item.de(meu.tipo)
	if not i.cargas:
		return false
	if i.cura_em_volta:
		for e in perto(u.x, u.z, Item.RAIO_DA_CURA):
			if e.time == u.time and not e.f.predio:
				curar(e, i.cura)
	else:
		curar(u, i.cura)
	u.mana = minf(u.mana_max, u.mana + i.da_mana)
	u.item_volta_em = tempo + Item.RECARGA
	meu.cargas -= 1
	if meu.cargas <= 0:
		u.itens.remove_at(vaga)
	usou_item.emit(u, i.tipo)
	return true


## Usa na hora, de onde está. Devolve falso se falta mana, a recarga não terminou ou não aprendeu.
func usar_habilidade(u: Heroi, qual: String, x: float, z: float, t: Unidade = null) -> bool:
	var nivel := u.nivel_de(qual)
	var q := Habilidade.de(qual)
	if not nivel or q.modo == "aura" or u.mana < q.mana or u.recarga_de(qual, tempo) > 0.0 or u.atordoada():
		return false
	var de := Vector2(u.x, u.z)
	Herois.usar(self, u, qual, nivel, x, z, t)
	u.volta_em[qual] = tempo + Herois.recarga(qual, nivel)
	u.mana -= q.mana
	if qual != "whirl":
		u.golpe = 0.001
		u.duracao_golpe = 0.8
		u.alvo_golpe = 0
		if x != u.x or z != u.z:
			u.giro = atan2(x - u.x, z - u.z)
	usou.emit(u, qual, de, x, z, t)
	return true


## Coletar, construir e reparar: ver Partida.
func _ordem_de_trabalho(u: Unidade) -> void:
	_proxima_ordem(u)


func _ocioso(_u: Unidade) -> void:
	pass


## Obra e produção ficam em Partida; aqui, só o tiro das torres e fortalezas.
func _passo_construcao(b: Construcao) -> void:
	b.ax = b.x
	b.az = b.z
	if b.clarao > 0.0:
		b.clarao -= DT * 3.0
	if not b.pronta() or not b.f.dano_max:
		return
	if b.recarga > 0.0:
		b.recarga -= DT
	if b.recarga > 0.0 or (passo_n + b.id) % 4:
		return
	var alvo: Unidade = null
	var menor := 1e9
	for e in perto(b.x, b.z, b.f.alcance + b.f.raio):
		if not _inimigo(b, e) or (e.f.predio and b.f.papel != "tower") or pacifica(b, e):
			continue
		var d := _dist(e.x, e.z, b.x, b.z)
		if e.f.predio: # a torre só atira em construção se não houver tropa no alcance
			d += 1000.0
		if d < menor:
			menor = d
			alvo = e
	if alvo:
		b.recarga = b.f.recarga
		b.giro = atan2(alvo.x - b.x, alvo.z - b.z)
		_bater(b, alvo)


func _usar_magia(u: Unidade) -> void:
	var magia := u.f.habilidade
	var custo: Array = MAGIAS[magia]
	if u.mana < custo[0] or u.recarga_magia > tempo:
		return
	var alvo := _alvo_da_magia(u, magia, custo[2])
	if not alvo:
		return
	lancou.emit(u, alvo, magia)
	var x := alvo.x
	var z := alvo.z
	match magia:
		"heal":
			curar(alvo, 36.0)
		"frost":
			for e in perto(x, z, 2.4):
				if e.time != u.time:
					ferir(e, 35.0, "m", u)
					aplicar(e, "frost", "lento", 4.0, 0.35)
		"wisp":
			aplicar(alvo, "wisp", "atordoado", 1.5 if alvo.f.heroi else 3.5, 1.0)
		"starchain":
			corrente(u, alvo, 4, 60.0, 0.78, magia)
		"frenzy":
			aplicar(alvo, "frenzy", "veloz", 18.0, 0.4)
		"raise":
			var c := _cadaver_perto(u)
			c.quando = -99.0 # cada corpo serve uma vez
			for lado in [-0.5, 0.5]:
				invocar("n_skel", u, c.x + lado, c.z, 45.0, c.id)
		"imp":
			invocar("d_fiend" if jogadores[u.dono].melhorias[2] else "d_imp", u, u.x + sin(u.giro) * 1.5, u.z + cos(u.giro) * 1.5, 40.0)
		"alch":
			por_zona("alch", u, x, z, 2.3, 4.0, 0.5)
	u.recarga_magia = tempo + custo[1]
	u.mana -= custo[0]
	u.golpe = 0.001
	u.duracao_golpe = 0.8
	u.alvo_golpe = 0
	if x != u.x or z != u.z:
		u.giro = atan2(x - u.x, z - u.z)


## Em quem usar a habilidade agora, ou nulo se não é hora. Quem invoca devolve a si mesmo.
func _alvo_da_magia(u: Unidade, magia: String, alcance: float) -> Unidade:
	match magia:
		"heal": # quem está mais ferido
			return _melhor(u, alcance, func(e: Unidade) -> bool: return e.time == u.time and not e.f.predio and e.vida < e.vida_max - 20.0 and not e.f.maquina,
				func(e: Unidade) -> float: return e.vida / e.vida_max)
		"frenzy": # o aliado mais robusto que esteja lutando
			return _melhor(u, alcance, func(e: Unidade) -> bool: return e.time == u.time and not e.f.predio and e != u and not e.f.trabalhador and em_combate(e) and not e.tem_efeito("frenzy"),
				func(e: Unidade) -> float: return -e.vida_max)
		"wisp":
			return _inimigo_perto(u, alcance, func(e: Unidade) -> bool: return not e.atordoada())
		"raise":
			return u if _cadaver_perto(u) and (em_combate(u) or _inimigo_perto(u, 13.0)) else null
		"imp":
			return u if em_combate(u) or _inimigo_perto(u, 11.0) else null
	return _inimigo_perto(u, alcance)


func _melhor(u: Unidade, r: float, serve: Callable, nota: Callable) -> Unidade:
	var melhor: Unidade = null
	var menor := 1e9
	for e in perto(u.x, u.z, r):
		if serve.call(e):
			var s: float = nota.call(e)
			if s < menor:
				menor = s
				melhor = e
	return melhor


## Tropa inimiga mais próxima.
func _inimigo_perto(u: Unidade, r: float, serve := Callable()) -> Unidade:
	return _melhor(u, r, func(e: Unidade) -> bool: return e.time != u.time and not e.f.predio and not pacifica(u, e) and (not serve or serve.call(e)),
		func(e: Unidade) -> float: return _dist(e.x, e.z, u.x, u.z))


func _cadaver_perto(u: Unidade) -> Cadaver:
	for c in cadaveres:
		var idade := tempo - c.quando
		if idade > 1.2 and idade < 26.0 and _dist(c.x, c.z, u.x, u.z) < MAGIAS.raise[2]:
			return c
	return null


## Raio que salta para o inimigo mais próximo que ainda não atingiu, cada vez mais fraco.
func corrente(u: Unidade, t: Unidade, saltos: int, dano: float, perda: float, habilidade: String) -> void:
	var atingidos := {}
	var de := u
	for i in saltos:
		if not t:
			return
		atingidos[t.id] = true
		saltou.emit(de, t, habilidade)
		ferir(t, dano, "m", u)
		dano *= perda
		de = t
		t = _melhor(de, 6.0, func(e: Unidade) -> bool: return e.time != u.time and not e.f.predio and not atingidos.has(e.id) and not pacifica(u, e),
			func(e: Unidade) -> float: return _dist(e.x, e.z, de.x, de.z))


func por_zona(habilidade: String, u: Unidade, x: float, z: float, raio: float, duracao: float, intervalo: float, nivel := 1) -> void:
	var q := Zona.new()
	q.habilidade = habilidade
	q.nivel = nivel
	q.x = x
	q.z = z
	q.raio = raio
	q.dono = u.dono
	q.origem = u.id
	q.resta = duracao
	q.intervalo = intervalo
	q.proximo = intervalo
	zonas.append(q)
	abriu_zona.emit(q)


# ---- ordens ----

func ordenar(u: Unidade, o: Dictionary, na_fila := false) -> void:
	if na_fila and not u.ordem.is_empty():
		u.fila.append(o)
		return
	u.fila.clear()
	u.entregando = false
	u.pronta_em = 0.0
	u.tem_caminho = false
	u.alvo = 0
	u.preso = 0.0
	u.vezes_preso = 0.0
	u.recalcular = 0.0
	if u.golpe < 0.5:
		u.golpe = 0.0
	if o.t == "parar":
		u.ordem = {}
		u.posto_x = u.x
		u.posto_z = u.z
	else:
		u.ordem = o


## Manda um grupo a um ponto em formação: corpo a corpo na frente, atiradores e cerco atrás.
func ordenar_grupo(us: Array[Unidade], t: String, x: float, z: float, na_fila := false) -> void:
	var n := us.size()
	if n == 0:
		return
	if n == 1:
		_mandar(us[0], t, x, z, na_fila)
		return
	var cx := 0.0
	var cz := 0.0
	for u in us:
		cx += u.x / n
		cz += u.z / n
	var a := atan2(x - cx, z - cz)
	var colunas := ceili(sqrt(n * 1.8))
	var ordem := _em_ordem(us, func(u: Unidade) -> float:
		var fileira := (30.0 if u.f.tipo_dano == "s" else 20.0) if u.f.a_distancia else 40.0 if u.f.trabalhador else 0.0
		return fileira + (5.0 if u.f.heroi else 0.0) - u.f.vida / 1000.0)
	var recuo := 0.0
	var i := 0
	while i < n:
		var fila := ordem.slice(i, i + colunas)
		var largura := 0.0
		for u in fila:
			largura += u.f.raio * 2.0 + 0.35
		fila = _em_ordem(fila, func(u: Unidade) -> float: return (u.x - cx) * cos(a) - (u.z - cz) * sin(a))
		var o := -largura / 2.0
		var fundo := 0.0
		for u in fila:
			o += u.f.raio + 0.17
			_mandar(u, t, x + cos(a) * o - sin(a) * recuo, z - sin(a) * o - cos(a) * recuo, na_fila)
			o += u.f.raio + 0.17
			fundo = maxf(fundo, u.f.raio)
		recuo += fundo * 2.0 + 0.45
		i += colunas


func _mandar(u: Unidade, t: String, x: float, z: float, na_fila: bool) -> void:
	var p := caminhos.livre_perto(x, z)
	if u.f.voa:
		p = [x, z]
	ordenar(u, {t = t, x = p[0], z = p[1], x2 = u.x, z2 = u.z}, na_fila)


## Ordena pela nota e, no empate, mantém a ordem de antes, o que sort_custom não garante.
func _em_ordem(us: Array[Unidade], nota: Callable) -> Array[Unidade]:
	var pares := []
	for i in us.size():
		pares.append([nota.call(us[i]), i])
	pares.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0] or (p[0] == q[0] and p[1] < q[1]))
	var l: Array[Unidade] = []
	for p in pares:
		l.append(us[p[1]])
	return l
