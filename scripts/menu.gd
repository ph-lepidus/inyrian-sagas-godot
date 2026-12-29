class_name Menu
extends Control
## Tela inicial: uma coluna de placas penduradas e, ao lado dela, o painel que a placa escolhida abre. Atrás, a
## cena 3D de palco.gd. As escolhas ficam em Preferencias, que a tela principal lê ao começar a partida.

signal comecou
signal continuou
signal mudou_povo
signal pediu_ajuda
signal pediu_partidas
signal pediu_configuracoes
signal pediu_tela_cheia

const DIFICULDADES := ["FACIL", "NORMAL", "DIFICIL"]
const RETRATOS := {h = "H_radomir", a = "H_naevys", o = "H_grukh", v = "H_dmitar"} ## A pé, para o rosto caber no cartão.
const NA_TELA := 0.55 ## Segundos que a coluna leva para descer.

var _botoes := {} ## Povo -> botão.
var _painel: Control ## O que está aberto ao lado da coluna, ou nulo.
var _descida: Tween


func _ready() -> void:
	_listar_povos()
	for d in DIFICULDADES:
		%Dificuldade.add_item(d)
	for i in Paisagens.LISTA.size():
		%Paisagem.add_item("MAPA_%d" % i)
	%Dificuldade.item_selected.connect(_mudar_dificuldade)
	%Paisagem.item_selected.connect(_mudar_paisagem)
	%Rival.item_selected.connect(func(i: int) -> void: _mudar_povo("rival", Preferencias.rivais()[i]))
	Preferencias.listar_velocidades(%Velocidade)
	Preferencias.listar_idiomas(%Idioma)
	Preferencias.regular_volume(%VolumeEfeitos, "volume_efeitos")
	Preferencias.regular_volume(%VolumeMusica, "volume_musica")
	%Teste.toggled.connect(func(v: bool) -> void: Preferencias.mudar("teste", v))
	%Skirmish.pressed.connect(func() -> void: abrir(null if _painel == %PainelSkirmish else %PainelSkirmish))
	%Ajustes.pressed.connect(func() -> void: abrir(null if _painel == %PainelAjustes else %PainelAjustes))
	%Comecar.pressed.connect(comecou.emit)
	%Continuar.pressed.connect(continuou.emit)
	%ComoJogar.pressed.connect(pediu_ajuda.emit)
	%Configuracoes.pressed.connect(pediu_configuracoes.emit)
	%Salvas.pressed.connect(pediu_partidas.emit)
	%TelaCheia.pressed.connect(pediu_tela_cheia.emit)
	%Sair.pressed.connect(func() -> void: get_tree().quit())
	for b: Button in [%Continuar, %Skirmish, %Salvas, %Comecar] + %Barra.get_children():
		_animar(b)
	%Coluna.resized.connect(_medir_correntes)
	Sons.nos_botoes(self)
	visibility_changed.connect(_ao_mudar)
	_ao_mudar()


func _ao_mudar() -> void:
	if is_visible_in_tree():
		_mostrar_escolhas()
		abrir(null)
		_descer()


## Na pausa dá para mudar a velocidade e o idioma, então o menu relê tudo quando volta.
func _mostrar_escolhas() -> void:
	var povo: String = Preferencias.ler("povo")
	for p in _botoes:
		_botoes[p].set_pressed_no_signal(p == povo)
	%Povo.text = "POVO_%s_0" % povo
	_mostrar_guardada()
	%SobrePovo.text = "POVO_%s_D" % povo
	%Rival.clear()
	for p in Preferencias.rivais():
		# O mesmo povo dos dois lados é possível, com um reino rival.
		%Rival.add_item(tr("SORTEAR") if not p else tr("RIVAL").format({n = tr("POVO_" + p)}) if p == povo else Janela.nome_dos_povos(p))
	%Rival.select(Preferencias.rivais().find(Preferencias.ler("rival")))
	%Dificuldade.select(Preferencias.ler("dificuldade"))
	%Paisagem.select(Preferencias.ler("paisagem"))
	%Velocidade.select(Preferencias.ler("velocidade"))
	%Idioma.select(Preferencias.IDIOMAS.keys().find(StringName(Preferencias.ler("idioma"))))
	%VolumeEfeitos.set_value_no_signal(Preferencias.ler("volume_efeitos"))
	%VolumeMusica.set_value_no_signal(Preferencias.ler("volume_musica"))
	%Teste.set_pressed_no_signal(Preferencias.ler("teste"))
	%SobreDificuldade.text = DIFICULDADES[Preferencias.ler("dificuldade")] + "_D"
	if is_visible_in_tree():
		%Palco.mostrar(povo, Preferencias.ler("paisagem"))


## O botão de continuar só existe se há uma partida guardada, e diz qual é.
func _mostrar_guardada() -> void:
	if not is_visible_in_tree():
		return
	var r := Gravacao.resumo()
	%Continuar.visible = not r.is_empty()
	if r:
		%Guardada.text = Janela.resumo_da_partida(r)
		%Guardada.add_theme_font_size_override("font_size", 15 if r.povos.size() == 2 else 12) # três nomes não cabem na letra maior


## Um cartão por povo, com o retrato de um herói e a cor dele.
func _listar_povos() -> void:
	var grupo := ButtonGroup.new()
	for p: String in Preferencias.POVOS:
		var c: Vector3 = Tropas.COR_DO_POVO[p]
		var cor := Color(c.x, c.y, c.z)
		var b := Button.new()
		b.text = "POVO_" + p
		b.toggle_mode = true
		b.button_group = grupo
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 122
		b.icon = Icones.fotografar(RETRATOS[p], c, self)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_constant_override("h_separation", 0)
		for s in ["normal", "hover", "pressed", "hover_pressed"]:
			var caixa: StyleBoxFlat = get_theme_stylebox("normal", "Button").duplicate()
			var escolhido: bool = s.ends_with("pressed")
			caixa.bg_color = cor.lightened(0.12) if escolhido else cor.darkened(0.6 if s == "normal" else 0.4)
			caixa.border_color = Color(1, 0.84, 0.36) if escolhido else Color(1, 0.94, 0.7) if s == "hover" else Color(0.086, 0.063, 0.157)
			caixa.set_border_width_all(4 if escolhido else 3)
			caixa.set_content_margin_all(5)
			b.add_theme_stylebox_override(s, caixa)
		b.pressed.connect(_mudar_povo.bind("povo", p))
		%Povos.add_child(b)
		_botoes[p] = b


## Abre um dos painéis no lugar do que estava aberto. Com nulo, só fecha.
func abrir(qual: Control) -> void:
	for p: Control in [%PainelSkirmish, %PainelAjustes]:
		p.visible = p == qual
	_painel = qual
	%Palco.desvio = 0.0 if not qual else 1.0
	if qual:
		qual.pivot_offset = Vector2(0, qual.size.y / 2.0)
		qual.scale = Vector2(0.9, 0.9)
		create_tween().tween_property(qual, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A coluna desce pelas correntes e balança ao parar.
func _descer() -> void:
	if _descida:
		_descida.kill()
	%Pendurado.position.y = -720.0
	_descida = create_tween()
	_descida.tween_property(%Pendurado, "position:y", 0.0, NA_TELA).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## As correntes vão do alto da tela à última placa.
func _medir_correntes() -> void:
	for c: Control in [$Pendurado/Corrente1, $Pendurado/Corrente2]:
		c.size.y = (%Coluna.position.y + %Coluna.size.y - 50.0 - c.position.y) / c.scale.y


## A placa cresce um pouco sob o mouse.
func _animar(b: Button) -> void:
	var crescer := func(k: float) -> void:
		b.pivot_offset = b.size / 2.0
		b.create_tween().tween_property(b, "scale", Vector2.ONE * k, 0.09)
	b.mouse_entered.connect(crescer.bind(1.04))
	b.mouse_exited.connect(crescer.bind(1.0))


func _mudar_povo(lado: String, p: String) -> void:
	if Preferencias.ler(lado) != p:
		if lado == "povo":
			Preferencias.mudar_povo(p)
		else:
			Preferencias.mudar(lado, p)
		_mostrar_escolhas()
		mudou_povo.emit()


func _notification(o_que: int) -> void:
	if o_que == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_mostrar_escolhas()


func _unhandled_key_input(e: InputEvent) -> void:
	if is_visible_in_tree() and _painel and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		abrir(null)


func _mudar_dificuldade(i: int) -> void:
	Preferencias.mudar("dificuldade", i)
	_mostrar_escolhas()


func _mudar_paisagem(i: int) -> void:
	Preferencias.mudar("paisagem", i)
	_mostrar_escolhas()
