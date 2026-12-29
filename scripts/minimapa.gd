class_name Minimapa
extends Control
## Mapa pequeno: mostra o relevo, as tropas e o pedaço à vista. Clicar ou arrastar leva a câmera;
## o botão direito dá ordens.

const COR_DO_ACAMPAMENTO := [Color(0.66, 0.88, 0.38), Color(1, 0.84, 0.35), Color(1, 0.84, 0.35), Color(1, 0.6, 0.29), Color(1, 0.35, 0.23)] ## Dos lobos à serpente: quanto mais vermelho, mais forte.

@export var camera: CameraRTS
@export var comando: Comando
@export var tropas: Tropas
var _fundo := TextureRect.new() ## O relevo, com a névoa por cima dele e por baixo dos sinais.
var _arrastando := false
var _alerta := Vector2.ZERO
var _alerta_ate := 0


func _ready() -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/minimapa.gdshader")
	m.set_shader_parameter("nevoa_mapa", tropas.nevoa.imagem)
	_fundo.material = m
	_fundo.show_behind_parent = true
	_fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fundo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(_fundo)
	_fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func montar(d: GeradorMapa.Mapa, paisagem: int) -> void:
	_fundo.texture = ImageTexture.create_from_image(pintar(d, paisagem))


## O relevo visto de cima, um ponto por casa.
static func pintar(d: GeradorMapa.Mapa, paisagem: int) -> Image:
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
	return img


## Círculo que pisca por alguns segundos onde há ataque.
func alertar(p: Vector2) -> void:
	_alerta = p
	_alerta_ate = Time.get_ticks_msec() + 4000


func _process(_dt: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not _fundo.texture:
		return
	var t := get_viewport().get_visible_rect().size
	var k := size / GeradorMapa.N
	if tropas.sim:
		var cores := range(tropas.sim.lados).map(func(dono: int) -> Color: # claras, para aparecer sobre o terreno
			var v := tropas.cor(dono)
			return Color(v.x, v.y, v.z).lightened(0.25))
		var nevoa := tropas.nevoa
		for m: Mina in tropas.sim.minas.values():
			if not nevoa.conhece_mina(m):
				continue
			draw_rect(Rect2(Vector2(m.x, m.z) * k - Vector2(3, 3), Vector2(6, 6)), Color(1.0, 0.82, 0.3))
		for a in tropas.sim.acampamentos:
			if a.restam > 0 and nevoa.explorou(a.x, a.z):
				draw_circle(Vector2(a.x, a.z) * k, 4.5, Color.BLACK)
				draw_circle(Vector2(a.x, a.z) * k, 3.5, COR_DO_ACAMPAMENTO[a.tipo])
		for u: Unidade in tropas.sim.unidades.values():
			if u.escondida or u.dono == Simulacao.NEUTRO or not nevoa.mostra(u):
				continue
			var c: Color = cores[u.dono]
			var lado := Vector2.ONE * (7.0 if u.f.heroi else 4.0 + u.f.lado * 1.4)
			draw_rect(Rect2(Vector2(u.x, u.z) * k - lado / 2.0, lado), Color.WHITE if u.id in tropas.selecao else c)
	if Time.get_ticks_msec() < _alerta_ate:
		draw_arc(_alerta * k, 6.0 + fmod(Time.get_ticks_msec() / 40.0, 14.0), 0, TAU, 24, Color(1, 0.3, 0.2), 2.0)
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
			comando.ordem_automatica(p, null, e.shift_pressed, _mina_em(p))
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


func _mina_em(p: Vector2) -> Mina:
	var m := tropas.sim.mina_perto(p.x, p.y)
	return m if m and tropas.nevoa.conhece_mina(m) and Vector2(m.x, m.z).distance_to(p) < 3.0 else null
