extends SceneTree
## Confere a sala do Skirmish e o que ela monta, sem jogar: cliques nas vagas, os times, as bases de cada mapa e a
## partida guardada. Nenhuma partida anda aqui, nem um passo.
## Uso: godot --path . -s testes/sala.gd

const COMBINACOES := [["", "?", false], ["", "av", true], ["a", "o", false], ["", "hhh", false], ["ov", "ha", false], ["????", "?", false], ["a", "hova", false], ["", "oooo", true], ["avh", "oovh", false], ["oooo", "oooo", false], ["vaho", "????", true]]

var erros := 0


func _init() -> void:
	_rodar.call_deferred()


func _ok(o_que: String, certo: bool) -> void:
	print("%s  %s" % ["ok    " if certo else "FALHOU", o_que])
	if not certo:
		erros += 1


func _clicar(c: Control) -> void:
	for apertado in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = c.get_global_rect().get_center()
		e.global_position = e.position
		e.pressed = apertado
		root.push_input(e)
	await process_frame


func _escolher(lista: OptionButton, i: int) -> void:
	lista.select(i)
	lista.item_selected.emit(i)
	await process_frame


func _rodar() -> void:
	RenderingServer.render_loop_enabled = false # aqui só interessa a lógica
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1600, 900)
	Preferencias.arquivo = "user://testes.cfg"
	Gravacao.arquivo = "user://testes.sav"
	Gravacao.apagar()
	_escolhas_antigas()
	if FileAccess.file_exists(Preferencias.arquivo):
		DirAccess.remove_absolute(Preferencias.arquivo)
	Preferencias.escolher("", "?", 1)
	var j: Node = load("res://principal.tscn").instantiate()
	root.add_child(j)
	await _tela(j)
	j.queue_free()
	await process_frame
	_cores()
	for c: Array in COMBINACOES:
		_partida(c[0], c[1], c[2])
	_partida_antiga()
	print("%d falha(s)" % erros)
	quit(erros)


## Quem já jogava tinha um rival, ou dois que lutavam entre si, e uma dificuldade só.
func _escolhas_antigas() -> void:
	for q in [["", 2, ["?2"], false], ["a", 0, ["a0"], false], ["av", 1, ["a1", "v1"], true]]:
		var c := ConfigFile.new()
		c.set_value("jogo", "rival", q[0])
		c.set_value("jogo", "dificuldade", q[1])
		c.save(Preferencias.arquivo)
		Preferencias.carregar()
		var esperado: Array = ["", "", "", ""] + q[2] + ["", "", ""].slice(0, 4 - q[2].size())
		_ok("escolhas de antes, contra \"%s\"" % q[0], Preferencias.ler("vagas") == esperado and Preferencias.ler("cada_um_por_si") == q[3])


func _tela(j: Node) -> void:
	await create_timer(Menu.NA_TELA + 0.2).timeout
	var m: Menu = j.menu
	var s := m.sala
	await _clicar(m.get_node("%Skirmish"))
	await create_timer(Sala.NA_TELA + 0.2).timeout
	_ok("a sala abre no lugar da coluna", s.is_visible_in_tree() and not m.get_node("%Coluna").is_visible_in_tree())
	var area: Rect2 = s.get_node("%Pendurada/Quadro").get_global_rect()
	_ok("o painel cabe na tela", s.get_global_rect().encloses(area) and area.encloses(s.get_node("%Comecar").get_global_rect()) and area.encloses(s._vagas[4].get_global_rect()))
	await _clicar(s._vagas[5].get_node("%Tirar"))
	_ok("sem inimigos não começa", s.get_node("%Comecar").disabled and s.get_node("%FaltaInimigo").visible and Preferencias.lados().size() == 1)
	for i in range(1, 9):
		await _clicar(s._vagas[i].get_node("%Vazia"))
	var l := Preferencias.lados()
	_ok("as oito vagas se enchem com cliques: 5 contra 4", l.size() == 9 and l.map(func(q: Dictionary) -> int: return q.time) == [0, 0, 0, 0, 0, 1, 1, 1, 1] and not s.get_node("%Comecar").disabled)
	_ok("o placar diz 5 e 4", s.get_node("%Conta").text == j.tr("CONTA_DOS_TIMES").format({a = 5, b = 4}))
	await _escolher(s._vagas[2].get_node("%Povo"), 3)
	await _escolher(s._vagas[7].get_node("%Dificuldade"), 2)
	_ok("cada IA com o seu povo e a sua dificuldade", Preferencias.ler("vagas") == ["?1", "o1", "?1", "?1", "?1", "?1", "?2", "?1"])
	await _escolher(s._vagas[0].get_node("%Povo"), 2)
	_ok("o povo do jogador muda, com os heróis da cena", Preferencias.ler("povo") == "o" and m.get_node("%Palco").povo == "o")
	await _musica(j)
	await _clicar(s.get_node("%CadaUmPorSi"))
	_ok("inimigos que lutam entre si ficam em times diferentes", Preferencias.lados().map(func(q: Dictionary) -> int: return q.time) == [0, 0, 0, 0, 0, 1, 2, 3, 4])
	await _clicar(s._vagas[3].get_node("%Tirar"))
	_ok("dá para tirar uma IA do meio", Preferencias.ler("vagas")[2] == "" and Preferencias.lados().size() == 8 and s._vagas[3].get_node("%Vazia").visible)
	await _mapa_pronto(s)
	_ok("o mapa tem uma base para cada lado", s._mapa.lados == 8 and s._mapa.bases.size() == 8 and s.get_node("%Mapa").texture != null)
	var antes := s.semente
	await _clicar(s.get_node("%OutroMapa"))
	_ok("outro mapa", s.semente != antes and s.get_node("%Fazendo").visible)
	await _mapa_pronto(s)
	_ok("fica pronto e é o da semente pedida", s._mapa.semente == s.semente)
	var c := ConfigFile.new()
	c.load(Preferencias.arquivo)
	_ok("as escolhas ficam guardadas", c.get_value("jogo", "vagas") == Preferencias.ler("vagas") and c.get_value("jogo", "cada_um_por_si") == true and c.get_value("jogo", "povo") == "o")
	for i in 3:
		Preferencias.mudar("idioma", str(Preferencias.IDIOMAS.keys()[i]))
		await process_frame
		var largos := s.find_children("*", "Control", true, false).filter(func(q: Control) -> bool: return q.is_visible_in_tree() and q.name not in ["Escuro", "Corrente1", "Corrente2", "Moldura", "Pendurada"] and q.get_combined_minimum_size().x > q.size.x + 0.5)
		_ok("textos cabem em %s" % Preferencias.IDIOMAS.values()[i], largos.is_empty() and area.encloses(s.get_node("%Teste").get_global_rect()))
	Preferencias.mudar("idioma", "en")
	await _clicar(s.get_node("%Voltar"))
	_ok("voltar mostra a coluna", not s.visible and m.get_node("%Coluna").is_visible_in_tree())
	await create_timer(Menu.NA_TELA + 0.2).timeout
	await _clicar(m.get_node("%Skirmish"))
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	root.push_input(e)
	await process_frame
	_ok("Esc também", not s.visible)


## A do menu segue tocando quando o povo muda, recomeça sem parar e dá lugar à da partida.
func _musica(j: Node) -> void:
	var sons: Sons = j.sons
	var toca := sons._musica
	await _musica_da_partida(sons)
	if not ResourceLoader.exists(Sons.DO_MENU):
		_ok("sem o arquivo da música do menu, toca a do povo", sons._povo == "o" and toca.playing)
		return
	_ok("a música do menu toca, e não muda com o povo", sons._povo == "menu" and toca.playing and toca.stream.resource_path == Sons.DO_MENU)
	toca.seek(toca.stream.get_length() - 0.3)
	await create_timer(1.0).timeout
	_ok("ela recomeça sozinha", toca.playing and toca.get_playback_position() < 5.0)
	sons.musica("o")
	await create_timer(0.8).timeout
	_ok("a de um povo entra no lugar dela", toca.stream is AudioStreamSynchronized and toca.playing)
	sons.musica_do_menu()
	await create_timer(0.8).timeout
	_ok("e ela volta com o menu", toca.stream.resource_path == Sons.DO_MENU and toca.playing)


## Pula para o fim de cada música, sem partida nenhuma: a seguinte entra sozinha.
func _musica_da_partida(sons: Sons) -> void:
	var toca := sons._musica
	sons.musica_da_partida("h")
	await create_timer(0.8).timeout
	var n := Sons._das_partidas().size()
	if n == 0:
		_ok("sem as músicas das partidas, toca a do povo", sons._povo == "h" and toca.stream is AudioStreamSynchronized and toca.playing)
	else:
		var tocadas := []
		for i in n * 3:
			tocadas.append(toca.stream.resource_path)
			toca.seek(toca.stream.get_length() - 0.2)
			await create_timer(0.6).timeout
		var voltas := range(3).all(func(v: int) -> bool: return Sons.DAS_PARTIDAS.filter(func(a: String) -> bool: return a in tocadas.slice(v * n, v * n + n)).size() == n)
		_ok("nas partidas, cada volta toca todas as músicas", voltas and toca.playing)
		_ok("nunca a mesma duas vezes seguidas", n == 1 or range(1, tocadas.size()).all(func(i: int) -> bool: return tocadas[i] != tocadas[i - 1]))
	sons.musica_do_menu()
	await create_timer(0.8).timeout


func _mapa_pronto(s: Sala) -> void:
	while s.get_node("%Fazendo").visible:
		await process_frame


## Quaisquer povos, em qualquer quantidade: nunca falta cor nem se repete.
func _cores() -> void:
	var certo := true
	for n in 2000:
		var povos := range(randi_range(2, 9)).map(func(i: int) -> String: return ["h", "a", "o", "v", "?"][randi() % (4 if i == 0 else 5)])
		var l := Tropas.cores_dos_povos(povos)
		for i in l.size():
			for k in i:
				if l[i].distance_to(l[k]) < 0.25:
					certo = false
					print("       cores parecidas em %s: %s e %s" % [povos, l[k], l[i]])
	_ok("cores diferentes em 2000 salas sorteadas", certo)


## Monta a partida de uma sala, parada, e confere o que ela diz.
func _partida(aliados: String, inimigos: String, por_si: bool) -> void:
	Preferencias.escolher(aliados, inimigos, 1)
	Preferencias.mudar("cada_um_por_si", por_si)
	var lados := Preferencias.lados()
	var povos := Preferencias.sortear(lados)
	var semente := randi_range(1, 100000)
	var s: Partida = load("res://scripts/principal.gd")._preparar_partida(semente, lados, povos, {})
	for i in range(1, s.lados):
		s.por_ia(i, lados[i].dificuldade)
	s.em_disputa = true
	var nome := "%s+%d x %s%s, mapa %d" % [povos[0], aliados.length(), inimigos, " por si" if por_si else "", semente]
	var casas := range(s.lados).map(func(i: int) -> Vector2: return s.jogadores[i].casa)
	_ok(nome + ": um lado por vaga, cada um com a sua base", s.lados == 1 + aliados.length() + inimigos.length() and casas.all(func(c: Vector2) -> bool: return casas.count(c) == 1 and casas.all(func(o: Vector2) -> bool: return o == c or o.distance_to(c) > 25.0)))
	_ok("  cada base tem mina, árvore e lugar para construir", range(s.lados).all(func(i: int) -> bool:
		var c: Vector2 = casas[i]
		var mina := s.mina_perto(c.x, c.y)
		var livres := 0
		for x in range(-12, 13, 2):
			for z in range(-12, 13, 2):
				livres += 1 if s.pode_construir("b_%s_forge" % s.jogadores[i].povo, i, c.x + x, c.y + z) else 0
		return Vector2(mina.x, mina.z).distance_to(c) < 11.0 and s.caminhos.arvore_perto(c.x, c.y, 18) >= 0 and livres >= 8))
	var fortalezas := range(s.lados).map(func(i: int) -> Unidade: return s.construcoes(i, "hall")[0])
	var certo := true
	for a: Unidade in fortalezas:
		for b: Unidade in fortalezas:
			certo = certo and s._inimigo(a, b) == (lados[a.dono].time != lados[b.dono].time)
		var alvo := s.jogadores[a.dono].ia._alvo_perto(casas[a.dono]) if s.jogadores[a.dono].ia else null
		certo = certo and (not alvo or lados[alvo.dono].time != lados[a.dono].time)
	_ok("  só se ataca quem é de outro time, e a IA também", certo)
	var fera: Unidade = s.unidades.values().filter(func(u: Unidade) -> bool: return u.dono == Simulacao.NEUTRO)[0]
	_ok("  as criaturas não são de nenhum time", fortalezas.all(func(f: Unidade) -> bool: return s._inimigo(f, fera)))
	var nevoa := Nevoa.new(0)
	nevoa.recomecar(true)
	nevoa.acompanhar(s, 0.0)
	_ok("  o jogador vê as bases dos aliados, e só elas", fortalezas.all(func(f: Unidade) -> bool: return nevoa.ve(f) == (lados[f.dono].time == 0)))
	var d := Gravacao.guardar(s, semente)
	var bytes := var_to_bytes(d)
	var r := Gravacao.refazer(bytes_to_var(bytes))
	_ok("  guardada e lida, é a mesma", var_to_bytes(Gravacao.guardar(r, semente)) == bytes)
	var fins: Array[int] = []
	r.terminou.connect(func(v: int) -> void: fins.append(v))
	for i in range(r.lados - 1, 0, -1): # caem os inimigos, do último ao primeiro, e a partida só acaba com eles
		if lados[i].time:
			_ok("  ainda em disputa", fins.is_empty()) if i == r.lados - 1 else null
			_derrubar(r, i)
	_ok("  sem inimigos, o time do jogador vence", fins == [0])
	r.encerrar()
	r = Gravacao.refazer(bytes_to_var(bytes))
	r.terminou.connect(func(v: int) -> void: fins.append(v))
	_derrubar(r, 0)
	_ok("  se o jogador cai, é derrota", fins.size() == 2 and fins[1] != 0 and not r.em_disputa)
	r.encerrar()
	s.encerrar()


func _derrubar(s: Partida, i: int) -> void:
	for b in s.construcoes(i):
		s.matar(b)
	s._conferir_fim()


## Uma partida guardada pela versão 0.16, com quatro jogadores ao todo e as criaturas no lugar 3.
func _partida_antiga() -> void:
	var s := Cenario.preparar(GeradorMapa.gerar(42), ["h", "a", "v"] as Array[String])
	s.por_ia(1, 1)
	s.por_ia(2, 1)
	var novo := Gravacao.guardar(s, 42)
	var d: Dictionary = bytes_to_var(var_to_bytes(novo))
	d.jogadores = d.jogadores.slice(0, 3) + [d.jogadores[-1]]
	d.ias = d.ias.slice(0, 3) + [d.ias[-1]]
	for q: Dictionary in d.jogadores:
		q.erase("time")
		q.erase("cor")
	for q: Dictionary in d.unidades:
		q.erase("time")
		q.dono = 3 if q.dono == Simulacao.NEUTRO else q.dono
	var r := Gravacao.refazer(d)
	_ok("partida guardada na versão anterior abre igual, cada um por si", var_to_bytes(Gravacao.guardar(r, 42)) == var_to_bytes(novo))
	r.encerrar()
	s.encerrar()
