extends SceneTree
## Simula teclado e mouse e confere menu, pausa, câmera, minimapa, seleção, ordens, grupos,
## economia, construções, altar e heróis, cartão de ordens, idiomas, vitória e derrota.
## Uso: godot --path . -s testes/controles.gd [-- povos [partes [mapa]]]   ("povos" são duas letras, a do jogador e a do rival, ou três, com dois inimigos;
## "partes" escolhe entre pausa, teclas, sons, nevoa, gravacao, economia, herois, criaturas, tropas e textos: tropas e herois dependem de economia, e criaturas, de herois; precisa de janela, por causa da borda da tela)

const Lugares := preload("lugares.gd")

var erros := 0
var povo := "h"
var rival := "h"
var inimigos := "h" ## Um ou dois povos.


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


## Construção do povo do jogador com um papel.
func _b(papel: String) -> String:
	return "b_%s_%s" % [povo, papel]


func _so(l: Array, u: Unidade) -> bool:
	return l.size() == 1 and l[0] == u


func _espera(s: float) -> void:
	await create_timer(s).timeout


func _rodar() -> void:
	RenderingServer.render_loop_enabled = false # aqui só interessa a lógica
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1600, 900)
	Preferencias.arquivo = "user://testes.cfg"
	if FileAccess.file_exists(Preferencias.arquivo):
		DirAccess.remove_absolute(Preferencias.arquivo)
	Gravacao.arquivo = "user://testes.sav"
	for i in Gravacao.LUGARES + 1:
		Gravacao.apagar(i)
	var a := OS.get_cmdline_user_args()
	if a:
		povo = a[0][0]
		rival = a[0][1]
		inimigos = a[0].substr(1)
	var j: Node = load("res://principal.tscn").instantiate()
	root.add_child(j)
	await _menu(j)
	var c: CameraRTS = j.camera
	var meio := root.get_visible_rect().size / 2.0
	root.warp_mouse(meio)
	_mover(meio)
	await _espera(0.5)
	_ok("começa na base", c.alvo.distance_to(j.cenario.base) < 4.0)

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
	_ok("espaço volta à base", c.alvo.distance_to(j.cenario.base + Vector2(0, 3)) < 0.1)

	for parte: Callable in [_pausa, _teclas, _sons, _nevoa, _gravacao, _economia, _herois, _criaturas, _tropas, _textos]:
		if a.size() < 2 or parte.get_method().trim_prefix("_") in a[1].split(","):
			if parte in [_criaturas, _tropas]: # mexem com quem está longe
				await _sem_nevoa(j)
			await parte.call(j)

	var chaves := FileAccess.open("res://textos/textos.csv", FileAccess.READ)
	chaves.get_csv_line()
	var faltam := 0
	while not chaves.eof_reached():
		var l := chaves.get_csv_line()
		if l.size() == 4 and (l[1].is_empty() or l[2].is_empty() or l[3].is_empty()):
			faltam += 1
	_ok("todo texto nos três idiomas", faltam == 0)
	for i in 3:
		_idioma(i)
		_ok("idioma %s" % Preferencias.ler("idioma"), j.tr("COMECAR") == ["Start battle", "Começar batalha", "Comenzar batalla"][i])
	_idioma(0)
	_torre()
	await _derrota(j)
	print("%d falha(s)" % erros)
	quit(erros)


func _idioma(i: int) -> void:
	Preferencias.mudar("idioma", str(Preferencias.IDIOMAS.keys()[i]))


func _pronto(j: Node) -> void:
	while j.carregando.visible:
		await process_frame
	await process_frame


## Aperta um botão da janela aberta pelo nome do texto.
func _na_janela(j: Node, texto: String) -> void:
	await process_frame # a janela se arruma no quadro seguinte
	for b: Button in j.get_node("%Janela").get_node("%Botoes").get_children():
		if b.text == texto:
			await _clicar(MOUSE_BUTTON_LEFT, _centro(b))
			return
	_ok("a janela tem o botão %s" % texto, false)


func _menu(j: Node) -> void:
	await _pronto(j)
	var m: Menu = j.menu
	await _coluna(j)
	_ok("abre no menu, sem mapa nem painel da partida", m.visible and not j.tropas.sim and not j.get_node("%PainelTropas").visible and not j.camera.ativa and root.disable_3d)
	_ok("sem partida guardada, sem o botão de continuar", not m.get_node("%Continuar").visible)
	for n in ["Campanha", "Multijogador"]:
		var b: Button = m.get_node("%" + n)
		await _clicar(MOUSE_BUTTON_LEFT, _centro(b))
		_ok("%s aparece fechada, com o aviso" % n, b.disabled and b.is_visible_in_tree() and b.get_node("Textos/Sobre").text == "EM_BREVE" and not m._painel)
	await _clicar(MOUSE_BUTTON_LEFT, _centro(m.get_node("%ComoJogar")))
	_ok("como jogar abre", j.janela.visible)
	_ok("som nos botões do menu", _tocou(j, ["click"]))
	await _toque(KEY_ESCAPE)
	_ok("Esc volta ao menu", not j.janela.visible and m.visible)
	await _clicar(MOUSE_BUTTON_LEFT, _centro(m.get_node("%Ajustes")))
	_ok("configurações abrem ao lado da coluna", m.get_node("%Idioma").is_visible_in_tree() and not m.get_node("%Povos").is_visible_in_tree())
	await _espera(0.3)
	await _clicar(MOUSE_BUTTON_LEFT, _centro(m.get_node("%Configuracoes")))
	_ok("e levam às teclas e aos gráficos", j.janela.visible and not j.janela._teclas.is_empty())
	await _toque(KEY_ESCAPE)
	_ok("Esc fecha primeiro a janela", not j.janela.visible and m.get_node("%Idioma").is_visible_in_tree())
	await _clicar(MOUSE_BUTTON_LEFT, _centro(m.get_node("%Skirmish")))
	_ok("Skirmish troca o painel pelo dele", m.get_node("%Povos").is_visible_in_tree() and not m.get_node("%Idioma").is_visible_in_tree())
	await _toque(KEY_ESCAPE)
	_ok("Esc fecha o painel", not m._painel and not m.get_node("%Povos").is_visible_in_tree())
	await _clicar(MOUSE_BUTTON_LEFT, _centro(m.get_node("%Skirmish")))
	await _clicar(MOUSE_BUTTON_LEFT, _centro(m.get_node("%Skirmish")))
	_ok("o segundo clique em Skirmish também", not m._painel)
	await _clicar(MOUSE_BUTTON_LEFT, _centro(m.get_node("%Skirmish")))
	await _espera(0.3)
	var palco: Palco = m.get_node("%Palco")
	_ok("a cena 3D ocupa a tela toda", palco.size == m.size and Vector2(palco.tela.size) == m.size)
	for i in [1, 2, 3, 0]:
		m.get_node("%Paisagem").item_selected.emit(i)
		await process_frame
		_ok("paisagem %d na cena do menu" % i, palco.paisagem == i and palco.get_node("Tela/Paisagem").has_node("serra%d" % i))
	await _povos(j)
	m.get_node("%Dificuldade").item_selected.emit(0)
	_ok("a dificuldade tem descrição", m.get_node("%SobreDificuldade").text == "FACIL_D")
	await _clicar(MOUSE_BUTTON_LEFT, _centro(m.get_node("%Teste")))
	var c := ConfigFile.new()
	c.load(Preferencias.arquivo)
	_ok("as escolhas ficam guardadas", c.get_value("jogo", "dificuldade") == 0 and c.get_value("jogo", "teste") == true)
	await _clicar(MOUSE_BUTTON_LEFT, _centro(m.get_node("%Comecar")))
	var semente: int = j.semente
	j.comecar_partida() # segundo clique durante a geração deve ser ignorado
	_ok("segundo clique em começar não conta", j.semente == semente)
	var tarefa: Thread = j._tarefa
	j.continuar_partida()
	_ok("nem outro pedido enquanto o mapa é feito", j._tarefa == tarefa)
	await _pronto(j)
	var a := OS.get_cmdline_user_args()
	if a.size() > 2: # repete uma partida que falhou
		j.gerar(int(a[2]))
		await _pronto(j)
	print("       mapa %d" % j.semente)
	_ok("trompa no começo", _tocou(j, ["horn"]))
	_ok("o mapa volta a ser desenhado, e a cena do menu para", not root.disable_3d and palco.tela.render_target_update_mode == SubViewport.UPDATE_DISABLED and not palco.is_processing())
	_ok("a partida começa", j.camera.ativa and not m.visible and j.get_node("%PainelTropas").visible and j.get_node("%PainelTeste").visible)
	_ok("a partida é dos povos escolhidos", _dos_povos(j.tropas.sim) and j.tropas.sim.em_disputa)
	for i in j.tropas.sim.lados:
		for k in i:
			_ok("times %d e %d de cores diferentes" % [k, i], (j.tropas.cor(k) - j.tropas.cor(i)).length() > 0.3)
	_ok("a IA joga por todos os inimigos, e só por eles", j.tropas.sim.jogadores.map(func(l: Jogador) -> bool: return l.ia != null) == [false, true, inimigos.length() == 2, false])
	_ok("começa com a fortaleza escolhida", j.comando.selecionadas().size() == 1 and j.comando.selecionadas()[0].tipo == _b("hall"))


## Espera a coluna do menu parar de descer.
func _coluna(j: Node) -> void:
	await _espera(Menu.NA_TELA + 0.2)
	_ok("a coluna do menu desceu", absf(j.menu.get_node("%Pendurado").position.y) < 0.5)


## Troca os povos no menu, com cliques. Os heróis da cena acompanham.
func _povos(j: Node) -> void:
	var m: Menu = j.menu
	for p: String in ["v", "o", "a", "h", povo]:
		await _clicar(MOUSE_BUTTON_LEFT, _centro(m.get_node("%Povos").get_child(Preferencias.POVOS.find(p))))
		_ok("botão do povo %s" % p, Preferencias.ler("povo") == p and m.get_node("%Povo").text == "POVO_%s_0" % p
			and m.get_node("%Povos").get_children().filter(func(b: Button) -> bool: return b.button_pressed).size() == 1)
		var palco: Palco = m.get_node("%Palco")
		_ok("os heróis dele na cena, e a música", palco.povo == p and Palco.HEROIS[p].all(func(h: String) -> bool: return palco.get_node("Tela/Povo").has_node(h)) and palco.get_node("Tela/Povo").get_child_count() == 8 and j.sons._povo == p)
	m.get_node("%Rival").select(0)
	m.get_node("%Rival").item_selected.emit(0)
	_ok("rival sorteado é sempre outro povo", range(40).all(func(_i: int) -> bool: return Preferencias.povos().size() == 2 and Preferencias.povos()[1] != povo))
	for dois in Preferencias.rivais().filter(func(p: String) -> bool: return p.length() == 2):
		m.get_node("%Rival").item_selected.emit(Preferencias.rivais().find(dois))
		var novo: String = dois[0]
		m.get_node("%Povos").get_child(Preferencias.POVOS.find(novo)).pressed.emit()
		var agora: String = Preferencias.ler("rival")
		_ok("contra %s, passar para %s troca os dois de lado" % [dois, novo], agora.length() == 2 and povo in agora and dois[1] in agora and m.get_node("%Rival").selected == Preferencias.rivais().find(agora))
		m.get_node("%Povos").get_child(Preferencias.POVOS.find(povo)).pressed.emit()
		_ok("e voltar desfaz a troca", Preferencias.ler("rival") == dois)
	var qual := Preferencias.rivais().find(inimigos)
	m.get_node("%Rival").item_selected.emit(qual)
	_ok("lista de rivais", m.get_node("%Rival").item_count == 8 and m.get_node("%Rival").selected == qual)
	_ok("menu sem a linha de comandos do jogo", not j.get_node("%Ajuda").visible)


## A partida tem os povos pedidos, na ordem, e uma base para cada um.
func _dos_povos(s: Partida) -> bool:
	var casas := range(s.lados).map(func(i: int) -> Vector2: return s.jogadores[i].casa)
	return s.jogadores.slice(0, s.lados).map(func(l: Jogador) -> String: return l.povo) == Array((povo + inimigos).split("")) \
		and range(s.lados).all(func(i: int) -> bool: return casas.count(casas[i]) == 1 and s.construcoes(i, "hall").size() > 0)


func _pausa(j: Node) -> void:
	var s: Partida = j.tropas.sim
	await _toque(KEY_ESCAPE)
	_ok("Esc primeiro tira a seleção", j.comando.selecionadas().is_empty() and not j.janela.visible)
	await _toque(KEY_ESCAPE)
	var t := s.tempo
	var ceu: float = j.ceu.tempo
	await _espera(0.4)
	_ok("Esc de novo pausa", j.janela.visible and s.tempo == t and j.ceu.tempo == ceu and not j.camera.ativa)
	await _toque(KEY_SPACE)
	await _toque(KEY_QUOTELEFT)
	_ok("na pausa as teclas do jogo não valem", j.comando.selecionadas().is_empty())
	await _na_janela(j, "COMO_JOGAR")
	await _na_janela(j, "VOLTAR")
	_ok("a ajuda volta para a pausa", j.janela.visible and j.janela.get_node("%Opcoes").visible)
	j.janela.get_node("%Velocidade").item_selected.emit(3)
	await _na_janela(j, "CONTINUAR")
	t = s.tempo
	await _espera(1.0)
	_ok("volta ao jogo na velocidade escolhida (%.2f)" % (s.tempo - t), not j.janela.visible and s.tempo - t > 1.6 and s.tempo - t < 2.6)
	await _toque(KEY_F10)
	_ok("F10 pausa", j.janela.visible)
	j.janela.get_node("%Velocidade").item_selected.emit(1)
	await _toque(KEY_ESCAPE)
	await _clicar(MOUSE_BUTTON_LEFT, _centro(j.get_node("%Pausar")))
	_ok("botão Menu pausa", j.janela.visible)
	await _toque(KEY_F10)
	_ok("F10 de novo volta ao jogo", not j.janela.visible and j.camera.ativa)


## Clica na tecla de uma ação, nas configurações, e aperta outra.
func _por_tecla(j: Node, a: String, k: Key) -> void:
	await _clicar(MOUSE_BUTTON_LEFT, _centro(j.janela._teclas[a]))
	await _toque(k)


func _mostrada(j: Node, a: String) -> String:
	return j.janela._teclas[a].get_node("Tecla").text


## Troca teclas pela tela de configurações e joga com elas. No fim, as padrão voltam.
func _teclas(j: Node) -> void:
	var g: Janela = j.janela
	var c: Comando = j.comando
	var s: Partida = j.tropas.sim
	var aviso: Label = g.get_node("%Texto")
	await _toque(KEY_P)
	_ok("P pausa", g.visible)
	await _toque(KEY_P)
	_ok("P de novo volta ao jogo", not g.visible)
	await _toque(KEY_P)
	await _na_janela(j, "CONFIGURACOES")
	await process_frame
	_ok("todas as teclas estão na tela", g._teclas.size() == Teclas.PADRAO.size() and g._teclas.values().all(func(b: Button) -> bool: return b.get_node("Tecla").text != "" and Rect2(0, 0, 1600, 900).encloses(b.get_global_rect())))
	var repetidas := {}
	for a in Teclas.PADRAO:
		repetidas[Teclas.nome(a)] = a
	_ok("nenhuma tecla padrão se repete", repetidas.size() == Teclas.PADRAO.size())

	await _clicar(MOUSE_BUTTON_LEFT, _centro(g._teclas.base))
	_ok("espera a tecla", _mostrada(j, "base") == "…" and aviso.text.contains(j.tr("ACAO_BASE")))
	await _toque(KEY_ESCAPE)
	_ok("Esc cancela a troca, sem sair", g.visible and aviso.text == "TECLAS_META" and _mostrada(j, "base") == j.tr("TECLA_ESPACO"))
	await _por_tecla(j, "base", KEY_B)
	_ok("troca por uma tecla livre", _mostrada(j, "base") == "B" and Teclas.trocada("base"))
	await _por_tecla(j, "c0", KEY_A)
	_ok("tecla em uso: as duas trocam", _mostrada(j, "c0") == "A" and _mostrada(j, "c4") == "Q" and aviso.text.contains(j.tr("ATACAR")))
	await _por_tecla(j, "g5", KEY_SHIFT)
	_ok("Shift sozinho não serve, e continua esperando", _mostrada(j, "g5") == "…" and aviso.text == j.tr("TECLA_COMBINA"))
	await _toque(KEY_F10)
	_ok("nem uma tecla fixa", _mostrada(j, "g5") == "…" and g.visible)
	await _toque(KEY_G)
	_ok("a seguinte vale", _mostrada(j, "g5") == "G")
	await _por_tecla(j, "barras", KEY_X)
	_ok("Alt não vai para outra ação", _mostrada(j, "barras") == "…" and _mostrada(j, "c9") == "X")
	await _toque(KEY_CTRL)
	_ok("Ctrl serve para as barras", _mostrada(j, "barras") == "Ctrl")
	await _por_tecla(j, "cima", KEY_W)
	await _por_tecla(j, "trocar", KEY_K)
	await _por_tecla(j, "c1", KEY_TAB)
	await _por_tecla(j, "pausa", KEY_J)
	g.find_child("Guardar", true, false).select(1)
	g.find_child("Guardar", true, false).item_selected.emit(1)
	var arquivo := ConfigFile.new()
	arquivo.load(Preferencias.arquivo)
	var guardadas: Dictionary = arquivo.get_value("jogo", "teclas")
	Teclas.carregar({})
	Teclas.carregar(guardadas)
	_ok("as trocas ficam guardadas", guardadas.size() == 9 and Teclas.nome("c4") == "Q" and Teclas.nome("trocar") == "K" and arquivo.get_value("jogo", "guardar_grupo") == 1)
	Teclas.carregar({c0 = KEY_X, c1 = "x", nada = 3})
	_ok("trocas sem sentido são ignoradas", Teclas.trocas().is_empty())
	Teclas.carregar(guardadas)
	await _toque(KEY_ESCAPE)
	_ok("Esc volta à pausa", g.visible and g.get_node("%Opcoes").visible)
	await _toque(KEY_P)
	_ok("P já não pausa", g.visible)
	await _toque(KEY_J)
	_ok("J, sim", not g.visible)

	# Em jogo
	j.camera.pular(Vector2(64, 64))
	await _toque(KEY_SPACE)
	_ok("espaço não faz mais nada", j.camera.alvo.distance_to(Vector2(64, 64)) < 0.1)
	await _toque(KEY_B)
	_ok("B volta à base", j.camera.alvo.distance_to(j.cenario.base + Vector2(0, 3)) < 0.1)
	j.camera.pular(Vector2(64, 64))
	_tecla(KEY_W, true)
	await _espera(0.25)
	_tecla(KEY_W, false)
	_ok("W move a câmera", j.camera.alvo.y < 63.0 and absf(j.camera.alvo.x - 64.0) < 0.1)
	var tr: Unidade = s.unidades.values().filter(func(u: Unidade) -> bool: return u.dono == Tropas.JOGADOR and u.f.trabalhador)[0]
	c.selecionar([tr.id])
	await _espera(0.15)
	_ok("o cartão mostra as teclas novas", j.get_node("%Ordens").get_child(0).tecla == "A" and j.get_node("%Ordens").get_child(4).tecla == "Q" and j.get_node("%Ordens").get_child(1).tecla == "Tab")
	await _toque(KEY_A)
	_ok("A abre a lista de obras", c.erguendo)
	await _toque(KEY_ESCAPE)
	await _toque(KEY_TAB)
	_ok("Tab aciona o segundo botão", c.modo == "reparar")
	await _toque(KEY_ESCAPE)
	await _toque(KEY_Q)
	_ok("Q ataca", c.modo == "avancar")
	await _toque(KEY_ESCAPE)
	await _toque(KEY_G, "shift")
	_ok("Shift já não guarda o grupo", c.do_grupo(5).is_empty() or not c.grupos.has(5) or c.do_grupo(5) == [tr.id])
	c.grupos.clear()
	await _toque(KEY_G, "alt")
	_ok("Alt guarda", c.do_grupo(5) == [tr.id])
	c.selecionar([])
	await _espera(0.1)
	_ok("a linha de comandos mostra as teclas novas", j.get_node("%Ajuda").text.contains("Ctrl: ") and j.get_node("%Ajuda").text.contains("B: ") and not j.get_node("%Ajuda").text.contains("{"))
	c.grupos.clear()

	# Qualidade gráfica
	j.pausar()
	await _na_janela(j, "CONFIGURACOES")
	var q: OptionButton = g.find_child("Qualidade", true, false)
	q.select(2)
	q.item_selected.emit(2)
	_ok("qualidade baixa: sem sombras nem suavização", not j.get_node("Sol").shadow_enabled and root.msaa_3d == Viewport.MSAA_DISABLED)
	q.select(0)
	q.item_selected.emit(0)
	_ok("alta: como antes", j.get_node("Sol").shadow_enabled and root.scaling_3d_scale == 1.0 and root.msaa_3d == Viewport.MSAA_4X)

	await _na_janela(j, "RESTAURAR_TECLAS")
	_ok("restaurar pede o segundo clique", Teclas.trocada("base"))
	await _na_janela(j, "TEM_CERTEZA")
	await process_frame
	_ok("e devolve as padrão", Teclas.trocas().is_empty() and _mostrada(j, "base") == j.tr("TECLA_ESPACO") and aviso.text == "TECLAS_RESTAURADAS" and Preferencias.ler("guardar_grupo") == 0)
	await _na_janela(j, "VOLTAR")
	await _na_janela(j, "CONTINUAR")


## A torre atira nas tropas inimigas e, só se não houver nenhuma, nas construções.
func _torre() -> void:
	var s := Partida.new(GeradorMapa.gerar(42), 42)
	var b := Vector2(s.mapa.bases[0][0], s.mapa.bases[0][1])
	var alvo := s.criar_construcao(_b("house"), Tropas.RIVAL, b.x, b.y)
	var fortaleza := s.criar_construcao(_b("hall"), Tropas.JOGADOR, b.x - 6.0, b.y)
	for i in 100:
		s.passo()
	_ok("a fortaleza não atira em construção", alvo.vida == alvo.vida_max)
	s.matar(fortaleza)
	s.criar_construcao(_b("tower"), Tropas.JOGADOR, b.x + 5.0, b.y)
	for i in 100:
		s.passo()
	_ok("a torre atira em construção", alvo.vida < alvo.vida_max)
	var tropa := s.criar("h_druz", Tropas.RIVAL, b.x + 5.0, b.y + 6.0)
	for i in 30: # deixa cair a flecha que já estava no ar
		s.passo()
	var antes := alvo.vida
	for i in 100:
		s.passo()
	_ok("com tropa no alcance, a torre deixa a construção", tropa.vida < tropa.vida_max and tropa.vida > 0.0 and alvo.vida == antes)
	s.matar(tropa)
	for i in 100:
		s.passo()
	_ok("sem a tropa, a torre volta à construção", alvo.vida < antes)
	s.encerrar()


## Outra partida, sem o modo de teste, em que o jogador perde tudo.
func _derrota(j: Node) -> void:
	Preferencias.mudar("teste", false)
	j.comecar_partida()
	await _pronto(j)
	var s: Partida = j.tropas.sim
	_ok("sem o modo de teste, sem os botões dele", not j.get_node("%PainelTeste").visible)
	for b in s.construcoes(Tropas.JOGADOR):
		s.matar(b, s.unidades.values().filter(func(u: Unidade) -> bool: return u.dono == Tropas.RIVAL)[0])
	j.salvar(true)
	_ok("a partida foi salva", Gravacao.resumo().get("povos") == Array((povo + inimigos).split("")))
	_ok("aviso de construção destruída", j.avisos.get_child_count() == 2)
	_passos(j, 2.0)
	await process_frame
	_ok("sem construções, o jogador perde", s.vencedor == (Tropas.RIVAL if s.lados == 2 else -1) and not s.em_disputa and j.janela.visible and j.janela.get_node("%Titulo").text == "DERROTA")
	_ok("quem perde não tem partida para continuar", Gravacao.resumo().is_empty())
	_ok("quem perde não tem mais tropas", j.tropas.contar(Tropas.JOGADOR) == 0)
	await _toque(KEY_ESCAPE)
	_ok("Esc não fecha o resultado", j.janela.visible)
	await _na_janela(j, "VOLTAR_AO_MENU")
	await _pronto(j)
	_ok("volta ao menu", j.menu.visible and not j.jogando and not j.get_node("%PainelTropas").visible)


## Onde a tropa aparece na tela.
func _na_tela(j: Node, u: Unidade) -> Vector2:
	return j.camera.unproject_position(j.tropas.figuras[u.id].no.position + Vector3(0, 0.9, 0))


func _centro(b: Control) -> Vector2:
	return b.global_position + b.size / 2.0


func _passos(j: Node, segundos: float) -> void:
	for i in int(segundos * 20.0):
		j.tropas.sim.passo()


## Aperta uma posição do cartão de ordens com o mouse.
func _ordem(j: Node, i: int, shift := false) -> void:
	if shift:
		_tecla(KEY_SHIFT, true, "shift")
	await _clicar(MOUSE_BUTTON_LEFT, _centro(j.get_node("%Ordens").get_child(i)), shift)
	if shift:
		_tecla(KEY_SHIFT, false)
	await process_frame


func _economia(j: Node) -> void:
	var c: Comando = j.comando
	var t: Tropas = j.tropas
	var s := t.sim
	var eu := s.jogadores[Tropas.JOGADOR]
	var centro := s.construcoes(Tropas.JOGADOR)[0]
	var base := Vector2(centro.x, centro.z)
	var meus := s.unidades.values().filter(func(u: Unidade) -> bool: return u.dono == Tropas.JOGADOR and u.f.trabalhador)
	j.camera.alvo_dist = 30.0
	j.camera.pular(base + Vector2(0, 3))
	await _espera(1.2)
	_ok("base com fortaleza e cinco camponeses", meus.size() == 5 and centro.tipo == _b("hall"))
	_ok("o rival começa igual", t.contar(Tropas.RIVAL) >= 5 and s.construcoes(Tropas.RIVAL)[0].tipo == "b_%s_hall" % rival)

	# Mina: clique mostra quanto tem; botão direito com camponeses manda coletar.
	var mina := s.mina_perto(base.x, base.y)
	var na_mina: Vector2 = j.camera.unproject_position(t.no_solo(mina.x, mina.z) + Vector3(0, 1.5, 0))
	await _clicar(MOUSE_BUTTON_LEFT, na_mina)
	_ok("clique na mina mostra o ouro", t.mina_escolhida == mina and j.get_node("%Caixa").visible and str(int(mina.ouro)) in j.get_node("%Numeros").text)
	for u in meus:
		s.ordenar(u, {t = "parar"})
		u.ultima_coleta = {}
	await process_frame
	await process_frame
	_ok("aviso de camponeses parados", j.get_node("%Ociosos").visible and c.ociosos().size() == 5)
	await _toque(KEY_PERIOD)
	_ok("tecla . acha um parado", c.selecionadas().size() == 1 and c.selecionadas()[0].f.trabalhador)
	c.selecionar(meus.map(func(u: Unidade) -> int: return u.id))
	j.camera.pular(base + Vector2(0, 3))
	await process_frame
	await _clicar(MOUSE_BUTTON_RIGHT, na_mina)
	_ok("botão direito na mina coleta ouro", meus.all(func(u: Unidade) -> bool: return u.ordem.get("t") == "coletar" and u.ordem.id == mina.id))
	var ouro: float = eu.ouro
	_passos(j, 25.0)
	await process_frame
	await process_frame
	_ok("o ouro entra (%d)" % (eu.ouro - ouro), eu.ouro > ouro and not j.get_node("%Ociosos").visible)

	# Árvore: a mais próxima da base que dê para apontar.
	var lenhador: Unidade = meus[0]
	c.selecionar([lenhador.id])
	var casa := -1
	for z in range(int(base.y) - 14, int(base.y) + 14):
		for x in range(int(base.x) - 14, int(base.x) + 14):
			var i := z * GeradorMapa.N + x
			if casa < 0 and x > 0 and z > 0 and x < GeradorMapa.N and z < GeradorMapa.N and s.mapa.arvores[i] > 0:
				var p: Vector2 = j.camera.unproject_position(t.no_solo(x + 0.5, z + 0.8))
				if Rect2(300, 80, 1000, 500).has_point(p) and not t.apontar(p) and not t.apontar_mina(p):
					await _clicar(MOUSE_BUTTON_RIGHT, p)
					if lenhador.ordem.get("t") == "coletar" and lenhador.ordem.id == 0:
						casa = lenhador.ordem.casa
	_ok("botão direito na árvore corta madeira", casa >= 0)
	var madeira: float = eu.madeira
	var pes: int = j.mapa._pe_da_arvore.size()
	s.mapa.arvores[casa] = 1 # cai no primeiro corte
	_passos(j, 60.0)
	_ok("a madeira entra (%d) %s" % [eu.madeira - madeira, lenhador.ordem], eu.madeira > madeira)
	_ok("árvore cortada cai no mapa", j.mapa._pe_da_arvore.size() < pes)

	# Obra pelo cartão: Q abre a lista, W escolhe a izba, clique no lugar.
	for i in 6:
		j.cenario.dar_recursos()
	c.selecionar(meus.slice(1, 4).map(func(u: Unidade) -> int: return u.id))
	await _toque(KEY_Q)
	_ok("Q abre a lista de construções", c.erguendo and j.get_node("%Ordens").get_child(8).ordem.nome == _b("ally2"))
	await _toque(KEY_ESCAPE)
	_ok("Esc fecha a lista e mantém a seleção", not c.erguendo and c.selecionadas().size() == 3)
	await _obra(j, 1, _b("house"))
	await _obra(j, 2, _b("barr"))
	await _ordem(j, 0)
	await _ordem(j, 8)
	_ok("construção que exige nível não abre", c.modo == "" and j.avisos.get_child_count() > 0)
	c.erguendo = false
	_passos(j, 70.0)
	await process_frame
	var quartel := s.construcoes(Tropas.JOGADOR, _b("barr"))
	_ok("izba e gridnitsa prontas", s.tem_pronta(Tropas.JOGADOR, _b("house")) and s.tem_pronta(Tropas.JOGADOR, _b("barr")))
	_ok("camponeses voltam à coleta depois da obra", c.ociosos().is_empty())
	if quartel.is_empty():
		return

	# Treino, fila, cancelamento e ponto de reunião.
	c.selecionar([centro.id])
	await process_frame
	ouro = eu.ouro
	await _ordem(j, 0, true)
	_ok("Shift treina cinco", centro.producao.size() == 5)
	await _espera(0.2)
	_ok("fila no painel", j.get_node("%Fila").get_child_count() == 5 and j.get_node("%Producao").visible)
	await _clicar(MOUSE_BUTTON_LEFT, _centro(j.get_node("%Fila").get_child(4)))
	_ok("clique na fila cancela", centro.producao.size() == 4)
	await _toque(KEY_V)
	_ok("V cancela o último", centro.producao.size() == 3)
	await _clicar(MOUSE_BUTTON_RIGHT, na_mina)
	_ok("ponto de reunião na mina", centro.reuniao.get("id") == mina.id)
	_passos(j, 50.0)
	var todos := s.unidades.values().filter(func(u: Unidade) -> bool: return u.dono == Tropas.JOGADOR and u.f.trabalhador)
	_ok("camponeses novos vão para a mina", todos.size() == 8 and todos.all(func(u: Unidade) -> bool: return not u.ultima_coleta.is_empty() or u.ordem.get("t") == "coletar"))
	c.selecionar([quartel[0].id])
	await _toque(KEY_Q)
	_ok("tecla treina na gridnitsa", quartel[0].producao.size() == 1)
	_passos(j, 40.0)
	_ok("tropa treinada", t.contar(Tropas.JOGADOR) == 9)

	# Nível da fortaleza e melhorias.
	c.selecionar([centro.id])
	await _toque(KEY_A)
	_ok("A evolui a fortaleza", centro.producao.size() == 1 and centro.producao[0].k == "nivel")
	_passos(j, 130.0)
	await process_frame
	_ok("fortaleza vira Kremlin", eu.nivel == 2 and t.figuras[centro.id].modelo == _b("hall2") and j.get_node("%Nome").text == _b("hall2"))

	# Conserto: o próximo clique com o botão direito em construção ferida.
	quartel[0].vida = quartel[0].vida_max * 0.5
	c.selecionar([meus[1].id, meus[2].id])
	j.camera.pular(Vector2(quartel[0].x, quartel[0].z + 3.0))
	await _espera(0.2)
	var no_quartel: Vector2 = j.camera.unproject_position(t.figuras[quartel[0].id].no.position + Vector3(0, 1.0, 0))
	await _clicar(MOUSE_BUTTON_RIGHT, no_quartel)
	_ok("botão direito conserta", meus[1].ordem.get("t") == "reparar")
	var antes := quartel[0].vida
	_passos(j, 20.0)
	_ok("a vida da construção sobe", quartel[0].vida > antes + 100.0)

	# Obra cancelada devolve 75%.
	j.cenario.dar_recursos()
	c.selecionar([meus[3].id])
	j.camera.pular(base + Vector2(0, 3))
	await _espera(0.2)
	await _obra(j, 5, _b("tower"))
	var torres := s.construcoes(Tropas.JOGADOR, _b("tower"))
	if torres:
		c.selecionar([torres[0].id])
		ouro = eu.ouro
		await _toque(KEY_V)
		_ok("cancelar a obra devolve 75%", s.construcoes(Tropas.JOGADOR, _b("tower")).is_empty() and is_equal_approx(eu.ouro - ouro, torres[0].f.ouro * 0.75))

	# O mapa montado de novo não refaz o que já foi cortado; mina vazia some.
	var de_pe: int = j.mapa._pe_da_arvore.size()
	var antes_da_troca := t.sim
	j._vestir(1)
	await process_frame
	_ok("árvores cortadas continuam cortadas", j.mapa._pe_da_arvore.size() <= de_pe and t.sim == antes_da_troca)
	j._vestir(0)
	mina.ouro = 10
	_passos(j, 40.0)
	await process_frame
	_ok("mina esgotada some e libera os camponeses", not s.minas.has(mina.id) and not j.mapa._nos_das_minas.has(Vector2i(roundi(mina.x), roundi(mina.z))))


## Altar, convocação, experiência, habilidades, morte e volta, com os botões e teclas de verdade.
func _herois(j: Node) -> void:
	var c: Comando = j.comando
	var t: Tropas = j.tropas
	var s := t.sim
	var eu := s.jogadores[Tropas.JOGADOR]
	var faixa: Node = j.get_node("%Herois")
	for i in 4:
		j.cenario.dar_recursos()
	for u: Unidade in s.unidades.values():
		if u.dono == Tropas.JOGADOR and u.f.trabalhador:
			c.selecionar([u.id])
			break
	j.camera.pular(j.cenario.base + Vector2(0, 3))
	await _espera(0.2)
	await _obra(j, 3, _b("altar"))
	_passos(j, 45.0)
	var altar := s.construcoes(Tropas.JOGADOR, "altar")[0]
	_ok("altar pronto", altar.pronta())
	var frente := s.caminhos.livre_perto(j.cenario.base.x + 1.0, j.cenario.base.y + 8.0)
	altar.reuniao = {x = frente[0], z = frente[1]}
	c.selecionar([altar.id])
	await process_frame
	var ouro: float = eu.ouro
	await _toque(KEY_Q)
	_ok("o primeiro herói é de graça", altar.producao.size() == 1 and eu.ouro == ouro)
	await _toque(KEY_Q)
	_ok("não dá para convocar o mesmo duas vezes", altar.producao.size() == 1)
	await _toque(KEY_W)
	_ok("nível 2 permite o segundo herói, pago", altar.producao.size() == 2 and is_equal_approx(ouro - eu.ouro, 425.0))
	_passos(j, 90.0)
	await process_frame
	await process_frame
	var hs := c.meus_herois()
	_ok("os dois heróis chegam", hs.size() == 2 and hs.all(func(h: Heroi) -> bool: return h.nivel == 1 and h.pontos == 1))
	if hs.size() < 2:
		return
	_ok("retratos na tela", faixa.visible and faixa.get_child_count() == 2)
	var h := hs[0]
	await _toque(KEY_F1)
	_ok("F1 seleciona o primeiro", _so(c.selecionadas(), h) and j.get_node("%BarraDeExperiencia").visible)
	await _clicar(MOUSE_BUTTON_LEFT, _centro(faixa.get_child(1)))
	_ok("o retrato seleciona o segundo", _so(c.selecionadas(), hs[1]))
	await _toque(KEY_F1)
	await _toque(KEY_F1)
	_ok("F1 duas vezes leva a câmera", j.camera.alvo.distance_to(Vector2(h.x, h.z)) < 1.0)

	await _toque(KEY_V)
	_ok("V abre as habilidades para aprender", c.aprendendo)
	await _toque(KEY_R)
	_ok("a suprema pede nível 6", h.pontos == 1 and h.aprendidas.is_empty())
	await _toque(KEY_Q)
	_ok("aprende e a lista fecha sem pontos", h.nivel_de(h.f.habilidades[0]) == 1 and h.pontos == 0 and not c.aprendendo)
	var vida_antes := h.vida_max
	for i in 5:
		j.get_node("%Experiencia").pressed.emit()
	_ok("cinco níveis: vida, pontos e suprema", h.nivel == 6 and h.pontos == 5 and h.vida_max == vida_antes + 5 * 85.0 and h.pode_aprender(h.f.habilidades[3]))
	await _toque(KEY_V)
	for k: Key in [KEY_R, KEY_W, KEY_E, KEY_W, KEY_Q]:
		await _toque(k)
	_ok("as quatro aprendidas", h.aprendidas.size() == 4 and h.pontos == 0 and not c.aprendendo)
	c._heroi = 0
	while hs[1].pontos:
		for k in hs[1].f.habilidades:
			hs[1].aprender(k)

	# Cada habilidade dos dois heróis, pelo teclado e com cliques, contra alvos parados.
	for u: Heroi in hs:
		await _toque(KEY_F1 if u == h else KEY_F2)
		for i in 4:
			var k: String = u.f.habilidades[i]
			var q := Habilidade.de(k)
			if q.modo == "aura":
				continue
			var p := s.caminhos.livre_perto(frente[0], frente[1])
			u.x = p[0]
			u.z = p[1]
			u.ax = p[0]
			u.az = p[1]
			s.ordenar(u, {t = "parar"})
			u.golpe = 0.0
			u.vida = u.vida_max
			for e: Unidade in s.unidades.values(): # ninguém fica na frente do clique
				if e.dono == Tropas.JOGADOR and e != u and not e.f.predio and not e.f.trabalhador:
					_por(s, e, u.x - 9.0, u.z - 3.0)
			var perto := s.caminhos.livre_perto(u.x + 1.5, u.z + 3.0)
			var alvo := s.criar(rival + "_" + {h = "druz", a = "blade", o = "grunt", v = "pike"}[rival], Tropas.RIVAL, perto[0], perto[1])
			alvo.vida_max = 5000.0
			alvo.vida = 5000.0
			s.ordenar(alvo, {t = "manter"})
			u.mana = 1.0
			j.camera.pular(Vector2(u.x, u.z + 1.0))
			await _espera(0.15)
			await _toque([KEY_Q, KEY_W, KEY_E, KEY_R][i])
			_ok("%s: sem mana, não usa" % k, u.mana < 5.0 and c.modo == "")
			u.mana = u.mana_max
			var invocadas := t.contar(Tropas.JOGADOR)
			var antes := Vector2(u.x, u.z)
			await _toque([KEY_Q, KEY_W, KEY_E, KEY_R][i])
			if q.modo != "propria":
				_ok("%s: espera o alvo" % k, c.modo == "usar" and c.habilidade == k)
				if q.modo == "alvo":
					await _clicar(MOUSE_BUTTON_LEFT, _na_tela(j, u))
					_ok("%s: não aceita o próprio herói" % k, c.modo == "usar" and u.recarga_de(k, s.tempo) == 0.0)
				await _clicar(MOUSE_BUTTON_LEFT, _na_tela(j, alvo) if q.modo == "alvo" else j.camera.unproject_position(t.no_solo(alvo.x, alvo.z)))
			_passos(j, 4.0)
			await process_frame
			var fez: bool = alvo.vida < 5000.0 or alvo.efeitos or u.efeitos.any(func(e: Dictionary) -> bool: return not e.nome.begins_with("aura")) or t.contar(Tropas.JOGADOR) > invocadas or antes.distance_to(Vector2(u.x, u.z)) > 1.0
			_ok("%s funciona" % k, c.modo == "" and fez and u.recarga_de(k, s.tempo) > 0.0 and u.mana < u.mana_max)
			await _espera(0.12) # o cartão se refaz dez vezes por segundo
			_ok("%s: recarga no botão" % k, j.get_node("%Ordens").get_child(i)._espera > 0.0)
			s.matar(alvo)
			for e: Unidade in s.unidades.values():
				if e.f.invocada:
					s.matar(e)

	c.selecionar([h.id, hs[1].id])
	var qual := c.heroi()
	await _toque(KEY_TAB)
	_ok("Tab troca as habilidades do cartão", c.heroi() != qual and c.selecionadas().size() == 2)
	s.matar(h, s.unidades.values().filter(func(u: Unidade) -> bool: return u.dono == Tropas.RIVAL)[0])
	await process_frame
	await process_frame
	_ok("herói caído espera no altar", _so(eu.caidos, h) and faixa.get_child_count() == 2)
	await _toque(KEY_F1)
	_ok("F1 no herói caído abre o altar", _so(c.selecionadas(), altar))
	ouro = eu.ouro
	await _toque(KEY_Q)
	_ok("reviver custa pelo nível", altar.producao.size() == 1 and is_equal_approx(ouro - eu.ouro, 150.0 + h.nivel * 50.0) and eu.caidos.is_empty())
	await _toque(KEY_V)
	_ok("cancelar devolve o ouro e o herói à espera", eu.ouro == ouro and _so(eu.caidos, h))
	await _toque(KEY_Q)
	_passos(j, 40.0)
	var de_volta := c.meus_herois()[0]
	_ok("volta com nível e habilidades", de_volta != h and de_volta.vida > 0.0 and de_volta.nivel == h.nivel and de_volta.aprendidas.size() == 4 and is_equal_approx(de_volta.vida_max, h.f.vida + (h.nivel - 1) * 85.0))
	c.selecionar([])
	await process_frame


## Desliga a névoa pelo botão do modo de teste.
func _sem_nevoa(j: Node) -> void:
	var b: CheckButton = j.get_node("%Nevoa")
	b.button_pressed = false
	await process_frame
	_ok("o botão de teste tira a névoa", not j.tropas.nevoa.ativa)


## O que a névoa esconde, o que ela lembra e o que não se pode clicar nem construir.
func _nevoa(j: Node) -> void:
	var c: Comando = j.comando
	var t: Tropas = j.tropas
	var s := t.sim
	var n := t.nevoa
	await _espera(0.3)
	var ela := s.construcoes(Tropas.RIVAL, "hall")[0]
	var rival_ali: Unidade = s.unidades.values().filter(func(u: Unidade) -> bool: return u.dono == Tropas.RIVAL and u.f.trabalhador)[0]
	_ok("a partida começa com névoa", n.ativa and n.ve_ponto(j.cenario.base.x, j.cenario.base.y) and not n.explorou(ela.x, ela.z))
	_ok("a base rival não aparece", not t.figuras[ela.id].no.visible and not t.figuras[rival_ali.id].no.visible)
	j.camera.pular(Vector2(ela.x, ela.z))
	await _espera(0.2)
	_ok("nem se deixa apontar", t.apontar(_na_tela(j, ela)) == null)
	var mina_dela := s.mina_perto(ela.x, ela.z)
	var na_mina: Vector2 = j.camera.unproject_position(t.no_solo(mina_dela.x, mina_dela.z) + Vector3(0, 1, 0))
	_ok("a mina de lá também não", t.apontar_mina(na_mina) == null)
	var antes: int = t.efeitos._prox
	t.efeitos.explosao(t.no_solo(ela.x, ela.z), 2.0)
	_ok("efeito sob a névoa não nasce", t.efeitos._prox == antes)

	# Um batedor chega perto, vê a base e morre.
	var meio := (Vector2(ela.x, ela.z) + Vector2(mina_dela.x, mina_dela.z)) / 2.0
	var p := s.caminhos.livre_perto(meio.x, meio.y)
	var batedor := s.criar(povo + "_worker", Tropas.JOGADOR, p[0], p[1])
	await _espera(0.4)
	_ok("quem chega perto revela", n.ve(ela) and t.figuras[ela.id].no.visible and t.apontar(_na_tela(j, ela)) == ela and t.apontar_mina(na_mina) == mina_dela)
	c.obra = _b("tower")
	var livre := Vector2.INF
	for i in 40: # um lugar vazio, à vista
		var q := Partida.alinhar(c.obra, p[0] + cos(i * 0.7) * (2.0 + i * 0.15), p[1] + sin(i * 0.7) * (2.0 + i * 0.15))
		if s.pode_construir(c.obra, Tropas.JOGADOR, q.x, q.y):
			livre = q
			break
	_ok("dá para construir onde já se viu", livre == Vector2.INF or c._cabe(livre))
	var escuro := Vector2.INF
	for z in range(4, 124, 3):
		for x in range(4, 124, 3):
			if escuro == Vector2.INF and not n.explorou(x, z) and s.pode_construir(c.obra, Tropas.JOGADOR, x, z):
				escuro = Vector2(x, z)
	_ok("não dá onde nunca se viu", escuro != Vector2.INF and not c._cabe(escuro))
	var inimigo := s.criar(rival + "_worker", Tropas.RIVAL, p[0] + 2.0, p[1] + 2.0)
	await _espera(0.3)
	c.selecionar([inimigo.id])
	await process_frame
	_ok("o inimigo à vista pode ser selecionado", _so(c.selecionadas(), inimigo) and t.figuras[inimigo.id].no.visible)
	s.matar(batedor)
	await _espera(0.4)
	_ok("sem o batedor, o inimigo some e sai da seleção", not t.figuras[inimigo.id].no.visible and c.selecionadas().is_empty())
	_ok("a construção vista continua na lembrança", not n.ve(ela) and n.explorou(ela.x, ela.z) and t.figuras[ela.id].no.visible and t.apontar(_na_tela(j, ela)) == ela)
	s.matar(inimigo)
	var b: CheckButton = j.get_node("%Nevoa")
	b.button_pressed = false
	await _espera(0.1)
	_ok("sem névoa, tudo aparece", t.figuras[rival_ali.id].no.visible or rival_ali.escondida or not s.pegar(rival_ali.id))
	b.button_pressed = true
	await _espera(0.1)
	_ok("e a névoa volta", n.ativa and not n.ve(ela))


## Verdade se todos estes sons tocaram desde a última pergunta.
func _tocou(j: Node, quais: Array) -> bool:
	var l: Dictionary = j.sons._ultimo
	var certo := quais.all(func(q: String) -> bool: return l.has(q))
	if not certo:
		print("       tocaram: ", l.keys())
	l.clear()
	return certo


func _sons(j: Node) -> void:
	var c: Comando = j.comando
	var t: Tropas = j.tropas
	var s := t.sim
	var sons: Sons = j.sons
	var faltam := []
	var nome := RegEx.create_from_string("Sons\\.(?:tocar|no_mapa)\\((.*)")
	var entre_aspas := RegEx.create_from_string("\"([a-z]+)\"")
	var usados := Tropas.SOM_DO_TIRO.values() + Tropas.SOM_DA_ZONA.values()
	for f in ["tropas", "efeitos", "comando", "painel", "avisos", "janela", "cartao", "menu", "principal", "preferencias"]:
		for a in nome.search_all(FileAccess.get_file_as_string("res://scripts/%s.gd" % f)):
			for q in entre_aspas.search_all(a.get_string(1)):
				usados.append(q.get_string(1))
	for q: String in usados + Sons.VARIAM + Sons.INTERVALO.keys():
		if not ResourceLoader.exists("res://sons/%s.wav" % q):
			faltam.append(q)
	_ok("todo som pedido tem arquivo %s" % [faltam], usados.size() > 40 and faltam.is_empty())
	await _espera(0.6)
	var faixa := sons._musica.stream as AudioStreamSynchronized
	_ok("toca a música do povo", sons._povo == povo and sons._musica.playing and faixa.get_sync_stream(0).resource_path.ends_with("musica_%s.ogg" % povo))
	_ok("sem luta, só os Nogoons têm tambor", (faixa.get_sync_stream_volume(1) > -60.0) == (povo == "o") and faixa.get_sync_stream_volume(2) <= -60.0)

	# Interface
	_tocou(j, [])
	var casa := s.construcoes(Tropas.JOGADOR, "hall")[0]
	var tr: Unidade = s.unidades.values().filter(func(u: Unidade) -> bool: return u.dono == Tropas.JOGADOR and u.f.trabalhador)[0]
	c.selecionar([tr.id])
	_ok("som de selecionar", _tocou(j, ["sel"]))
	c.ordem_automatica(Vector2(casa.x, casa.z + 6.0), null, false)
	_ok("som de ordem", _tocou(j, ["ord"]))
	await _toque(KEY_S)
	_ok("som de botão, também pela tecla", _tocou(j, ["click"]))
	s.avisou.emit(Tropas.JOGADOR, "LUGAR_RUIM", {}, false)
	_ok("som de aviso ruim", _tocou(j, ["err"]))

	# Mapa: perto se ouve, longe e sob a névoa, não.
	j.ir_para_base()
	await _espera(0.1)
	_tocou(j, [])
	t.efeitos.explosao(t.no_solo(casa.x, casa.z), 2.0)
	_ok("explosão na base se ouve", _tocou(j, ["boom"]))
	var ela := s.construcoes(Tropas.RIVAL, "hall")[0]
	await _espera(0.1)
	j.camera.pular(Vector2(ela.x, ela.z))
	await _espera(0.1)
	_tocou(j, [])
	t.efeitos.explosao(t.no_solo(ela.x, ela.z), 2.0)
	_ok("sob a névoa, não", not sons._ultimo.has("boom"))
	t.efeitos.explosao(t.no_solo(casa.x, casa.z), 2.0)
	_ok("longe da câmera, também não", not sons._ultimo.has("boom"))
	j.ir_para_base()

	# Uma luta de verdade chama os tambores.
	var tropa: String = Ficha.de(_b("barr")).treina[0]
	var delas: String = Ficha.de("b_%s_barr" % rival).treina[0]
	var todas := []
	for i in 10:
		for lado in 2:
			var p := s.caminhos.livre_perto(casa.x - 5.0 + i, casa.z + 6.0 + lado * 1.5)
			todas.append(s.criar(delas if lado else tropa, lado, p[0], p[1]))
			todas[-1].vida_max = 5000.0
			todas[-1].vida = 5000.0
	_tocou(j, [])
	await _espera(4.0)
	_ok("a luta faz barulho", sons._ultimo.has("clash") or sons._ultimo.has("thud") or sons._ultimo.has("arrow") or sons._ultimo.has("gun"))
	_ok("os tambores entram na luta", sons._calor > 0.5 and faixa.get_sync_stream_volume(1) > -10.0 and faixa.get_sync_stream_volume(2) > -10.0)
	_tocou(j, [])
	for u: Unidade in todas:
		if s.pegar(u.id):
			s.matar(u)
	_ok("som de morte", sons._ultimo.has("die") or sons._ultimo.has("roar"))

	# Volumes, na pausa
	j.pausar()
	await process_frame
	_tocou(j, [])
	var v: HSlider = j.janela.get_node("%VolumeEfeitos")
	var r := v.get_global_rect()
	await _clicar(MOUSE_BUTTON_LEFT, r.position + r.size * Vector2(0.25, 0.5))
	var canal := AudioServer.get_bus_index("Efeitos")
	_ok("volume dos efeitos muda e dá a medida", absf(Preferencias.ler("volume_efeitos") - 0.25) < 0.06 and is_equal_approx(AudioServer.get_bus_volume_linear(canal), Preferencias.ler("volume_efeitos")) and _tocou(j, ["done"]))
	v.value = 0.0
	_tocou(j, [])
	Sons.tocar("click")
	_ok("no zero, nada toca", sons._ultimo.is_empty())
	v.value = 0.6
	var m: HSlider = j.janela.get_node("%VolumeMusica")
	m.value = 0.0
	await process_frame
	_ok("música no zero para", sons._musica.stream_paused)
	m.value = 0.45
	await process_frame
	var arquivo := ConfigFile.new()
	arquivo.load(Preferencias.arquivo)
	_ok("e volta, e os volumes ficam guardados", not sons._musica.stream_paused and is_equal_approx(arquivo.get_value("jogo", "volume_musica"), 0.45) and is_equal_approx(arquivo.get_value("jogo", "volume_efeitos"), 0.6))
	await _na_janela(j, "CONTINUAR")
	c.selecionar([])


## Salva, sai, continua e confere que tudo voltou. As partes seguintes jogam a partida lida.
func _gravacao(j: Node) -> void:
	var c: Comando = j.comando
	var t: Tropas = j.tropas
	var s := t.sim
	# Algo de cada coisa para guardar: árvore e mina a menos, obra, produção, grupo e uma construção rival lembrada.
	var ela := s.construcoes(Tropas.RIVAL, "hall")[0]
	var batedor := s.criar(povo + "_worker", Tropas.JOGADOR, ela.x, ela.z + 6.0)
	await _espera(0.4)
	s.matar(batedor)
	await _espera(0.4)
	s.jogadores[Tropas.RIVAL].nivel = 2 # evoluiu sem o jogador ver
	s.terminou_construcao.emit(ela)
	var antes_dela: String = t.figuras[ela.id].modelo
	_ok("a fortaleza rival é lembrada como era", antes_dela != t.modelo_de(ela) and t.nevoa.mostra(ela) and not t.nevoa.ve(ela))
	var casa: int = j.mapa._pe_da_arvore.keys()[0]
	s.mapa.arvores[casa] = 0
	s.caminhos.liberar(casa)
	var mina: Mina = s.minas.values()[-1]
	s.minas.erase(mina.id)
	s.caminhos.ocupar(mina.x, mina.z, 4, 0)
	var meus := s.unidades.values().filter(func(u: Unidade) -> bool: return u.dono == Tropas.JOGADOR and u.f.trabalhador)
	var hall := s.construcoes(Tropas.JOGADOR, "hall")[0]
	var lugar := s.caminhos.livre_perto(hall.x + 6.0, hall.z + 6.0)
	var obra := s.criar_construcao(_b("house"), Tropas.JOGADOR, roundf(lugar[0]), roundf(lugar[1]), 0.4)
	s.jogadores[0].ouro += 500.0
	s.produzir(hall, "tropa", povo + "_worker")
	c.selecionar([meus[0].id, meus[1].id])
	c.guardar_grupo(3)
	j.camera.pular(Vector2(50, 70))
	await _espera(0.2)
	j.pausar()
	var tudo := Gravacao.guardar(s, j.semente)
	var copia := Gravacao.refazer(bytes_to_var(var_to_bytes(tudo)))
	var explorado: PackedInt64Array = t.nevoa._explorado.duplicate()
	var paisagem: int = j._paisagem
	await _na_janela(j, "SALVAR_E_SAIR")
	await _coluna(j)
	var m: Menu = j.menu
	var b: Button = m.get_node("%Continuar")
	_ok("o menu oferece a partida salva", b.visible and Array((povo + inimigos).split("")).all(func(p: String) -> bool: return m.get_node("%Guardada").text.contains(j.tr("POVO_" + p))) and m.get_node("%Guardada").text.contains(Janela.relogio(s.tempo)))
	m.get_node("%Paisagem").item_selected.emit((paisagem + 1) % 4) # a da partida salva não muda com a do menu
	await _clicar(MOUSE_BUTTON_LEFT, _centro(b))
	await _pronto(j)
	Preferencias.mudar("paisagem", paisagem)
	var n := t.sim
	while copia.passo_n < n.passo_n:
		copia.passo()
	_ok("a partida lida é a mesma", n != s and n.jogadores[1].ia != null and var_to_bytes(Gravacao.guardar(n, j.semente)) == var_to_bytes(Gravacao.guardar(copia, j.semente)))
	copia.encerrar()
	_ok("câmera, seleção, grupo e paisagem voltam", j.camera.alvo.distance_to(Vector2(50, 70)) < 0.1 and c.selecionadas().size() == 2 and c.do_grupo(3).size() == 2 and j._paisagem == paisagem)
	var falta := 0
	for i in explorado.size():
		falta += 1 if explorado[i] & ~t.nevoa._explorado[i] else 0
	_ok("a névoa volta com o que já se viu", t.nevoa.ativa and falta == 0 and t.nevoa.mostra(n.pegar(ela.id)))
	_ok("e com a fortaleza rival como era", t.figuras[ela.id].modelo == antes_dela and t.figuras[ela.id].mudou)
	_ok("a árvore cortada e a mina esgotada não voltam", not j.mapa._pe_da_arvore.has(casa) and not j.mapa._nos_das_minas.has(Vector2i(roundi(mina.x), roundi(mina.z))) and j.mapa._nos_das_minas.size() == n.minas.size())
	_ok("obra e produção continuam", n.pegar(obra.id).obra < 1.0 and n.pegar(hall.id).producao.size() > 0 and absf(j.ceu.tempo - n.tempo) < 1.0)

	# Salva sozinha de tempos em tempos e quando a janela fecha.
	await _espera(1.2)
	var guardado: float = Gravacao.resumo().tempo
	j._desde_a_gravacao = j.ENTRE_GRAVACOES
	await _espera(0.1)
	_ok("salva sozinha", Gravacao.resumo().tempo > guardado)
	guardado = Gravacao.resumo().tempo
	await _espera(0.2)
	j.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	_ok("salva ao fechar a janela", Gravacao.resumo().tempo > guardado)

	await _lugares(j)
	t = j.tropas
	n = t.sim

	# Um arquivo estragado não derruba o jogo.
	var bytes := FileAccess.get_file_as_bytes(Gravacao.arquivo)
	bytes[bytes.size() - 20] = bytes[bytes.size() - 20] ^ 255
	var a := FileAccess.open(Gravacao.arquivo, FileAccess.WRITE)
	a.store_buffer(bytes)
	a.close()
	_ok("arquivo estragado é recusado", Gravacao.ler().is_empty())
	j.continuar_partida()
	_ok("e some, sem mexer no jogo", Gravacao.resumo().is_empty() and not j.carregando.visible and t.sim == n)
	n.jogadores[Tropas.RIVAL].nivel = 1
	n.matar(n.pegar(obra.id))
	n.cancelar_producao(n.pegar(hall.id), 0) # a economia conta os trabalhadores
	c.grupos.clear()
	c.selecionar([])


func _escrever(texto: String) -> void:
	for q in texto:
		for apertada in [true, false]:
			var e := InputEventKey.new()
			e.keycode = OS.find_keycode_from_string(q.to_upper())
			e.unicode = q.unicode_at(0)
			e.pressed = apertada
			Input.parse_input_event(e)
	await process_frame


## Aperta um botão de um dos lugares para salvar.
func _no_lugar(j: Node, i: int, texto: String) -> void:
	await process_frame
	await process_frame
	for b: Button in j.janela.get_node("%Tabela").get_node("Lugar%d" % i).get_children():
		if b.text == texto:
			await _clicar(MOUSE_BUTTON_LEFT, _centro(b))
			await process_frame
			return
	_ok("o lugar %d tem o botão %s" % [i, texto], false)


func _nome_do_lugar(j: Node, i: int) -> LineEdit:
	return j.janela.find_child("Nome%d" % i, true, false)


## Os cinco lugares com nome: salvar, mudar o nome, substituir, carregar e apagar.
func _lugares(j: Node) -> void:
	var g: Janela = j.janela
	j.pausar()
	await _na_janela(j, "SALVAR_OU_CARREGAR")
	await process_frame
	_ok("são cinco lugares, vazios", g.get_node("%Tabela").get_child_count() == 10 and range(1, 6).all(func(i: int) -> bool: return Gravacao.resumo(i).is_empty() and _nome_do_lugar(j, i).text == ""))
	var automatica := FileAccess.get_md5(Gravacao.arquivo)
	await _clicar(MOUSE_BUTTON_LEFT, _centro(_nome_do_lugar(j, 2)))
	await _escrever("wasd p 1")
	_ok("escreve o nome sem mexer no jogo", _nome_do_lugar(j, 2).text == "wasd p 1" and g.visible)
	await _no_lugar(j, 2, "SALVAR")
	await process_frame
	_ok("salva com o nome escrito", Gravacao.resumo(2).get("nome") == "wasd p 1" and _nome_do_lugar(j, 2).text == "wasd p 1")
	await _no_lugar(j, 5, "SALVAR")
	_ok("sem nome, ganha um", Gravacao.resumo(5).get("nome") == j.tr("PARTIDA_N").format({n = 5}))
	_ok("a gravação automática não muda", FileAccess.get_md5(Gravacao.arquivo) == automatica)

	# Nome novo, com Enter e ao sair da janela
	var partida := var_to_bytes(Gravacao.ler(2))
	await process_frame
	await _clicar(MOUSE_BUTTON_LEFT, _centro(_nome_do_lugar(j, 2)))
	_nome_do_lugar(j, 2).select_all()
	await _escrever("Outro nome")
	await _toque(KEY_ENTER)
	_ok("Enter muda o nome, e a partida é a mesma", Gravacao.resumo(2).nome == "Outro nome" and var_to_bytes(Gravacao.ler(2)) == partida)
	await _clicar(MOUSE_BUTTON_LEFT, _centro(_nome_do_lugar(j, 5)))
	_nome_do_lugar(j, 5).select_all()
	await _escrever("Quinta")
	await _na_janela(j, "VOLTAR")
	await process_frame
	_ok("voltar também guarda o nome, e cai na pausa", Gravacao.resumo(5).nome == "Quinta" and g.get_node("%Opcoes").visible)

	# Substituir, apagar e carregar pedem o segundo clique
	await _na_janela(j, "CONTINUAR")
	await _espera(0.4)
	j.pausar()
	await _na_janela(j, "SALVAR_OU_CARREGAR")
	var quando: float = Gravacao.resumo(2).tempo
	await _no_lugar(j, 2, "SUBSTITUIR")
	_ok("um clique não substitui", Gravacao.resumo(2).tempo == quando)
	await _no_lugar(j, 5, "APAGAR")
	_ok("nem apaga, e só um botão pergunta", Gravacao.existe(5) and g.get_node("%Tabela").find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "TEM_CERTEZA").size() == 1)
	await _no_lugar(j, 5, "TEM_CERTEZA")
	_ok("dois apagam", not Gravacao.existe(5))
	await _no_lugar(j, 2, "SUBSTITUIR")
	await _no_lugar(j, 2, "TEM_CERTEZA")
	_ok("dois substituem, com o mesmo nome", Gravacao.resumo(2).tempo > quando and Gravacao.resumo(2).nome == "Outro nome")
	quando = Gravacao.resumo(2).tempo
	var s: Partida = j.tropas.sim
	await _toque(KEY_ESCAPE)
	await _na_janela(j, "SALVAR_E_SAIR")
	await _coluna(j)

	# Do menu só dá para carregar, mudar o nome e apagar
	await _clicar(MOUSE_BUTTON_LEFT, _centro(j.menu.get_node("%Salvas")))
	await process_frame
	_ok("no menu não há o que salvar", g.visible and not _nome_do_lugar(j, 1).editable and j.janela.get_node("%Tabela").get_node("Lugar2").get_child_count() == 2 and j.janela.get_node("%Tabela").get_node("Lugar1").get_child_count() == 0)
	await _no_lugar(j, 2, "CARREGAR")
	await _pronto(j)
	_ok("carrega a partida", not g.visible and not j.menu.visible and j.tropas.sim != s and j.tropas.sim.tempo >= quando and j.tropas.sim.tempo < quando + 2.0)
	Gravacao.apagar(2)
	j.salvar(true)


## Acampamentos e itens, com o herói que restou em campo e cliques de verdade.
func _criaturas(j: Node) -> void:
	var c: Comando = j.comando
	var t: Tropas = j.tropas
	var s := t.sim
	var h := c.meus_herois()[0]
	var a: Simulacao.Acampamento = s.acampamentos.filter(func(q: Simulacao.Acampamento) -> bool: return q.tipo == 0 and q.restam > 0)[0]
	var lobos := s.unidades.values().filter(func(u: Unidade) -> bool: return u.dono == Simulacao.NEUTRO and u.acampamento == s.acampamentos.find(a))
	_ok("acampamentos no mapa", s.acampamentos.size() > 10 and lobos.size() == a.restam)
	var lobo: Unidade = lobos[0]
	_por(s, h, lobo.x, lobo.z + 3.0)
	h.vida = h.vida_max
	c.selecionar([h.id])
	j.camera.pular(Vector2(h.x, h.z))
	await _espera(0.2)
	_passos(j, 5.0)
	await process_frame
	_ok("criatura não provoca nem é atacada sozinha", h.vida == h.vida_max and lobo.vida == lobo.vida_max)
	await _clicar(MOUSE_BUTTON_LEFT, _na_tela(j, lobo))
	await process_frame
	_ok("clique mostra a criatura", _so(c.selecionadas(), lobo) and j.get_node("%Nome").text == "c_wolf" and not j.get_node("%Bolsa").visible)
	c.selecionar([h.id])
	await _clicar(MOUSE_BUTTON_RIGHT, _na_tela(j, lobo))
	_ok("botão direito ataca a criatura", h.ordem.get("t") == "atacar")
	for i in 40:
		h.vida = h.vida_max
		if a.restam:
			var vivo: Unidade = lobos.filter(func(u: Unidade) -> bool: return u.vida > 0.0)[0]
			s.ordenar(h, {t = "atacar", id = vivo.id})
		_passos(j, 2.0)
		if not a.restam:
			break
	_ok("o acampamento cai e deixa um item", a.restam == 0 and s.itens.any(func(q: Simulacao.ItemNoChao) -> bool: return Vector2(q.x - a.x, q.z - a.z).length() < 12.0))
	await process_frame
	for i in s.itens.duplicate():
		s.recolheu.emit(h, i) # some da tela
		s.itens.erase(i)
	h.itens.clear()
	await _espera(0.3)
	await process_frame
	_ok("bolsa vazia não ocupa espaço", not j.get_node("%Bolsa").visible)

	j.get_node("%Item").pressed.emit()
	await process_frame
	var i: Simulacao.ItemNoChao = s.itens.back() # a IA também derruba acampamentos
	_por(s, h, i.x + 3.0, i.z + 2.0)
	j.camera.pular(Vector2(i.x, i.z))
	await _espera(0.2)
	for e in s.perto(i.x, i.z, 12.0): # um rival em cima do item receberia o clique
		if e.dono == Tropas.RIVAL:
			s.matar(e)
	await process_frame
	var p: Vector2 = j.camera.unproject_position(t.no_solo(i.x, i.z) + Tropas.BOLSA)
	_mover(p)
	await process_frame
	await process_frame
	var dica: Control = j.get_node("%DicaDoItem")
	_ok("o ponteiro mostra o item, num texto pequeno", t.item_sobre == i and dica.visible and dica.size.y < 60.0 and dica.size.x < 400.0)
	await _clicar(MOUSE_BUTTON_RIGHT, p)
	_ok("botão direito manda recolher", h.ordem.get("t") == "recolher")
	_passos(j, 5.0)
	await _espera(0.3)
	_ok("o item vai para a bolsa", i not in s.itens and h.itens.size() == 1 and h.itens[0].tipo == i.tipo and j.get_node("%Bolsa").visible and t.item_sobre == null and not dica.visible)

	h.itens.clear()
	h.guardar("potion", 2)
	h.vida = 100.0
	await _toque(KEY_KP_1)
	_ok("teclado numérico usa a poção", h.vida == 350.0 and h.itens[0].cargas == 1)
	await _toque(KEY_KP_1)
	_ok("espera entre um uso e outro", h.itens[0].cargas == 1)
	_passos(j, Item.RECARGA + 0.1)
	await _espera(0.3)
	h.vida = 100.0
	await _clicar(MOUSE_BUTTON_LEFT, _centro(j.get_node("%Bolsa").get_child(0)))
	_ok("clique usa a última e a vaga se esvazia", h.vida == 350.0 and h.itens.is_empty())
	var antes := [s.dano_a_mais(h), h.vida_max]
	for k in ["crown", "claws", "ring", "boots", "heart", "amulet"]:
		h.guardar(k, 0)
	_ok("itens de vestir valem na hora", s.dano_a_mais(h) == antes[0] + 27.0 and h.vida_max == antes[1] + 550.0)
	j.get_node("%Item").pressed.emit()
	i = s.itens.back()
	_por(s, h, i.x, i.z)
	s.ordenar(h, {t = "recolher", id = i.id, x = i.x, z = i.z})
	_passos(j, 2.0)
	_ok("com a bolsa cheia, o item fica no chão", i in s.itens and h.itens.size() == Item.VAGAS)
	h.itens.clear()
	h.guardar("scroll", 1)
	_passos(j, Item.RECARGA)
	await _espera(0.3)
	await _clicar(MOUSE_BUTTON_LEFT, _centro(j.get_node("%Bolsa").get_child(0)))
	_ok("pergaminho cura", h.itens.is_empty())
	c.selecionar([])
	await process_frame
	_itens_do_rival(s)
	await process_frame


## O herói inimigo desvia para pegar um item, não o larga quando o exército marcha e usa o que pegou.
func _itens_do_rival(s: Partida) -> void:
	var ia := s.jogadores[Tropas.RIVAL].ia
	var a := s.acampamentos[0]
	var h := s.criar(Ficha.de("b_%s_altar" % rival).treina[0], Tropas.RIVAL, a.x, a.z) as Heroi
	for e in s.perto(h.x, h.z, 25.0):
		if e != h and not e.f.predio:
			s.matar(e)
	ia._atacada_em = IA.NUNCA # senão a marcha seria para defender a base
	s.itens.clear()
	s.por_item("potion", h.x + 9.0, h.z)
	var so: Array[Unidade] = [h]
	ia._buscar_item(h, so)
	_ok("o herói inimigo vai pegar o item", h.ordem.get("t") == "recolher")
	ia._mandar(so, h.x - 30.0, h.z)
	_ok("e a marcha do exército não o tira de lá", h.ordem.get("t") == "recolher")
	for k in 160:
		if h.itens.is_empty():
			s.passo()
			if h.ordem.get("t") != "recolher":
				ia._buscar_item(h, so)
	_ok("o item vai para a bolsa dele", h.itens.size() == 1 and s.itens.is_empty())
	h.vida = h.vida_max * 0.3
	h.item_volta_em = 0.0
	var antes := h.vida
	var cargas: int = h.itens[0].cargas
	ia._usar_itens(h)
	_ok("e ele bebe a poção quando está ferido", h.vida > antes and (h.itens.is_empty() or h.itens[0].cargas == cargas - 1))
	s.por_item("ring", h.x + 9.0, h.z)
	ia._buscar_item(h, so)
	ia._mandar(so, h.x - 30.0, h.z, "mover", true)
	_ok("ao recuar, ele larga o item", h.ordem.get("t") == "mover")
	s.itens.clear()
	s.matar(h)


func _por(s: Partida, u: Unidade, x: float, z: float) -> void:
	var p := s.caminhos.livre_perto(x, z)
	u.x = p[0]
	u.z = p[1]
	s.ordenar(u, {t = "parar"})


## Ergue pelo cartão a construção de uma posição da lista, com cliques de verdade.
func _obra(j: Node, i: int, tipo: String) -> void:
	var c: Comando = j.comando
	var s: Partida = j.tropas.sim
	await _toque(KEY_Q)
	await _ordem(j, i)
	var onde := Vector2.INF
	for r in range(6, 13):
		for k in 24:
			var p: Vector2 = Partida.alinhar(tipo, j.cenario.base.x + cos(k / 24.0 * TAU) * r, j.cenario.base.y + sin(k / 24.0 * TAU) * r)
			var tela: Vector2 = j.camera.unproject_position(j.tropas.no_solo(p.x, p.y))
			var chao: Vector2 = j.camera.no_relevo(tela)
			if onde == Vector2.INF and Rect2(300, 80, 900, 480).has_point(tela) and Partida.alinhar(tipo, chao.x, chao.y) == p and Lugares.com_folga(s, tipo, Tropas.JOGADOR, p):
				onde = tela
	_mover(onde)
	await process_frame
	await process_frame
	_ok("%s aparece sob o ponteiro" % tipo, c.modo == "erguer" and c._modelo_da_obra != null)
	var n := s.construcoes(Tropas.JOGADOR, tipo).size()
	await _clicar(MOUSE_BUTTON_LEFT, onde)
	await process_frame
	_ok("%s: o clique fecha a lista" % tipo, c.modo == "" and not c.erguendo and c._modelo_da_obra == null)
	for k in 20 * 12:
		if s.construcoes(Tropas.JOGADOR, tipo).size() == n:
			s.passo()
	_ok("%s: a obra começa" % tipo, s.construcoes(Tropas.JOGADOR, tipo).size() == n + 1)


## Dica de cada ordem do cartão, para achar texto sem tradução.
func _textos(j: Node) -> void:
	var c: Comando = j.comando
	var s: Partida = j.tropas.sim
	var sem := {}
	var vistas := 0
	var tipos := s.unidades.values().filter(func(u: Unidade) -> bool: return u.dono == Tropas.JOGADOR)
	for t: String in Ficha.construcoes(povo):
		tipos.append(s.criar_construcao(t, Tropas.JOGADOR, 3, 3))
	for idioma in 3:
		_idioma(idioma)
		for u: Unidade in tipos:
			if not s.unidades.has(u.id):
				continue
			c.selecionar([u.id])
			for lista in [false, true] if u.f.trabalhador or u.f.heroi else [false]:
				c.erguendo = lista and u.f.trabalhador
				c.aprendendo = lista and u.f.heroi
				for b: BotaoOrdem in j.get_node("%Ordens").get_children():
					if b.ordem.is_empty():
						continue
					vistas += 1
					var dica: Control = b._make_custom_tooltip("")
					for r in dica.find_children("*", "Label", true, false):
						for p in r.text.replace("(", " ").replace(")", " ").split(" ", false):
							if "_" in p or "{" in p or (p.length() > 3 and p == p.to_upper() and p.to_lower() != p):
								sem[p] = true
					dica.free()
	c.selecionar([])
	for t: String in Ficha.construcoes(povo):
		var l := s.construcoes(Tropas.JOGADOR, t)
		s.matar(l[-1])
	_ok("dicas sem texto cru (%d vistas)%s" % [vistas, "" if sem.is_empty() else ": " + ", ".join(sem.keys())], sem.is_empty() and vistas > 100)
	await process_frame


func _tropas(j: Node) -> void:
	var c: Comando = j.comando
	var t: Tropas = j.tropas
	var sim := t.sim
	var ja := t.contar(Tropas.JOGADOR)
	var antigas := sim.unidades.keys()
	j.get_node("%Reforcos").pressed.emit()
	j.get_node("%Reforcos").pressed.emit()
	_ok("reforços", t.contar(Tropas.JOGADOR) == ja + 16)
	var meus := sim.unidades.values().filter(func(u: Unidade) -> bool: return u.dono == Tropas.JOGADOR and not u.f.predio)
	var soldados := meus.filter(func(u: Unidade) -> bool: return not u.f.trabalhador)
	var rivais := sim.unidades.values().filter(func(u: Unidade) -> bool: return u.dono == Tropas.RIVAL and not u.f.predio and not u.f.trabalhador)
	j.camera.alvo_dist = 26.0
	j.camera.pular(Vector2(soldados[3].x, soldados[3].z + 3.0))
	await _espera(1.0)
	var presas := soldados.filter(func(u: Unidade) -> bool: return u.id not in antigas and not u.f.voa and sim.caminhos.bloqueado(u.x, u.z))
	_ok("nenhuma tropa nasce dentro de obstáculo", presas.is_empty())

	var arqueira: Unidade = meus.filter(func(u: Unidade) -> bool: return u.tipo == {h = "h_archer", a = "a_archer", o = "t_spear", v = "v_strel"}[povo])[0]
	await _clicar(MOUSE_BUTTON_LEFT, _na_tela(j, arqueira))
	var uma := c.selecionadas()
	_ok("clique seleciona uma", uma.size() == 1)
	# O clique pega quem estiver na frente, que pode ser um herói: o painel mostra o nome e o título dele.
	var nome: String = "%s, %s" % [tr(uma[0].tipo), tr(uma[0].tipo + "_T")] if uma[0].f.heroi else uma[0].tipo
	_ok("painel mostra a tropa (%s, no painel %s)" % [nome, j.get_node("%Nome").text], j.get_node("%Caixa").visible and j.get_node("%Nome").text == nome)
	await _clicar(MOUSE_BUTTON_LEFT, _na_tela(j, uma[0]), false, true)
	_ok("dois cliques pegam o tipo todo", c.selecionadas().size() == meus.filter(func(u: Unidade) -> bool: return u.tipo == uma[0].tipo and c._a_vista(u)).size())
	_botao(MOUSE_BUTTON_LEFT, Vector2(300, 60), true)
	await process_frame
	_mover(Vector2(1580, 640))
	await process_frame
	_botao(MOUSE_BUTTON_LEFT, Vector2(1580, 640), false)
	await process_frame
	_ok("retângulo pega tropas, não construções", c.selecionadas().size() > 10 and c.selecionadas().all(func(u: Unidade) -> bool: return not u.f.predio))
	await _toque(KEY_QUOTELEFT)
	# Conta de novo: quem luta com criaturas pode cair ou invocar.
	soldados = sim.unidades.values().filter(func(u: Unidade) -> bool: return u.dono == Tropas.JOGADOR and not u.f.predio and not u.f.trabalhador)
	_ok("tecla do exército inteiro", c.selecionadas().size() == soldados.size())

	await _toque(KEY_2, "alt")
	await _toque(KEY_ESCAPE)
	_ok("Esc tira a seleção", c.selecionadas().is_empty() and not j.get_node("%Caixa").visible)
	await _toque(KEY_2)
	_ok("grupo guardado e chamado", c.selecionadas().size() == soldados.size())
	_ok("botão do grupo na tela", j.get_node("%Grupos").get_child_count() == 1)
	c.selecionar([arqueira.id])
	await _toque(KEY_5)
	_ok("grupo vazio guarda a seleção", c.do_grupo(5) == [arqueira.id])

	var antes := Vector2(arqueira.x, arqueira.z)
	# Um ponto do chão a uns 4 de distância ou pouco mais, à vista, sem tropa nem painel por cima.
	var destino := Vector2.ZERO
	for i in 60:
		var livre := sim.caminhos.livre_perto(antes.x + cos(i * 0.6) * (3.5 + i * 0.1), antes.y + sin(i * 0.6) * (3.5 + i * 0.1))
		var solo := t.no_solo(livre[0], livre[1])
		destino = j.camera.unproject_position(solo)
		if antes.distance_to(Vector2(livre[0], livre[1])) > 3.0 and not t.apontar(destino) and j.camera.no_relevo(destino).distance_to(Vector2(solo.x, solo.z)) < 1.0 and Rect2(300, 40, 1250, 580).has_point(destino):
			break
	await _clicar(MOUSE_BUTTON_RIGHT, destino)
	_ok("botão direito manda andar", arqueira.ordem.get("t") == "mover")
	await _clicar(MOUSE_BUTTON_RIGHT, _na_tela(j, arqueira), true)
	_ok("Shift enfileira", arqueira.fila.size() == 1)
	var ate := sim.tempo + 1.5 # pelo relógio do jogo, que atrasa num computador ocupado
	var longe := 0.0 # a maior distância, porque a segunda ordem traz a tropa de volta
	while sim.tempo < ate:
		await process_frame
		longe = maxf(longe, antes.distance_to(Vector2(arqueira.x, arqueira.z)))
	_ok("a tropa andou", longe > 1.5)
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
	var bt: Button = j.get_node("%Ordens").get_child(5)
	await _clicar(MOUSE_BUTTON_LEFT, bt.global_position + bt.size / 2.0)
	_ok("botão Parar do painel", arqueira.ordem.is_empty() and c.selecionadas().size() == 1)

	var mm: Control = j.minimapa
	await _clicar(MOUSE_BUTTON_RIGHT, mm.global_position + mm.size * 0.5)
	_ok("ordem pelo minimapa", arqueira.ordem.get("t") == "mover")

	# Um rival bem à vista: ele pode estar caçando criaturas, com uma delas na frente.
	var rival: Unidade = null
	for r: Unidade in rivais:
		if r.vida <= 0.0 or r.escondida:
			continue
		j.camera.pular(Vector2(r.x, r.z))
		await _espera(0.2)
		if t.apontar(_na_tela(j, r)) == r:
			rival = r
			break
	await _clicar(MOUSE_BUTTON_RIGHT, _na_tela(j, rival))
	_ok("botão direito no inimigo ataca", arqueira.ordem.get("t") == "atacar" and sim.pegar(arqueira.ordem.id).dono == Tropas.RIVAL)
	await _clicar(MOUSE_BUTTON_LEFT, _na_tela(j, rival))
	_ok("rival mostra números, sem ordens", c.selecionadas().size() == 1 and not j.get_node("%Ordens").visible)

	# O ataque inimigo precisa chegar à base e a luta precisa ter mortos dos dois lados.
	c.selecionar([])
	var eu := sim.jogadores[Tropas.JOGADOR]
	var ele := sim.jogadores[Tropas.RIVAL]
	var antes_da_luta := t.contar(Tropas.RIVAL)
	j.get_node("%Ataque").pressed.emit()
	_ok("ataque inimigo", t.contar(Tropas.RIVAL) == antes_da_luta + 9 and ele.ia.estado == "atacar")
	_ok("de todos os inimigos", range(1, sim.lados).all(func(i: int) -> bool: return sim.jogadores[i].ia.estado == "atacar"))
	for i in 3:
		j.get_node("%Reforcos").pressed.emit()
	var abates := _abates(sim)
	await _batalha(j, 120.0, "depois do ataque")
	_ok("o ataque chegou e houve luta (%d abates)" % (_abates(sim) - abates), _abates(sim) > abates)
	var caiu := 0
	var eliminados := []
	sim.avisou.connect(func(dono: int, chave: String, dados: Dictionary, _bom: bool) -> void:
		if dono == Tropas.JOGADOR and chave == "ELIMINADO":
			eliminados.append(dados.n))
	for i in 12 * inimigos.length(): # insiste até as bases rivais caírem
		if sim.vencedor >= 0:
			break
		for k in 5:
			j.get_node("%Reforcos").pressed.emit()
		c.todo_o_exercito()
		if caiu == 0 and not ele.vivo:
			caiu = 1
			_ok("um inimigo cai e a partida segue contra o outro", sim.em_disputa and not j.janela.visible and t.contar(Tropas.RIVAL) == 0 and sim.jogadores[2].vivo
				and eliminados == ["POVO_%s_0" % inimigos[0]])
		var alvo: Construcao = (sim.construcoes(Tropas.RIVAL) + sim.construcoes(2))[0]
		sim.ordenar_grupo(c.minhas(), "avancar", alvo.x, alvo.z)
		await _batalha(j, 60.0, "no contra-ataque")
	await process_frame
	if sim.vencedor > 0: # os reforços marcharam e deixaram a base para quem já estava nela
		print("       a base do jogador caiu primeiro, aos %d s" % sim.tempo)
	_ok("a base rival cai e o jogador vence", sim.vencedor == Tropas.JOGADOR and range(1, sim.lados).all(func(i: int) -> bool: return sim.construcoes(i).is_empty() and t.contar(i) == 0))
	_ok("janela de vitória com os números", j.janela.visible and j.janela.get_node("%Titulo").text == "VITORIA" and j.janela.get_node("%Tabela").get_child_count() == 8 + 7 * sim.lados and eu.destruidas > 0)
	_ok("mortos saem da seleção", c.selecionadas().size() == t.selecao.size())
	await _na_janela(j, "CONTINUAR_OLHANDO")
	_ok("dá para continuar olhando", not j.janela.visible and j.camera.ativa)
	j.get_node("%Ataque").pressed.emit()
	_ok("sem base, o rival não ataca", t.contar(Tropas.RIVAL) == 0)


## Do jogador ou, com dois inimigos, de qualquer um: eles podem marchar um contra o outro.
func _abates(s: Partida) -> int:
	return s.jogadores[0].abates if s.lados == 2 else s.jogadores.reduce(func(n: int, l: Jogador) -> int: return n + l.abates, 0)


func _batalha(j: Node, segundos: float, quando: String) -> void:
	var t: Tropas = j.tropas
	var pior := 0.0
	var total := 0.0
	var n := int(20 * segundos)
	for i in n:
		var t0 := Time.get_ticks_usec()
		t.sim.passo()
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		pior = maxf(pior, ms)
		total += ms
	await process_frame
	print("       %d contra %d %s; passo: %.2f ms em média, %.2f no pior" % [t.contar(Tropas.JOGADOR), t.contar(Tropas.RIVAL), quando, total / n, pior])
