class_name Comando
extends Control
## Seleção, grupos e ordens. O comportamento segue ui.js, do jogo web.

signal selecao_mudou
signal modo_mudou

const MAXIMO := 40
const VERDE := Color(0.3, 1, 0.35)
const VERMELHO := Color(1, 0.25, 0.15)
const AZUL := Color(0.3, 0.8, 1)

@export var tropas: Tropas
@export var efeitos: Efeitos
@export var camera: CameraRTS

var modo := "": ## Ordem que espera um clique: avancar, patrulhar ou nenhuma.
	set(v):
		if v != modo:
			modo = v
			Input.set_default_cursor_shape(Input.CURSOR_CROSS if v else Input.CURSOR_ARROW)
			modo_mudou.emit()
var grupos := {} ## Número de 1 a 9 -> ids.
var _inicio := Vector2.INF ## Onde o retângulo de seleção começou.
var _fim := Vector2.ZERO
var _ultimo_grupo := 0
var _hora_grupo := 0


func comecar() -> void:
	grupos.clear()
	_inicio = Vector2.INF
	modo = ""
	selecionar([])
	tropas.sim.morreu.connect(func(_u: Unidade) -> void: selecao_mudou.emit())


# ---- seleção ----

func selecionar(ids: Array) -> void:
	var l: Array[int] = []
	for id: int in ids:
		if id not in l and tropas.sim.pegar(id) and l.size() < MAXIMO:
			l.append(id)
	tropas.selecao = l
	if minhas().is_empty():
		modo = ""
	selecao_mudou.emit()


func selecionadas() -> Array[Unidade]:
	var l: Array[Unidade] = []
	for id in tropas.selecao:
		var u := tropas.sim.pegar(id)
		if u:
			l.append(u)
	return l


## Só as do jogador: uma tropa rival pode ser selecionada para ver os números, mas não obedece.
func minhas() -> Array[Unidade]:
	return selecionadas().filter(func(u: Unidade) -> bool: return u.dono == Tropas.JOGADOR)


func todo_o_exercito() -> void:
	selecionar(_ids(tropas.sim.unidades.values().filter(func(u: Unidade) -> bool: return u.dono == Tropas.JOGADOR and not u.f.trabalhador)))


func _ids(us: Array) -> Array:
	return us.map(func(u: Unidade) -> int: return u.id)


func _clique(p: Vector2, somar: bool, do_mesmo_tipo: bool) -> void:
	var u := tropas.apontar(p)
	if not u:
		if not somar:
			selecionar([])
		return
	var meu := u.dono == Tropas.JOGADOR
	var atuais := _ids(minhas()) if somar and meu else []
	if do_mesmo_tipo and meu:
		selecionar(atuais + _ids(tropas.na_area(get_viewport_rect()).filter(func(o: Unidade) -> bool: return o.tipo == u.tipo)))
	elif u.id in atuais:
		atuais.erase(u.id)
		selecionar(atuais)
	else:
		selecionar(atuais + [u.id])


func _retangulo(r: Rect2, somar: bool) -> void:
	var l: Array = tropas.na_area(r)
	var soldados := l.filter(func(u: Unidade) -> bool: return not u.f.trabalhador)
	if soldados: # havendo soldados, os trabalhadores ficam de fora
		l = soldados
	selecionar((_ids(minhas()) if somar else []) + _ids(l))


# ---- grupos ----

func do_grupo(n: int) -> Array:
	return grupos.get(n, []).filter(func(id: int) -> bool: return tropas.sim.pegar(id) != null)


func guardar_grupo(n: int) -> void:
	var l := _ids(minhas())
	if l:
		grupos[n] = l
		selecao_mudou.emit()


## Seleciona o grupo; duas vezes seguidas também leva a câmera. Vazio, guarda a seleção nele.
func chamar_grupo(n: int) -> void:
	var l := do_grupo(n)
	if l.is_empty():
		guardar_grupo(n)
		return
	selecionar(l)
	if _ultimo_grupo == n and Time.get_ticks_msec() - _hora_grupo < 400:
		var u := tropas.sim.pegar(l[0])
		camera.pular(Vector2(u.x, u.z))
	_ultimo_grupo = n
	_hora_grupo = Time.get_ticks_msec()


# ---- ordens ----

func parar() -> void:
	modo = ""
	for u in minhas():
		tropas.sim.ordenar(u, {t = "parar"})


func manter() -> void:
	modo = ""
	for u in minhas():
		tropas.sim.ordenar(u, {t = "manter"})


func escolher(qual: String) -> void:
	if not minhas().is_empty():
		modo = "" if modo == qual else qual


## Botão direito: ataca, segue ou anda, conforme o que está sob o ponteiro. "e" é a tropa apontada.
func ordem_automatica(chao: Vector2, e: Unidade, na_fila: bool) -> void:
	var us := minhas()
	if us.is_empty() or chao == Vector2.INF:
		return
	if e and e.dono != Tropas.JOGADOR:
		_todas(us, {t = "atacar", id = e.id}, na_fila)
		_sinal(Vector2(e.x, e.z), VERMELHO)
	elif e and e.id not in tropas.selecao:
		_todas(us, {t = "seguir", id = e.id}, na_fila)
		_sinal(Vector2(e.x, e.z), VERDE)
	else:
		tropas.sim.ordenar_grupo(us, "mover", chao.x, chao.y, na_fila)
		_sinal(chao, VERDE)


## Clique que completa a ordem escolhida no painel ou no teclado.
func ordem_do_modo(chao: Vector2, e: Unidade, na_fila: bool) -> void:
	var us := minhas()
	if us and chao != Vector2.INF:
		if modo == "avancar" and e and e.dono != Tropas.JOGADOR:
			_todas(us, {t = "atacar", id = e.id}, na_fila)
		else:
			tropas.sim.ordenar_grupo(us, modo, chao.x, chao.y, na_fila)
		_sinal(chao, VERMELHO if modo == "avancar" else AZUL)
	if not na_fila:
		modo = ""


func _todas(us: Array[Unidade], o: Dictionary, na_fila: bool) -> void:
	for u in us:
		tropas.sim.ordenar(u, o.duplicate(), na_fila)


func _sinal(p: Vector2, cor: Color) -> void:
	efeitos.ordem(tropas.no_solo(p.x, p.y), cor)


# ---- entrada ----

func _process(_dt: float) -> void:
	if not camera.ativa:
		return
	tropas.todas_as_barras = Input.is_key_pressed(KEY_ALT)
	var m := get_viewport().get_mouse_position()
	var u := tropas.apontar(m) if _inicio == Vector2.INF and get_viewport().gui_get_hovered_control() == null else null
	tropas.sobre = u.id if u else 0


func _draw() -> void:
	if _arrastando():
		var r := Rect2(_inicio, _fim - _inicio).abs()
		draw_rect(r, Color(0.35, 1, 0.4, 0.12))
		draw_rect(r, Color(0.35, 1, 0.4, 0.9), false, 1.5)


func _arrastando() -> bool:
	return _inicio != Vector2.INF and _inicio.distance_to(_fim) > 8.0


## O fim do arrasto vale mesmo que o botão seja solto sobre o painel.
func _input(e: InputEvent) -> void:
	if _inicio == Vector2.INF:
		return
	if e is InputEventMouseMotion:
		_fim = e.position
		queue_redraw()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
		_fim = e.position
		if _arrastando():
			_retangulo(Rect2(_inicio, _fim - _inicio).abs(), e.shift_pressed)
		_inicio = Vector2.INF
		queue_redraw()


func _unhandled_input(e: InputEvent) -> void:
	if not camera.ativa:
		return
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT:
			if modo:
				ordem_do_modo(camera.no_relevo(e.position), tropas.apontar(e.position), e.shift_pressed)
			else:
				_clique(e.position, e.shift_pressed, e.double_click or e.ctrl_pressed)
				_inicio = e.position
				_fim = e.position
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			if modo:
				modo = ""
			else:
				ordem_automatica(camera.no_relevo(e.position), tropas.apontar(e.position), e.shift_pressed)
	elif e is InputEventKey and e.pressed and not e.echo:
		_tecla(e)


func _tecla(e: InputEventKey) -> void:
	# Pela posição no teclado, porque com Shift o número vira outro símbolo.
	var n: int = e.physical_keycode - KEY_0
	if n >= 1 and n <= 9:
		if e.ctrl_pressed or e.alt_pressed or e.shift_pressed:
			guardar_grupo(n)
		else:
			chamar_grupo(n)
		return
	if e.physical_keycode == KEY_QUOTELEFT:
		todo_o_exercito()
		return
	if e.ctrl_pressed or e.alt_pressed:
		return
	match e.keycode:
		KEY_A: escolher("avancar")
		KEY_S: parar()
		KEY_D: manter()
		KEY_F: escolher("patrulhar")
		KEY_ESCAPE:
			if modo:
				modo = ""
			else:
				selecionar([])
