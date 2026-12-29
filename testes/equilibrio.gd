extends SceneTree
## Vitórias da IA contra a IA entre os quatro povos. Cada semente é jogada duas vezes por par, com
## os lados trocados, porque as bases do mapa não são iguais. Também joga trios, três vezes cada, uma
## com cada povo em primeiro.
## Uso: godot --headless --path . -s testes/equilibrio.gd -- dificuldade [semente inicial] [quantas] [povos]
##      dificuldade: 0 fácil, 1 normal, 2 difícil
##      povos: só esse par ou trio, como "ha" ou "hao"; sem isto, os seis pares

const PARES := ["ha", "ho", "hv", "ao", "av", "ov"]
const LIMITE := 40 * 60.0


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var dificuldade := int(a[0])
	var inicio := int(a[1]) if a.size() > 1 else 1
	var vitorias := {h = 0, a = 0, o = 0, v = 0}
	var empates := 0
	for semente in range(inicio, inicio + (int(a[2]) if a.size() > 2 else 1)):
		for grupo: String in [a[3]] if a.size() > 3 else PARES:
			for i in grupo.length():
				var lados := grupo.substr(i) + grupo.left(i)
				var s := _jogar(semente * 101, lados, dificuldade)
				var quem := lados[s.vencedor] if s.vencedor >= 0 else "-"
				if s.vencedor < 0:
					empates += 1
				else:
					vitorias[quem] += 1
				print("partida %d %s vence %s em %d s; níveis dos heróis %s" % [semente, lados, quem, s.tempo, str(range(s.lados).map(_niveis.bind(s)))])
				s.encerrar()
	print("total %s, %d empates" % [vitorias, empates])
	quit()


func _jogar(semente: int, povos: String, dificuldade: int) -> Partida:
	var s := Partida.new(GeradorMapa.gerar(semente), semente)
	var l: Array[String] = []
	l.assign(povos.split(""))
	s.povoar(l, semente)
	for i in s.lados:
		s.por_ia(i, dificuldade)
	s.em_disputa = true
	while s.vencedor < 0 and s.tempo < LIMITE:
		s.passo()
	return s


func _niveis(dono: int, s: Partida) -> Array:
	var l := s.jogadores[dono].caidos.map(func(h: Heroi) -> int: return h.nivel)
	for u: Unidade in s.unidades.values():
		if u.dono == dono and u.f.heroi:
			l.append((u as Heroi).nivel)
	return l
