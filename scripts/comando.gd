class_name Comando
extends Control
## Seleção, grupos, ordens e escolha do lugar das obras. O comportamento segue ui.js, do jogo web.

signal selecao_mudou
signal modo_mudou
signal pediu_pausa
signal apertou_ordem(i: int, shift: bool) ## Tecla de uma posição do cartão.

const MAXIMO := 40
const VERDE := Color(0.3, 1, 0.35)
const VERMELHO := Color(1, 0.25, 0.15)
const AZUL := Color(0.3, 0.8, 1)

@export var tropas: Tropas
@export var efeitos: Efeitos
@export var camera: CameraRTS

const AMARELO := Color(1, 0.85, 0.3)

var modo := "": ## Ordem que espera um clique: avancar, patrulhar, reparar, erguer ou nenhuma.
	set(v):
		if v != modo:
			modo = v
			Input.set_default_cursor_shape(Input.CURSOR_CROSS if v else Input.CURSOR_ARROW)
			modo_mudou.emit()
var erguendo := false: ## Lista de construções aberta no cartão de ordens.
	set(v):
		erguendo = v
		if not v and modo == "erguer":
			modo = ""
		modo_mudou.emit()
var obra := "" ## Construção que espera o clique do lugar.
var _modelo_da_obra: MeshInstance3D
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
	tropas.sim.terminou_construcao.connect(func(_b: Construcao) -> void: selecao_mudou.emit())


# ---- seleção ----

func selecionar(ids: Array) -> void:
	var l: Array[int] = []
	for id: int in ids:
		if id not in l and tropas.sim.pegar(id) and l.size() < MAXIMO:
			l.append(id)
	tropas.selecao = l
	tropas.mina_escolhida = null
	modo = ""
	erguendo = false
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


## Tropas do jogador selecionadas, sem as construções.
func minhas_tropas() -> Array[Unidade]:
	return minhas().filter(func(u: Unidade) -> bool: return not u.f.predio)


func trabalhadores() -> Array[Unidade]:
	return minhas().filter(func(u: Unidade) -> bool: return u.f.trabalhador)


func ociosos() -> Array[Unidade]:
	var l: Array[Unidade] = []
	for u: Unidade in tropas.sim.unidades.values():
		if u.dono == Tropas.JOGADOR and u.f.trabalhador and u.ordem.is_empty() and u.ultima_coleta.is_empty():
			l.append(u)
	return l


## Seleciona o próximo trabalhador parado e leva a câmera até ele.
func proximo_ocioso() -> void:
	var l := _ids(ociosos())
	if l.is_empty():
		return
	var i := l.find(tropas.selecao[0]) if tropas.selecao else -1
	selecionar([l[(i + 1) % l.size()]])
	var u := selecionadas()[0]
	camera.pular(Vector2(u.x, u.z))


func todo_o_exercito() -> void:
	selecionar(_ids(tropas.sim.unidades.values().filter(func(u: Unidade) -> bool: return u.dono == Tropas.JOGADOR and not u.f.trabalhador and not u.f.predio)))


func _ids(us: Array) -> Array:
	return us.map(func(u: Unidade) -> int: return u.id)


func _clique(p: Vector2, somar: bool, do_mesmo_tipo: bool) -> void:
	var u := tropas.apontar(p)
	if not u:
		if not somar:
			selecionar([])
			tropas.mina_escolhida = tropas.apontar_mina(p)
			selecao_mudou.emit()
		return
	var meu := u.dono == Tropas.JOGADOR
	var atuais := _ids(minhas()) if somar and meu else []
	if do_mesmo_tipo and meu:
		selecionar(atuais + _ids(tropas.sim.unidades.values().filter(func(o: Unidade) -> bool: return o.dono == u.dono and o.tipo == u.tipo and not o.escondida and _a_vista(o))))
	elif u.id in atuais:
		atuais.erase(u.id)
		selecionar(atuais)
	else:
		selecionar(atuais + [u.id])


func _a_vista(u: Unidade) -> bool:
	var p := tropas.no_solo(u.x, u.z) + Vector3(0, 0.8, 0)
	return not camera.is_position_behind(p) and get_viewport_rect().has_point(camera.unproject_position(p))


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
	_todas(minhas_tropas(), {t = "parar"}, false)


func manter() -> void:
	modo = ""
	_todas(minhas_tropas(), {t = "manter"}, false)


func escolher(qual: String) -> void:
	if not minhas_tropas().is_empty():
		modo = "" if modo == qual else qual


## Mostra a construção sob o ponteiro, à espera do clique.
func preparar_obra(tipo: String) -> void:
	obra = tipo
	modo = ""
	modo = "erguer"


## Botão direito: ataca, coleta, conserta, segue ou anda, conforme o que está sob o ponteiro. "e" é
## a tropa ou construção apontada. Só com construções selecionadas, marca o ponto de reunião.
func ordem_automatica(chao: Vector2, e: Unidade, na_fila: bool, mina: Mina = null) -> void:
	var us := minhas_tropas()
	if chao == Vector2.INF:
		return
	if us.is_empty():
		_reunir(chao, e, mina)
		return
	var tr := trabalhadores()
	var outras: Array[Unidade] = us.filter(func(u: Unidade) -> bool: return not u.f.trabalhador)
	var arvore := _arvore_em(chao) if tr and not e and not mina else -1
	if e and e.dono != Tropas.JOGADOR:
		_todas(us, {t = "atacar", id = e.id}, na_fila)
		_sinal(Vector2(e.x, e.z), VERMELHO)
	elif tr and (mina or arvore >= 0):
		_todas(tr, {t = "coletar", id = mina.id if mina else 0, casa = arvore}, na_fila)
		tropas.sim.ordenar_grupo(outras, "mover", chao.x, chao.y, na_fila)
		_sinal(Vector2(mina.x, mina.z + 2.6) if mina else chao, AMARELO)
	elif e and tr and tropas.sim.precisa_de_reparo(e):
		_todas(tr, {t = "reparar", id = e.id}, na_fila)
		tropas.sim.ordenar_grupo(outras, "mover", chao.x, chao.y, na_fila)
		_sinal(chao, VERDE)
	elif e and e.tipo == "b_h_hall" and tr.any(func(u: Unidade) -> bool: return u.carga > 0):
		_voltar_com_a_carga(tr)
		tropas.sim.ordenar_grupo(outras, "mover", chao.x, chao.y, na_fila)
		_sinal(chao, VERDE)
	elif e and not e.f.predio and e.id not in tropas.selecao:
		_todas(us, {t = "seguir", id = e.id}, na_fila)
		_sinal(Vector2(e.x, e.z), VERDE)
	else:
		tropas.sim.ordenar_grupo(us, "mover", chao.x, chao.y, na_fila)
		_sinal(chao, VERDE)


func _reunir(chao: Vector2, e: Unidade, mina: Mina) -> void:
	var arvore := _arvore_em(chao) if not e and not mina else -1
	var alguma := false
	for b: Construcao in minhas():
		if b.f.treina.is_empty():
			continue
		alguma = true
		if mina:
			b.reuniao = {x = mina.x, z = mina.z, id = mina.id}
		elif e == b:
			b.reuniao = {}
		elif e and e.dono == Tropas.JOGADOR and not e.f.predio:
			b.reuniao = {x = e.x, z = e.z, id = e.id}
		elif arvore >= 0:
			b.reuniao = {x = chao.x, z = chao.y, casa = arvore}
		else:
			b.reuniao = {x = chao.x, z = chao.y}
	if alguma:
		_sinal(chao, VERDE)


func _voltar_com_a_carga(tr: Array[Unidade]) -> void:
	for u in tr:
		if not u.carga:
			continue
		var o: Dictionary = u.ordem if u.ordem.get("t") == "coletar" else u.ultima_coleta
		if o.is_empty():
			o = {t = "coletar", id = tropas.sim.mina_perto(u.x, u.z).id if u.carga_ouro else 0, casa = -1}
		tropas.sim.ordenar(u, o.duplicate())
		u.entregando = true


## Árvore que dá para cortar junto de um ponto do chão, ou -1. No meio do bosque, vale a mais
## próxima da beira.
func _arvore_em(chao: Vector2) -> int:
	const N := GeradorMapa.N
	var melhor := -1
	var menor := 1.6
	for z in range(maxi(0, int(chao.y) - 2), mini(N, int(chao.y) + 3)):
		for x in range(maxi(0, int(chao.x) - 2), mini(N, int(chao.x) + 3)):
			var d := Vector2(x + 0.5, z + 0.8).distance_to(chao)
			if tropas.sim.mapa.arvores[z * N + x] > 0 and d < menor:
				menor = d
				melhor = z * N + x
	return tropas.sim.caminhos.arvore_perto(chao.x, chao.y, 12) if melhor >= 0 else -1


## Clique que completa a ordem escolhida no cartão ou no teclado.
func ordem_do_modo(chao: Vector2, e: Unidade, na_fila: bool) -> void:
	var us := minhas_tropas()
	if us and chao != Vector2.INF:
		if modo == "erguer":
			if not _erguer(chao, na_fila):
				return
		elif modo == "reparar":
			if not e or e.dono != Tropas.JOGADOR or not (e.f.predio or e.f.maquina):
				tropas.sim.avisou.emit(Tropas.JOGADOR, "ESCOLHA_CONSTRUCAO", {}, false)
				return
			_todas(trabalhadores(), {t = "reparar", id = e.id}, na_fila)
			_sinal(chao, VERDE)
		elif modo == "avancar" and e and e.dono != Tropas.JOGADOR:
			_todas(us, {t = "atacar", id = e.id}, na_fila)
			_sinal(chao, VERMELHO)
		else:
			tropas.sim.ordenar_grupo(us, modo, chao.x, chao.y, na_fila)
			_sinal(chao, VERMELHO if modo == "avancar" else AZUL)
	if not na_fila:
		modo = ""


## Manda erguer o trabalhador mais próximo, de preferência um que ainda não esteja em outra obra; na
## fila, sempre o mesmo. O preço é pago quando ele chega.
func _erguer(chao: Vector2, na_fila: bool) -> bool:
	var s := tropas.sim
	var p := Partida.alinhar(obra, chao.x, chao.y)
	var tr := trabalhadores()
	if tr.is_empty():
		return true
	if not s.pode_construir(obra, Tropas.JOGADOR, p.x, p.y):
		s.avisou.emit(Tropas.JOGADOR, "LUGAR_RUIM", {}, false)
		return false
	var f := Ficha.de(obra)
	var j := s.jogadores[Tropas.JOGADOR]
	if j.ouro < f.ouro or j.madeira < f.madeira:
		s.avisou.emit(Tropas.JOGADOR, "FALTA_OURO" if j.ouro < f.ouro else "FALTA_MADEIRA", {}, false)
		return false
	var quem := tr[0]
	if not na_fila:
		var livres := tr.filter(func(u: Unidade) -> bool: return u.ordem.get("t") not in ["construir", "reparar"])
		if livres:
			tr = livres
			quem = tr[0]
		for u in tr:
			if Vector2(u.x, u.z).distance_to(p) < Vector2(quem.x, quem.z).distance_to(p):
				quem = u
	s.ordenar(quem, {t = "construir", tipo = obra, x = p.x, z = p.y}, na_fila)
	if not na_fila:
		erguendo = false
	return true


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
	tropas.mina_sobre = tropas.apontar_mina(m) if not u and modo != "erguer" and _inicio == Vector2.INF and get_viewport().gui_get_hovered_control() == null else null
	_mostrar_obra(camera.no_relevo(m) if modo == "erguer" and get_viewport().gui_get_hovered_control() == null else Vector2.INF)
	_marcar_obras_pedidas()


## Construção transparente sob o ponteiro, com as casas livres em verde e as ocupadas em vermelho.
func _mostrar_obra(chao: Vector2) -> void:
	if chao == Vector2.INF:
		if _modelo_da_obra:
			_modelo_da_obra.queue_free()
			_modelo_da_obra = null
		return
	if _modelo_da_obra and _modelo_da_obra.get_meta("tipo") != obra:
		_modelo_da_obra.queue_free()
		_modelo_da_obra = null
	if not _modelo_da_obra:
		_modelo_da_obra = Modelos.criar(obra, Vector3.ZERO, 0.0, Vector3.ONE)
		_modelo_da_obra.set_meta("tipo", obra)
		_modelo_da_obra.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tropas.add_child(_modelo_da_obra)
	var f := Ficha.de(obra)
	var p := Partida.alinhar(obra, chao.x, chao.y)
	var pode := tropas.sim.pode_construir(obra, Tropas.JOGADOR, p.x, p.y)
	_modelo_da_obra.position = Vector3(p.x, tropas.mapa.assento(p.x, p.y, f.raio), p.y)
	_modelo_da_obra.set_instance_shader_parameter("cor_time", Vector3(0.4, 1, 0.5) if pode else Vector3(1, 0.25, 0.2))
	_modelo_da_obra.set_instance_shader_parameter("estado", Vector3(5.0, 0.15 if pode else 0.6, 0.0))
	for z in f.lado:
		for x in f.lado:
			var c := p + Vector2(x + 0.5, z + 0.5) - Vector2.ONE * f.raio
			var livre := pode and not tropas.sim.caminhos.bloqueado(c.x, c.y)
			efeitos.marca(tropas.no_solo(c.x, c.y) + Vector3(0, 0.16, 0), 0.46, Efeitos.LASCA, Color(0.2, 1, 0.2, 0.35) if livre else Color(1, 0.15, 0.2, 0.35))


## Lugares das obras já pedidas, enquanto o trabalhador não chega.
func _marcar_obras_pedidas() -> void:
	for u: Unidade in tropas.sim.unidades.values():
		if u.dono != Tropas.JOGADOR or not u.f.trabalhador:
			continue
		for o: Dictionary in [u.ordem] + u.fila:
			if o.get("t") == "construir":
				var r := Ficha.de(o.tipo).raio
				var p := tropas.no_solo(o.x, o.z) + Vector3(0, 0.2, 0)
				efeitos.marca(p, r, Efeitos.LASCA, Color(0.3, 1, 0.4, 0.22))
				efeitos.marca(p, r * 1.4, Efeitos.SELECAO, Color(0.4, 1, 0.5, 0.8))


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
				_direito(e.position, e.shift_pressed)
	elif e is InputEventKey and e.pressed and not e.echo:
		_tecla(e)


func _direito(p: Vector2, na_fila: bool) -> void:
	var u := tropas.apontar(p)
	ordem_automatica(camera.no_relevo(p), u, na_fila, null if u else tropas.apontar_mina(p))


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
	if e.keycode == KEY_PERIOD:
		proximo_ocioso()
	elif e.keycode == KEY_ESCAPE:
		if modo:
			modo = ""
		elif erguendo:
			erguendo = false
		elif tropas.selecao or tropas.mina_escolhida:
			selecionar([])
		else:
			pediu_pausa.emit()
	elif e.keycode >= KEY_A and e.keycode <= KEY_Z:
		var i := Cartao.TECLAS.find(OS.get_keycode_string(e.keycode))
		if i >= 0:
			apertou_ordem.emit(i, e.shift_pressed)
