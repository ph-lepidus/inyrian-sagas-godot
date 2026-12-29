class_name GeradorMapa
extends RefCounted
## Gera o mapa a partir de uma semente: relevo, estradas, água, florestas e as três bases em
## simetria de 120 graus. É a mesma conta de world.js, do jogo web, e a mesma semente dá o mesmo
## mapa nos dois jogos (conferido por testes/comparar_mapa.gd).
##
## Com mais de três lados, só nesta versão, há uma base para cada um, na mesma roda, e a simetria acompanha.
##
## Só usa float (64 bits) e contas de 32 bits com máscara. Vector2 e Vector3 guardam 32 bits
## e mudariam o resultado.

const N := 128 ## Casas por lado.
const V := N + 1 ## Vértices por lado.
const M32 := 0xFFFFFFFF
const CENTRO := N / 2.0

class Mapa:
	var semente: int
	var lados: int ## Bases do mapa, de três a nove.
	var alturas: PackedFloat32Array ## Uma por vértice.
	var estrada: PackedFloat32Array ## Quanto o vértice é de terra batida, de 0 a 1.
	var floresta: PackedFloat32Array ## Quanto o vértice é de chão de floresta.
	var bloqueio: PackedInt32Array ## Por casa: 0 livre, -1 relevo ou água funda, -2 árvore.
	var arvores: PackedInt32Array ## Por casa: madeira que resta; -1 é árvore só de cenário.
	var enfeites: Array[Dictionary] ## Capim, flores e pedras: x, z, tipo, escala, angulo.
	var bases: Array
	var minas: Array ## Minas ao lado de cada base.
	var expansoes: Array
	var meios: Array
	var pequenos: Array
	var distantes: Array
	var alcance: PackedByteArray ## Casas a que se chega andando.

	func altura(x: float, z: float) -> float:
		x = clampf(x, 0.0, N - 0.01)
		z = clampf(z, 0.0, N - 0.01)
		var cx := int(x)
		var cz := int(z)
		var i := cz * V + cx
		var u := x - cx
		return lerpf(lerpf(alturas[i], alturas[i + 1], u), lerpf(alturas[i + V], alturas[i + V + 1], u), z - cz)


## Mesmo sorteio do jogo web (mulberry32).
class Sorteio:
	var a: int
	func _init(s: int) -> void:
		a = s & M32
	func prox() -> float:
		a = (a + 0x6D2B79F5) & M32
		var t := ((a ^ (a >> 15)) * (1 | a)) & M32
		t = ((t + (((t ^ (t >> 7)) * (61 | t)) & M32)) & M32) ^ t
		return float((t ^ (t >> 14)) & M32) / 4294967296.0


var _lados: int
var _sd: int
var _cos: Array[float] = []
var _sin: Array[float] = []
var _circulos: Array = []
var _estradas: Array = []
var _linhas: Array = []


static func gerar(semente: int, lados := 3) -> Mapa:
	lados = maxi(3, lados)
	for i in 12 if lados == 3 else 40:
		var m := GeradorMapa.new()._tentar(semente + i * 7919, lados)
		if m:
			m.semente = semente
			m.lados = lados
			return m
	push_error("Nenhum mapa válido para a semente %d" % semente)
	return null


func _suave(a: float, b: float, x: float) -> float:
	x = clampf((x - a) / (b - a), 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


func _hash(x: int, y: int, s: int) -> float:
	var h := (x * 374761393 + y * 668265263 + (s + _sd) * 1274126177) & M32
	h = ((h ^ (h >> 13)) * 1103515245) & M32
	return float(h ^ (h >> 16)) / 4294967296.0


func _valor(x: float, y: float, s: int) -> float:
	var fx := floorf(x)
	var fy := floorf(y)
	var u := x - fx
	var v := y - fy
	u = u * u * (3.0 - 2.0 * u)
	v = v * v * (3.0 - 2.0 * v)
	var ix := int(fx)
	var iy := int(fy)
	var a := _hash(ix, iy, s)
	var b := _hash(ix, iy + 1, s)
	a += (_hash(ix + 1, iy, s) - a) * u
	b += (_hash(ix + 1, iy + 1, s) - b) * u
	return a + (b - a) * v


func _ruido(x: float, y: float, s: int) -> float:
	return _valor(x, y, s) * 0.65 + _valor(x * 2.1 + 9.0, y * 2.1 + 5.0, s + 1) * 0.35


## Ruído igual em cada fatia do mapa.
func _simetrico(x: float, z: float, f: float, s: int) -> float:
	x -= CENTRO
	z -= CENTRO
	var t := 0.0
	for k in _lados:
		t += _ruido((x * _cos[k] - z * _sin[k]) * f + 200.0, (x * _sin[k] + z * _cos[k]) * f + 200.0, s)
	return (t / 3.0 - 0.5) * 1.75 + 0.5 if _lados == 3 else (t / _lados - 0.5) * sqrt(_lados) + 0.5 # a média de mais ruídos é mais lisa


func _dist(ax: float, az: float, bx: float, bz: float) -> float:
	return sqrt((ax - bx) * (ax - bx) + (az - bz) * (az - bz))


func _dist_trecho(x: float, z: float, a: Array, b: Array) -> float:
	var dx: float = b[0] - a[0]
	var dz: float = b[1] - a[1]
	var q := dx * dx + dz * dz
	var t := clampf(((x - a[0]) * dx + (z - a[1]) * dz) / (q if q != 0.0 else 1.0), 0.0, 1.0)
	return _dist(x, z, a[0] + dx * t, a[1] + dz * t)


## Relevo de uma linha do mapa. Roda em várias threads, por isso só lê os campos e devolve tudo
## num pacote próprio.
func _linha(z: int) -> void:
	var alt := PackedFloat32Array()
	var est := PackedFloat32Array()
	var cla := PackedFloat32Array()
	var rdv := PackedFloat32Array()
	for x in V:
		var ox := x + (_ruido(x * 0.13, z * 0.13, 50) - 0.5) * 7.0
		var oz := z + (_ruido(x * 0.13 + 40.0, z * 0.13, 51) - 0.5) * 7.0
		var r := _dist(x, z, CENTRO, CENTRO)
		var cl := 0.0
		var bd := 0.0
		for c in _circulos:
			var q: float = c[2]
			var d := _dist(x, z, c[0], c[1])
			cl = maxf(cl, 1.0 - _suave(q - 1.5, q + 2.5, d))
			bd = maxf(bd, (1.0 - _suave(q * 0.4, q * 0.85, d)) * 0.8)
		var rd := 99.0
		for e in _estradas:
			rd = minf(rd, _dist_trecho(ox, oz, e[0], e[1]))
		var rv := 1.0 - _suave(1.7, 3.8, rd)
		var morro := _suave(0.6, 0.72, _simetrico(x, z, 0.075, 10))
		var agua := _suave(0.40, 0.32, _simetrico(x, z, 0.055, 20))
		var borda := _suave(58.5, 62.5, r)
		var h := 1.0 + (_simetrico(x, z, 0.05, 1) - 0.5) * 1.5 * (1.0 - cl)
		h = lerpf(h, 3.6 + _ruido(x * 0.3, z * 0.3, 3) * 3.0, morro * (1.0 - cl) * (1.0 - rv))
		h = lerpf(h, -1.25, agua * (1.0 - cl) * (1.0 - morro))
		if rv > 0.0:
			h = lerpf(h, clampf(h, -0.12, 1.35), rv)
		h = lerpf(h, 4.5 + _ruido(x * 0.2, z * 0.2, 4) * 4.0, borda)
		h += (_ruido(x * 0.35, z * 0.35, 7) - 0.5) * 0.16
		alt.append(h)
		cla.append(cl)
		rdv.append(rv)
		est.append(maxf(rv * 0.85, bd) * (1.0 - borda))
	_linhas[z] = [alt, est, cla, rdv]


func _tentar(semente: int, lados: int) -> Mapa:
	_lados = lados
	var r := Sorteio.new(semente)
	var th := r.prox() * TAU
	var sg := -1.0 if r.prox() < 0.5 else 1.0
	var K := TAU / lados
	_sd = int(r.prox() * 1000.0)
	for k in lados:
		_cos.append(cos(k * K))
		_sin.append(sin(k * K))
	var roda := func(raio: float, d: float) -> Array:
		var l := []
		for k in lados:
			var a := th + k * K + sg * d
			l.append([CENTRO + cos(a) * raio, CENTRO + sin(a) * raio])
		return l
	var m := Mapa.new()
	m.bases = roda.call(42.0, 0.0)
	m.minas = roda.call(50.5, 0.0)
	m.meios = roda.call(25.0, K / 2.0)
	if lados <= 4:
		m.expansoes = roda.call(47.0, 0.62)
		m.pequenos = roda.call(40.0, -0.6)
	else: # entre uma base e outra só cabe um acampamento, na beira do mapa
		m.pequenos = roda.call(53.0, K / 2.0)
	if lados == 3:
		m.distantes = roda.call(54.0, K / 2.0)
	var centro := [CENTRO, CENTRO]

	for par in [[m.bases, 13.5 if lados < 9 else 12.5], [m.minas, 6.0], [m.expansoes, 8.5], [m.meios, 8.0], [m.pequenos, 5.5], [m.distantes, 5.0], [[centro], 10.0]]:
		for p in par[0]:
			_circulos.append([p[0], p[1], par[1]])
	for k in lados:
		var q := (k + lados - 1) % lados
		if lados > 3:
			_estradas.append_array([[m.bases[k], m.meios[k]], [m.bases[k], m.meios[q]], [m.meios[k], centro], [m.bases[k], m.minas[k]], [m.bases[k], m.pequenos[k]]])
			if m.expansoes:
				_estradas.append_array([[m.bases[k], m.expansoes[k]], [m.expansoes[k], m.meios[k]]])
			else:
				_estradas.append([m.pequenos[q], m.bases[k]])
			continue
		_estradas.append_array([[m.bases[k], m.meios[k]], [m.bases[k], m.meios[q]], [m.meios[k], centro],
			[m.bases[k], m.expansoes[k]], [m.bases[k], m.pequenos[k]], [m.expansoes[k], m.distantes[k]],
			[m.expansoes[k], m.meios[k]], [m.pequenos[k], m.distantes[q]], [m.bases[k], m.minas[k]]])

	_linhas.resize(V)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_linha, V))
	var cla := PackedFloat32Array()
	var rdv := PackedFloat32Array()
	for l in _linhas:
		m.alturas.append_array(l[0])
		m.estrada.append_array(l[1])
		cla.append_array(l[2])
		rdv.append_array(l[3])
	m.floresta.resize(V * V)
	m.bloqueio.resize(N * N)
	m.arvores.resize(N * N)

	# Onde não se anda: encostas, água funda e a borda do mapa.
	var H := m.alturas
	for z in N:
		for x in N:
			var i := z * V + x
			var a := maxf(maxf(H[i], H[i + 1]), maxf(H[i + V], H[i + V + 1]))
			var b := minf(minf(H[i], H[i + 1]), minf(H[i + V], H[i + V + 1]))
			if x < 2 or z < 2 or x > N - 3 or z > N - 3 or _dist(x + 0.5, z + 0.5, CENTRO, CENTRO) > 60.5 or a - b > 0.95 or b < -0.42:
				m.bloqueio[z * N + x] = -1

	_plantar(m, th, cla, rdv)
	if not _ligado(m, centro):
		return null

	for i in 5200:
		var x := 3.0 + r.prox() * (N - 6)
		var z := 3.0 + r.prox() * (N - 6)
		var v := int(z) * V + int(x)
		if m.bloqueio[int(z) * N + int(x)] or m.estrada[v] > 0.35 or H[v] < 0.25:
			continue
		var q := r.prox()
		var escala := 0.7 + r.prox() * 0.8
		m.enfeites.append({x = x, z = z, tipo = 0 if q < 0.72 else 1 if q < 0.95 else 2, escala = escala, angulo = r.prox() * 6.3})
	return m


func _plantar(m: Mapa, th: float, cla: PackedFloat32Array, rdv: PackedFloat32Array) -> void:
	var bosques := []
	for k in _lados:
		for s in [1.0, -1.0]:
			var a: float = th + k * TAU / _lados + s * 1.35
			bosques.append([m.bases[k][0] + cos(a) * 11.0, m.bases[k][1] + sin(a) * 11.0])
	for z in range(1, N - 1):
		for x in range(1, N - 1):
			var j := z * N + x
			var i := z * V + x
			var px := x + 0.5
			var pz := z + 0.5
			var r := _dist(px, pz, CENTRO, CENTRO)
			if (r < 60.0 and m.bloqueio[j]) or r > 66.0:
				continue
			var f := 0.0
			for b in bosques:
				if _dist(px, pz, b[0], b[1]) < 3.5:
					f = 0.9
			if f == 0.0 and cla[i] < 0.15 and rdv[i] < 0.12:
				if _simetrico(px, pz, 0.085, 30) > 0.52:
					f = 0.82
				for b in m.bases:
					if _dist(px, pz, b[0], b[1]) < 18.5:
						f = 0.82
				if r > 57.0:
					f = 0.8
			if r > 60.0 and r < 66.0:
				f = 0.45
			if f == 0.0:
				continue
			if _hash(x, z, 77) < f:
				if r < 60.0:
					m.bloqueio[j] = -2
					m.arvores[j] = 100
				else:
					m.arvores[j] = -1
			for o in [0, 1, V, V + 1]:
				m.floresta[i + o] = maxf(m.floresta[i + o], 0.8)


## Confere se dá para andar da primeira base até todos os pontos importantes.
func _ligado(m: Mapa, centro: Array) -> bool:
	m.alcance.resize(N * N)
	var inicio := int(m.bases[0][1]) * N + int(m.bases[0][0])
	var pilha := PackedInt32Array([inicio])
	m.alcance[inicio] = 1
	while not pilha.is_empty():
		var j := pilha[-1]
		pilha.resize(pilha.size() - 1)
		for d in [1, -1, N, -N]:
			var k: int = j + d
			if k > 0 and k < N * N and not m.alcance[k] and not m.bloqueio[k]:
				m.alcance[k] = 1
				pilha.append(k)
	for p in m.bases + m.expansoes + m.meios + m.pequenos + m.distantes + [centro]:
		if not m.alcance[int(p[1]) * N + int(p[0])]:
			return false
	return true
