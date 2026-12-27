extends SceneTree
## Simula teclado e mouse e confere câmera, minimapa, idiomas e botões.
## Uso: godot --path . -s testes/controles.gd   (precisa de janela, por causa da borda da tela)

var erros := 0


func _init() -> void:
	_rodar.call_deferred()


func _ok(nome: String, certo: bool) -> void:
	print(("ok     " if certo else "FALHOU ") + nome)
	erros += 0 if certo else 1


func _tecla(k: Key, apertada: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = apertada
	Input.parse_input_event(e)


func _botao(b: MouseButton, p: Vector2, apertado: bool) -> void:
	var e := InputEventMouseButton.new()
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
	_ok("começa na base", c.alvo.distance_to(Vector2(j._dados.bases[0][0], j._dados.bases[0][1] + 1.5)) < 0.1)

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
	_ok("espaço volta à base", c.alvo.distance_to(Vector2(j._dados.bases[0][0], j._dados.bases[0][1] + 1.5)) < 0.1)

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

	for i in 4:
		j._trocar_paisagem(i)
		await process_frame
	_ok("quatro paisagens", j.mapa.paisagem == 3 and j.mostruario.get_child_count() == 20)
	var antes: int = j.semente
	j.gerar(antes + 1)
	j.gerar(antes + 2) # segundo clique durante a geração deve ser ignorado
	while not c.ativa:
		await process_frame
	_ok("novo mapa", j._dados.semente == antes + 1 and j.mostruario.get_child_count() == 20)
	print("%d falha(s)" % erros)
	quit(erros)
