class_name PainelTropas
extends Control
## Parte de baixo da tela: retrato e números do que está selecionado, fila de produção, cartão de
## ordens e grupos.

@export var comando: Comando
@export var icones: Icones
var _botoes: Array[BotaoOrdem] = []
var _vagas: Array[BotaoOrdem] = [] ## A bolsa do herói.
var _espera := 0.0
var _fila_mostrada := []


func _ready() -> void:
	for i in Cartao.VAGAS:
		var b := BotaoOrdem.new()
		b.pressed.connect(func() -> void: apertar(i, Input.is_key_pressed(KEY_SHIFT)))
		%Ordens.add_child(b)
		_botoes.append(b)
	for i in Item.VAGAS:
		var b := BotaoOrdem.new()
		b.custom_minimum_size = Vector2(32, 32)
		b.pressed.connect(comando.usar_item.bind(i))
		%Bolsa.add_child(b)
		_vagas.append(b)
	comando.selecao_mudou.connect(refazer)
	comando.modo_mudou.connect(_cartao)
	comando.apertou_ordem.connect(apertar)


func _notification(o_que: int) -> void:
	if o_que == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready() and comando.tropas.sim:
		refazer()


## Aciona uma posição do cartão, por clique ou pela tecla.
func apertar(i: int, shift: bool) -> void:
	_cartao() # a situação pode ter mudado desde o último desenho
	var o := _botoes[i].ordem
	if o.is_empty():
		return
	var falta: String = o.get("falta", "")
	if falta:
		comando.tropas.sim.avisou.emit(Tropas.JOGADOR, "REQUER" if falta.begins_with("b_") else falta, {n = falta}, false)
	else:
		Sons.tocar("click")
		o.acao.call(shift)
	_cartao()
	_numeros()


func _cartao() -> void:
	var l := Cartao.de(comando, icones)
	var j := comando.tropas.sim.jogadores[Tropas.JOGADOR]
	for i in l.size():
		var o: Dictionary = l[i] if l[i] else {}
		if o.has("custo"):
			o.caro = o.custo.ouro > j.ouro or o.custo.madeira > j.madeira
		_botoes[i].mostrar(o, Teclas.nome("c%d" % i))


func _process(dt: float) -> void:
	_espera -= dt
	if _espera <= 0.0 and %Caixa.visible:
		_espera = 0.1
		_cartao()
		_numeros()


func refazer() -> void:
	var us := comando.selecionadas()
	var mina := comando.tropas.mina_escolhida
	%Caixa.visible = not us.is_empty() or mina != null
	%Ajuda.visible = visible and not %Caixa.visible # ocupam o mesmo lugar
	%Ordens.visible = not comando.minhas().is_empty()
	%Uma.visible = us.size() == 1 or mina != null
	%Varias.visible = us.size() > 1
	if us.size() > 1:
		_por_tipo(us)
	elif us or mina:
		var modelo := comando.tropas.modelo_de(us[0]) if us else "b_mine"
		%Retrato.texture = icones.de(modelo, us[0].dono if us else -1)
		var heroi: bool = us and us[0].f.heroi
		%Nome.text = "%s, %s" % [tr(modelo), tr(modelo + "_T")] if heroi else modelo
		%Descricao.text = "" if heroi else "CRIATURA_NEUTRA_D" if us and us[0].dono == Simulacao.NEUTRO else (us[0].tipo if us else "b_mine") + "_D"
	_grupos()
	_cartao()
	_numeros()


func _numeros() -> void:
	var us := comando.selecionadas()
	var mina := comando.tropas.mina_escolhida
	%Vida.visible = us.size() == 1
	%BarraDeExperiencia.visible = us.size() == 1 and us[0].f.heroi
	_bolsa(us[0] as Heroi if us.size() == 1 else null)
	if us.size() != 1:
		%Mana.hide()
		%Producao.hide()
		if mina:
			%Numeros.text = tr("OURO_RESTANTE").format({n = int(mina.ouro)})
		elif us.is_empty():
			%Caixa.hide() # a mina escolhida acabou
			%Ajuda.visible = visible
		return
	var u := us[0]
	%Vida.max_value = u.vida_max
	%Vida.value = u.vida
	%VidaTexto.text = "%d / %d" % [ceili(u.vida), u.vida_max]
	%Mana.visible = u.mana_max > 0.0
	%Mana.max_value = maxf(1.0, u.mana_max)
	%Mana.value = u.mana
	%ManaTexto.text = "%d / %d" % [int(u.mana), u.mana_max]
	if u.f.heroi:
		_experiencia(u as Heroi)
	var partes := []
	if u.f.dano_max > 0.0:
		var k := comando.tropas.sim.fator_ataque(u)
		var a := comando.tropas.sim.dano_a_mais(u)
		partes.append("%s %d–%d (%s)" % [tr("DANO"), roundi((u.f.dano_min + a) * k), roundi((u.f.dano_max + a) * k), tr("DANO_" + u.f.tipo_dano)])
	partes.append("%s %d (%s)" % [tr("ARMADURA"), comando.tropas.sim.armadura(u), tr("ARMADURA_" + u.f.tipo_armadura)])
	if u.f.a_distancia:
		partes.append("%s %d" % [tr("ALCANCE"), u.alcance()])
	if u.f.voa:
		partes.append(tr("VOADORA"))
	if u.f.invocada:
		partes.append(tr("SOME_EM").format({n = ceili(u.some_em)}))
	if u.carga:
		partes.append("%s: %d" % [tr("OURO" if u.carga_ouro else "MADEIRA"), u.carga])
	%Numeros.text = "  ·  ".join(partes)
	_producao(u as Construcao if u.dono == Tropas.JOGADOR else null)


## Os itens do herói. A fileira só aparece quando ele tem algum.
func _bolsa(h: Heroi) -> void:
	%Bolsa.visible = h != null and not h.itens.is_empty()
	if not %Bolsa.visible:
		return
	for n in Item.VAGAS:
		if n >= h.itens.size():
			_vagas[n].mostrar({}, "")
			continue
		var i := Item.de(h.itens[n].tipo)
		var o := {icone = load("res://icones/item_%s.svg" % i.tipo), nome = "ITEM_" + i.tipo, dica = "ITEM_%s_D" % i.tipo, atalho = ""}
		if i.cargas:
			o.etiqueta = str(h.itens[n].cargas)
			o.espera = maxf(0.0, h.item_volta_em - comando.tropas.sim.tempo) / Item.RECARGA
			o.atalho = Teclas.nome("i%d" % (n + 1))
			o.dica = "%s %s" % [tr(o.dica), tr("ITEM_DE_USAR")]
		_vagas[n].mostrar(o, Teclas.nome("i%d" % (n + 1)).trim_prefix("Num ") if i.cargas else "")


func _experiencia(h: Heroi) -> void:
	if h.nivel >= Heroi.NIVEL_MAXIMO:
		%BarraDeExperiencia.value = 1.0
		%ExperienciaTexto.text = tr("NIVEL_MAXIMO").format({n = h.nivel})
		return
	var de := Habilidade.experiencia(h.nivel - 1)
	var ate := Habilidade.experiencia(h.nivel)
	%BarraDeExperiencia.value = (h.experiencia - de) / (ate - de)
	%ExperienciaTexto.text = tr("NIVEL_E_XP").format({n = h.nivel, x = int(h.experiencia), m = int(ate)})


## Barra da obra ou da produção e a fila, em que cada ícone cancela o pedido.
func _producao(b: Construcao) -> void:
	%Producao.visible = b != null and (not b.pronta() or not b.producao.is_empty())
	%Descricao.visible = not %Producao.visible and %Descricao.text != ""
	if not %Producao.visible:
		_fila_mostrada = []
		return
	if b.pronta():
		var p := b.producao[0]
		%Progresso.value = p.tempo / p.total
		%ProgressoTexto.text = "%s  %d s" % [tr(_nome_do_pedido(b, p)), ceili(p.total - p.tempo)]
	else:
		%Progresso.value = b.obra
		%ProgressoTexto.text = tr("EM_OBRA").format({n = int(b.obra * 100.0)})
	var fila := [b.id] + b.producao.map(func(p: Dictionary) -> Array: return [p.k, p.o_que])
	if fila == _fila_mostrada: # refazer os botões a cada quadro perderia os cliques
		return
	_fila_mostrada = fila
	_esvaziar(%Fila)
	for i in b.producao.size():
		var p := b.producao[i]
		var bt := _botao(p.o_que if p.k in ["tropa", "renascer"] else b.tipo, "", "", 34.0)
		if p.k == "melhoria":
			bt.icon = Cartao.icone_da_melhoria(b.f.povo, p.o_que)
		elif p.k == "nivel":
			bt.icon = Cartao.ICONES.nivel
		bt.tooltip_text = "%s\n%s" % [tr(_nome_do_pedido(b, p)), tr("CANCELAR_PEDIDO")]
		bt.pressed.connect(func() -> void:
			Sons.tocar("click")
			comando.tropas.sim.cancelar_producao(b, i))
		%Fila.add_child(bt)


func _nome_do_pedido(b: Construcao, p: Dictionary) -> String:
	match p.k:
		"tropa", "renascer": return p.o_que
		"melhoria": return comando.tropas.sim.nome_da_melhoria(b.dono, p.o_que)
	return comando.tropas.sim.nome_do_nivel(b.dono, comando.tropas.sim.jogadores[b.dono].nivel + 1)


## Um botão por tipo: clique deixa só aquele tipo, Shift + clique tira.
func _por_tipo(us: Array[Unidade]) -> void:
	_esvaziar(%Varias)
	var ativo := comando.heroi()
	var tipos := {}
	for u in us:
		if not tipos.has(u.tipo):
			tipos[u.tipo] = []
		tipos[u.tipo].append(u.id)
	for t in tipos:
		var b := _botao(t, str(tipos[t].size()), "")
		b.tooltip_text = t
		if ativo and t == ativo.tipo: # as habilidades do cartão são dele
			b.add_theme_stylebox_override("normal", b.get_theme_stylebox("pressed"))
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
		var b := _botao(tipo, str(ids.size()), Teclas.nome("g%d" % n))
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
		b.custom_minimum_size = Vector2(38, 44)
		b.tooltip_text = "GRUPO_NOVO"
		b.pressed.connect(comando.guardar_grupo.bind(vago))
		%Grupos.add_child(b)


func _botao(tipo: String, quantos: String, tecla: String, lado := 44.0) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(lado, lado)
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
	for t in [[quantos, true], [tecla, false]]:
		if t[0]:
			var r := Label.new()
			r.text = t[0]
			BotaoOrdem.por_etiqueta(b, r, t[1])
	return b


func _esvaziar(no: Node) -> void:
	for f in no.get_children():
		no.remove_child(f)
		f.queue_free()
