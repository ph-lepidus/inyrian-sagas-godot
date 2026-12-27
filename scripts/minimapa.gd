class_name Minimapa
extends Control
## Mapa pequeno: mostra o relevo, as tropas e o pedaço à vista. Clicar ou arrastar leva a câmera;
## o botão direito dá ordens.

@export var camera: CameraRTS
@export var comando: Comando
@export var tropas: Tropas
var _fundo: ImageTexture
var _arrastando := false


func montar(d: GeradorMapa.Mapa, paisagem: int) -> void:
	const N := GeradorMapa.N
	var p := Paisagens.LISTA[paisagem]
	var img := Image.create_empty(N, N, false, Image.FORMAT_RGB8)
	for z in N:
		for x in N:
			var v := z * GeradorMapa.V + x
			var h := d.alturas[v]
			var c := Paisagens.rgb(p.cores[1])
			if h < -0.2: c = Paisagens.rgb(p.agua_funda if h < -0.6 else p.agua_rasa)
			elif d.bloqueio[z * N + x] == -1: c = Paisagens.rgb(p.cores[3])
			elif d.arvores[z * N + x]: c = Paisagens.rgb(p.cores[5]) * 0.8
			elif d.estrada[v] > 0.45: c = Paisagens.rgb(p.cores[2])
			c *= 0.8 + clampf(h, 0.0, 4.0) * 0.08
			img.set_pixel(x, z, Color(c.x, c.y, c.z))
	for m in d.minas + d.expansoes + d.meios + [[N / 2.0, N / 2.0]]:
		img.fill_rect(Rect2i(int(m[0]) - 1, int(m[1]) - 1, 3, 3), Color(1.0, 0.82, 0.3))
	for i in 3:
		img.fill_rect(Rect2i(int(d.bases[i][0]) - 2, int(d.bases[i][1]) - 2, 5, 5), Color(0.35, 0.6, 1.0) if i == 0 else Color(0.9, 0.9, 0.9))
	_fundo = ImageTexture.create_from_image(img)


func _process(_dt: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not _fundo:
		return
	draw_texture_rect(_fundo, Rect2(Vector2.ZERO, size), false)
	var t := get_viewport().get_visible_rect().size
	var k := size / GeradorMapa.N
	if tropas.sim:
		for u: Unidade in tropas.sim.unidades.values():
			var c := Color(0.45, 0.75, 1) if u.dono == Tropas.JOGADOR else Color(1, 0.25, 0.2)
			var lado := Vector2(4, 4)
			draw_rect(Rect2(Vector2(u.x, u.z) * k - lado / 2.0, lado), Color.WHITE if u.id in tropas.selecao else c)
	var pts := PackedVector2Array()
	for c in [Vector2.ZERO, Vector2(t.x, 0), t, Vector2(0, t.y), Vector2.ZERO]:
		pts.append(camera.no_chao(c) * k)
	draw_polyline(pts, Color.WHITE, 1.5)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.79, 0.62, 0.3), false, 2.0)


func _gui_input(e: InputEvent) -> void:
	if not camera.ativa:
		return
	if e is InputEventMouseButton and e.pressed:
		var p: Vector2 = (e.position / size * GeradorMapa.N).clamp(Vector2.ONE, Vector2.ONE * (GeradorMapa.N - 1.01))
		if e.button_index == MOUSE_BUTTON_RIGHT:
			comando.ordem_automatica(p, null, e.shift_pressed)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if comando.modo:
				comando.ordem_do_modo(p, null, e.shift_pressed)
			else:
				_arrastando = true
				camera.pular(p)
		accept_event()
	elif e is InputEventMouseButton:
		_arrastando = false
	elif e is InputEventMouseMotion and _arrastando:
		camera.pular(e.position / size * GeradorMapa.N)
		accept_event()
