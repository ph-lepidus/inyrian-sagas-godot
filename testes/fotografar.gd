extends SceneTree
## Abre o jogo e guarda imagens de vários pontos, para conferir o visual sem jogar.
## Uso: godot --path . -s testes/fotografar.gd -- pasta [semente] [paisagem,paisagem...] [vista,vista...] [idioma]
## Vistas: perto, base, luta, meio, noite.

var jogo: Node


func _init() -> void:
	_rodar.call_deferred()


func _rodar() -> void:
	var a := OS.get_cmdline_user_args()
	var pasta := a[0]
	var semente := int(a[1]) if a.size() > 1 else 42
	var quais := a[2].split(",") if a.size() > 2 else PackedStringArray(["0", "1", "2", "3"])
	var vistas := a[3].split(",") if a.size() > 3 else PackedStringArray(["perto", "base", "luta", "meio", "noite"])
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1600, 900)
	# Só desenha na hora da foto: sem placa de vídeo, cada quadro custa caro.
	RenderingServer.render_loop_enabled = false
	jogo = load("res://principal.tscn").instantiate()
	root.add_child(jogo)
	jogo._trocar_idioma(int(a[4]) if a.size() > 4 else 0)
	await _pronto()
	root.warp_mouse(Vector2(800, 400)) # longe da borda, que move a câmera
	for q in quais:
		jogo._trocar_paisagem(int(q))
		for v in vistas:
			jogo.gerar(semente) # cada vista parte da mesma situação
			await _pronto()
			await _vista(v)
			jogo.camera.dist = jogo.camera.alvo_dist
			await process_frame
			RenderingServer.render_loop_enabled = true
			for i in 2:
				await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [pasta, q, v], 0.9)
			RenderingServer.render_loop_enabled = false
			print("%s_%s: %d ms desde o início" % [q, v, Time.get_ticks_msec()])
	quit()


func _pronto() -> void:
	while not jogo.camera.ativa:
		await process_frame


func _vista(v: String) -> void:
	var cenario: Cenario = jogo.cenario
	var tropas: Tropas = jogo.tropas
	var comando: Comando = jogo.comando
	jogo.ceu.tempo = 480.0 * 0.65 if v == "noite" else 0.0
	cenario.nomes_visiveis = v == "base"
	jogo.camera.alvo_dist = {perto = 13.0, luta = 20.0, meio = 34.0}.get(v, 27.0)
	jogo.camera.pular(cenario.base + Vector2(0, 3) if v == "noite" else cenario.reuniao)
	if v == "perto":
		comando.selecionar([tropas.sim.unidades.values().filter(func(u: Unidade) -> bool: return u.tipo == "h_volkhv")[0].id])
	elif v == "base":
		comando.todo_o_exercito()
		comando.guardar_grupo(1)
	elif v in ["luta", "meio"]:
		comando.todo_o_exercito()
		tropas.sim.ordenar_grupo(comando.minhas(), "avancar", cenario.acampamento.x, cenario.acampamento.y)
		var baixas := 0
		while baixas < 3 and tropas.sim.tempo < 120.0:
			tropas.sim.passo()
			baixas = 35 - comando.minhas().size() - tropas.contar(Tropas.RIVAL)
		var meio := Vector2.ZERO
		var n := 0
		for u: Unidade in tropas.sim.unidades.values():
			if tropas.sim.em_combate(u):
				meio += Vector2(u.x, u.z)
				n += 1
		jogo.camera.pular(meio / maxi(1, n))
	await create_timer(1.6).timeout
