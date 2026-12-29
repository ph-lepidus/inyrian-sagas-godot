extends SceneTree
## Fotografa modelos lado a lado, para conferir forma, pintura e movimento sem abrir uma partida.
## Uso: godot --path . -s testes/vitrine.gd -- arquivo.png nome,nome... [angulo] [cor r,g,b] [largura da célula]
## Cada modelo ocupa uma linha: parado, de costas, andando (dois passos) e três momentos do golpe.

const POSES := [[0.0, 0.0, 0.0, 0.0], [PI, 0.0, 0.0, 0.0], [0.6, 0.4, 1.0, 0.0], [0.6, 2.9, 1.0, 0.0], [0.6, 0.0, 0.0, 0.3], [0.6, 0.0, 0.0, 0.5], [-0.9, 0.0, 0.0, 0.5]]


func _init() -> void:
	_rodar.call_deferred()


func _rodar() -> void:
	var a := OS.get_cmdline_user_args()
	var nomes := a[1].split(",")
	var angulo := float(a[2]) if a.size() > 2 else 0.45
	var rgb := (a[3] if a.size() > 3 else "0.17,0.4,0.9").split_floats(",")
	var lado := int(a[4]) if a.size() > 4 else 230
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(16, 16)
	var folha: Image
	for l in nomes.size():
		var predio := nomes[l].begins_with("b_") or nomes[l] == "item" or not FileAccess.file_exists("res://modelos/%s.ossos" % nomes[l])
		var poses := POSES.slice(0, 2) + [[0.6, 0.0, 0.0, 0.0], [-0.8, 0.0, 0.0, 0.0]] if predio else POSES
		if not folha:
			folha = Image.create(lado * poses.size(), lado * nomes.size(), false, Image.FORMAT_RGBA8)
		for c in poses.size():
			var v := SubViewport.new()
			v.size = Vector2i(lado, lado)
			v.own_world_3d = true
			v.msaa_3d = Viewport.MSAA_4X
			v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			root.add_child(v)
			var amb := WorldEnvironment.new()
			amb.environment = Environment.new()
			amb.environment.background_mode = Environment.BG_COLOR
			amb.environment.background_color = Color(0.36, 0.5, 0.28)
			v.add_child(amb)
			var peca := Modelos.criar(nomes[l], Vector3.ZERO, angulo + poses[c][0], Vector3(rgb[0], rgb[1], rgb[2]))
			peca.material_override = Modelos.sem_nevoa(nomes[l])
			peca.set_instance_shader_parameter("movimento", Vector4(poses[c][1], poses[c][2], poses[c][3], 0.2))
			peca.set_instance_shader_parameter("estado", Vector3(5.0 if predio else float(Ficha.de(nomes[l]).estilo), 0.0, 0.0))
			v.add_child(peca)
			var sol := DirectionalLight3D.new()
			v.add_child(sol)
			sol.look_at_from_position(Vector3(0.5, 0.75, 0.6), Vector3.ZERO)
			var caixa := peca.mesh.get_aabb()
			var alto := maxf(caixa.size.y, maxf(caixa.size.x, caixa.size.z)) * 1.15
			var cam := Camera3D.new()
			cam.fov = 24.0
			v.add_child(cam)
			var olho := Vector3(0, caixa.get_center().y, 0)
			cam.look_at_from_position(olho + Vector3(0, alto * 1.1, alto / (2.0 * tan(deg_to_rad(12.0)))), olho)
			for i in 3:
				await RenderingServer.frame_post_draw
			var foto := v.get_texture().get_image()
			foto.convert(Image.FORMAT_RGBA8)
			folha.blit_rect(foto, Rect2i(0, 0, lado, lado), Vector2i(c * lado, l * lado))
			v.queue_free()
	folha.save_png(a[0])
	quit()
