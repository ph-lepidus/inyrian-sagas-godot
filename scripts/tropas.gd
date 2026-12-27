class_name Tropas
extends Node3D
## Põe a Simulacao em cena: avança os passos, desenha as tropas entre um passo e outro e
## transforma os acontecimentos em efeitos.

const JOGADOR := 0
const RIVAL := 1
const CORES := [Vector3(0.17, 0.4, 0.9), Vector3(0.8, 0.09, 0.1)]
const TEMPO_CORPO := 24.0 ## Segundos até o corpo começar a afundar.

class Figura:
	var u: Unidade
	var no: MeshInstance3D
	var altura: float ## Do pé ao topo do modelo.
	var fase := 0.0
	var andando := 0.0
	var morta := -1.0 ## Segundos desde a morte, ou -1.
	var chao: float

@export var mapa: MapaVisual
@export var efeitos: Efeitos
@export var camera: CameraRTS

var sim: Simulacao
var figuras := {} ## id -> Figura das tropas vivas.
var selecao: Array[int] = [] ## Quem ganha círculo e barra. Escrito pelo Comando.
var sobre := 0 ## Tropa sob o ponteiro.
var todas_as_barras := false
var ms_passo := 0.0 ## Tempo médio de um passo da simulação, em milissegundos.
var _corpos: Array[Figura] = []
var _projeteis := {} ## Projetil -> MeshInstance3D, ou null se for só brilho.
var _sobra := 0.0


func comecar(dados: GeradorMapa.Mapa) -> void:
	for f in get_children():
		remove_child(f)
		f.queue_free()
	figuras.clear()
	_corpos.clear()
	_projeteis.clear()
	selecao.clear()
	sobre = 0
	_sobra = 0.0
	efeitos.limpar()
	sim = Simulacao.new(dados, dados.semente)
	sim.nasceu.connect(_nasceu)
	sim.morreu.connect(_morreu)
	sim.golpeou.connect(_golpeou)
	sim.esquivou.connect(_esquivou)
	sim.atirou.connect(_atirou)
	sim.acertou.connect(_acertou)
	sim.lancou.connect(_lancou)


func contar(dono: int) -> int:
	var n := 0
	for u: Unidade in sim.unidades.values():
		if u.dono == dono:
			n += 1
	return n


func no_solo(x: float, z: float) -> Vector3:
	return Vector3(x, maxf(mapa.altura(x, z), -0.3), z)


func _process(dt: float) -> void:
	if not sim or not camera.ativa:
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
	for f: Figura in figuras.values():
		_desenhar(f, dt, parte)
	_desenhar_projeteis(dt, parte)
	_desenhar_corpos(dt)
	efeitos.terminar_quadro()


func _desenhar(f: Figura, dt: float, parte: float) -> void:
	var u := f.u
	var p := no_solo(lerpf(u.ax, u.x, parte), lerpf(u.az, u.z, parte))
	var v := Vector2(u.x - u.ax, u.z - u.az).length() / Simulacao.DT
	f.andando = lerpf(f.andando, minf(1.0, v / 2.6) if v > 0.5 else 0.0, minf(1.0, dt * 10.0))
	f.fase = fmod(f.fase + v * dt * 2.9 / sqrt(f.altura / 1.75), TAU * 100.0)
	f.no.position = p
	f.no.rotation.y = lerp_angle(f.no.rotation.y, u.giro, minf(1.0, dt * 25.0))
	var golpe := minf(1.0, u.golpe + parte * Simulacao.DT / u.duracao_golpe) if u.golpe > 0.0 else 0.0
	f.no.set_instance_shader_parameter("movimento", Vector4(f.fase, f.andando, golpe, fmod(u.id * 1.7, 6.0)))
	f.no.set_instance_shader_parameter("estado", Vector3(u.f.estilo, clampf(u.clarao, 0.0, 1.0), 0.0))

	if u.efeitos:
		if u.atordoada():
			for i in 3:
				var a := efeitos.agora * 4.0 + i * 2.09
				efeitos.marca(p + Vector3(cos(a) * 0.4, f.altura + 0.2, sin(a) * 0.4), 0.22, Efeitos.ESTRELA, Color(1, 0.9, 0.4), Efeitos.DE_FRENTE, 1.0, efeitos.agora * 3.0)
		if u.soma("lento") > 0.0:
			efeitos.marca(p + Vector3(0, 0.12, 0), 0.8, Efeitos.CLARAO, Color(0.5, 0.8, 1), Efeitos.NO_CHAO, 1.0)
	var escolhida := u.id in selecao
	if escolhida or sobre == u.id:
		var c := Color(0.35, 1, 0.4) if u.dono == JOGADOR else Color(1, 0.3, 0.22)
		c.a = 1.0 if escolhida else 0.55
		efeitos.marca(p + Vector3(0, 0.1, 0), u.f.raio * 1.35 + 0.12, Efeitos.SELECAO, c)
	if escolhida or sobre == u.id or todas_as_barras or u.vida < u.f.vida - 1.0:
		_barras(f, p)


func _barras(f: Figura, p: Vector3) -> void:
	var u := f.u
	var k := u.vida / u.f.vida
	var c := Color(0.95, 0.2, 0.14)
	if u.dono == JOGADOR:
		c = Color(0.25, 0.9, 0.25) if k > 0.6 else Color(0.95, 0.8, 0.15) if k > 0.3 else Color(1, 0.25, 0.15)
	var alto := 0.072 * maxf(1.0, camera.dist / 24.0)
	var largo := clampf(u.f.raio * 1.15, 0.42, 0.95)
	p.y += f.altura + 0.28
	efeitos.barra(p, largo, alto, k, c)
	if u.f.mana:
		efeitos.barra(p - Vector3(0, alto * 1.75, 0), largo, alto * 0.6, u.mana / u.f.mana, Color(0.3, 0.5, 1))


func _desenhar_projeteis(dt: float, parte: float) -> void:
	for p: Simulacao.Projetil in _projeteis:
		var pos := Vector3(lerpf(p.ax, p.x, parte), lerpf(p.ay, p.y, parte), lerpf(p.az, p.z, parte))
		var a := atan2(p.tx - p.x0, p.tz - p.z0)
		var atras := Vector3(sin(a), 0, cos(a))
		var no: MeshInstance3D = _projeteis[p]
		if no:
			no.position = pos
			no.rotation.y = efeitos.agora * 6.0 if p.tipo == "rock" else a
			no.show()
		if p.tipo == "arrow":
			efeitos.feixe(pos, pos - atras * 1.3, 0.035, Color(0.9, 0.9, 0.8, 0.35))
		elif p.tipo == "bullet":
			efeitos.feixe(pos, pos - atras * 1.2, 0.05, Color(1, 0.9, 0.6))
		elif Efeitos.COR_MAGIA.has(p.tipo):
			var c: Color = Efeitos.COR_MAGIA[p.tipo]
			efeitos.marca(pos, 0.42, Efeitos.BRILHO, c, Efeitos.DE_FRENTE, 1.0)
			efeitos.marca(pos, 0.21, Efeitos.ESTRELA, Color(1, 1, 1, 0.9), Efeitos.DE_FRENTE, 1.0, efeitos.agora * 5.0)
			if randf() < dt * 42.0: # rastro igual com qualquer número de quadros por segundo
				efeitos.particula(pos, Efeitos.BRILHO, 0.25, 0.35, c)


func _desenhar_corpos(dt: float) -> void:
	for f in _corpos:
		f.morta += dt
		if f.morta < 1.0:
			f.no.set_instance_shader_parameter("estado", Vector3(f.u.f.estilo, 0.0, minf(1.0, f.morta / 0.75)))
		if f.morta > TEMPO_CORPO:
			f.no.position.y = f.chao - (f.morta - TEMPO_CORPO) * 0.25
			if f.morta > TEMPO_CORPO + 4.0:
				f.no.queue_free()
	_corpos = _corpos.filter(func(f: Figura) -> bool: return f.morta <= TEMPO_CORPO + 4.0)


# ---- acontecimentos da simulação ----

func _nasceu(u: Unidade) -> void:
	var f := Figura.new()
	f.u = u
	f.no = Modelos.criar(u.tipo, no_solo(u.x, u.z), u.giro, CORES[u.dono])
	f.altura = f.no.mesh.get_aabb().end.y
	add_child(f.no)
	figuras[u.id] = f


func _morreu(u: Unidade) -> void:
	var f: Figura = figuras[u.id]
	figuras.erase(u.id)
	selecao.erase(u.id)
	if sobre == u.id:
		sobre = 0
	f.morta = 0.0
	f.chao = f.no.position.y
	_corpos.append(f)
	f.no.set_instance_shader_parameter("movimento", Vector4(f.fase, 0.0, 0.0, 0.0))
	efeitos.morte(f.no.position + Vector3(0, 1, 0))


func _golpeou(u: Unidade, alvo: Unidade) -> void:
	var a := atan2(u.x - alvo.x, u.z - alvo.z)
	efeitos.pancada(no_solo(alvo.x, alvo.z) + Vector3(sin(a) * 0.2, 0.95, cos(a) * 0.2))


func _esquivou(u: Unidade) -> void:
	var r := Label3D.new()
	r.text = "ESQUIVOU"
	r.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	r.no_depth_test = true
	r.fixed_size = true
	r.pixel_size = 0.0009
	r.font_size = 24
	r.outline_size = 8
	r.modulate = Color(0.75, 0.9, 1)
	r.position = no_solo(u.x, u.z) + Vector3(0, 2.2, 0)
	add_child(r)
	var t := r.create_tween()
	t.tween_property(r, "position:y", r.position.y + 1.0, 0.9)
	t.tween_callback(r.queue_free)


func _atirou(p: Simulacao.Projetil) -> void:
	var no: MeshInstance3D = null
	if p.tipo in ["arrow", "rock"]:
		no = Modelos.criar("p_" + p.tipo, Vector3(p.x, p.y, p.z), 0.0, Vector3.ONE)
		no.scale = Vector3.ONE * 1.15
		no.hide()
		add_child(no)
	elif p.tipo == "bullet":
		efeitos.disparo(Vector3(p.x0, p.y0, p.z0))
	_projeteis[p] = no


func _acertou(p: Simulacao.Projetil) -> void:
	efeitos.impacto(Vector3(p.tx, p.ty, p.tz), p.tipo)
	if _projeteis[p]:
		_projeteis[p].queue_free()
	_projeteis.erase(p)


func _lancou(u: Unidade, alvo: Unidade, habilidade: String) -> void:
	efeitos.conjurou(no_solo(u.x, u.z))
	var p := no_solo(alvo.x, alvo.z)
	match habilidade:
		"heal": efeitos.cura(p)
		"frost": efeitos.gelo(p, 2.4)
		"wisp": efeitos.hipnose(p)


# ---- consultas da interface ----

## Tropa sob um ponto da tela, ou nula: a mais próxima da câmera entre as que o raio atravessa.
func apontar(tela: Vector2) -> Unidade:
	var o := camera.project_ray_origin(tela)
	var fim := o + camera.project_ray_normal(tela) * 120.0
	var melhor: Unidade = null
	var menor := INF
	for f: Figura in figuras.values():
		var p := f.no.position
		var par := Geometry3D.get_closest_points_between_segments(o, fim, p, p + Vector3(0, f.altura * 0.85, 0))
		var d := o.distance_squared_to(par[0])
		if par[0].distance_to(par[1]) < f.u.f.raio + 0.12 and d < menor:
			menor = d
			melhor = f.u
	return melhor


## Tropas do jogador cujo corpo aparece dentro do retângulo da tela.
func na_area(r: Rect2) -> Array[Unidade]:
	var l: Array[Unidade] = []
	for f: Figura in figuras.values():
		var p := f.no.position + Vector3(0, 0.8, 0)
		if f.u.dono == JOGADOR and not camera.is_position_behind(p) and r.has_point(camera.unproject_position(p)):
			l.append(f.u)
	return l
