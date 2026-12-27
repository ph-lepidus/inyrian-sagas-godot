class_name Efeitos
extends Node3D
## Faíscas, fumaça, brilhos, marcas no chão e barras de vida. Uma partícula é escrita uma vez, ao
## nascer, e shaders/efeito.gdshaderinc calcula o resto do voo. Marcas e barras são refeitas a
## cada quadro, entre comecar_quadro() e terminar_quadro().

enum {BRILHO = 0, FUMACA = 1, ESTRELA = 2, ONDA = 3, FEIXE = 5, BARRA = 6, LASCA = 7, SELECAO = 8, CACO = 11, CLARAO = 12}
enum {DE_FRENTE, NO_CHAO, ESTICADA, EM_BARRA}

const PARTICULAS := 3000 ## As mais antigas dão lugar às novas.
const POR_QUADRO := 900
const RUIDO := preload("res://texturas/ruido.png")
## Cor do brilho de cada projétil mágico.
const COR_MAGIA := {star = Color(0.65, 0.6, 1.0), ice = Color(0.5, 0.82, 1.0), wisp = Color(0.4, 0.85, 1.0)}

var agora := 0.0
var _particulas: MultiMesh
var _marcas: MultiMesh
var _barras: MultiMesh
var _prox := 0
var _n_marcas := 0
var _n_barras := 0
var _mat := ShaderMaterial.new()
var _mat_frente := ShaderMaterial.new()


func _ready() -> void:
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

## o: vel, peso, fim (tamanho final), giro, alfa, soma, orienta.
func particula(p: Vector3, forma: int, tam: float, duracao: float, cor: Color, o := {}) -> void:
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


func morte(p: Vector3) -> void:
	faiscas(p, 6, Color(0.7, 0.2, 0.12), 2.4, 0.13, 0.5)


func cura(p: Vector3) -> void:
	var c := Color(0.6, 1, 0.5)
	for i in 9:
		particula(p + Vector3(_r(0.5), randf() * 0.6, _r(0.5)), ESTRELA, 0.13, 0.9, c, {vel = Vector3(0, 1.2 + randf(), 0)})
	particula(p + Vector3(0, 0.1, 0), ONDA, 0.3, 0.6, c, {fim = 1.1, orienta = NO_CHAO})


func gelo(p: Vector3, r: float) -> void:
	var c := Color(0.5, 0.82, 1)
	p.y += 0.15
	particula(p, ONDA, r * 0.2, 0.55, c, {fim = r * 1.08, orienta = NO_CHAO})
	particula(p, CLARAO, r * 0.4, 0.7, c, {fim = r, orienta = NO_CHAO, alfa = 0.8})
	for i in 20 + int(r * 6):
		var a := randf() * TAU
		var q := r * randf_range(0.3, 1.0)
		var d := Vector3(cos(a), 0, sin(a)) * q
		particula(p + d * 0.4, CACO, 0.2, 0.7, c, {vel = d * 1.6 + Vector3(0, 1 + randf() * 2.4, 0), peso = 5.0, giro = _r(3.0)})


func hipnose(p: Vector3) -> void:
	for i in 14:
		particula(p + Vector3(_r(0.6), 1 + _r(0.6), _r(0.6)), BRILHO, 0.22, 1.2, COR_MAGIA.wisp, {vel = Vector3(0, 0.5, 0)})


func conjurou(p: Vector3) -> void:
	for i in 6:
		particula(p + Vector3(_r(0.4), 1.2, _r(0.4)), BRILHO, 0.16, 0.5, Color(0.6, 0.8, 1), {vel = Vector3(0, 1.4, 0)})


func disparo(p: Vector3) -> void:
	fumaca(p, 3, Color(0.7, 0.7, 0.7), 0.5)
	particula(p, ESTRELA, 0.6, 0.1, Color(1, 0.8, 0.4))


func impacto(p: Vector3, projetil: String) -> void:
	if projetil == "rock":
		fumaca(p - Vector3(0, 0.6, 0), 7, Color(0.5, 0.43, 0.35), 0.9)
		faiscas(p, 10, Color(0.8, 0.6, 0.4), 4.0, 0.12)
	elif COR_MAGIA.has(projetil):
		faiscas(p, 7, COR_MAGIA[projetil], 3.0, 0.2, 0.4)
		particula(p, BRILHO, 0.4, 0.3, COR_MAGIA[projetil], {fim = 1.0})
	else:
		faiscas(p, 3, Color(0.9, 0.7, 0.5), 2.0, 0.09, 0.3)


## Construção que cai ou mina que se esgota.
func desabou(p: Vector3, r: float) -> void:
	for i in 26:
		fumaca(p + Vector3(_r(r), 0.2 + randf(), _r(r)), 1, Color(0.42, 0.37, 0.32), 1.3, 1.0, 2.4)
	faiscas(p + Vector3(0, 1, 0), 24, Color(1, 0.55, 0.15), 5.0, 0.2, 0.8)
	particula(p + Vector3(0, 0.3, 0), ONDA, r * 0.3, 0.5, Color(1, 0.85, 0.6), {fim = r * 1.6, orienta = NO_CHAO})


## Sinal no chão de que a ordem foi dada.
func ordem(p: Vector3, cor: Color) -> void:
	p.y += 0.12
	particula(p, ONDA, 0.95, 0.5, cor, {fim = 0.15, orienta = NO_CHAO})
	particula(p, CLARAO, 0.5, 0.5, cor, {fim = 0.1, orienta = NO_CHAO})
