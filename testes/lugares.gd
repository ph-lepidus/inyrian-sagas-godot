## Acha onde erguer uma construção nos testes.


## Lugar livre para uma construção em volta de um ponto, longe do caminho até a mina.
static func achar(s: Partida, tipo: String, dono: int, centro: Vector2) -> Vector2:
	var m := s.mina_perto(centro.x, centro.y)
	var mina := Vector2(m.x, m.z)
	for r in range(7, 20):
		for i in 24:
			var p := centro + Vector2.from_angle(i / 24.0 * TAU) * r
			p = Partida.alinhar(tipo, p.x, p.y)
			if p.distance_to(mina) > 7.0 and absf(angle_difference(centro.angle_to_point(p), centro.angle_to_point(mina))) > 0.5 and com_folga(s, tipo, dono, p):
				return p
	return Vector2.INF


## Deixa uma casa de passagem em volta.
static func com_folga(s: Partida, tipo: String, dono: int, p: Vector2) -> bool:
	if not s.pode_construir(tipo, dono, p.x, p.y):
		return false
	var r := Ficha.de(tipo).raio + 0.5
	for i in 12:
		var d := Vector2.from_angle(i / 12.0 * TAU)
		d *= r / maxf(absf(d.x), absf(d.y))
		if s.caminhos.bloqueado(p.x + d.x, p.y + d.y):
			return false
	return true
