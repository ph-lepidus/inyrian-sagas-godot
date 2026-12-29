extends SceneTree
## Repete partidas inteiras de IA contra IA que o jogo web jogou (testes/partidas_web.json) e diz
## até quando as duas contas andam juntas, quem vence e quando cada onda sai. A busca de caminho
## desempata diferente, então uma hora as partidas se separam; as decisões têm de continuar parecidas.
## O Normal daqui é mais forte que o do jogo web desde a etapa 13; aqui ele joga com os números de lá.
## Os heróis da IA daqui também pegam e usam mais itens, o que separa as partidas depois da primeira caçada.
## Uso: godot --headless --path . -s testes/comparar_partidas.gd [-- posição na lista, a partir de 0]

const CAMPOS := ["ouro", "madeira", "suprimento", "limite", "nível", "melhorias", "níveis dos heróis", "itens", "tropas", "construções"]


func _init() -> void:
	var l: Array = JSON.parse_string(FileAccess.get_file_as_string("res://testes/partidas_web.json"))
	var quais := OS.get_cmdline_user_args()
	IA.NIVEIS[1].renda = 0.7
	IA.NIVEIS[1].teto = [350.0, 65.0]
	for povo in IA.JEITOS:
		IA.JEITOS[povo].teto[1] = IA.JEITOS[povo].teto[0]
	for i in l.size():
		if quais.is_empty() or str(i) in quais:
			_comparar(l[i])
	quit()


func _comparar(e: Dictionary) -> void:
	var semente := int(e.semente)
	var s := Partida.new(GeradorMapa.gerar(semente), semente)
	var povos: Array[String] = []
	povos.assign(e.povos.split(""))
	s.povoar(povos, semente)
	for i in s.lados:
		s.por_ia(i, int(e.niveis[i]))
		if e.niveis[i] == 1.0:
			s.jogadores[i].renda = IA.NIVEIS[1].renda * IA.JEITOS[povos[i]].renda
	s.em_disputa = true
	s.sorteio = GeradorMapa.Sorteio.new(semente)
	s._arrumar_grade()
	var juntas := -1.0
	var ondas := range(s.lados).map(func(_i: int) -> Array: return [])
	var pior := 0.0
	var inicio := Time.get_ticks_msec()
	while s.passo_n < 40 * 1200 and s.vencedor < 0 and s.jogadores[0].vivo: # no jogo web, tudo para quando o primeiro cai
		var t0 := Time.get_ticks_usec()
		s.passo()
		pior = maxf(pior, (Time.get_ticks_usec() - t0) / 1000.0)
		for i in s.lados:
			if s.jogadores[i].ia.onda > ondas[i].size():
				ondas[i].append(roundi(s.tempo))
		if juntas < 0.0 and s.passo_n % 200 == 0 and s.passo_n / 200 <= e.fotos.size():
			for i in s.lados:
				var j := s.jogadores[i]
				var meus := s.unidades.values().filter(func(u: Unidade) -> bool: return u.dono == i)
				var predios := s.construcoes(i).size()
				var aqui := [j.ouro, j.madeira, j.suprimento, j.limite, j.nivel, j.melhorias[0] + j.melhorias[1] + j.melhorias[2],
					meus.reduce(func(n: int, u: Unidade) -> int: return n + ((u as Heroi).nivel if u.f.heroi else 0), 0),
					meus.reduce(func(n: int, u: Unidade) -> int: return n + ((u as Heroi).itens.size() if u.f.heroi else 0), 0), meus.size() - predios, predios]
				var web: Array = e.fotos[s.passo_n / 200 - 1][i]
				for k in CAMPOS.size():
					if absf(aqui[k] - web[k]) > (0.01 if k > 1 else 25.0) and juntas < 0.0:
						juntas = s.tempo
						print("  %d: lado %d, %s %s, no jogo web %s" % [semente, i, CAMPOS[k], aqui[k], web[k]])
	print("partida %d (%s, %s): juntas até %s. Vence %d em %d s; no jogo web, %d em %d s" % [semente, e.povos, str(e.niveis).replace(".0", ""), "o fim" if juntas < 0.0 else "%d s" % juntas, s.vencedor, s.tempo, e.vencedor, e.segundos])
	print("  acampamentos limpos: %d; no jogo web, %d" % [s.acampamentos.filter(func(a: Simulacao.Acampamento) -> bool: return a.restam <= 0).size(), e.limpos])
	print("  ondas em %s; no jogo web, %s. Passo: %.2f ms em média, %.1f no pior" % [ondas, str(e.ondas).replace(".0", ""), float(Time.get_ticks_msec() - inicio) / s.passo_n, pior])
	s.encerrar()
