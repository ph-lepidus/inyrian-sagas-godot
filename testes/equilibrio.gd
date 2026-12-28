extends SceneTree
## Vitórias da IA contra a IA entre os quatro povos. Cada semente é jogada duas vezes por par, com
## os lados trocados, porque as bases do mapa não são iguais.
## Uso: godot --headless --path . -s testes/equilibrio.gd -- dificuldade [semente inicial] [quantas]
##      dificuldade: 0 fácil, 1 normal, 2 difícil

const POVOS := "haov"
const LIMITE := 40 * 60.0


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var dificuldade := int(a[0])
	var inicio := int(a[1]) if a.size() > 1 else 1
	var vitorias := {h = 0, a = 0, o = 0, v = 0}
	var empates := 0
	for semente in range(inicio, inicio + (int(a[2]) if a.size() > 2 else 1)):
		for i in 4:
			for k in range(i + 1, 4):
				for lados: String in [POVOS[i] + POVOS[k], POVOS[k] + POVOS[i]]:
					var s := _jogar(semente * 101, lados, dificuldade)
					var quem := lados[s.vencedor] if s.vencedor >= 0 else "-"
					if s.vencedor < 0:
						empates += 1
					else:
						vitorias[quem] += 1
					print("partida %d %s vence %s em %d s; níveis dos heróis %s" % [semente, lados, quem, s.tempo, str([_niveis(s, 0), _niveis(s, 1)])])
					s.encerrar()
	print("total %s, %d empates" % [vitorias, empates])
	quit()


func _jogar(semente: int, povos: String, dificuldade: int) -> Partida:
	var s := Partida.new(GeradorMapa.gerar(semente), semente)
	s.por_minas()
	var bases := Partida.sortear_bases(semente)
	for i in 2:
		s.jogadores[i].povo = povos[i]
		s.por_base(i, bases[i])
		s.por_ia(i, dificuldade)
	s.por_acampamentos()
	s.em_disputa = true
	while s.vencedor < 0 and s.tempo < LIMITE:
		s.passo()
	return s


func _niveis(s: Partida, dono: int) -> Array:
	var l := s.jogadores[dono].caidos.map(func(h: Heroi) -> int: return h.nivel)
	for u: Unidade in s.unidades.values():
		if u.dono == dono and u.f.heroi:
			l.append((u as Heroi).nivel)
	return l
