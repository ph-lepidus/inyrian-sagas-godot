class_name Herois
## O que cada habilidade de herói faz, seguindo a tabela AB, em data.js, do jogo web. As auras não
## estão aqui: Simulacao as aplica a partir dos números de Habilidade.

const PULSO := 0.5 ## Segundos entre um dano e outro das zonas.


## Efeito de usar uma habilidade no ponto (x, z) ou no alvo t.
static func usar(s: Simulacao, u: Heroi, qual: String, nivel: int, x: float, z: float, t: Unidade) -> void:
	var h := Habilidade.de(qual)
	var v := Habilidade.valor_de(qual, nivel)
	match qual:
		# Radomir
		"bash":
			_avancar_ate(s, u, t)
			s.ferir(t, v, "m", u)
			_atordoar(s, t, qual, 1.0 + nivel * 0.5)
		"cry":
			for e in _aliados(s, u, h.raio):
				s.curar(e, v)
				s.aplicar(e, qual, "armadura", 12.0, 1.0 + nivel * 2.0)
		"bogatyri":
			for i in 3:
				var a := u.giro + (i - 1) * 0.9
				s.invocar("s_bogatyr", u, u.x + sin(a) * 2.0, u.z + cos(a) * 2.0, 40.0)
		# Miroslava
		"bolt":
			s.corrente(u, t, 3 + nivel, v, 0.82, qual)
		"bear":
			_reforcar(_a_frente(s, u, "s_bear", 0.0, 1.8, 50.0), [700.0, 1000.0, 1400.0][nivel - 1], 1.0 + (nivel - 1) * 0.35)
		"blizzard":
			s.por_zona(qual, u, x, z, h.raio, 8.0, PULSO)
		# Grukh
		"stomp":
			for e in _inimigos(s, u, u.x, u.z, h.raio):
				s.ferir(e, v, "m", u)
				_atordoar(s, e, qual, 1.0 + nivel * 0.5)
		"whirl":
			s.aplicar(u, qual, "gira", 5.0, v)
		"fury":
			s.aplicar(u, "fury", "cresce", 25.0, 0.35)
			s.aplicar(u, "fury_dano", "dano", 25.0, 0.6)
			s.aplicar(u, "fury_pressa", "veloz", 25.0, 0.25)
			u.vida_da_furia = 700.0
			u.vida_max += u.vida_da_furia
			u.vida += u.vida_da_furia
			u.efeitos = u.efeitos.filter(func(e: Dictionary) -> bool: return e.tipo not in ["atordoado", "lento"])
		# Zharka
		"embers":
			s.por_zona(qual, u, x, z, h.raio, 5.0, PULSO, nivel)
		"drain":
			s.ferir(t, v, "m", u)
			s.curar(u, v)
		"hound":
			for i in 2 if nivel > 2 else 1:
				_reforcar(_a_frente(s, u, "d_hound", i - 0.4, 1.8, 45.0), 420.0 if nivel == 1 else 700.0, 1.4 if nivel > 1 else 1.0)
		"portal":
			var q := s.caminhos.livre_perto(x, z)
			for e in _inimigos(s, u, x, z, h.raio):
				s.ferir(e, 180.0, "m", u)
				s.aplicar(e, qual, "atordoado", 2.0, 1.0)
			s.invocar("d_lord", u, q[0], q[1], 45.0)
		# Naevys
		"umbral":
			s.atirar(u, t, v, "m", "umbral", {nome = qual, tipo = "lento", tempo = 4.0, valor = 0.4})
		"volley":
			s.por_zona(qual, u, x, z, h.raio, 4.0, PULSO, nivel)
		"eclipse":
			for e in _inimigos(s, u, u.x, u.z, h.raio):
				if not e.f.predio:
					s.ferir(e, 180.0, "m", u)
					s.aplicar(e, qual, "lento", 8.0, 0.5)
			for e in _aliados(s, u, h.raio):
				s.aplicar(e, "eclipse_pressa", "veloz", 8.0, 0.3)
		# Ildrath
		"nova":
			for e in _inimigos(s, u, x, z, h.raio):
				s.ferir(e, v * (0.4 if e.f.predio else 1.0), "m", u)
				s.aplicar(e, qual, "lento", 4.0, 0.3)
		"blink":
			var longe := 8.0 + nivel * 2.0
			var d := s._dist(x, z, u.x, u.z)
			if d > longe:
				x = u.x + (x - u.x) / d * longe
				z = u.z + (z - u.z) / d * longe
			_pular(u, s.caminhos.livre_perto(x, z))
		"starfall":
			s.por_zona(qual, u, x, z, h.raio, 1.6, 1.6)
		# Ludmila
		"vcharge":
			_avancar_ate(s, u, t)
			s.ferir(t, v, "m", u)
			s.aplicar(t, qual, "lento", 3.0, 0.45)
		"vsmoke":
			s.por_zona(qual, u, x, z, h.raio, 5.0, PULSO, nivel)
		"vorder":
			for e in _aliados(s, u, h.raio):
				if not e.f.trabalhador:
					s.aplicar(e, "vorder_dano", "dano", 14.0, 0.35)
					s.aplicar(e, "vorder_pressa", "veloz", 14.0, 0.3)
		# Dmitar
		"vkeg":
			for e in _inimigos(s, u, x, z, h.raio):
				s.ferir(e, v, "s" if e.f.predio else "m", u)
		"vfalc":
			_reforcar(_a_frente(s, u, "v_falc", 0.0, 1.6, 45.0), [340.0, 500.0, 700.0][nivel - 1], 1.0 + (nivel - 1) * 0.35)
		"vbomb":
			s.por_zona(qual, u, x, z, h.raio, 6.0, PULSO)


## Segundos até poder usar de novo. O Passo Estelar volta mais cedo a cada nível.
static func recarga(qual: String, nivel: int) -> float:
	return 10.0 - nivel * 2.0 if qual == "blink" else Habilidade.de(qual).recarga


## O que uma zona faz a cada pulso. "de" é quem a criou, ou nulo se já caiu.
static func pulsar(s: Simulacao, q: Simulacao.Zona, de: Unidade) -> void:
	var v := Habilidade.valor_de(q.habilidade, q.nivel)
	if q.habilidade == "vbomb": # onde cai a bala, só para a tela
		var a := s.sorteio.prox() * TAU
		var r := s.sorteio.prox() * 4.5
		s.explodiu.emit(q, q.x + cos(a) * r, q.z + sin(a) * r)
	elif q.habilidade == "starfall":
		s.explodiu.emit(q, q.x, q.z)
	var time := s.jogadores[q.dono].time
	for e in s.perto(q.x, q.z, q.raio):
		if e.time == time:
			continue
		var predio := e.f.predio
		match q.habilidade:
			"alch":
				s.ferir(e, 5.0 if predio else 10.0, "m", de, true)
			"blizzard":
				s.ferir(e, 15.0 if predio else 30.0, "m", de, true)
				s.aplicar(e, "blizzard", "lento", 1.0, 0.5)
			"embers":
				s.ferir(e, v / 2.0 * (0.5 if predio else 1.0), "m", de, true)
			"volley":
				s.ferir(e, v / 2.0 * (0.4 if predio else 1.0), "m", de, true)
			"starfall":
				s.ferir(e, 210.0 if predio else 420.0, "m", de, true)
				s.aplicar(e, "starfall", "atordoado", 1.5, 1.0)
			"vsmoke":
				s.aplicar(e, "vsmoke", "lento", 1.0, 0.25)
				s.aplicar(e, "vsmoke_dano", "dano", 1.0, -v / 100.0)
			"vbomb":
				s.ferir(e, 25.0 if predio else 35.0, "s" if predio else "m", de, true)


static func _inimigos(s: Simulacao, u: Unidade, x: float, z: float, r: float) -> Array[Unidade]:
	return s.perto(x, z, r).filter(func(e: Unidade) -> bool: return e.time != u.time)


## Tropas do mesmo time em volta, com quem usa.
static func _aliados(s: Simulacao, u: Unidade, r: float) -> Array[Unidade]:
	return s.perto(u.x, u.z, r).filter(func(e: Unidade) -> bool: return e.time == u.time and not e.f.predio)


## Heróis ficam atordoados por menos tempo.
static func _atordoar(s: Simulacao, t: Unidade, nome: String, duracao: float) -> void:
	s.aplicar(t, nome, "atordoado", duracao * (0.6 if t.f.heroi else 1.0), 1.0)


static func _avancar_ate(s: Simulacao, u: Unidade, t: Unidade) -> void:
	var a := atan2(t.x - u.x, t.z - u.z)
	var d := t.f.raio + u.f.raio + 0.1
	_pular(u, s.caminhos.livre_perto(t.x - sin(a) * d, t.z - cos(a) * d))


static func _pular(u: Unidade, p: Array[float]) -> void:
	u.x = p[0]
	u.ax = p[0]
	u.z = p[1]
	u.az = p[1]


static func _a_frente(s: Simulacao, u: Unidade, tipo: String, desvio: float, longe: float, duracao: float) -> Unidade:
	return s.invocar(tipo, u, u.x + sin(u.giro + desvio) * longe, u.z + cos(u.giro + desvio) * longe, duracao)


static func _reforcar(e: Unidade, vida: float, forca: float) -> void:
	e.vida_max = vida
	e.vida = vida
	e.forca = forca
