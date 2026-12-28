extends SceneTree
## Abre o jogo e guarda imagens de vários pontos, para conferir o visual sem jogar.
## Uso: godot --path . -s testes/fotografar.gd -- pasta [semente] [paisagem,paisagem...] [vista,vista...] [idioma] [povos]
## "povos" são duas letras, a do jogador e a do rival: h, a, o ou v.
## Vistas: menu, inicio, vila, erguer, dica, mago, muitas, luta, ataque, noite, pausa, ajuda, vitoria, derrota.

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
	jogo = load("res://principal.tscn").instantiate()
	root.add_child(jogo)
	Preferencias.mudar("idioma", str(Preferencias.IDIOMAS.keys()[int(a[4]) if a.size() > 4 else 0]))
	Preferencias.mudar("teste", false)
	var povos := a[5] if a.size() > 5 else "hh"
	povo = povos[0]
	Preferencias.mudar("povo", povo)
	Preferencias.mudar("rival", povos[1])
	await _pronto()
	root.warp_mouse(Vector2(800, 400)) # longe da borda, que move a câmera
	for q in quais:
		Preferencias.mudar("paisagem", int(q))
		for v in vistas:
			jogo.gerar(semente, v != "menu") # cada vista parte da mesma situação
			await _pronto()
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


func _vista(v: String) -> void:
	if v == "menu":
		jogo.menu._mostrar_escolhas()
		await create_timer(6.0).timeout
		return
	var cenario: Cenario = jogo.cenario
	var tropas: Tropas = jogo.tropas
	var comando: Comando = jogo.comando
	var s := tropas.sim
	jogo.ceu.tempo = 480.0 * 0.65 if v == "noite" else 0.0
	tropas.nomes_visiveis = v == "vila"
	jogo.camera.alvo_dist = {inicio = 22.0, luta = 24.0, erguer = 24.0, ataque = 26.0}.get(v, 30.0)
	if v != "inicio":
		_povoar()
		_andar(15.0)
	jogo.camera.pular(cenario.base + Vector2(0, 1))
	comando.selecionar([])
	match v:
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
		"pausa":
			jogo.pausar()
		"ajuda":
			jogo.pausar()
			jogo.janela.ajuda(jogo.janela.pausa)
		"vitoria", "derrota":
			_andar(400.0)
			for b in s.construcoes(Tropas.RIVAL if v == "vitoria" else Tropas.JOGADOR):
				s.matar(b)
			_andar(2.0)
	await create_timer(1.6).timeout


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
	for papel in ["barr", "house", "forge", "tower"]:
		var tipo := "b_%s_%s" % [povo, papel]
		var p := Lugares.achar(s, tipo, Tropas.JOGADOR, c.base)
		s.ordenar(gente.pop_back(), {t = "construir", tipo = tipo, x = p.x, z = p.y})
		_andar(8.0) # a próxima só procura lugar depois que esta começou
