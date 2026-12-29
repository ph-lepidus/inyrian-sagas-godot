class_name CameraRTS
extends Camera3D
## Câmera de estratégia: setas, borda da tela, arrastar com o botão do meio e roda.
## Os números são os de camUpd, em view.js, do jogo web.

const DIST_MIN := 12.0
const DIST_MAX := 40.0
const BORDA := 8.0 ## Largura da faixa da tela que move a câmera, em pixels.

@export var mapa: MapaVisual
var alvo := Vector2(64, 64) ## Ponto do chão (x, z) para onde a câmera vai.
var alvo_dist := 25.0
var centro := Vector2(64, 64) ## Ponto do chão em que ela está agora.
var dist := 25.0
var ativa := false
var _arrastando := false
var _dentro := true
var _tremor := 0.0 ## Quanto a câmera ainda balança.


func _ready() -> void:
	fov = rad_to_deg(0.8)
	near = 0.5
	far = 400.0


func _notification(o_que: int) -> void:
	if o_que == NOTIFICATION_WM_MOUSE_EXIT or o_que == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_dentro = false
		_arrastando = false
	elif o_que == NOTIFICATION_WM_MOUSE_ENTER or o_que == NOTIFICATION_APPLICATION_FOCUS_IN:
		_dentro = true


func pular(p: Vector2) -> void:
	alvo = p
	_limitar()
	centro = alvo


## Balanço de um golpe forte em um ponto do chão. De longe, sente-se menos.
func tremer(p: Vector2, forca: float) -> void:
	var longe := p.distance_to(centro)
	if ativa and longe < 28.0:
		_tremor = maxf(_tremor, forca * (1.0 - longe / 28.0))


func _limitar() -> void:
	alvo = alvo.clamp(Vector2(6, 6), Vector2(GeradorMapa.N - 6, GeradorMapa.N - 2))
	alvo_dist = clampf(alvo_dist, DIST_MIN, DIST_MAX)


func _unhandled_input(e: InputEvent) -> void:
	if not ativa:
		return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_MIDDLE:
			_arrastando = e.pressed
		elif e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var passo: float = 0.11 * (e.factor if e.factor > 0.0 else 1.0)
			alvo_dist *= exp(-passo if e.button_index == MOUSE_BUTTON_WHEEL_UP else passo)
			_limitar()
	elif e is InputEventMouseMotion and _arrastando:
		var k := dist / get_viewport().get_visible_rect().size.y * 1.1
		alvo -= Vector2(e.relative.x, e.relative.y * 1.25) * k
		_limitar()
		centro = alvo


func _process(dt: float) -> void:
	if not ativa:
		return
	var d := Vector2(int(Teclas.segurando("direita")) - int(Teclas.segurando("esquerda")), int(Teclas.segurando("baixo")) - int(Teclas.segurando("cima")))
	if _dentro and not _arrastando and get_window().has_focus():
		var m := get_viewport().get_mouse_position()
		var t := get_viewport().get_visible_rect().size
		if m.x < BORDA: d.x = -1
		elif m.x > t.x - BORDA: d.x = 1
		if m.y < BORDA: d.y = -1
		elif m.y > t.y - BORDA: d.y = 1
	alvo += d * dist * 1.25 * dt
	_limitar()
	var f := 1.0 - pow(0.0001, dt)
	centro += (alvo - centro) * f
	dist += (alvo_dist - dist) * f * 0.8
	posicionar()
	if _tremor > 0.01:
		position += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * _tremor * 0.25
		_tremor *= pow(0.02, dt)
	else:
		_tremor = 0.0


func posicionar() -> void:
	var incl := lerpf(0.8, 1.02, smoothstep(12.0, 34.0, dist)) # de longe, olha mais de cima
	var y := 1.0 + maxf(0.0, mapa.altura(centro.x, centro.y) - 1.0) * 0.3
	look_at_from_position(Vector3(centro.x, y + sin(incl) * dist, centro.y + cos(incl) * dist), Vector3(centro.x, y, centro.y))


## Ponto do nível do chão sob um ponto da tela, ou o mais longe possível se ele mirar o horizonte.
func no_chao(tela: Vector2) -> Vector2:
	var o := project_ray_origin(tela)
	var d := project_ray_normal(tela)
	var p := o + d * (-o.y / d.y if d.y < -0.01 else 200.0)
	return Vector2(p.x, p.z)


## Ponto do relevo sob um ponto da tela, ou Vector2.INF se o ponteiro mira o céu.
func no_relevo(tela: Vector2) -> Vector2:
	var o := project_ray_origin(tela)
	var d := project_ray_normal(tela)
	if d.y >= -0.01:
		return Vector2.INF
	var p := o + d * maxf(0.0, (8.0 - o.y) / d.y)
	for i in 400:
		if p.y <= maxf(mapa.altura(p.x, p.z), MapaVisual.NIVEL_AGUA):
			return Vector2(p.x, p.z).clamp(Vector2.ONE, Vector2.ONE * (GeradorMapa.N - 1.01))
		p += d * 0.15
	return Vector2.INF
