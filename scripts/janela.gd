class_name Janela
extends ColorRect
## Janela no meio da tela, com o jogo parado atrás: pausa, ajuda e fim da partida.

signal fechou
signal pediu_menu
signal pediu_tela_cheia

const AJUDA := ["SELECIONAR", "BOTAO_DIREITO", "TECLAS", "FILA", "GRUPOS", "HEROIS", "CRIATURAS", "NEVOA", "CAMERA", "BASE"]

var _ao_voltar := Callable() ## O que Esc faz, ou vazio se não há para onde voltar.


func _ready() -> void:
	Preferencias.listar_velocidades(%Velocidade)
	Preferencias.listar_idiomas(%Idioma)
	Preferencias.regular_volume(%VolumeEfeitos, "volume_efeitos")
	Preferencias.regular_volume(%VolumeMusica, "volume_musica")
	Sons.nos_botoes(self)


func pausa() -> void:
	_abrir("PAUSA", "", fechar)
	%Velocidade.select(Preferencias.ler("velocidade"))
	%Idioma.select(Preferencias.IDIOMAS.keys().find(StringName(Preferencias.ler("idioma"))))
	%VolumeEfeitos.set_value_no_signal(Preferencias.ler("volume_efeitos"))
	%VolumeMusica.set_value_no_signal(Preferencias.ler("volume_musica"))
	%Opcoes.show()
	_botao("CONTINUAR", fechar)
	_botao("COMO_JOGAR", ajuda.bind(pausa))
	_botao("TELA_CHEIA", pediu_tela_cheia.emit)
	_botao("SAIR_PARA_MENU", _ir_para_menu)


func ajuda(volta := fechar) -> void:
	_abrir("COMO_JOGAR", "AJUDA_META", volta)
	%Tabela.columns = 2
	for a in AJUDA:
		_celula("AJUDA_" + a, Color(0.95, 0.8, 0.45))
		var r := _celula("AJUDA_%s_D" % a, Color(0.88, 0.9, 0.94))
		r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		r.custom_minimum_size.x = 700
	_botao("VOLTAR", volta)


## Resultado e números dos dois lados.
func fim(s: Partida) -> void:
	var venceu := s.vencedor == Tropas.JOGADOR
	Sons.tocar("level" if venceu else "dark")
	Sons.tocar("horn")
	_abrir("VITORIA" if venceu else "DERROTA", "VITORIA_D" if venceu else "DERROTA_D", Callable())
	%Tabela.columns = 7
	for c in ["", "TREINADAS", "ABATES", "PERDAS", "ARRASADAS", "OURO", "MADEIRA"]:
		_celula(c, Color(0.95, 0.8, 0.45))
	for i in Partida.LADOS:
		var j := s.jogadores[i]
		_celula(nome_do_lado(s, i), Color.WHITE)
		for n in [j.treinadas, j.abates, j.perdas, j.destruidas, j.ouro_colhido, j.madeira_colhida]:
			_celula(str(int(n)), Color(0.88, 0.9, 0.94)).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var duracao := Label.new()
	duracao.text = tr("DURACAO").format({t = relogio(s.tempo)})
	%Tabela.add_child(duracao)
	_botao("VOLTAR_AO_MENU", _ir_para_menu)
	if venceu:
		_botao("CONTINUAR_OLHANDO", fechar)


## Nome do reino de um lado. Se os dois são do mesmo povo, o rival é outro reino dele.
func nome_do_lado(s: Partida, i: int) -> String:
	var povo := s.jogadores[i].povo
	if i == Tropas.JOGADOR:
		return tr("VOCE").format({n = tr("POVO_%s_0" % povo)})
	return tr("POVO_%s_%d" % [povo, 1 if povo == s.jogadores[Tropas.JOGADOR].povo else 0])


static func relogio(segundos: float) -> String:
	return "%d:%02d" % [int(segundos / 60.0), int(segundos) % 60]


func fechar() -> void:
	hide()
	fechou.emit()


func _ir_para_menu() -> void:
	hide()
	pediu_menu.emit()


func _unhandled_key_input(e: InputEvent) -> void:
	if visible and e.pressed and not e.echo:
		get_viewport().set_input_as_handled()
		if e.keycode in [KEY_ESCAPE, KEY_F10] and _ao_voltar:
			_ao_voltar.call()


func _abrir(titulo: String, texto: String, volta: Callable) -> void:
	_ao_voltar = volta
	for no: Node in [%Tabela, %Botoes]:
		for f in no.get_children():
			no.remove_child(f)
			f.queue_free()
	%Titulo.text = titulo
	%Texto.text = texto
	%Texto.visible = texto != ""
	%Opcoes.hide()
	show()


func _celula(texto: String, cor: Color) -> Label:
	var r := Label.new()
	r.text = texto
	r.add_theme_color_override("font_color", cor)
	%Tabela.add_child(r)
	return r


func _botao(texto: String, acao: Callable) -> void:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(300, 44)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(Sons.tocar.bind("click"))
	b.pressed.connect(acao)
	%Botoes.add_child(b)
