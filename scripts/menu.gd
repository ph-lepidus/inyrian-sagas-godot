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

const NA_TELA := 0.55 ## Segundos que a coluna leva para descer.

var _painel: Control ## O que está aberto ao lado da coluna, a sala ou nulo.
var _descida: Tween

@onready var sala: Sala = %Sala


func _ready() -> void:
	Preferencias.listar_idiomas(%Idioma)
	Preferencias.regular_volume(%VolumeEfeitos, "volume_efeitos")
	Preferencias.regular_volume(%VolumeMusica, "volume_musica")
	%Skirmish.pressed.connect(func() -> void: abrir(sala))
	%Ajustes.pressed.connect(func() -> void: abrir(null if _painel == %PainelAjustes else %PainelAjustes))
	sala.comecou.connect(comecou.emit)
	sala.voltou.connect(func() -> void: abrir(null))
	sala.mudou_povo.connect(func() -> void:
		_mostrar_cena()
		mudou_povo.emit())
	sala.mudou_paisagem.connect(_mostrar_cena)
	%Continuar.pressed.connect(continuou.emit)
	%ComoJogar.pressed.connect(pediu_ajuda.emit)
	%Configuracoes.pressed.connect(pediu_configuracoes.emit)
	%Salvas.pressed.connect(pediu_partidas.emit)
	%TelaCheia.pressed.connect(pediu_tela_cheia.emit)
	%Sair.pressed.connect(func() -> void: get_tree().quit())
	for b: Button in [%Continuar, %Skirmish, %Salvas] + %Barra.get_children():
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
	_mostrar_guardada()
	%Idioma.select(Preferencias.IDIOMAS.keys().find(StringName(Preferencias.ler("idioma"))))
	%VolumeEfeitos.set_value_no_signal(Preferencias.ler("volume_efeitos"))
	%VolumeMusica.set_value_no_signal(Preferencias.ler("volume_musica"))
	_mostrar_cena()


## Os heróis do povo do jogador, na paisagem escolhida.
func _mostrar_cena() -> void:
	if is_visible_in_tree():
		%Palco.mostrar(Preferencias.ler("povo"), Preferencias.ler("paisagem"))


## O botão de continuar só existe se há uma partida guardada, e diz qual é.
func _mostrar_guardada() -> void:
	if not is_visible_in_tree():
		return
	var r := Gravacao.resumo()
	%Continuar.visible = not r.is_empty()
	if r:
		%Guardada.text = Janela.resumo_da_partida(r)
		%Guardada.add_theme_font_size_override("font_size", 15 if %Guardada.text.length() < 32 else 12) # três nomes não cabem na letra maior


## Abre um painel ao lado da coluna, no lugar do que estava aberto, ou a sala, que toma a tela toda. Com nulo, só fecha.
func abrir(qual: Control) -> void:
	var da_sala := _painel == sala
	_painel = qual
	sala.visible = qual == sala
	%PainelAjustes.visible = qual == %PainelAjustes
	for c: Control in [%Pendurado, %Titulo, %Barra, %Etapa]:
		c.visible = qual != sala
	%Palco.desvio = 1.0 if qual == %PainelAjustes else 0.0
	if da_sala:
		_descer()
	if qual == %PainelAjustes:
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


func _notification(o_que: int) -> void:
	if o_que == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_mostrar_escolhas()


func _unhandled_key_input(e: InputEvent) -> void:
	if is_visible_in_tree() and _painel and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		abrir(null)
