class_name Menu
extends Control
## Tela inicial. As escolhas ficam em Preferencias, que a tela principal lê ao começar a partida.

signal comecou
signal continuou
signal mudou_paisagem
signal mudou_povo
signal pediu_ajuda
signal pediu_partidas
signal pediu_configuracoes
signal pediu_tela_cheia

const DIFICULDADES := ["FACIL", "NORMAL", "DIFICIL"]


var _botoes := {} ## Povo -> botão.


func _ready() -> void:
	_listar_povos()
	for d in DIFICULDADES:
		%Dificuldade.add_item(d)
	for i in Paisagens.LISTA.size():
		%Paisagem.add_item("MAPA_%d" % i)
	%Dificuldade.item_selected.connect(_mudar_dificuldade)
	%Paisagem.item_selected.connect(_mudar_paisagem)
	Preferencias.listar_velocidades(%Velocidade)
	Preferencias.listar_idiomas(%Idioma)
	Preferencias.regular_volume(%VolumeEfeitos, "volume_efeitos")
	Preferencias.regular_volume(%VolumeMusica, "volume_musica")
	%Teste.toggled.connect(func(v: bool) -> void: Preferencias.mudar("teste", v))
	%Comecar.pressed.connect(comecou.emit)
	%Continuar.pressed.connect(continuou.emit)
	%ComoJogar.pressed.connect(pediu_ajuda.emit)
	%Configuracoes.pressed.connect(pediu_configuracoes.emit)
	%Salvas.pressed.connect(pediu_partidas.emit)
	%TelaCheia.pressed.connect(pediu_tela_cheia.emit)
	%Sair.pressed.connect(func() -> void: get_tree().quit())
	Sons.nos_botoes(self)
	visibility_changed.connect(_mostrar_escolhas)
	_mostrar_escolhas()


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


## O botão de continuar só existe se há uma partida guardada, e diz qual é.
func _mostrar_guardada() -> void:
	if not is_visible_in_tree():
		return
	var r := Gravacao.resumo()
	%Continuar.visible = not r.is_empty()
	if r:
		%Guardada.text = Janela.resumo_da_partida(r)
		%Guardada.add_theme_font_size_override("font_size", 13 if r.povos.size() == 2 else 11) # três nomes não cabem na letra maior


## Um botão por povo, com a cor dele.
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
		b.custom_minimum_size.y = 44
		for s in ["normal", "hover", "pressed", "hover_pressed"]:
			var caixa: StyleBoxFlat = get_theme_stylebox(s, "Button").duplicate()
			var escolhido: bool = s.ends_with("pressed")
			caixa.bg_color = cor.darkened(0.35 if escolhido else 0.72 if s == "normal" else 0.6)
			caixa.border_color = Color(1, 0.85, 0.4) if escolhido else cor
			caixa.set_border_width_all(2 if escolhido else 1)
			caixa.content_margin_left = 6
			caixa.content_margin_right = 6
			b.add_theme_stylebox_override(s, caixa)
		b.pressed.connect(_mudar_povo.bind("povo", p))
		%Povos.add_child(b)
		_botoes[p] = b
	%Rival.item_selected.connect(func(i: int) -> void: _mudar_povo("rival", Preferencias.rivais()[i]))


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


func _mudar_dificuldade(i: int) -> void:
	Preferencias.mudar("dificuldade", i)
	_mostrar_escolhas()


func _mudar_paisagem(i: int) -> void:
	Preferencias.mudar("paisagem", i)
	mudou_paisagem.emit()
