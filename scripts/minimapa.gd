class_name Minimapa
extends Control
## Mapa pequeno: mostra o relevo e o pedaço à vista. Clicar ou arrastar leva a câmera.

@export var camera: CameraRTS
var _fundo: ImageTexture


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
	var pts := PackedVector2Array()
	for c in [Vector2.ZERO, Vector2(t.x, 0), t, Vector2(0, t.y), Vector2.ZERO]:
		pts.append(camera.no_chao(c) * k)
	draw_polyline(pts, Color.WHITE, 1.5)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.79, 0.62, 0.3), false, 2.0)


func _gui_input(e: InputEvent) -> void:
	var clique: bool = e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT
	var arrasto: bool = e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT
	if camera.ativa and (clique or arrasto):
		camera.pular(e.position / size * GeradorMapa.N)
		accept_event()
