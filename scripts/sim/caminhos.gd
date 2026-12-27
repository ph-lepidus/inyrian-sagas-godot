class_name Caminhos
## Por onde se anda: linha livre, caminho em volta dos obstáculos e casa livre mais próxima.
## Segue world.js, do jogo web, mas a busca usa o AStarGrid2D do Godot, que é bem mais rápido
## que a mesma conta em GDScript.

const N := GeradorMapa.N

var mapa: GeradorMapa.Mapa
var _grade := AStarGrid2D.new()


func _init(m: GeradorMapa.Mapa) -> void:
	mapa = m
	_grade.region = Rect2i(0, 0, N, N)
	_grade.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grade.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grade.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grade.update()
	for z in N:
		for x in N:
			if m.bloqueio[z * N + x]:
				_grade.set_point_solid(Vector2i(x, z))


static func casa(x: float, z: float) -> int:
	return int(z) * N + int(x)


func bloqueado(x: float, z: float) -> bool:
	return x < 0.0 or z < 0.0 or x >= N or z >= N or mapa.bloqueio[int(z) * N + int(x)] != 0


## Ocupa ou libera um quadrado de lado s, com o centro em x, z.
func ocupar(x: float, z: float, s: int, valor: int) -> void:
	var a := int(roundf(x - s / 2.0))
	var b := int(roundf(z - s / 2.0))
	for j in s:
		for i in s:
			mapa.bloqueio[(b + j) * N + a + i] = valor
			_grade.set_point_solid(Vector2i(a + i, b + j), valor != 0)


## Dá para ir em linha reta, com folga dos dois lados?
func linha_livre(x0: float, z0: float, x1: float, z1: float) -> bool:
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
		if bl[int(z) * N + int(x)]:
			return false
		if i < n - 1 and i > 1 and (bl[int(z + pz) * N + int(x + px)] or bl[int(z - pz) * N + int(x - px)]):
			return false
	return true


func achar(x0: float, z0: float, x1: float, z1: float) -> PackedFloat64Array:
	var fim := Vector2i(clampi(int(x1), 0, N - 1), clampi(int(z1), 0, N - 1))
	var bruto := _grade.get_id_path(Vector2i(int(x0), int(z0)), fim, true)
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
			if linha_livre(ax, az, px[q], pz[q]):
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
