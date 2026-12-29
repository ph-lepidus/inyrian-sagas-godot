extends SceneTree
## Abre o jogo e guarda imagens de vários pontos, para conferir o visual sem jogar.
## Uso: godot --path . -s testes/fotografar.gd -- pasta [semente] [paisagem,paisagem...] [vista,vista...] [idioma] [povos]
## "povos" são duas letras, a do jogador e a do rival, ou três, com dois inimigos: h, a, o ou v.
## Vistas: menu, skirmish (a sala) e ajustes (o painel do menu), continuar (o menu com uma partida salva), salvas e salvas_menu (os lugares para salvar), retomada (a base rival lembrada, depois de salvar e ler), inicio, vila, erguer, dica, mago, muitas, luta, ataque, noite, pausa, config, config_trocada, alta, media, baixa, ajuda, vitoria,
## derrota, altar, heroi, aprender, mira, fera0 a fera4 (um acampamento de cada tipo), caca, itens, longe, bolsa,
## nevoa (o começo), nevoa_rival (tropas à beira da base rival, que já foi vista), nevoa_noite, e uma por habilidade: usa_ e o nome dela.

const Lugares := preload("lugares.gd")

var jogo: Node
var povo := "h"


func _init() -> void:
	_rodar.call_deferred()


func _rodar() -> void:
	var a := OS.get_cmdline_user_args()
	var pasta := a[0]
	var semente := int(a[1]) if a.size() > 1 else 42
	var quais := a[2].split(",") if a.size() > 2 else PackedStringArray(["0", "1", "2", "3"])
	var vistas := a[3].split(",") if a.size() > 3 else PackedStringArray(["inicio", "vila", "erguer", "luta", "ataque", "noite"])
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1600, 900)
	# Só desenha na hora da foto: sem placa de vídeo, cada quadro custa caro.
	RenderingServer.render_loop_enabled = false
	Preferencias.arquivo = "user://testes.cfg"
	Gravacao.arquivo = "user://testes.sav"
	for i in Gravacao.LUGARES + 1:
		Gravacao.apagar(i)
	jogo = load("res://principal.tscn").instantiate()
	root.add_child(jogo)
	Preferencias.mudar("idioma", str(Preferencias.IDIOMAS.keys()[int(a[4]) if a.size() > 4 else 0]))
	Preferencias.mudar("teste", false)
	var povos := a[5] if a.size() > 5 else "hh"
	povo = povos[0]
	Preferencias.escolher("", povos.substr(1), 1)
	Preferencias.mudar("povo", povo)
	await _pronto()
	root.warp_mouse(Vector2(800, 400)) # longe da borda, que move a câmera
	for q in quais:
		Preferencias.mudar("paisagem", int(q))
		for v in vistas:
			jogo.janela.hide()
			if v == "menu" or v == "skirmish" or v == "ajustes":
				await _menu(v)
			else:
				jogo.gerar(semente) # cada vista parte da mesma situação
				await _pronto()
			if not v.begins_with("nevoa") and v not in ["menu", "skirmish", "ajustes", "continuar", "retomada", "salvas_menu"]: # as outras vistas mostram o mapa inteiro
				jogo.tropas.nevoa.ativa = false
				jogo.ceu.fundo_preto = false
			if v.begins_with("salvas"):
				await _salvas(v == "salvas_menu")
			elif v in ["menu", "skirmish", "ajustes"]:
				pass
			elif v in ["continuar", "retomada"]:
				await _guardar(v == "retomada")
			else:
				await _vista(v)
			jogo.camera.dist = jogo.camera.alvo_dist
			await process_frame
			RenderingServer.render_loop_enabled = true
			for i in 2:
				await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/%s_%s_%s.jpg" % [pasta, povos, q, v], 0.9)
			RenderingServer.render_loop_enabled = false
			print("%s_%s: %d ms desde o início" % [q, v, Time.get_ticks_msec()])
	quit()


func _pronto() -> void:
	while jogo.carregando.visible:
		await process_frame


## O menu, com um dos painéis aberto ou só a coluna.
func _menu(v: String) -> void:
	jogo.abrir_menu()
	jogo.menu._mostrar_escolhas()
	jogo.menu.abrir({"skirmish": jogo.menu.sala, "ajustes": jogo.menu.get_node("%PainelAjustes")}.get(v))
	await create_timer(2.0).timeout
	while v == "skirmish" and jogo.menu.sala.get_node("%Fazendo").visible:
		await process_frame


## Vai à beira da base rival, volta ao menu pelo botão de salvar e, se for o caso, continua.
func _guardar(continuar: bool) -> void:
	await _vista("nevoa_rival")
	jogo._sair_para_o_menu()
	await _pronto()
	jogo.menu._mostrar_escolhas()
	if continuar:
		jogo.continuar_partida()
		await _pronto()
	else:
		await create_timer(4.0).timeout


func _salvas(no_menu: bool) -> void:
	await _vista("vila")
	jogo.salvar(true, 1, "Antes do ataque")
	jogo.tropas.sim.tempo = 1507.0
	jogo.salvar(true, 2, "Só com arqueiros, no Difícil!")
	jogo.salvar(true, 4, "Partida 4")
	if no_menu:
		jogo.abrir_menu()
		await _pronto()
		jogo.menu.pediu_partidas.emit()
	else:
		jogo.pausar()
		jogo.janela.partidas(jogo.janela.pausa)
		jogo.janela.find_child("Nome3", true, false).grab_focus()


func _vista(v: String) -> void:
	var cenario: Cenario = jogo.cenario
	var tropas: Tropas = jogo.tropas
	var comando: Comando = jogo.comando
	var s := tropas.sim
	jogo.ceu.tempo = 480.0 * 0.65 if v == "noite" else 0.0
	tropas.nomes_visiveis = v == "vila"
	jogo.camera.alvo_dist = {inicio = 22.0, luta = 24.0, erguer = 24.0, ataque = 26.0}.get(v, 30.0)
	if v == "nevoa":
		_andar(4.0)
		await create_timer(1.0).timeout
		jogo.camera.pular(cenario.base + Vector2(0, 1))
		return
	if v != "inicio":
		_povoar()
		_andar(15.0)
	jogo.camera.pular(cenario.base + Vector2(0, 1))
	comando.selecionar([])
	if v.begins_with("usa_"):
		await _usar(v.trim_prefix("usa_"))
		return
	if v.begins_with("fera"): # uma criatura escolhida
		var a: Simulacao.Acampamento = s.acampamentos.filter(func(q: Simulacao.Acampamento) -> bool: return q.tipo == int(v[4]))[0]
		jogo.camera.alvo_dist = 18.0
		jogo.camera.pular(Vector2(a.x, a.z))
		comando.selecionar([s.perto(a.x, a.z, 6.0).filter(func(u: Unidade) -> bool: return u.dono == Simulacao.NEUTRO)[0].id])
		await create_timer(0.5).timeout
		return
	match v:
		"nevoa_rival", "nevoa_noite":
			if v == "nevoa_noite":
				s.tempo = 480.0 * 0.65
				jogo.ceu.tempo = s.tempo
			var ela := s.construcoes(Tropas.RIVAL, "hall")[0]
			var quem := s.criar(povo + "_worker", Tropas.JOGADOR, ela.x, ela.z + 6.0) # vê a base inteira e volta
			tropas.nevoa.atualizar(s)
			s.unidades.erase(quem.id)
			tropas.figuras[quem.id].no.queue_free()
			tropas.figuras.erase(quem.id)
			for i in 6:
				s.criar(povo + "_" + {h = "druz", a = "blade", o = "grunt", v = "pike"}[povo], Tropas.JOGADOR, ela.x - 5.0 + i * 2.0, ela.z + 14.0)
			for i in 3:
				await create_timer(0.3).timeout
			jogo.camera.alvo_dist = 34.0
			jogo.camera.pular(Vector2(ela.x, ela.z + 7.0))
		"caca": # um herói e reforços contra o acampamento das expansões
			var h := _heroi("", 3)
			cenario.reforcar()
			var a: Simulacao.Acampamento = s.acampamentos.filter(func(q: Simulacao.Acampamento) -> bool: return q.tipo == 1)[0]
			for u: Unidade in s.unidades.values():
				if u.dono == Tropas.JOGADOR and not u.f.predio and not u.f.trabalhador:
					var p := s.caminhos.livre_perto(a.x + randf_range(-2, 2), a.z + 7.0)
					u.x = p[0]
					u.z = p[1]
			comando.selecionar([h.id])
			var todos: Array[Unidade] = []
			todos.assign(s.unidades.values().filter(func(u: Unidade) -> bool: return u.dono == Tropas.JOGADOR and not u.f.predio and not u.f.trabalhador))
			s.ordenar_grupo(todos, "avancar", a.x, a.z)
			_andar(4.0)
			jogo.camera.alvo_dist = 20.0
			jogo.camera.pular(Vector2(a.x, a.z + 2.0))
		"itens", "longe", "bolsa": # a bolsa cheia, e o ponteiro num item do chão ou da bolsa
			var h := _heroi("", 4)
			comando.selecionar([h.id])
			for k in ["potion", "claws", "scroll", "mana", "crown"]:
				h.guardar(k, Item.de(k).cargas)
			s.por_item("scroll" if v == "longe" else "boots", h.x + 3.0, h.z + 1.0)
			s.por_item("heart", h.x - 3.0, h.z + 2.0)
			jogo.camera.alvo_dist = CameraRTS.DIST_MAX if v == "longe" else 20.0
			jogo.camera.pular(Vector2(h.x, h.z))
			await create_timer(1.0).timeout
			var b: Control = jogo.get_node("%Bolsa").get_child(2)
			root.warp_mouse(b.global_position + b.size / 2.0 if v == "bolsa" else jogo.camera.unproject_position(tropas.no_solo(h.x + 3.0, h.z + 1.0) + Vector3(0, 0.4, 0)))
		"inicio":
			comando.selecionar(_meus(povo + "_worker").slice(0, 1))
		"vila", "noite":
			var centro := s.construcoes(Tropas.JOGADOR, "hall")[0]
			for i in 3:
				s.produzir(centro, "tropa", povo + "_worker")
			_andar(4.0)
			comando.selecionar([centro.id])
		"erguer":
			comando.selecionar(_meus(povo + "_worker").slice(0, 3))
			comando.erguendo = true
			comando.preparar_obra("b_%s_magic" % povo)
		"dica": # ponteiro parado sobre a primeira ordem do quartel
			comando.selecionar([s.construcoes(Tropas.JOGADOR, "barr")[0].id])
			await process_frame
			var b: Control = jogo.get_node("%Ordens").get_child(0)
			root.warp_mouse(b.global_position + b.size / 2.0)
		"mago": # a tropa com mais números no painel
			cenario.reforcar()
			comando.selecionar(_meus({h = "h_volkhv", a = "a_mage", o = "o_warlock", v = "v_alch"}[povo]))
		"muitas": # um botão por tipo e três grupos
			cenario.reforcar()
			comando.selecionar(s.unidades.values().filter(func(u: Unidade) -> bool: return u.dono == Tropas.JOGADOR and not u.f.predio).map(func(u: Unidade) -> int: return u.id))
			for n in range(1, 4):
				comando.guardar_grupo(n)
		"luta":
			cenario.reforcar()
			cenario.reforcar()
			comando.todo_o_exercito()
			comando.guardar_grupo(1)
			s.ordenar_grupo(comando.minhas(), "avancar", cenario.base_rival.x, cenario.base_rival.y)
			while not s.construcoes(Tropas.RIVAL).any(func(b: Construcao) -> bool: return b.pronta() and b.vida < b.vida_max * 0.55) and s.tempo < 260.0:
				s.passo()
			jogo.camera.pular(cenario.base_rival)
		"ataque":
			cenario.reforcar()
			cenario.atacar()
			comando.todo_o_exercito()
			while not s.construcoes(Tropas.JOGADOR).any(func(b: Construcao) -> bool: return b.pronta() and b.vida < b.vida_max) and s.tempo < 260.0:
				s.passo()
		"altar": # um herói caído, outro à espera, e o ponteiro sobre o segundo
			var altar := s.construcoes(Tropas.JOGADOR, "altar")[0]
			s.jogadores[0].nivel = 2
			s.matar(_heroi(altar.f.treina[0], 3))
			_andar(1.0)
			comando.selecionar([altar.id])
			await process_frame
			var b: Control = jogo.get_node("%Ordens").get_child(1)
			root.warp_mouse(b.global_position + b.size / 2.0)
		"heroi", "aprender", "mira":
			var h := _heroi("", 6)
			var outro := _heroi("", 3, 1)
			var com_alvo := func(k: String) -> bool: return Habilidade.de(k).modo in ["ponto", "alvo"]
			if v == "mira" and not h.f.habilidades.any(com_alvo): # Grukh não mira em nada
				h = outro
			cenario.reforcar()
			comando.selecionar([h.id])
			comando.aprendendo = v == "aprender"
			jogo.camera.pular(Vector2(h.x, h.z))
			await process_frame
			var b: Control = jogo.get_node("%Ordens").get_child(0)
			if v == "mira":
				comando.usar(h.f.habilidades.filter(com_alvo)[0], false)
			else:
				root.warp_mouse(b.global_position + b.size / 2.0)
		"pausa":
			jogo.pausar()
		"config":
			jogo.pausar()
			jogo.janela.configuracoes(jogo.janela.pausa)
		"config_trocada":
			Teclas.carregar({c0 = KEY_A, c4 = KEY_Q, base = KEY_BACKSPACE, exercito = KEY_KP_ENTER, barras = KEY_CTRL, cima = KEY_W, c1 = KEY_UP})
			jogo.pausar()
			jogo.janela.configuracoes(jogo.janela.pausa)
			jogo.janela._teclas.ocioso.pressed.emit()
		"alta", "media", "baixa":
			Preferencias.mudar("qualidade", ["alta", "media", "baixa"].find(v))
			jogo._mudar_qualidade()
			jogo.camera.alvo_dist = 22.0
		"ajuda":
			jogo.pausar()
			jogo.janela.ajuda(jogo.janela.pausa)
		"eliminado": # o segundo inimigo cai e o primeiro continua
			_andar(400.0)
			for b in s.construcoes(2):
				s.matar(b)
			_andar(1.0)
		"vitoria", "derrota":
			_andar(400.0)
			for i in range(1, s.lados) if v == "vitoria" else [Tropas.JOGADOR]:
				for b in s.construcoes(i):
					s.matar(b)
			_andar(2.0)
	await create_timer(1.6).timeout


## Um herói do jogador na frente da base, no nível pedido e com tudo o que pode ter aprendido.
func _heroi(tipo: String, nivel: int, qual := 0) -> Heroi:
	var s: Partida = jogo.tropas.sim
	if not tipo:
		tipo = Ficha.de("b_%s_altar" % povo).treina[qual]
	var p := s.caminhos.livre_perto(jogo.cenario.base.x + qual * 2.0, jogo.cenario.base.y + 8.0)
	var h := s.criar(tipo, Tropas.JOGADOR, p[0], p[1]) as Heroi
	h.giro = 0.0
	s.ganhar_experiencia(h, Habilidade.experiencia(nivel - 1))
	for i in [3, 0, 1, 2, 0, 1]:
		h.aprender(h.f.habilidades[i])
	if qual:
		h.pontos += 1
	h.mana = h.mana_max
	return h


## Fotografa uma habilidade no meio do efeito, com inimigos na frente.
func _usar(k: String) -> void:
	var s: Partida = jogo.tropas.sim
	var altar := Ficha.de("b_%s_altar" % povo).treina
	var h := _heroi("", 6, 0 if k in Ficha.de(altar[0]).habilidades else 1)
	var perto := Habilidade.de(k).modo == "propria"
	var alvo: Unidade
	for i in 8:
		alvo = s.criar("h_druz", Tropas.RIVAL, h.x + (i % 4 - 1.5) * 1.5, h.z + (2.0 if perto else 5.0) + i / 4)
		s.ordenar(alvo, {t = "manter"})
	for i in 4:
		s.ordenar(s.criar(povo + "_" + {h = "archer", a = "archer", o = "grunt", v = "strel"}[povo], Tropas.JOGADOR, h.x + (i - 1.5) * 1.5, h.z - 2.0), {t = "manter"})
	jogo.camera.alvo_dist = 20.0
	jogo.camera.pular(Vector2(h.x, h.z + 2.0))
	jogo.comando.selecionar([h.id])
	await create_timer(1.0).timeout
	s.usar_habilidade(h, k, alvo.x if not perto else h.x, alvo.z if not perto else h.z, alvo)
	await create_timer({blizzard = 2.0, embers = 2.0, volley = 1.5, vsmoke = 2.0, vbomb = 2.0, starfall = 1.3, fury = 1.0, whirl = 1.0, umbral = 0.2, vfalc = 0.8, eclipse = 0.8}.get(k, 0.25)).timeout


func _meus(tipo: String) -> Array:
	return jogo.tropas.sim.unidades.values().filter(func(u: Unidade) -> bool: return u.dono == Tropas.JOGADOR and u.tipo == tipo).map(func(u: Unidade) -> int: return u.id)


func _andar(segundos: float) -> void:
	for i in int(segundos * 20.0):
		jogo.tropas.sim.passo()


## Põe todos para trabalhar e ergue algumas construções; a última fica pela metade.
func _povoar() -> void:
	var c: Cenario = jogo.cenario
	var s: Partida = jogo.tropas.sim
	for i in 4:
		c.dar_recursos()
	var gente := _meus(povo + "_worker").map(func(i: int) -> Unidade: return s.pegar(i))
	for papel in ["barr", "house", "altar", "forge", "tower"]:
		var tipo := "b_%s_%s" % [povo, papel]
		var p := Lugares.achar(s, tipo, Tropas.JOGADOR, c.base)
		s.ordenar(gente.pop_back(), {t = "construir", tipo = tipo, x = p.x, z = p.y})
		_andar(8.0) # a próxima só procura lugar depois que esta começou
