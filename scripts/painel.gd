class_name PainelTropas
extends Control
## Parte de baixo da tela: retrato e números da tropa, contagem por tipo, ordens e grupos.

const ORDENS := {avancar = ["A", "ATACAR"], parar = ["S", "PARAR"], manter = ["D", "MANTER"], patrulhar = ["F", "PATRULHAR"]}

@export var comando: Comando
@export var icones: Icones
var _botoes := {} ## Ordem -> botão.
var _espera := 0.0


func _ready() -> void:
	for o in ORDENS:
		var b := Button.new()
		b.name = o
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(132, 44)
		b.toggle_mode = o in ["avancar", "patrulhar"]
		b.pressed.connect(_apertou.bind(o))
		%Ordens.add_child(b)
		_botoes[o] = b
	comando.selecao_mudou.connect(refazer)
	comando.modo_mudou.connect(_marcar_modo)
	_traduzir()


func _notification(o_que: int) -> void:
	if o_que == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_traduzir()
		if comando.tropas.sim:
			refazer()


func _traduzir() -> void:
	for o in ORDENS:
		var b: Button = _botoes[o]
		b.text = "%s  [%s]" % [tr(ORDENS[o][1]), ORDENS[o][0]]
		b.tooltip_text = ORDENS[o][1] + "_DICA"


func _apertou(o: String) -> void:
	match o:
		"parar": comando.parar()
		"manter": comando.manter()
		_: comando.escolher(o)
	_marcar_modo()


func _marcar_modo() -> void:
	for o in ["avancar", "patrulhar"]:
		_botoes[o].set_pressed_no_signal(comando.modo == o)


func _process(dt: float) -> void:
	_espera -= dt
	if _espera <= 0.0 and %Caixa.visible:
		_espera = 0.1
		_numeros()


func refazer() -> void:
	var us := comando.selecionadas()
	%Caixa.visible = not us.is_empty()
	%Ordens.visible = not comando.minhas().is_empty()
	var uma := us.size() == 1
	%Uma.visible = uma
	%Varias.visible = us.size() > 1
	if uma:
		%Retrato.texture = icones.de(us[0].tipo, us[0].dono)
		%Nome.text = us[0].tipo
		%Descricao.text = us[0].tipo + "_D"
	elif us:
		_por_tipo(us)
	_grupos()
	_numeros()


func _numeros() -> void:
	var us := comando.selecionadas()
	if us.size() != 1:
		return
	var u := us[0]
	%Vida.max_value = u.f.vida
	%Vida.value = u.vida
	%VidaTexto.text = "%d / %d" % [ceili(u.vida), u.f.vida]
	%Mana.visible = u.f.mana > 0.0
	%Mana.max_value = maxf(1.0, u.f.mana)
	%Mana.value = u.mana
	%ManaTexto.text = "%d / %d" % [int(u.mana), u.f.mana]
	var partes := [
		"%s %d–%d (%s)" % [tr("DANO"), u.f.dano_min, u.f.dano_max, tr("DANO_" + u.f.tipo_dano)],
		"%s %d (%s)" % [tr("ARMADURA"), u.f.armadura, tr("ARMADURA_" + u.f.tipo_armadura)],
	]
	if u.f.a_distancia:
		partes.append("%s %d" % [tr("ALCANCE"), u.f.alcance])
	%Numeros.text = "  ·  ".join(partes)


## Um botão por tipo: clique deixa só aquele tipo, Shift + clique tira.
func _por_tipo(us: Array[Unidade]) -> void:
	_esvaziar(%Varias)
	var tipos := {}
	for u in us:
		if not tipos.has(u.tipo):
			tipos[u.tipo] = []
		tipos[u.tipo].append(u.id)
	for t in tipos:
		var b := _botao(t, str(tipos[t].size()), "")
		b.tooltip_text = t
		b.pressed.connect(func() -> void:
			var ids: Array = comando.selecionadas().map(func(u: Unidade) -> int: return u.id)
			comando.selecionar(ids.filter(func(i: int) -> bool: return (i in tipos[t]) != Input.is_key_pressed(KEY_SHIFT))))
		%Varias.add_child(b)


func _grupos() -> void:
	_esvaziar(%Grupos)
	var atual := comando.minhas().map(func(u: Unidade) -> int: return u.id)
	atual.sort()
	var ja_guardado := false
	var vago := 0
	for n in range(1, 10):
		var ids: Array = comando.do_grupo(n)
		if ids.is_empty():
			if vago == 0:
				vago = n
			continue
		ids.sort()
		var conta := {}
		for i in ids:
			var t: String = comando.tropas.sim.pegar(i).tipo
			conta[t] = conta.get(t, 0) + 1
		var tipo: String = conta.keys().reduce(func(a: String, b: String) -> String: return b if conta[b] > conta[a] else a)
		var b := _botao(tipo, str(ids.size()), str(n))
		b.tooltip_text = "GRUPO_DICA"
		b.toggle_mode = true
		b.button_pressed = ids == atual
		ja_guardado = ja_guardado or ids == atual
		b.pressed.connect(comando.chamar_grupo.bind(n))
		%Grupos.add_child(b)
	if vago and atual and not ja_guardado:
		var b := Button.new()
		b.text = "+"
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(44, 52)
		b.tooltip_text = "GRUPO_NOVO"
		b.pressed.connect(comando.guardar_grupo.bind(vago))
		%Grupos.add_child(b)


func _botao(tipo: String, quantos: String, tecla: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(52, 52)
	b.icon = icones.de(tipo, Tropas.JOGADOR)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for s in ["normal", "hover", "pressed", "hover_pressed"]:
		var caixa: StyleBoxFlat = get_theme_stylebox(s, "Button").duplicate()
		caixa.set_content_margin_all(2)
		if s.ends_with("pressed"):
			caixa.border_color = Color(1, 0.85, 0.4)
			caixa.set_border_width_all(2)
		b.add_theme_stylebox_override(s, caixa)
	_etiqueta(b, quantos, PRESET_BOTTOM_RIGHT, Color.WHITE)
	if tecla:
		_etiqueta(b, tecla, PRESET_TOP_LEFT, Color(1, 0.85, 0.4))
	return b


func _etiqueta(b: Button, texto: String, onde: LayoutPreset, cor: Color) -> void:
	var r := Label.new()
	r.text = texto
	r.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	r.add_theme_font_size_override("font_size", 14)
	r.add_theme_color_override("font_color", cor)
	r.add_theme_color_override("font_outline_color", Color.BLACK)
	r.add_theme_constant_override("outline_size", 5)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 4)
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if onde == PRESET_BOTTOM_RIGHT else HORIZONTAL_ALIGNMENT_LEFT
	r.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM if onde == PRESET_BOTTOM_RIGHT else VERTICAL_ALIGNMENT_TOP
	b.add_child(r)


func _esvaziar(no: Node) -> void:
	for f in no.get_children():
		no.remove_child(f)
		f.queue_free()
