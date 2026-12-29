class_name Efeitos
extends Node3D
## Faíscas, fumaça, brilhos, marcas no chão e barras de vida. Uma partícula é escrita uma vez, ao
## nascer, e shaders/efeito.gdshaderinc calcula o resto do voo. Marcas e barras são refeitas a
## cada quadro, entre comecar_quadro() e terminar_quadro().

enum {BRILHO = 0, FUMACA = 1, ESTRELA = 2, ONDA = 3, FEIXE = 5, BARRA = 6, LASCA = 7, SELECAO = 8, CACO = 11, CLARAO = 12}
enum {DE_FRENTE, NO_CHAO, ESTICADA, EM_BARRA, RISCO}

const PARTICULAS := 3000 ## As mais antigas dão lugar às novas.
const POR_QUADRO := 900
const RUIDO := preload("res://texturas/ruido.png")
## Cor do brilho de cada projétil mágico e, abaixo, o tamanho.
const COR_MAGIA := {star = Color(0.65, 0.6, 1.0), ice = Color(0.5, 0.82, 1.0), wisp = Color(0.4, 0.85, 1.0),
	moon = Color(0.7, 0.85, 1.0), fire = Color(1.0, 0.45, 0.12), skull = Color(0.4, 1.0, 0.55),
	marrow = Color(0.8, 0.85, 1.0), umbral = Color(0.62, 0.35, 1.0)}
const TAMANHO_MAGIA := {star = 0.42, ice = 0.42, wisp = 0.4, moon = 0.75, fire = 0.45, skull = 0.45, marrow = 0.3, umbral = 0.7}
const DURACAO_DO_RAIO := 0.32

var nevoa: Nevoa ## Nenhuma partícula nasce onde o jogador não vê.
var agora := 0.0
var _particulas: MultiMesh
var _marcas: MultiMesh
var _barras: MultiMesh
var _prox := 0
var _raios := [] ## [de, até, cor, quando some]
var _n_marcas := 0
var _n_barras := 0
var _mat := ShaderMaterial.new()
var _mat_frente := ShaderMaterial.new()


func _ready() -> void:
	process_priority = 100 # depois de Tropas e Comando, que põem as marcas do quadro
	_mat.shader = preload("res://shaders/efeito.gdshader")
	_mat_frente.shader = preload("res://shaders/efeito_na_frente.gdshader")
	_mat.render_priority = 1 # depois da água
	_mat_frente.render_priority = 2
	_mat.set_shader_parameter("ruido", RUIDO)
	_mat_frente.set_shader_parameter("ruido", RUIDO)
	_marcas = _malha(POR_QUADRO, _mat)
	_particulas = _malha(PARTICULAS, _mat)
	_barras = _malha(POR_QUADRO, _mat_frente)
	limpar()


func _malha(n: int, mat: Material) -> MultiMesh:
	var quadro := QuadMesh.new()
	quadro.size = Vector2(2, 2)
	quadro.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = quadro
	mm.instance_count = n
	var no := MultiMeshInstance3D.new()
	no.multimesh = mm
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# As matrizes carregam dados, e não posições comuns: a caixa precisa ser dada à mão.
	no.custom_aabb = AABB(Vector3(-20, -20, -20), Vector3(GeradorMapa.N + 40, 60, GeradorMapa.N + 40))
	add_child(no)
	return mm


func limpar() -> void:
	_raios.clear()
	for i in PARTICULAS:
		_escrever(_particulas, i, Vector3(0, -1000, 0), Vector3.ZERO, Vector3.ZERO, Vector3(0.001, -9, 0), Color.BLACK, Color(0, 0, 0, 0))
	comecar_quadro(0.0)
	terminar_quadro()


func _escrever(mm: MultiMesh, i: int, p: Vector3, vel: Vector3, tam: Vector3, vida: Vector3, cor: Color, dados: Color) -> void:
	mm.set_instance_transform(i, Transform3D(Basis(vel, tam, vida), p))
	mm.set_instance_color(i, cor)
	mm.set_instance_custom_data(i, dados)


func comecar_quadro(dt: float) -> void:
	agora += dt
	_n_marcas = 0
	_n_barras = 0
	if _raios:
		_raios = _raios.filter(func(r: Array) -> bool: return r[3] > agora)
		for r in _raios:
			var c: Color = r[2]
			c.a = (r[3] - agora) / DURACAO_DO_RAIO
			feixe(r[0], r[1], 0.04 + 0.2 * c.a, c)


func _process(_dt: float) -> void:
	terminar_quadro()


func terminar_quadro() -> void:
	_mat.set_shader_parameter("agora", agora)
	_mat_frente.set_shader_parameter("agora", agora)
	_marcas.visible_instance_count = _n_marcas
	_barras.visible_instance_count = _n_barras


# ---- peças refeitas a cada quadro ----

func marca(p: Vector3, tam: float, forma: int, cor: Color, orienta := NO_CHAO, soma := 0.3, giro := 0.0) -> void:
	if _n_marcas < POR_QUADRO:
		_escrever(_marcas, _n_marcas, p, Vector3.ZERO, Vector3(0, tam, tam), Vector3(0, 0, giro), cor, Color(forma, soma, orienta, 0))
		_n_marcas += 1


func feixe(de: Vector3, ate: Vector3, largura: float, cor: Color) -> void:
	if _n_marcas < POR_QUADRO:
		_escrever(_marcas, _n_marcas, de, ate - de, Vector3(0, largura, largura), Vector3.ZERO, cor, Color(FEIXE, 1, ESTICADA, 0))
		_n_marcas += 1


func barra(p: Vector3, largura: float, altura: float, parte: float, cor: Color) -> void:
	if _n_barras < POR_QUADRO:
		_escrever(_barras, _n_barras, p, Vector3.ZERO, Vector3(0, largura, altura), Vector3.ZERO, cor, Color(BARRA, 0, EM_BARRA, parte))
		_n_barras += 1


# ---- partículas ----

## o: vel, peso, fim (tamanho final), giro, alfa, soma, orienta; sempre, para nascer também sob a névoa.
func particula(p: Vector3, forma: int, tam: float, duracao: float, cor: Color, o := {}) -> void:
	if nevoa and not nevoa.ve_ponto(p.x, p.z) and not o.has("sempre"):
		return
	var fim: float = o.get("fim", tam * 0.3 if forma in [BRILHO, ESTRELA, CACO] else tam)
	cor.a = o.get("alfa", 1.0)
	_escrever(_particulas, _prox, p, o.get("vel", Vector3.ZERO), Vector3(o.get("peso", 0.0), tam, fim), Vector3(duracao, agora, o.get("giro", 0.0)), cor, Color(forma, o.get("soma", 1.0), o.get("orienta", DE_FRENTE), randf()))
	_prox = (_prox + 1) % PARTICULAS


func _r(v: float) -> float:
	return randf_range(-v, v)


func faiscas(p: Vector3, n: int, cor: Color, rapidez := 3.0, tam := 0.16, duracao := 0.5) -> void:
	for i in n:
		particula(p, BRILHO, tam, duracao * randf_range(0.5, 1.5), cor, {vel = Vector3(_r(rapidez), randf() * rapidez, _r(rapidez)), peso = 8.0})


func fumaca(p: Vector3, n: int, cor: Color, tam := 0.6, rapidez := 0.8, duracao := 1.4) -> void:
	for i in n:
		particula(p + Vector3(_r(tam * 0.5), 0, _r(tam * 0.5)), FUMACA, tam * 0.5, duracao * randf_range(0.6, 1.3), cor,
			{vel = Vector3(_r(rapidez), 0.4 + randf() * rapidez, _r(rapidez)), fim = tam * 1.7, alfa = 0.5, soma = 0.0, giro = _r(3.0)})


func pancada(p: Vector3) -> void:
	faiscas(p, 5, Color(1, 0.8, 0.45), 3.0, 0.12, 0.35)
	particula(p, ESTRELA, 0.35, 0.16, Color(1, 0.9, 0.7), {fim = 0.7, giro = _r(3.0)})


func morte(p: Vector3, grande := false) -> void:
	Sons.no_mapa("roar" if grande else "die", p.x, p.z, 0.6)
	faiscas(p, 6, Color(0.7, 0.2, 0.12), 2.4, 0.13, 0.5)


func cura(p: Vector3) -> void:
	Sons.no_mapa("heal", p.x, p.z, 0.5)
	var c := Color(0.6, 1, 0.5)
	for i in 9:
		particula(p + Vector3(_r(0.5), randf() * 0.6, _r(0.5)), ESTRELA, 0.13, 0.9, c, {vel = Vector3(0, 1.2 + randf(), 0)})
	particula(p + Vector3(0, 0.1, 0), ONDA, 0.3, 0.6, c, {fim = 1.1, orienta = NO_CHAO})


## Onda que se abre no chão e joga cacos para cima: gelo, ou o que a cor disser.
func onda(p: Vector3, r: float, c: Color) -> void:
	Sons.no_mapa("ice", p.x, p.z)
	p.y += 0.15
	particula(p, ONDA, r * 0.2, 0.55, c, {fim = r * 1.08, orienta = NO_CHAO})
	particula(p, CLARAO, r * 0.4, 0.7, c, {fim = r, orienta = NO_CHAO, alfa = 0.8})
	for i in 20 + int(r * 6):
		var a := randf() * TAU
		var q := r * randf_range(0.3, 1.0)
		var d := Vector3(cos(a), 0, sin(a)) * q
		particula(p + d * 0.4, CACO, 0.2, 0.7, c, {vel = d * 1.6 + Vector3(0, 1 + randf() * 2.4, 0), peso = 5.0, giro = _r(3.0)})


func hipnose(p: Vector3) -> void:
	Sons.no_mapa("magic", p.x, p.z)
	for i in 14:
		particula(p + Vector3(_r(0.6), 1 + _r(0.6), _r(0.6)), BRILHO, 0.22, 1.2, COR_MAGIA.wisp, {vel = Vector3(0, 0.5, 0)})


## Relâmpago quebrado entre dois pontos.
func raio(de: Vector3, ate: Vector3, c: Color) -> void:
	if nevoa and not nevoa.ve_ponto(ate.x, ate.z):
		return
	Sons.no_mapa("bolt", ate.x, ate.z, 0.6)
	var antes := de
	for i in range(1, 7):
		var q := de.lerp(ate, i / 6.0)
		if i < 6:
			q += Vector3(_r(0.45), _r(0.45), _r(0.45))
		_raios.append([antes, q, c, agora + DURACAO_DO_RAIO])
		antes = q
	faiscas(ate, 9, c, 3.5, 0.16, 0.4)


func explosao(p: Vector3, r: float) -> void:
	Sons.no_mapa("boom", p.x, p.z, 0.5 + r * 0.15)
	var c := Color(1, 0.55, 0.15)
	for i in 16 + int(r * 10):
		var a := randf() * TAU
		var q := randf() * r
		var d := Vector3(cos(a), 0, sin(a)) * q
		particula(p + d * 0.3, BRILHO, 0.35 + r * 0.16, randf_range(0.4, 0.9), c, {vel = d * 2.0 + Vector3(0, 1 + randf() * r * 1.6, 0), peso = 3.0, fim = 0.1})
	fumaca(p, 5 + int(r * 3), Color(0.2, 0.17, 0.16), 0.7 + r * 0.25, r * 0.6, 1.8)
	particula(p, ONDA, r * 0.3, 0.4, Color(1, 0.85, 0.6), {fim = r * 1.15, orienta = NO_CHAO})
	particula(p + Vector3(0, 0.4, 0), BRILHO, r * 1.3, 0.22, Color(1, 0.9, 0.7), {fim = r * 0.6})


## Chamas em roda por onde um demônio chega.
func portal(p: Vector3, r := 1.0) -> void:
	Sons.no_mapa("summon", p.x, p.z)
	particula(p + Vector3(0, 0.12, 0), SELECAO, r * 1.4, 1.2, Color(1, 0.4, 0.1), {fim = r * 1.5, orienta = NO_CHAO})
	for i in int(26 * r):
		var a := randf() * TAU
		particula(p + Vector3(cos(a), 0, sin(a)) * r, BRILHO, 0.4, 0.9, Color(1, 0.4, 0.08), {vel = Vector3(-cos(a) * 0.6, 1.5 + randf() * 3.0, -sin(a) * 0.6)})
	fumaca(p + Vector3(0, 0.3, 0), 6, Color(0.12, 0.05, 0.05), 0.9)


## Tropa invocada que se desfaz.
func sumiu(p: Vector3) -> void:
	fumaca(p + Vector3(0, 0.6, 0), 7, Color(0.55, 0.5, 0.6), 0.7)
	faiscas(p + Vector3(0, 1, 0), 8, Color(0.7, 0.6, 1), 2.0)


func frenesi(p: Vector3) -> void:
	Sons.no_mapa("magic", p.x, p.z, 0.6)
	for i in 12:
		var a := i / 12.0 * TAU
		particula(p + Vector3(cos(a) * 0.7, 0.1, sin(a) * 0.7), BRILHO, 0.18, 0.8, Color(1, 0.3, 0.15), {vel = Vector3(0, 1.8, 0)})


## Um tanto do fogo alquímico que arde num círculo do chão, a cada quadro.
func chamas(p: Vector3, r: float, dt: float) -> void:
	for i in int(dt * 30.0 * r + randf()):
		var a := randf() * TAU
		var q := sqrt(randf()) * r
		particula(p + Vector3(cos(a) * q, 0.3, sin(a) * q), BRILHO, 0.5, 0.6, Color(0.5, 1, 0.25) if randf() < 0.5 else Color(1, 0.75, 0.2), {vel = Vector3(0, 1.2, 0)})


func conjurou(p: Vector3, c: Color) -> void:
	for i in 6:
		particula(p + Vector3(_r(0.4), 1.2, _r(0.4)), BRILHO, 0.16, 0.5, c, {vel = Vector3(0, 1.4, 0)})


func disparo(p: Vector3, canhao := false) -> void:
	if canhao:
		fumaca(p, 9, Color(0.75, 0.75, 0.75), 0.9, 1.2)
		faiscas(p, 8, Color(1, 0.7, 0.3), 4.0)
		return
	fumaca(p, 3, Color(0.7, 0.7, 0.7), 0.5)
	particula(p, ESTRELA, 0.6, 0.1, Color(1, 0.8, 0.4))


func impacto(p: Vector3, projetil: String) -> void:
	if projetil in ["bomb", "ball"]:
		explosao(p, 1.5)
	elif projetil == "rock":
		Sons.no_mapa("thud", p.x, p.z)
		fumaca(p - Vector3(0, 0.6, 0), 7, Color(0.5, 0.43, 0.35), 0.9)
		faiscas(p, 10, Color(0.8, 0.6, 0.4), 4.0, 0.12)
	elif COR_MAGIA.has(projetil):
		faiscas(p, 7, COR_MAGIA[projetil], 3.0, 0.2, 0.4)
		particula(p, BRILHO, 0.4, 0.3, COR_MAGIA[projetil], {fim = 1.0})
	else:
		Sons.no_mapa("hit", p.x, p.z, 0.4)
		faiscas(p, 3, Color(0.9, 0.7, 0.5), 2.0, 0.09, 0.3)


## Construção que cai ou mina que se esgota.
func desabou(p: Vector3, r: float) -> void:
	Sons.no_mapa("crumble", p.x, p.z)
	Sons.no_mapa("boom", p.x, p.z, 0.5 + r * 0.12)
	for i in 26:
		fumaca(p + Vector3(_r(r), 0.2 + randf(), _r(r)), 1, Color(0.42, 0.37, 0.32), 1.3, 1.0, 2.4)
	faiscas(p + Vector3(0, 1, 0), 24, Color(1, 0.55, 0.15), 5.0, 0.2, 0.8)
	particula(p + Vector3(0, 0.3, 0), ONDA, r * 0.3, 0.5, Color(1, 0.85, 0.6), {fim = r * 1.6, orienta = NO_CHAO})


## Sinal no chão de que a ordem foi dada.
func ordem(p: Vector3, cor: Color) -> void:
	p.y += 0.12
	particula(p, ONDA, 0.95, 0.5, cor, {fim = 0.15, orienta = NO_CHAO, sempre = true})
	particula(p, CLARAO, 0.5, 0.5, cor, {fim = 0.1, orienta = NO_CHAO, sempre = true})


# ---- heróis ----

## Rastro de quem avança de um salto até o alvo.
func rastro(de: Vector3, ate: Vector3, c: Color) -> void:
	for i in 20:
		var p := de.lerp(ate, i / 20.0)
		particula(p + Vector3(0, 0.8, 0), BRILHO, 0.5, 0.3 + i * 0.015, c)
		fumaca(p + Vector3(0, 0.1, 0), 1, Color(0.6, 0.5, 0.4), 0.5)


## Coluna de luz que se fecha. Marca chegadas e níveis ganhos.
func coluna(p: Vector3, alto: float, c: Color) -> void:
	particula(p, FEIXE, 0.8, 0.9, c, {vel = Vector3(0, alto, 0), fim = 0.1, orienta = ESTICADA})


func nivel(p: Vector3, subiu := false) -> void:
	Sons.no_mapa("level" if subiu else "done", p.x, p.z, 1.0 if subiu else 0.6)
	var c := Color(1, 0.85, 0.4)
	coluna(p, 9.0, c)
	for i in 24:
		var a := i / 24.0 * TAU
		particula(p + Vector3(cos(a) * 0.8, 0.1, sin(a) * 0.8), ESTRELA, 0.2, 1.0, c, {vel = Vector3(cos(a) * 0.4, 2.0 + randf() * 1.5, sin(a) * 0.4)})


func tremor(p: Vector3, r: float) -> void:
	Sons.no_mapa("quake", p.x, p.z)
	for k in 3:
		particula(p + Vector3(0, 0.15, 0), ONDA, r * 0.2, 0.5 + k * 0.15, Color(1, 0.7, 0.35), {fim = r * (0.7 + k * 0.2), orienta = NO_CHAO})
	for i in 26:
		var a := i / 26.0 * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var q := p + d * (1.0 + randf() * (r - 1.0))
		fumaca(q + Vector3(0, 0.1, 0), 1, Color(0.45, 0.36, 0.26), 0.9, 0.6)
		particula(q, LASCA, 0.13, 0.8, Color(0.4, 0.33, 0.26), {vel = d + Vector3(0, 4.0 + randf() * 3.0, 0), peso = 12.0, soma = 0.0, giro = _r(3.0)})


## Vida que corre de um para o outro.
func dreno(de: Vector3, ate: Vector3) -> void:
	Sons.no_mapa("dark", de.x, de.z, 0.5)
	var c := Color(1, 0.15, 0.2)
	_raios.append([de, ate, c, agora + DURACAO_DO_RAIO])
	for i in 16:
		var t := randf_range(0.4, 0.8)
		particula(de + Vector3(_r(0.2), _r(0.2), _r(0.2)), BRILHO, 0.22, t, c, {vel = (ate - de) / t})


func eclipse(p: Vector3, r: float) -> void:
	Sons.no_mapa("dark", p.x, p.z)
	particula(p + Vector3(0, 0.2, 0), ONDA, 2.0, 1.2, Color(0.7, 0.6, 1), {fim = r * 1.05, orienta = NO_CHAO})
	particula(p + Vector3(0, 0.2, 0), SELECAO, r * 0.8, 3.0, Color(0.6, 0.5, 1), {fim = r, orienta = NO_CHAO, alfa = 0.7})
	for i in 50:
		var a := randf() * TAU
		var q := p + Vector3(cos(a), 0, sin(a)) * sqrt(randf()) * r
		particula(q + Vector3(0, randf() * 3.0, 0), BRILHO, 0.25, randf_range(0.8, 1.8), Color(0.75, 0.65, 1), {vel = Vector3(0, 1.5, 0)})


## Um tanto do que cai numa zona, a cada quadro: gelo, brasas, flechas, fumaça ou balas de canhão.
func chuva(habilidade: String, p: Vector3, r: float, dt: float) -> void:
	for i in int(dt * 30.0 * r + randf()):
		var a := randf() * TAU
		var q := p + Vector3(cos(a), 0, sin(a)) * sqrt(randf()) * r
		match habilidade:
			"blizzard":
				particula(q + Vector3(-1.5, 7, 0), CACO, 0.16, 0.5, Color(0.8, 0.93, 1), {vel = Vector3(3, -13, 0), fim = 0.15, giro = 0.2})
				if randf() < 0.4:
					particula(q + Vector3(0, 0.3, 0), FUMACA, 0.5, 1.0, Color(0.85, 0.92, 1), {vel = Vector3(2, 0, 0), fim = 1.3, alfa = 0.22, soma = 0.0})
			"embers":
				particula(q + Vector3(0.8, 7, 0), BRILHO, 0.36, 0.47, Color(1, 0.5, 0.1), {vel = Vector3(-1.8, -14, 0), fim = 0.3})
				if randf() < 0.3:
					particula(q + Vector3(0, 0.3, 0), BRILHO, 0.5, 0.5, Color(1, 0.45, 0.1), {vel = Vector3(0, 1.2, 0)})
			"volley":
				particula(q + Vector3(-1, 8, 0), FEIXE, 0.07, 0.42, Color(0.8, 0.85, 1), {vel = Vector3(2.4, -19, 0), orienta = RISCO})
				if randf() < 0.3:
					particula(q + Vector3(0, 0.15, 0), ESTRELA, 0.18, 0.3, Color(0.7, 0.75, 1))
			"vsmoke":
				if randf() < 0.35:
					particula(q + Vector3(0, 0.3 + randf() * 0.9, 0), FUMACA, 0.9, 1.6, Color(0.72, 0.74, 0.72), {vel = Vector3(_r(0.4), 0.25, _r(0.4)), fim = 1.8, alfa = 0.32, soma = 0.0, giro = _r(3.0)})
			"vbomb":
				if randf() < 0.25:
					particula(q + Vector3(-2, 9, 0), BRILHO, 0.3, 0.4, Color(1, 0.7, 0.3), {vel = Vector3(5, -22, 0), fim = 0.3})
				if randf() < 0.15:
					fumaca(q + Vector3(0, 0.2, 0), 1, Color(0.3, 0.27, 0.25), 0.8)


## Estrela a caminho do chão. "falta" vai de 1, no alto, a 0.
func estrela_cadente(p: Vector3, falta: float) -> void:
	var c := p + Vector3(-9, 22, -4) * falta
	marca(c, 2.4, BRILHO, Color(0.8, 0.65, 1), DE_FRENTE, 1.0)
	marca(c, 1.5, ESTRELA, Color.WHITE, DE_FRENTE, 1.0, agora * 4.0)
	feixe(c, c + Vector3(-5, 11, -2), 0.9, Color(0.8, 0.6, 1, 0.9))
	particula(c + Vector3(_r(0.5), _r(0.5), 0), BRILHO, 0.8, 0.6, Color(0.75, 0.55, 1))
