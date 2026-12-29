class_name Tropas
extends Node3D
## Põe a Partida em cena: avança os passos, desenha tropas e construções entre um passo e outro
## e transforma os acontecimentos em efeitos.

const JOGADOR := 0
const RIVAL := 1
const DO_JOGADOR := Color(0.35, 1, 0.4) ## Círculos e barras: do jogador, de aliados e de inimigos.
const DE_ALIADO := Color(0.35, 0.78, 1)
const DE_INIMIGO := Color(1, 0.3, 0.22)
const COR_DO_POVO := {h = Vector3(0.17, 0.4, 0.9), a = Vector3(0.61, 0.3, 1.0), o = Vector3(0.86, 0.2, 0.12), v = Vector3(0.04, 0.52, 0.36)}
## Para quem joga com um povo que já tem dono, nesta ordem. O vermelho fica de fora se há nogoons, que já são assim.
const CORES_A_MAIS := [Vector3(0.8, 0.09, 0.1), Vector3(0.9, 0.6, 0.08), Vector3(0.08, 0.68, 0.76), Vector3(0.93, 0.4, 0.62), Vector3(0.5, 0.74, 0.12), Vector3(0.8, 0.8, 0.84), Vector3(0.42, 0.24, 0.12), Vector3(0.1, 0.1, 0.14)]
const COR_DA_MAGIA := {h = Color(0.6, 0.8, 1), a = Color(0.7, 0.6, 1), o = Color(1, 0.4, 0.15), v = Color(0.5, 1, 0.7)}
const COM_MODELO := {arrow = "p_arrow", rock = "p_rock", spear = "p_spear", bomb = "p_bomb", ball = "p_ball"} ## Projéteis que são objetos.
const COR_DA_ZONA := {alch = Color(0.5, 1, 0.3), blizzard = Color(0.6, 0.85, 1), embers = Color(1, 0.45, 0.1), volley = Color(0.7, 0.7, 1), starfall = Color(0.8, 0.6, 1), vsmoke = Color(0.6, 0.65, 0.62), vbomb = Color(1, 0.6, 0.2)}
const COR_DO_NEUTRO := Color(1, 0.85, 0.3)
## Som de cada projétil ao sair e de cada zona ao se abrir. Os que faltam são mágicos.
const SOM_DO_TIRO := {arrow = "arrow", marrow = "arrow", spear = "arrow", bullet = "gun", ball = "boom", rock = "thud", bomb = "arrow", fire = "fire", ice = "ice"}
const SOM_DA_ZONA := {embers = "fire", volley = "arrow", blizzard = "storm", starfall = "dark", alch = "fire", vsmoke = "fire", vbomb = "horn"}
const BOLSA := Vector3(0, 0.5, 0) ## Do chão ao meio de um item caído.
const TAMANHO_DO_HEROI := 1.05
const TEMPO_CORPO := 24.0 ## Segundos até o corpo começar a afundar.

class Figura:
	var u: Unidade
	var no: MeshInstance3D
	var altura: float ## Do pé ao topo do modelo.
	var fase := 0.0
	var andando := 0.0
	var morta := -1.0 ## Segundos desde a morte, ou -1.
	var chao: float
	var modelo: String
	var rotulo: Label3D ## Nome, só nas construções.
	var tamanho := 1.0
	var volta := 0.0 ## Quanto já girou no Redemoinho de Machados.
	var carga: MeshInstance3D ## O que o trabalhador traz nas costas.
	var mudou := false ## A construção mudou de modelo enquanto o jogador não a via.
	var obra_vista := 1.0 ## Quanto da obra já estava erguido na última vez em que ele a viu.

@export var mapa: MapaVisual
@export var efeitos: Efeitos
@export var camera: CameraRTS

var sim: Partida
var nevoa := Nevoa.new(JOGADOR)
var figuras := {} ## id -> Figura das tropas vivas e das construções.
var selecao: Array[int] = [] ## Quem ganha círculo e barra. Escrito pelo Comando.
var sobre := 0 ## Tropa ou construção sob o ponteiro.
var mina_escolhida: Mina
var mina_sobre: Mina
var item_sobre: Simulacao.ItemNoChao
var nomes_visiveis := false:
	set(v):
		nomes_visiveis = v
		for f: Figura in figuras.values():
			if f.rotulo:
				f.rotulo.visible = v
var todas_as_barras := false
var velocidade := 1.0 ## Do jogo; 0 é pausa.
var ms_passo := 0.0 ## Tempo médio de um passo da simulação, em milissegundos.
var _corpos: Array[Figura] = []
var _itens := {} ## ItemNoChao -> MeshInstance3D
var _projeteis := {} ## Projetil -> MeshInstance3D, ou null se for só brilho.
var _sobra := 0.0


func _ready() -> void:
	efeitos.nevoa = nevoa
	for m: ShaderMaterial in [MapaVisual.TERRENO, MapaVisual.AGUA]:
		m.set_shader_parameter("nevoa_mapa", nevoa.imagem)
	Modelos.usar_nevoa(nevoa.imagem)


## Mostra uma partida, que pode já ter começado. Com névoa, só aparece o que o jogador vê. A
## lembrança é a que veio de guardar_lembranca().
func comecar(partida: Partida, com_nevoa := false, lembranca := {}) -> void:
	for f in get_children():
		remove_child(f)
		f.queue_free()
	figuras.clear()
	_corpos.clear()
	_projeteis.clear()
	selecao.clear()
	sobre = 0
	mina_escolhida = null
	mina_sobre = null
	item_sobre = null
	_itens.clear()
	_sobra = 0.0
	efeitos.limpar()
	if sim:
		sim.encerrar()
	sim = partida
	if sim.jogadores[JOGADOR].cor == Vector3.ZERO: # testes e partidas salvas antes de a cor ir com elas
		colorir(sim, sim.jogadores.slice(0, sim.lados).map(func(j: Jogador) -> String: return j.povo))
	nevoa.recomecar(com_nevoa, lembranca.get("nevoa", {}))
	nevoa.acompanhar(sim, 0.0)
	sim.nasceu.connect(_nasceu)
	sim.morreu.connect(_morreu)
	sim.golpeou.connect(_golpeou)
	sim.esquivou.connect(_esquivou)
	sim.atirou.connect(_atirou)
	sim.acertou.connect(_acertou)
	sim.lancou.connect(_lancou)
	sim.saltou.connect(func(de: Unidade, para: Unidade, k: String) -> void: efeitos.raio(_peito(de), _peito(para), Color(0.6, 0.85, 1) if k == "bolt" else Color(0.75, 0.6, 1)))
	sim.usou.connect(_usou)
	sim.explodiu.connect(_explodiu)
	sim.subiu_de_nivel.connect(func(h: Heroi) -> void: efeitos.nivel(no_solo(h.x, h.z), true))
	sim.chegou.connect(func(h: Heroi) -> void: efeitos.nivel(no_solo(h.x, h.z)))
	sim.invocou.connect(_invocou)
	sim.saqueou.connect(_saqueou)
	sim.caiu_item.connect(_caiu_item)
	sim.recolheu.connect(_recolheu)
	sim.usou_item.connect(_usou_item)
	sim.terminou_construcao.connect(_terminou)
	sim.obra_comecou.connect(func(b: Construcao) -> void:
		Sons.no_mapa("build", b.x, b.z)
		efeitos.fumaca(no_solo(b.x, b.z), 10, Color(0.55, 0.47, 0.36), 1.4))
	sim.abriu_zona.connect(func(q: Simulacao.Zona) -> void: Sons.no_mapa(SOM_DA_ZONA.get(q.habilidade, "magic"), q.x, q.z))
	sim.entregou.connect(func(u: Unidade, ouro: bool) -> void:
		if u.dono == JOGADOR:
			Sons.no_mapa("gold" if ouro else "chop", u.x, u.z, 0.22))
	sim.treinou.connect(func(u: Unidade) -> void:
		if u.dono == JOGADOR:
			Sons.no_mapa("done", u.x, u.z, 0.5))
	sim.trabalhou.connect(_trabalhou)
	sim.cortou.connect(_cortou)
	sim.arvore_caiu.connect(mapa.derrubar)
	sim.mina_acabou.connect(_mina_acabou)
	for u: Unidade in sim.unidades.values():
		_nasceu(u)
	var vistas: Dictionary = lembranca.get("construcoes", {})
	for id in vistas:
		if figuras.has(id):
			_por_construcao(figuras[id], vistas[id])
	for l in mapa.lugares_das_minas() if lembranca else []: # as que se esgotaram antes de salvar
		if not sim.minas.values().any(func(m: Mina) -> bool: return m.x == l[0] and m.z == l[1]):
			mapa.tirar_mina(l[0], l[1])
	for i in sim.itens: # a luta do menu já chega andando
		_caiu_item(i)
	for p in sim.projeteis:
		_atirou(p)


## O que o jogador sabe do mapa e como viu pela última vez as construções do rival, para salvar.
func guardar_lembranca() -> Dictionary:
	var vistas := {}
	for f: Figura in figuras.values():
		if f.u.f.predio and inimigo(f.u):
			vistas[f.u.id] = {modelo = f.modelo, obra = f.obra_vista}
	return {nevoa = nevoa.guardar(), construcoes = vistas}


func _exit_tree() -> void:
	if sim:
		sim.encerrar()


func cor(dono: int) -> Vector3:
	return MapaVisual.COR_NEUTRA if dono == Simulacao.NEUTRO else sim.jogadores[dono].cor


## Uma cor para cada lado: a do povo para o primeiro de cada um e, para os outros, as que sobram. O povo por
## sortear fica com uma das que sobram, para a cor da sala ser a mesma da partida.
static func cores_dos_povos(povos: Array) -> Array[Vector3]:
	var l: Array[Vector3] = []
	var a_mais := CORES_A_MAIS.slice(1 if "o" in povos else 0)
	for p: String in COR_DO_POVO:
		if p not in povos:
			a_mais.append(COR_DO_POVO[p])
	for i in povos.size():
		l.append(COR_DO_POVO[povos[i]] if COR_DO_POVO.has(povos[i]) and povos.find(povos[i]) == i else a_mais.pop_front())
	return l


static func colorir(s: Partida, povos: Array) -> void:
	var l := cores_dos_povos(povos)
	for i in l.size():
		s.jogadores[i].cor = l[i]


## É do time do jogador, ou é o próprio?
func aliado(u: Unidade) -> bool:
	return u.time == sim.jogadores[JOGADOR].time


## Quem o jogador pode atacar, contando as criaturas neutras.
func inimigo(u: Unidade) -> bool:
	return not aliado(u)


func _cor_do_circulo(u: Unidade) -> Color:
	return DO_JOGADOR if u.dono == JOGADOR else COR_DO_NEUTRO if u.dono == Simulacao.NEUTRO else DE_ALIADO if aliado(u) else DE_INIMIGO


func contar(dono: int) -> int:
	var n := 0
	for u: Unidade in sim.unidades.values():
		if u.dono == dono and not u.f.predio:
			n += 1
	return n


## Meio do corpo, de onde saem e aonde chegam os raios.
func _peito(u: Unidade) -> Vector3:
	return no_solo(u.x, u.z) + Vector3(0, 1.6 if u.f.predio else 1.1 + (Simulacao.ALTURA_DO_VOO if u.f.voa else 0.0), 0)


func no_solo(x: float, z: float) -> Vector3:
	return Vector3(x, maxf(mapa.altura(x, z), -0.3), z)


func _process(dt: float) -> void:
	dt *= velocidade
	if not sim or not dt:
		return
	efeitos.comecar_quadro(dt)
	# Se o computador travar por um instante, a luta atrasa em vez de pular.
	_sobra = minf(_sobra + dt, 4.0 * Simulacao.DT)
	while _sobra >= Simulacao.DT:
		var t0 := Time.get_ticks_usec()
		sim.passo()
		ms_passo = lerpf(ms_passo, (Time.get_ticks_usec() - t0) / 1000.0, 0.05)
		_sobra -= Simulacao.DT
	var parte := _sobra / Simulacao.DT
	nevoa.acompanhar(sim, parte)
	for f: Figura in figuras.values():
		if f.u.f.predio:
			_desenhar_construcao(f, dt)
		else:
			_desenhar(f, dt, parte)
	for m in [mina_escolhida, mina_sobre]:
		if m:
			efeitos.marca(Vector3(m.x, mapa.assento(m.x, m.z, 2.0) + 0.2, m.z), 2.8, Efeitos.SELECAO, Color(1, 0.85, 0.3))
	for q in sim.zonas:
		if not nevoa.ve_ponto(q.x, q.z):
			continue
		var p := no_solo(q.x, q.z)
		efeitos.marca(p + Vector3(0, 0.15, 0), q.raio * 1.1, Efeitos.SELECAO, COR_DA_ZONA[q.habilidade] if sim.jogadores[q.dono].time == sim.jogadores[JOGADOR].time else Color(1, 0.25, 0.12))
		match q.habilidade:
			"alch": efeitos.chamas(p, q.raio, dt)
			"starfall": efeitos.estrela_cadente(p, clampf((q.resta - _sobra) / q.intervalo, 0.0, 1.0))
			_: efeitos.chuva(q.habilidade, p, q.raio, dt)
	_desenhar_projeteis(dt, parte)
	_desenhar_corpos(dt)
	_desenhar_itens()


func _desenhar(f: Figura, dt: float, parte: float) -> void:
	var u := f.u
	f.no.visible = not u.escondida and nevoa.ve(u)
	if not f.no.visible:
		return
	var p := no_solo(lerpf(u.ax, u.x, parte), lerpf(u.az, u.z, parte))
	var chao := p
	if u.f.voa:
		p.y += Simulacao.ALTURA_DO_VOO + sin(efeitos.agora * 1.6 + u.id) * 0.18
	var v := Vector2(u.x - u.ax, u.z - u.az).length() / Simulacao.DT
	f.andando = lerpf(f.andando, minf(1.0, v / 2.6) if v > 0.5 else 0.0, minf(1.0, dt * 10.0))
	f.fase = fmod(f.fase + v * dt * 2.9 / sqrt(f.altura / 1.75), TAU * 100.0)
	f.no.position = p
	if u.f.heroi and u.soma("gira") > 0.0: # os machados giram com o corpo
		f.volta += dt * 16.0
		f.no.rotation.y = u.giro + f.volta
		if randf() < dt * 40.0:
			var a := randf() * TAU
			efeitos.particula(p + Vector3(cos(a) * 1.8, 0.9, sin(a) * 1.8), Efeitos.BRILHO, 0.3, 0.3, Color(1, 0.6, 0.3), {vel = Vector3(-sin(a), 0, cos(a)) * 6.0})
	else:
		f.volta = 0.0
		f.no.rotation.y = lerp_angle(f.no.rotation.y, u.giro, minf(1.0, dt * 25.0))
	if u.f.heroi:
		f.tamanho = lerpf(f.tamanho, TAMANHO_DO_HEROI * (1.0 + u.soma("cresce")), minf(1.0, dt * 4.0))
		f.no.scale = Vector3.ONE * f.tamanho
		efeitos.marca(chao + Vector3(0, 0.08, 0), u.f.raio * 1.7, Efeitos.CLARAO, Color(1, 0.85, 0.4) if u.dono == JOGADOR else DE_ALIADO if aliado(u) else Color(1, 0.35, 0.2), Efeitos.NO_CHAO, 0.6)
	var golpe := minf(1.0, u.golpe + parte * Simulacao.DT / u.duracao_golpe) if u.golpe > 0.0 else 0.0
	f.no.set_instance_shader_parameter("movimento", Vector4(f.fase, f.andando, golpe, fmod(u.id * 1.7, 6.0)))
	f.no.set_instance_shader_parameter("estado", Vector3(u.f.estilo, clampf(u.clarao, 0.0, 1.0), 0.0))
	if u.f.trabalhador:
		_mostrar_carga(f)

	if u.efeitos:
		if u.atordoada():
			for i in 3:
				var a := efeitos.agora * 4.0 + i * 2.09
				efeitos.marca(p + Vector3(cos(a) * 0.4, f.altura * f.tamanho + 0.2, sin(a) * 0.4), 0.22, Efeitos.ESTRELA, Color(1, 0.9, 0.4), Efeitos.DE_FRENTE, 1.0, efeitos.agora * 3.0)
		if u.soma("lento") > 0.0:
			efeitos.marca(chao + Vector3(0, 0.12, 0), 0.8, Efeitos.CLARAO, Color(0.5, 0.8, 1), Efeitos.NO_CHAO, 1.0)
		if u.soma("veloz") > 0.0:
			efeitos.marca(chao + Vector3(0, 0.12, 0), 0.8, Efeitos.CLARAO, Color(1, 0.3, 0.12), Efeitos.NO_CHAO, 1.0)
	var escolhida := u.id in selecao
	if escolhida or sobre == u.id:
		var c := _cor_do_circulo(u)
		c.a = 1.0 if escolhida else 0.55
		efeitos.marca(chao + Vector3(0, 0.1, 0), u.f.raio * 1.35 + 0.12, Efeitos.SELECAO, c)
	if escolhida or sobre == u.id or todas_as_barras or u.vida < u.vida_max - 1.0 or u.f.heroi:
		_barras(f, p)


func _mostrar_carga(f: Figura) -> void:
	var u := f.u
	if not u.carga:
		if f.carga:
			f.carga.queue_free()
			f.carga = null
		return
	if f.carga:
		return
	f.carga = Modelos.criar("gold" if u.carga_ouro else "wood", Vector3(0, 1.02, -0.32), 0.0 if u.carga_ouro else PI / 2.0, Vector3.ONE)
	f.carga.scale = Vector3.ONE * 1.1
	f.no.add_child(f.carga)


func _desenhar_construcao(f: Figura, dt: float) -> void:
	var b := f.u as Construcao
	var p := f.no.position
	f.no.visible = nevoa.mostra(b)
	if not f.no.visible:
		return
	if not nevoa.ve(b): # só a lembrança dela: nada do que acontece lá aparece
		f.no.set_instance_shader_parameter("estado", Vector3(5.0, 0.0, 0.0))
		_marcar_construcao(b, p)
		return
	if f.mudou:
		_por_construcao(f)
		p = f.no.position
	f.no.set_instance_shader_parameter("estado", Vector3(5.0, clampf(b.clarao, 0.0, 1.0) * 0.5, 0.0))
	if not b.pronta():
		_mostrar_obra(f, b.obra)
		efeitos.barra(p + Vector3(0, 1.6, 0), b.f.raio * 0.6, 0.1, maxf(0.01, b.obra), Color(0.95, 0.75, 0.25))
		if randf() < dt * 5.0:
			efeitos.fumaca(p + Vector3(randf_range(-1, 1) * b.f.raio, 0.1, randf_range(-1, 1) * b.f.raio), 1, Color(0.6, 0.52, 0.42), 0.7)
	else:
		var k := b.vida / b.vida_max
		if k < 0.6: # pega fogo conforme apanha
			for i in 5 if k < 0.3 else 3 if k < 0.45 else 2:
				var a := i * 2.4 + b.id
				var q := p + Vector3(cos(a) * b.f.raio * 0.6, 1.2 + (i % 3) * 0.7, sin(a) * b.f.raio * 0.6)
				if randf() < dt * 14.0:
					efeitos.particula(q + Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2)), Efeitos.BRILHO, 0.55 + (0.6 - k), 0.7, Color(1, 0.5, 0.12), {vel = Vector3(0.1, 1.6, 0)})
				if randf() < dt * 2.0:
					efeitos.fumaca(q + Vector3(0, 0.7, 0), 1, Color(0.12, 0.11, 0.11), 0.9, 0.6, 2.0)
		if b.f.papel == "forge" and randf() < dt * 3.0:
			efeitos.fumaca(p + Vector3(0.3, 3, -0.5), 1, Color(0.3, 0.3, 0.32), 0.6, 0.4, 2.0)
		if b.producao and randf() < dt * 3.6:
			efeitos.particula(p + Vector3(randf_range(-0.7, 0.7) * b.f.raio, 0.4, b.f.raio * 0.9), Efeitos.BRILHO, 0.12, 0.9, Color(0.3, 0.6, 1), {vel = Vector3(0, 1, 0)})
	_marcar_construcao(b, p)
	var escolhida := b.id in selecao
	if escolhida or sobre == b.id or todas_as_barras or (b.pronta() and b.vida < b.vida_max - 1.0):
		_barra_de_vida(b, p + Vector3(0, minf(f.altura, 5.0) + 0.6, 0), b.f.raio * 0.7)
	if escolhida and b.dono == JOGADOR and b.reuniao and b.f.treina:
		var r := no_solo(b.reuniao.x, b.reuniao.z)
		efeitos.marca(r + Vector3(0, 0.12, 0), 0.7, Efeitos.SELECAO, Color(0.35, 1, 0.4))
		efeitos.feixe(r, r + Vector3(0, 1.8, 0), 0.06, Color(0.9, 1, 0.9))
		efeitos.marca(r + Vector3(0, 1.8, 0), 0.32, Efeitos.CACO, Color(0.3, 0.6, 1), Efeitos.DE_FRENTE, 0.0)
		efeitos.feixe(p + Vector3(0, 0.4, 0), r + Vector3(0, 0.4, 0), 0.07, Color(0.35, 1, 0.4, 0.35))


## Círculo de quem está na seleção ou sob o ponteiro.
func _marcar_construcao(b: Construcao, p: Vector3) -> void:
	var escolhida := b.id in selecao
	if escolhida or sobre == b.id:
		efeitos.marca(p + Vector3(0, 0.2, 0), b.f.raio * 1.38, Efeitos.SELECAO, Color(_cor_do_circulo(b), 1.0 if escolhida else 0.55))


func _barra_de_vida(u: Unidade, p: Vector3, largo: float) -> float:
	var k := u.vida / u.vida_max
	var c := Color(0.95, 0.2, 0.14)
	if u.dono == JOGADOR:
		c = Color(0.25, 0.9, 0.25) if k > 0.6 else Color(0.95, 0.8, 0.15) if k > 0.3 else Color(1, 0.25, 0.15)
	elif u.dono == Simulacao.NEUTRO:
		c = Color(0.95, 0.7, 0.25)
	elif aliado(u):
		c = Color(0.25, 0.65, 0.95)
	var alto := 0.072 * maxf(1.0, camera.dist / 24.0)
	efeitos.barra(p, largo, alto, k, c)
	return alto


func _barras(f: Figura, p: Vector3) -> void:
	var u := f.u
	var largo := 0.8 if u.f.heroi else clampf(u.f.raio * 1.15, 0.42, 0.95)
	p.y += f.altura * f.tamanho + 0.28
	var alto := _barra_de_vida(u, p, largo)
	if u.mana_max:
		efeitos.barra(p - Vector3(0, alto * 1.75, 0), largo, alto * 0.6, u.mana / u.mana_max, Color(0.3, 0.5, 1))


func _desenhar_projeteis(dt: float, parte: float) -> void:
	for p: Simulacao.Projetil in _projeteis:
		var pos := Vector3(lerpf(p.ax, p.x, parte), lerpf(p.ay, p.y, parte), lerpf(p.az, p.z, parte))
		var a := atan2(p.tx - p.x0, p.tz - p.z0)
		var atras := Vector3(sin(a), 0, cos(a))
		var no: MeshInstance3D = _projeteis[p]
		if not nevoa.ve_ponto(p.x, p.z):
			if no:
				no.hide()
			continue
		if no:
			no.position = pos
			no.rotation.y = efeitos.agora * 6.0 if p.tipo in ["rock", "bomb"] else a
			no.show()
		if p.tipo in ["arrow", "spear"]:
			efeitos.feixe(pos, pos - atras * 1.3, 0.035, Color(0.9, 0.9, 0.8, 0.35))
		elif p.tipo == "bullet":
			efeitos.feixe(pos, pos - atras * 1.2, 0.05, Color(1, 0.9, 0.6))
		elif Efeitos.COR_MAGIA.has(p.tipo):
			var c: Color = Efeitos.COR_MAGIA[p.tipo]
			var tam: float = Efeitos.TAMANHO_MAGIA[p.tipo]
			efeitos.marca(pos, tam, Efeitos.BRILHO, c, Efeitos.DE_FRENTE, 1.0)
			efeitos.marca(pos, tam * 0.5, Efeitos.ESTRELA, Color(1, 1, 1, 0.9), Efeitos.DE_FRENTE, 1.0, efeitos.agora * 5.0)
			if randf() < dt * 42.0: # rastro igual com qualquer número de quadros por segundo
				efeitos.particula(pos, Efeitos.BRILHO, tam * 0.6, 0.35, c)


## O brilho dos baús, e a marca do que está sob o ponteiro.
func _desenhar_itens() -> void:
	for i: Simulacao.ItemNoChao in _itens:
		var p: Vector3 = _itens[i].position
		_itens[i].visible = nevoa.ve_ponto(i.x, i.z)
		if not _itens[i].visible:
			continue
		efeitos.marca(p + Vector3(0, 0.1, 0), 0.9 + sin(efeitos.agora * 3.0 + i.id) * 0.1, Efeitos.CLARAO, COR_DO_NEUTRO, Efeitos.NO_CHAO, 0.8)
		if i == item_sobre:
			efeitos.marca(p + Vector3(0, 0.12, 0), 0.8, Efeitos.SELECAO, COR_DO_NEUTRO)


func _desenhar_corpos(dt: float) -> void:
	for f in _corpos:
		f.morta += dt
		f.no.visible = nevoa.ve_ponto(f.u.x, f.u.z)
		if f.morta < 1.0:
			f.no.set_instance_shader_parameter("estado", Vector3(f.u.f.estilo, 0.0, minf(1.0, f.morta / 0.75)))
		if f.u.f.voa: # despenca
			f.no.position.y = f.chao + maxf(0.0, Simulacao.ALTURA_DO_VOO - f.morta * 5.0)
		if f.morta > TEMPO_CORPO:
			f.no.position.y = f.chao - (f.morta - TEMPO_CORPO) * 0.25
			if f.morta > TEMPO_CORPO + 4.0:
				f.no.queue_free()
	_corpos = _corpos.filter(func(f: Figura) -> bool: return f.morta <= TEMPO_CORPO + 4.0)


# ---- acontecimentos da simulação ----

func _nasceu(u: Unidade) -> void:
	var f := Figura.new()
	f.u = u
	figuras[u.id] = f
	if u.f.predio:
		_por_construcao(f)
		return
	f.modelo = u.tipo
	f.no = Modelos.criar(u.tipo, no_solo(u.x, u.z), u.giro, cor(u.dono))
	f.altura = f.no.mesh.get_aabb().end.y
	add_child(f.no)


## Modelo de uma construção. A fortaleza muda de cara a cada nível.
func modelo_de(u: Unidade) -> String:
	return sim.nome_do_nivel(u.dono, sim.jogadores[u.dono].nivel) if u.f.papel == "hall" else u.tipo


## Com "lembrada", fica como o jogador a viu pela última vez: modelo e quanto da obra.
func _por_construcao(f: Figura, lembrada := {}) -> void:
	var b := f.u as Construcao
	var obra: float = lembrada.get("obra", b.obra)
	if f.no:
		f.no.queue_free()
	f.modelo = lembrada.get("modelo", modelo_de(b))
	f.mudou = f.modelo != modelo_de(b) or (obra < 1.0) == b.pronta()
	f.no = Modelos.criar(f.modelo, Vector3(b.x, mapa.assento(b.x, b.z, b.f.raio), b.z), 0.0, cor(b.dono))
	f.altura = f.no.mesh.get_aabb().end.y
	f.obra_vista = obra
	if obra < 1.0:
		f.no.material_override = Modelos.em_obra(f.modelo)
		_mostrar_obra(f, obra)
	add_child(f.no)
	var r := Label3D.new()
	r.text = f.modelo # a chave de tradução; o Label3D traduz sozinho
	r.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	r.no_depth_test = true
	r.fixed_size = true
	r.pixel_size = 0.0011
	r.font_size = 26
	r.outline_size = 10
	r.position.y = f.altura + 0.25
	r.visible = nomes_visiveis
	f.no.add_child(r)
	f.rotulo = r


func _mostrar_obra(f: Figura, obra: float) -> void:
	f.obra_vista = obra
	f.no.set_instance_shader_parameter("altura_da_obra", (0.06 + obra * 0.94) * f.altura)


## Obra pronta ou fortaleza que subiu de nível, que muda todas as do mesmo dono.
func _terminou(b: Construcao) -> void:
	for f: Figura in figuras.values():
		if f.u == b or (f.u.f.predio and f.u.dono == b.dono and f.modelo != modelo_de(f.u)):
			if nevoa.ve(f.u):
				_por_construcao(f)
			else:
				f.mudou = true
	if b.dono == JOGADOR and not Sons.calado():
		Sons.tocar("done")
	var p := no_solo(b.x, b.z)
	efeitos.fumaca(p + Vector3(0, 0.2, 0), 8, Color(0.6, 0.55, 0.45), 1.5)
	for i in 18:
		efeitos.particula(p + Vector3(randf_range(-1, 1) * b.f.raio, randf() * 3.0, randf_range(-1, 1) * b.f.raio), Efeitos.ESTRELA, 0.2, 1.1, Color(1, 0.9, 0.5), {vel = Vector3(0, 1, 0)})


func _trabalhou(u: Unidade, alvo: Unidade) -> void:
	if u.escondida:
		return
	Sons.no_mapa("build", u.x, u.z, 0.55)
	efeitos.faiscas(no_solo(u.x + sin(u.giro) * 0.7, u.z + cos(u.giro) * 0.7) + Vector3(0, 0.9, 0), 3, Color(1, 0.8, 0.4), 2.0, 0.09, 0.35)
	if randf() < 0.5:
		var r := alvo.f.raio
		efeitos.fumaca(no_solo(alvo.x + randf_range(-r, r), alvo.z + randf_range(-r, r)) + Vector3(0, 0.2, 0), 1, Color(0.6, 0.52, 0.4), 0.7)


func _cortou(_u: Unidade, casa: int) -> void:
	const N := GeradorMapa.N
	var p := no_solo(casa % N + 0.5, casa / N + 0.5) + Vector3(0, 0.9, 0)
	Sons.no_mapa("chop", p.x, p.z, 0.5)
	for i in 3:
		efeitos.particula(p + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3)), Efeitos.LASCA, 0.08, 0.6, Color(0.75, 0.58, 0.36),
			{vel = Vector3(randf_range(-1.5, 1.5), 1.5, randf_range(-1.5, 1.5)), peso = 7.0, soma = 0.0, giro = randf() * 3.0})


func _mina_acabou(m: Mina) -> void:
	mapa.tirar_mina(m.x, m.z)
	efeitos.desabou(no_solo(m.x, m.z), 2.0)
	if mina_escolhida == m:
		mina_escolhida = null
	if mina_sobre == m:
		mina_sobre = null


func _morreu(u: Unidade) -> void:
	var f: Figura = figuras[u.id]
	figuras.erase(u.id)
	selecao.erase(u.id)
	if sobre == u.id:
		sobre = 0
	if not nevoa.ve(u) and (u.f.predio or u.f.invocada):
		f.no.queue_free()
		return
	if u.f.predio:
		efeitos.desabou(f.no.position, u.f.raio)
		f.rotulo.hide()
		var t := f.no.create_tween()
		t.tween_property(f.no, "position:y", f.no.position.y - f.altura * 1.1, 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.parallel().tween_method(func(k: float) -> void: f.no.rotation.z = sin(k * 40.0) * 0.02, 0.0, 1.0, 1.4)
		t.tween_callback(f.no.queue_free)
		return
	if f.carga:
		f.carga.queue_free()
	if u.f.invocada:
		efeitos.sumiu(f.no.position)
		f.no.queue_free()
		return
	f.morta = 0.0
	f.chao = no_solo(u.x, u.z).y
	_corpos.append(f)
	f.no.set_instance_shader_parameter("movimento", Vector4(f.fase, 0.0, 0.0, 0.0))
	efeitos.morte(f.no.position + Vector3(0, 1, 0), u.f.raio > 0.65)


func _golpeou(u: Unidade, alvo: Unidade) -> void:
	var a := atan2(u.x - alvo.x, u.z - alvo.z)
	var d := alvo.f.raio if alvo.f.predio else 0.2
	Sons.no_mapa("thud" if u.f.raio > 0.7 else "clash", alvo.x, alvo.z, 0.55)
	if u.f.area: # golpe largo
		efeitos.fumaca(no_solo(alvo.x, alvo.z), 6, Color(0.55, 0.47, 0.36), 0.8)
	efeitos.pancada(no_solo(alvo.x, alvo.z) + Vector3(sin(a) * d, 1.2 if alvo.f.predio else 0.95, cos(a) * d))


func _esquivou(u: Unidade) -> void:
	_letreiro(u, "ESQUIVOU", Color(0.75, 0.9, 1))


func _saqueou(u: Unidade, vitima: Unidade, ouro: int) -> void:
	if u.dono == JOGADOR:
		_letreiro(vitima, "+%d" % ouro, Color(1, 0.84, 0.35))


func _caiu_item(i: Simulacao.ItemNoChao) -> void:
	var no := Modelos.criar("item", no_solo(i.x, i.z), 0.4, Vector3.ONE)
	add_child(no)
	_itens[i] = no
	efeitos.coluna(no.position, 5.0, COR_DO_NEUTRO)


func _recolheu(h: Heroi, i: Simulacao.ItemNoChao) -> void:
	_itens[i].queue_free()
	_itens.erase(i)
	if item_sobre == i:
		item_sobre = null
	efeitos.nivel(no_solo(h.x, h.z))


func _usou_item(h: Heroi, tipo: String) -> void:
	var p := no_solo(h.x, h.z)
	var i := Item.de(tipo)
	if i.da_mana:
		Sons.no_mapa("magic", h.x, h.z, 0.6)
		efeitos.conjurou(p, Color(0.4, 0.6, 1))
		efeitos.particula(p + Vector3(0, 0.12, 0), Efeitos.ONDA, 0.3, 0.7, Color(0.4, 0.6, 1), {fim = 1.3, orienta = Efeitos.NO_CHAO})
	elif not i.cura_em_volta:
		efeitos.cura(p)
	else:
		efeitos.onda(p, Item.RAIO_DA_CURA, Color(0.5, 1, 0.5))
		for e in sim.perto(h.x, h.z, Item.RAIO_DA_CURA):
			if e.time == h.time and not e.f.predio:
				efeitos.cura(no_solo(e.x, e.z))


## Palavra que sobe de uma tropa e some.
func _letreiro(u: Unidade, texto: String, c: Color) -> void:
	if not nevoa.ve(u):
		return
	var r := Label3D.new()
	r.text = texto
	r.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	r.no_depth_test = true
	r.fixed_size = true
	r.pixel_size = 0.0009
	r.font_size = 24
	r.outline_size = 8
	r.modulate = c
	r.position = no_solo(u.x, u.z) + Vector3(0, 2.2, 0)
	add_child(r)
	var t := r.create_tween()
	t.tween_property(r, "position:y", r.position.y + 1.0, 0.9)
	t.tween_callback(r.queue_free)


func _atirou(p: Simulacao.Projetil) -> void:
	var no: MeshInstance3D = null
	if COM_MODELO.has(p.tipo):
		no = Modelos.criar(COM_MODELO[p.tipo], Vector3(p.x, p.y, p.z), 0.0, Vector3.ONE)
		no.scale = Vector3.ONE * 1.15
		no.hide()
		add_child(no)
	Sons.no_mapa(SOM_DO_TIRO.get(p.tipo, "magic"), p.x0, p.z0, 0.5)
	if p.tipo in ["bullet", "ball"]:
		efeitos.disparo(Vector3(p.x0, p.y0, p.z0), p.tipo == "ball")
	_projeteis[p] = no


func _acertou(p: Simulacao.Projetil) -> void:
	efeitos.impacto(Vector3(p.tx, p.ty, p.tz), p.tipo)
	if _projeteis[p]:
		_projeteis[p].queue_free()
	_projeteis.erase(p)


func _lancou(u: Unidade, alvo: Unidade, habilidade: String) -> void:
	efeitos.conjurou(no_solo(u.x, u.z), COR_DA_MAGIA[u.f.povo])
	var p := no_solo(alvo.x, alvo.z)
	match habilidade:
		"heal": efeitos.cura(p)
		"frost": efeitos.onda(p, 2.4, Color(0.5, 0.82, 1))
		"wisp": efeitos.hipnose(p)
		"frenzy": efeitos.frenesi(p)


## Um herói usou uma habilidade. "de" é onde ele estava, para as que o tiram do lugar.
func _usou(u: Heroi, habilidade: String, de: Vector2, x: float, z: float, alvo: Unidade) -> void:
	var p := no_solo(u.x, u.z)
	var c: Color = COR_DA_MAGIA[u.f.povo]
	efeitos.conjurou(p, c)
	efeitos.particula(p + Vector3(0, 0.12, 0), Efeitos.SELECAO, 1.1, 0.8, c, {fim = 1.4, orienta = Efeitos.NO_CHAO})
	var onde := no_solo(x, z)
	var aqui := Vector2(u.x, u.z)
	match habilidade:
		"bash", "vcharge":
			efeitos.rastro(no_solo(de.x, de.y), p, Color(1, 0.85, 0.4) if habilidade == "bash" else Color(0.7, 1, 0.85))
			efeitos.pancada(_peito(alvo))
			_tremer(aqui, 0.3)
		"cry":
			efeitos.onda(p, 8.0, Color(1, 0.8, 0.35))
			for e in sim.perto(u.x, u.z, 8.0):
				if e.time == u.time and not e.f.predio:
					efeitos.cura(no_solo(e.x, e.z))
		"stomp":
			efeitos.tremor(p, 4.5)
			_tremer(aqui, 0.8)
		"fury":
			efeitos.onda(p, 3.0, Color(1, 0.3, 0.1))
			_tremer(aqui, 0.5)
		"drain":
			efeitos.dreno(_peito(alvo), _peito(u))
			efeitos.cura(p)
		"portal":
			efeitos.explosao(onde, 3.0)
			_tremer(Vector2(x, z), 1.0)
		"eclipse":
			efeitos.eclipse(p, 11.0)
			_tremer(aqui, 0.6)
		"nova": efeitos.onda(onde, 3.6, Color(0.55, 0.8, 1))
		"blink":
			efeitos.onda(no_solo(de.x, de.y), 1.4, Color(0.75, 0.55, 1))
			efeitos.onda(p, 1.4, Color(0.75, 0.55, 1))
		"vorder":
			Sons.no_mapa("magic", u.x, u.z, 0.6)
			efeitos.onda(p, 10.0, Color(0.4, 1, 0.7))
		"vkeg":
			efeitos.explosao(onde, 3.4)
			_tremer(Vector2(x, z), 0.6)


## A estrela que chega ao chão ou uma das balas do bombardeio.
func _explodiu(q: Simulacao.Zona, x: float, z: float) -> void:
	if q.habilidade == "starfall":
		efeitos.explosao(no_solo(x, z), q.raio)
		efeitos.onda(no_solo(x, z), q.raio, Color(0.8, 0.65, 1))
		_tremer(Vector2(x, z), 1.4)
	else:
		efeitos.explosao(no_solo(x, z), 1.8)
		_tremer(Vector2(x, z), 0.3)


## O morto que virou esqueleto some do chão; os demônios chegam por um portal.
func _invocou(_u: Unidade, quem: Unidade, cadaver: int) -> void:
	if not cadaver:
		var p := no_solo(quem.x, quem.z)
		match quem.tipo:
			"s_bogatyr":
				efeitos.coluna(p, 11.0, Color(0.6, 0.8, 1))
				efeitos.onda(p, 1.6, Color(0.6, 0.8, 1))
			"s_bear": efeitos.onda(p, 1.8, Color(0.6, 0.9, 1))
			"v_falc": efeitos.fumaca(p + Vector3(0, 0.3, 0), 8, Color(0.7, 0.68, 0.64), 0.8)
			_: efeitos.portal(p, 2.6 if quem.tipo == "d_lord" else 1.0)
		return
	for f in _corpos:
		if f.u.id == cadaver:
			efeitos.onda(f.no.position, 1.4, Color(0.4, 1, 0.5))
			f.no.queue_free()
			_corpos.erase(f)
			return


func _tremer(p: Vector2, forca: float) -> void:
	if nevoa.ve_ponto(p.x, p.y):
		camera.tremer(p, forca)


# ---- consultas da interface ----

## Tropa ou construção sob um ponto da tela, ou nula: a mais próxima da câmera entre as que o raio
## atravessa.
func apontar(tela: Vector2) -> Unidade:
	var o := camera.project_ray_origin(tela)
	var fim := o + camera.project_ray_normal(tela) * 120.0
	var melhor: Unidade = null
	var menor := INF
	for f: Figura in figuras.values():
		var d := INF
		if f.u.escondida or not nevoa.mostra(f.u):
			continue
		if f.u.f.predio:
			d = _distancia_da_caixa(o, fim, f.no.position, f.u.f.raio * 0.85, f.altura * 0.85)
		else:
			var p := f.no.position
			var par := Geometry3D.get_closest_points_between_segments(o, fim, p, p + Vector3(0, f.altura * 0.85, 0))
			if par[0].distance_to(par[1]) < f.u.f.raio + 0.12:
				d = o.distance_squared_to(par[0])
		if d < menor:
			menor = d
			melhor = f.u
	return melhor


func apontar_item(tela: Vector2) -> Simulacao.ItemNoChao:
	var o := camera.project_ray_origin(tela)
	var fim := o + camera.project_ray_normal(tela) * 120.0
	for i: Simulacao.ItemNoChao in _itens:
		if not nevoa.ve_ponto(i.x, i.z):
			continue
		var p: Vector3 = _itens[i].position + BOLSA
		if Geometry3D.get_closest_point_to_segment(p, o, fim).distance_to(p) < 0.75:
			return i
	return null


func apontar_mina(tela: Vector2) -> Mina:
	var o := camera.project_ray_origin(tela)
	var fim := o + camera.project_ray_normal(tela) * 120.0
	for m: Mina in sim.minas.values():
		if nevoa.conhece_mina(m) and _distancia_da_caixa(o, fim, no_solo(m.x, m.z), 1.8, 2.4) < INF:
			return m
	return null


func _distancia_da_caixa(o: Vector3, fim: Vector3, pe: Vector3, raio: float, alto: float) -> float:
	var p: Variant = AABB(pe - Vector3(raio, 0.2, raio), Vector3(raio * 2.0, alto + 0.2, raio * 2.0)).intersects_segment(o, fim)
	return INF if p == null else o.distance_squared_to(p)


## Tropas do jogador cujo corpo aparece dentro do retângulo da tela ou, se não houver nenhuma, uma
## construção.
func na_area(r: Rect2) -> Array[Unidade]:
	var l: Array[Unidade] = []
	var predios: Array[Unidade] = []
	for f: Figura in figuras.values():
		var p := f.no.position + Vector3(0, 0.8, 0)
		if f.u.dono == JOGADOR and not f.u.escondida and not camera.is_position_behind(p) and r.has_point(camera.unproject_position(p)):
			(predios if f.u.f.predio else l).append(f.u)
	return l if l or not predios else [predios[0]] as Array[Unidade]
