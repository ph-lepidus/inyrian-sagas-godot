class_name Caminhos
## Por onde se anda: linha livre, caminho em volta dos obstáculos e casa livre mais próxima.
## Segue world.js, do jogo web, mas a busca usa o AStarGrid2D do Godot, que é bem mais rápido
## que a mesma conta em GDScript.

const N := GeradorMapa.N

var mapa: GeradorMapa.Mapa
var _grade := AStarGrid2D.new()
var _a_pe: PackedByteArray ## Casas a que se chega andando, contando as que as árvores cortadas abriram.
var _quadros := {} ## Número de quem ocupa -> [x, z, lado] do canto.


func _init(m: GeradorMapa.Mapa) -> void:
	mapa = m
	_a_pe = m.alcance.duplicate()
	_grade.region = Rect2i(0, 0, N, N)
	_grade.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grade.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grade.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grade.update()
	for z in N:
		for x in N:
			if m.bloqueio[z * N + x]:
				_grade.set_point_solid(Vector2i(x, z))


## O que não sai do mapa, para Gravacao.
func guardar() -> Dictionary:
	return {a_pe = _a_pe, quadros = _quadros}


func restaurar(d: Dictionary) -> void:
	_a_pe = d.a_pe
	_quadros = d.quadros


static func casa(x: float, z: float) -> int:
	return int(z) * N + int(x)


func bloqueado(x: float, z: float) -> bool:
	return x < 0.0 or z < 0.0 or x >= N or z >= N or mapa.bloqueio[int(z) * N + int(x)] != 0


## Ocupa um quadrado de lado s, com o centro em x, z, com o número de quem fica nele. 0 libera.
func ocupar(x: float, z: float, s: int, valor: int) -> void:
	var a := int(roundf(x - s / 2.0))
	var b := int(roundf(z - s / 2.0))
	if valor:
		_quadros[valor] = [a, b, s]
	else:
		_quadros.erase(mapa.bloqueio[b * N + a])
	for j in s:
		for i in s:
			mapa.bloqueio[(b + j) * N + a + i] = valor
			_grade.set_point_solid(Vector2i(a + i, b + j), valor != 0)


## Abre a casa de uma árvore cortada.
func liberar(j: int) -> void:
	mapa.bloqueio[j] = 0
	_grade.set_point_solid(Vector2i(j % N, j / N), false)
	if not _a_pe[j] and _vizinha_a_pe(j):
		_abrir_clareira(j)


## Uma árvore a menos pode ligar ao resto do mapa uma clareira que estava fechada.
func _abrir_clareira(j: int) -> void:
	var pilha := [j]
	_a_pe[j] = 1
	while pilha:
		var k: int = pilha.pop_back()
		for d in [1, -1, N, -N]:
			if k + d >= 0 and k + d < N * N and not _a_pe[k + d] and not mapa.bloqueio[k + d]:
				_a_pe[k + d] = 1
				pilha.append(k + d)


func _vizinha_a_pe(j: int) -> bool:
	return _a_pe[j + 1] or _a_pe[j - 1] or _a_pe[j + N] or _a_pe[j - N]


## Dá para ir em linha reta, com folga dos dois lados? Quem vai até uma construção ou árvore
## ignora as casas dela: "dentro" é o número da construção, "arvore" é a casa.
func linha_livre(x0: float, z0: float, x1: float, z1: float, dentro := 0, arvore := -1) -> bool:
	var dx := x1 - x0
	var dz := z1 - z0
	var d := sqrt(dx * dx + dz * dz)
	var n := ceili(d / 0.35)
	var q := d if d > 0.0 else 1.0
	var px := -dz / q * 0.32
	var pz := dx / q * 0.32
	var bl := mapa.bloqueio
	for i in range(1, n + 1):
		var t := float(i) / n
		var x := x0 + dx * t
		var z := z0 + dz * t
		var j := int(z) * N + int(x)
		if bl[j] and bl[j] != dentro and j != arvore:
			return false
		if i < n - 1 and i > 1:
			j = int(z + pz) * N + int(x + px)
			if bl[j] and bl[j] != dentro and j != arvore:
				return false
			j = int(z - pz) * N + int(x - px)
			if bl[j] and bl[j] != dentro and j != arvore:
				return false
	return true


## Abre ou fecha na busca, por um instante, o destino que também é obstáculo.
func _abrir(dentro: int, arvore: int, fechado: bool) -> void:
	if arvore >= 0:
		_grade.set_point_solid(Vector2i(arvore % N, arvore / N), fechado and mapa.bloqueio[arvore] != 0)
	var q: Array = _quadros.get(dentro, [])
	if q:
		_grade.fill_solid_region(Rect2i(q[0], q[1], q[2], q[2]), fechado)


func achar(x0: float, z0: float, x1: float, z1: float, dentro := 0, arvore := -1) -> PackedFloat64Array:
	var fim := Vector2i(clampi(int(x1), 0, N - 1), clampi(int(z1), 0, N - 1))
	_abrir(dentro, arvore, false)
	var bruto := _grade.get_id_path(Vector2i(int(x0), int(z0)), fim, true)
	_abrir(dentro, arvore, true)
	var saida := PackedFloat64Array()
	var n := bruto.size()
	if n == 0:
		return saida
	var px := PackedFloat64Array()
	var pz := PackedFloat64Array()
	for c in bruto:
		px.append(c.x + 0.5)
		pz.append(c.y + 0.5)
	if bruto[n - 1] == fim:
		px[n - 1] = x1
		pz[n - 1] = z1
	if n < 2:
		return PackedFloat64Array([px[0], pz[0]])
	# Troca o caminho em degraus por trechos retos.
	var ax := x0
	var az := z0
	var i := 1
	while i < n:
		var k := i
		var q := mini(n - 1, i + 24)
		while q > i:
			if linha_livre(ax, az, px[q], pz[q], dentro, arvore):
				k = q
				break
			q -= 3 if q - i > 6 else 1
		ax = px[k]
		az = pz[k]
		saida.append(ax)
		saida.append(az)
		i = k + 1
	return saida


func livre_perto(x: float, z: float, raio := 9.0) -> Array[float]:
	x = clampf(x, 1.0, N - 2)
	z = clampf(z, 1.0, N - 2)
	if not bloqueado(x, z):
		return [x, z]
	var r := 0.7
	while r < raio:
		for i in 12:
			var a := i / 12.0 * TAU
			var qx := x + cos(a) * r
			var qz := z + sin(a) * r
			if not bloqueado(qx, qz) and mapa.alcance[casa(qx, qz)]:
				return [qx, qz]
		r += 0.7
	return [x, z]


## Árvore que dá para cortar mais próxima, ou -1. Pula as que ficam em clareiras fechadas. "volta" é a fortaleza: entre duas árvores à mesma
## distância, ganha a do lado dela. "fora" traz as casas a pular.
func arvore_perto(x: float, z: float, raio: int, volta: Unidade = null, fora := {}) -> int:
	var melhor := -1
	var menor := 1e9
	var cx := int(x)
	var cz := int(z)
	var bl := mapa.bloqueio
	for r in raio + 1:
		if melhor >= 0 and r > menor + 1.5:
			break
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1, 1 if absi(dz) == r else maxi(1, 2 * r)):
				var a := cx + dx
				var c := cz + dz
				if a < 1 or c < 1 or a >= N - 1 or c >= N - 1:
					continue
				var j := c * N + a
				if mapa.arvores[j] <= 0 or fora.has(j) or (bl[j + 1] and bl[j - 1] and bl[j + N] and bl[j - N]) or not _vizinha_a_pe(j):
					continue
				var d := sqrt((a + 0.5 - x) ** 2 + (c + 0.5 - z) ** 2)
				if volta:
					d += sqrt((a + 0.5 - volta.x) ** 2 + (c + 0.5 - volta.z) ** 2) * 0.5
				if d < menor:
					menor = d
					melhor = j
	return melhor
