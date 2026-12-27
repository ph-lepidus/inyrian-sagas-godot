extends SceneTree
## Simula teclado e mouse e confere câmera, minimapa, seleção, ordens, grupos, painel e idiomas.
## Uso: godot --path . -s testes/controles.gd   (precisa de janela, por causa da borda da tela)

var erros := 0


func _init() -> void:
	_rodar.call_deferred()


func _ok(nome: String, certo: bool) -> void:
	print(("ok     " if certo else "FALHOU ") + nome)
	erros += 0 if certo else 1


func _tecla(k: Key, apertada: bool, mod := "") -> void:
	var e := InputEventKey.new()
	e.shift_pressed = mod == "shift"
	e.alt_pressed = mod == "alt"
	e.keycode = k
	e.physical_keycode = k
	e.pressed = apertada
	Input.parse_input_event(e)


func _botao(b: MouseButton, p: Vector2, apertado: bool, shift := false, duplo := false) -> void:
	var e := InputEventMouseButton.new()
	e.shift_pressed = shift
	e.double_click = duplo
	e.button_index = b
	e.position = p
	e.global_position = p
	e.pressed = apertado
	Input.parse_input_event(e)


func _mover(p: Vector2, rel := Vector2.ZERO) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	e.relative = rel
	Input.parse_input_event(e)


func _clicar(b: MouseButton, p: Vector2, shift := false, duplo := false) -> void:
	_botao(b, p, true, shift, duplo)
	_botao(b, p, false, shift, duplo)
	await process_frame


func _toque(k: Key, mod := "") -> void:
	_tecla(k, true, mod)
	_tecla(k, false, mod)
	await process_frame


func _espera(s: float) -> void:
	await create_timer(s).timeout


func _rodar() -> void:
	RenderingServer.render_loop_enabled = false # aqui só interessa a lógica
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1600, 900)
	var j: Node = load("res://principal.tscn").instantiate()
	root.add_child(j)
	while not j.camera.ativa:
		await process_frame
	var c: CameraRTS = j.camera
	var meio := root.get_visible_rect().size / 2.0
	root.warp_mouse(meio)
	_mover(meio)
	await _espera(0.5)
	_ok("começa no exército, perto da base", c.alvo == j.cenario.reuniao and c.alvo.distance_to(j.cenario.base) < 22.0)

	for t in [[KEY_RIGHT, Vector2.RIGHT], [KEY_LEFT, Vector2.LEFT], [KEY_UP, Vector2.UP], [KEY_DOWN, Vector2.DOWN]]:
		c.pular(Vector2(64, 64))
		_tecla(t[0], true)
		await _espera(0.25)
		_tecla(t[0], false)
		_ok("seta %s" % OS.get_keycode_string(t[0]), (c.alvo - Vector2(64, 64)).normalized().dot(t[1]) > 0.99)

	var d := c.alvo_dist
	_botao(MOUSE_BUTTON_WHEEL_UP, meio, true)
	await process_frame
	_ok("roda aproxima", c.alvo_dist < d)
	for i in 60:
		_botao(MOUSE_BUTTON_WHEEL_DOWN, meio, true)
	await process_frame
	_ok("distância tem limite", is_equal_approx(c.alvo_dist, CameraRTS.DIST_MAX))

	c.pular(Vector2(64, 64))
	_botao(MOUSE_BUTTON_MIDDLE, meio, true)
	_mover(meio + Vector2(80, 0), Vector2(80, 0))
	await process_frame
	_botao(MOUSE_BUTTON_MIDDLE, meio, false)
	await process_frame
	_ok("arrastar puxa o mapa", c.alvo.x < 63.0)

	c.pular(Vector2(64, 64))
	root.warp_mouse(Vector2(meio.x * 2 - 2, meio.y)) # a borda lê o ponteiro de verdade
	await _espera(0.4)
	root.warp_mouse(meio)
	_ok("borda da tela move", not root.has_focus() or c.alvo.x > 65.0)
	if not root.has_focus():
		print("       (sem foco na janela: borda não testada)")

	var mm: Control = j.minimapa
	_botao(MOUSE_BUTTON_LEFT, mm.global_position + mm.size * 0.25, true)
	_botao(MOUSE_BUTTON_LEFT, mm.global_position + mm.size * 0.25, false)
	await process_frame
	_ok("minimapa leva a câmera", c.alvo.distance_to(Vector2(32, 32)) < 1.0)

	_tecla(KEY_SPACE, true)
	_tecla(KEY_SPACE, false)
	await process_frame
	_ok("espaço volta à base", c.alvo.distance_to(Vector2(j._dados.bases[0][0], j._dados.bases[0][1] + 3.0)) < 0.1)

	await _tropas(j)

	var chaves := FileAccess.open("res://textos/textos.csv", FileAccess.READ)
	chaves.get_csv_line()
	var faltam := 0
	while not chaves.eof_reached():
		var l := chaves.get_csv_line()
		if l.size() == 4 and (l[1].is_empty() or l[2].is_empty() or l[3].is_empty()):
			faltam += 1
	_ok("todo texto nos três idiomas", faltam == 0)
	for i in 3:
		j._trocar_idioma(i)
		_ok("idioma %s" % j.IDIOMAS[i], j.get_node("%Novo").tr("NOVO_MAPA") == ["New map", "Novo mapa", "Nuevo mapa"][i])
	j._trocar_idioma(0)

	var sim: Simulacao = j.tropas.sim
	for i in 4:
		j._trocar_paisagem(i)
		await process_frame
	_ok("a luta continua ao trocar a paisagem", j.tropas.sim == sim)
	_ok("quatro paisagens", j.mapa.paisagem == 3 and j.cenario.get_child_count() == 9)
	var antes: int = j.semente
	j.gerar(antes + 1)
	j.gerar(antes + 2) # segundo clique durante a geração deve ser ignorado
	while not c.ativa:
		await process_frame
	_ok("novo mapa", j._dados.semente == antes + 1 and j.cenario.get_child_count() == 9)
	print("%d falha(s)" % erros)
	quit(erros)


## Onde a tropa aparece na tela.
func _na_tela(j: Node, u: Unidade) -> Vector2:
	return j.camera.unproject_position(j.tropas.figuras[u.id].no.position + Vector3(0, 0.9, 0))


func _tropas(j: Node) -> void:
	var c: Comando = j.comando
	var t: Tropas = j.tropas
	var sim := t.sim
	j.camera.pular(j.cenario.reuniao)
	await _espera(1.0)
	var meus := sim.unidades.values().filter(func(u: Unidade) -> bool: return u.dono == Tropas.JOGADOR)
	var rivais := sim.unidades.values().filter(func(u: Unidade) -> bool: return u.dono == Tropas.RIVAL)
	_ok("exércitos no mapa", meus.size() == 25 and rivais.size() == 12)
	var soltas := meus.filter(func(u: Unidade) -> bool: return sim.caminhos.bloqueado(u.x, u.z))
	_ok("nenhuma tropa nasce dentro de obstáculo", soltas.is_empty())

	var arqueira: Unidade = meus.filter(func(u: Unidade) -> bool: return u.tipo == "h_archer")[0]
	await _clicar(MOUSE_BUTTON_LEFT, _na_tela(j, arqueira))
	var uma := c.selecionadas()
	_ok("clique seleciona uma", uma.size() == 1)
	_ok("painel mostra a tropa", j.get_node("%Caixa").visible and j.get_node("%Nome").text == uma[0].tipo)
	await _clicar(MOUSE_BUTTON_LEFT, _na_tela(j, uma[0]), false, true)
	_ok("dois cliques pegam o tipo todo", c.selecionadas().size() == meus.filter(func(u: Unidade) -> bool: return u.tipo == uma[0].tipo).size())
	_botao(MOUSE_BUTTON_LEFT, Vector2(300, 60), true)
	await process_frame
	_mover(Vector2(1580, 640))
	await process_frame
	_botao(MOUSE_BUTTON_LEFT, Vector2(1580, 640), false)
	await process_frame
	_ok("retângulo pega só soldados", c.selecionadas().size() > 15 and c.selecionadas().all(func(u: Unidade) -> bool: return not u.f.trabalhador))
	await _toque(KEY_QUOTELEFT)
	_ok("tecla do exército inteiro", c.selecionadas().size() == 23)

	await _toque(KEY_2, "alt")
	await _toque(KEY_ESCAPE)
	_ok("Esc tira a seleção", c.selecionadas().is_empty() and not j.get_node("%Caixa").visible)
	await _toque(KEY_2)
	_ok("grupo guardado e chamado", c.selecionadas().size() == 23)
	_ok("botão do grupo na tela", j.get_node("%Grupos").get_child_count() == 1)
	c.selecionar([arqueira.id])
	await _toque(KEY_5)
	_ok("grupo vazio guarda a seleção", c.do_grupo(5) == [arqueira.id])

	var antes := Vector2(arqueira.x, arqueira.z)
	# Um ponto do chão a uns 4 de distância, à vista, sem tropa nem painel por cima.
	var destino := Vector2.ZERO
	for i in 24:
		var livre := sim.caminhos.livre_perto(antes.x + cos(i * 0.6) * (3.5 + i * 0.1), antes.y + sin(i * 0.6) * (3.5 + i * 0.1))
		var solo := t.no_solo(livre[0], livre[1])
		destino = j.camera.unproject_position(solo)
		if not t.apontar(destino) and j.camera.no_relevo(destino).distance_to(Vector2(solo.x, solo.z)) < 1.0 and Rect2(300, 40, 1250, 580).has_point(destino):
			break
	await _clicar(MOUSE_BUTTON_RIGHT, destino)
	_ok("botão direito manda andar", arqueira.ordem.get("t") == "mover")
	await _clicar(MOUSE_BUTTON_RIGHT, _na_tela(j, arqueira), true)
	_ok("Shift enfileira", arqueira.fila.size() == 1)
	await _espera(1.5)
	_ok("a tropa andou", antes.distance_to(Vector2(arqueira.x, arqueira.z)) > 1.5)
	await _toque(KEY_S)
	_ok("S para", arqueira.ordem.is_empty() and arqueira.fila.is_empty())
	await _toque(KEY_D)
	_ok("D mantém a posição", arqueira.ordem.get("t") == "manter")
	await _toque(KEY_F)
	await _clicar(MOUSE_BUTTON_LEFT, destino)
	_ok("F e clique patrulham", arqueira.ordem.get("t") == "patrulhar" and c.modo == "")
	await _toque(KEY_A)
	_ok("A espera o clique", c.modo == "avancar")
	await _clicar(MOUSE_BUTTON_RIGHT, destino)
	_ok("botão direito cancela", c.modo == "" and arqueira.ordem.get("t") == "patrulhar")
	var bt: Button = j.get_node("%Ordens").get_child(1)
	await _clicar(MOUSE_BUTTON_LEFT, bt.global_position + bt.size / 2.0)
	_ok("botão Parar do painel", arqueira.ordem.is_empty() and c.selecionadas().size() == 1)

	var mm: Control = j.minimapa
	await _clicar(MOUSE_BUTTON_RIGHT, mm.global_position + mm.size * 0.5)
	_ok("ordem pelo minimapa", arqueira.ordem.get("t") == "mover")

	var rival: Unidade = rivais[0]
	j.camera.pular(Vector2(rival.x, rival.z))
	await _espera(0.3)
	await _clicar(MOUSE_BUTTON_RIGHT, _na_tela(j, rival))
	_ok("botão direito no inimigo ataca", arqueira.ordem.get("t") == "atacar" and sim.pegar(arqueira.ordem.id).dono == Tropas.RIVAL)
	await _clicar(MOUSE_BUTTON_LEFT, _na_tela(j, rival))
	_ok("rival mostra números, sem ordens", c.selecionadas().size() == 1 and not j.get_node("%Ordens").visible)

	# O ataque inimigo precisa chegar à base e a luta precisa ter mortos dos dois lados.
	j.get_node("%Reforcos").pressed.emit()
	_ok("reforços", t.contar(Tropas.JOGADOR) == 33)
	j.get_node("%Ataque").pressed.emit()
	_ok("ataque inimigo", t.contar(Tropas.RIVAL) == 21)
	var pior := 0.0
	var total := 0.0
	for i in 20 * 90:
		var t0 := Time.get_ticks_usec()
		sim.passo()
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		pior = maxf(pior, ms)
		total += ms
	await process_frame
	print("       %d contra %d depois de 90 s; passo: %.2f ms em média, %.2f no pior" % [t.contar(Tropas.JOGADOR), t.contar(Tropas.RIVAL), total / 1800.0, pior])
	_ok("o ataque chegou e houve luta", t.contar(Tropas.RIVAL) < 21)
	c.todo_o_exercito()
	j.get_node("%Ataque").pressed.emit()
	sim.ordenar_grupo(c.minhas(), "avancar", j.cenario.acampamento.x, j.cenario.acampamento.y)
	total = 0.0
	pior = 0.0
	for i in 20 * 90:
		var t0 := Time.get_ticks_usec()
		sim.passo()
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		pior = maxf(pior, ms)
		total += ms
	await process_frame
	print("       %d contra %d depois do contra-ataque; passo: %.2f ms em média, %.2f no pior" % [t.contar(Tropas.JOGADOR), t.contar(Tropas.RIVAL), total / 1800.0, pior])
	var no_campo := c.minhas().filter(func(u: Unidade) -> bool: return Vector2(u.x, u.z).distance_to(j.cenario.acampamento) < 8.0)
	_ok("o exército vence e alcança o acampamento", t.contar(Tropas.RIVAL) == 0 and no_campo.size() == c.minhas().size())
	_ok("mortos saem da seleção", c.selecionadas().size() == t.selecao.size())
