extends SceneTree
## Repete em GDScript os cinco minutos de economia que o jogo web simulou
## (testes/economia_web.json): coleta, obras, treino, melhoria e nível, com as ordens nas mesmas
## horas. A busca de caminho desempata diferente, então os totais podem variar um pouco.
## Uso: godot --headless --path . -s testes/comparar_economia.gd

const CAMPOS := ["ouro", "madeira", "suprimento", "limite", "nivel", "lâminas", "tropas", "construções", "mina"]
const FOLGA := [90.0, 30.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 90.0]


func _init() -> void:
	var erros := 0
	for e in JSON.parse_string(FileAccess.get_file_as_string("res://testes/economia_web.json")):
		erros += _comparar(e)
	quit(erros)


func _comparar(e: Dictionary) -> int:
	var d := GeradorMapa.gerar(int(e.semente))
	var s := Partida.new(d, int(e.semente))
	s.por_minas()
	var casa := s.por_base(0, int(e.base))
	var trab: Array[Unidade] = []
	for u: Unidade in s.unidades.values():
		if u.f.trabalhador:
			trab.append(u)
	var mina: Mina = s.minas[int(trab[0].ordem.id)]
	s.sorteio = GeradorMapa.Sorteio.new(int(e.semente))
	s._arrumar_grade()
	var cabe := PackedStringArray()
	for z in range(2, 126, 3):
		for x in range(2, 126, 3):
			cabe.append(str(int(s.pode_construir("b_h_house", 0, x + 0.5, z + 0.5))))
			cabe.append(str(int(s.pode_construir("b_h_barr", 0, x, z))))
	var erros := 0
	if "".join(cabe) != e.cabe:
		print("economia %d: lugares para construir DIFERENTES" % e.semente)
		erros += 1
	casa.reuniao = {x = mina.x, z = mina.z, id = mina.id}
	var pior := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	for i in 6000:
		for o in e.obras:
			if int(o.t) != i:
				continue
			if o.has("tipo"):
				for q in o.quem:
					s.ordenar(trab[int(q)], {t = "construir", tipo = o.tipo, x = o.x, z = o.z})
			elif o.k == "u":
				s.produzir(s.construcoes(0, o.em)[0], "tropa", o.o_que)
			elif o.k == "up":
				s.produzir(s.construcoes(0, o.em)[0], "melhoria", int(o.o_que))
			else:
				s.produzir(casa, "nivel")
		s.passo()
		if i % 200 != 199:
			continue
		var j := s.jogadores[0]
		var prontas := s.construcoes(0).filter(func(b: Construcao) -> bool: return b.pronta()).size()
		var aqui := [j.ouro, j.madeira, j.suprimento, j.limite, j.nivel, j.melhorias[0], s.unidades.size() - s.construcoes(0).size(), prontas, mina.ouro]
		var web: Array = e.fotos[i / 200]
		for k in CAMPOS.size():
			var dif := absf(aqui[k] - web[k])
			pior[k] = maxf(pior[k], dif)
			if dif > FOLGA[k]:
				erros += 1
				print("economia %d, %d s: %s %s, no jogo web %s" % [e.semente, (i + 1) / 20, CAMPOS[k], aqui[k], web[k]])
	print("economia %d: 5 min, maior diferença de %d de ouro e %d de madeira%s" % [e.semente, pior[0], pior[1], "" if not erros else ", %d ERROS" % erros])
	return erros
