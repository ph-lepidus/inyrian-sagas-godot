extends SceneTree
## Abre o jogo e guarda imagens de vários pontos, para conferir o visual sem jogar.
## Uso: godot --path . -s testes/fotografar.gd -- pasta [semente] [paisagem,paisagem...]

func _init() -> void:
	_rodar.call_deferred()


func _rodar() -> void:
	var a := OS.get_cmdline_user_args()
	var pasta := a[0]
	var semente := int(a[1]) if a.size() > 1 else 42
	var quais := a[2].split(",") if a.size() > 2 else PackedStringArray(["0", "1", "2", "3"])
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1600, 900)
	# Só desenha na hora da foto: sem placa de vídeo, cada quadro custa caro.
	RenderingServer.render_loop_enabled = false
	var jogo: Node = load("res://principal.tscn").instantiate()
	root.add_child(jogo)
	while not jogo.camera.ativa:
		await process_frame
	jogo.gerar(semente)
	while not jogo.camera.ativa:
		await process_frame
	jogo.camera.ativa = false
	for q in quais:
		jogo._trocar_paisagem(int(q))
		var b := Vector2(jogo._dados.bases[0][0], jogo._dados.bases[0][1] + 1.5)
		var vistas := {perto = [b + Vector2(0, 3), 13.0, 0.0], base = [b, 27.0, 0.0], meio = [Vector2(jogo._dados.meios[0][0], jogo._dados.meios[0][1]), 40.0, 0.0]}
		if q == quais[0]:
			vistas.noite = [b, 27.0, 480.0 * 0.65]
		for v in vistas:
			jogo.ceu.tempo = vistas[v][2]
			jogo.mostruario.nomes_visiveis = v == "perto"
			jogo.camera.pular(vistas[v][0])
			jogo.camera.dist = vistas[v][1]
			jogo.camera.posicionar()
			await process_frame
			RenderingServer.render_loop_enabled = true
			for i in 2:
				await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [pasta, q, v], 0.9)
			RenderingServer.render_loop_enabled = false
			print("%s_%s: %d ms desde o início" % [q, v, Time.get_ticks_msec()])
	quit()
