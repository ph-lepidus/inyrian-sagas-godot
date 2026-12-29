class_name Janela
extends ColorRect
## Janela no meio da tela, com o jogo parado atrás: pausa, ajuda, partidas salvas e fim da partida.

signal fechou
signal pediu_menu
signal pediu_tela_cheia
signal pediu_salvar(lugar: int, nome: String)
signal pediu_carregar(lugar: int)

const AJUDA := ["SELECIONAR", "BOTAO_DIREITO", "TECLAS", "FILA", "GRUPOS", "HEROIS", "CRIATURAS", "NEVOA", "CAMERA", "BASE"]

var em_disputa := false ## Há uma partida em andamento atrás da janela, que dá para salvar.
var _duvida: Button ## Botão que espera o segundo clique.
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
	_botao("SALVAR_OU_CARREGAR", partidas.bind(pausa))
	_botao("COMO_JOGAR", ajuda.bind(pausa))
	_botao("TELA_CHEIA", pediu_tela_cheia.emit)
	_botao("SALVAR_E_SAIR", _ir_para_menu)


func ajuda(volta := fechar) -> void:
	_abrir("COMO_JOGAR", "AJUDA_META", volta)
	%Tabela.columns = 2
	for a in AJUDA:
		_celula("AJUDA_" + a, Color(0.95, 0.8, 0.45))
		var r := _celula("AJUDA_%s_D" % a, Color(0.88, 0.9, 0.94))
		r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		r.custom_minimum_size.x = 700
	_botao("VOLTAR", volta)


## Os lugares para salvar. O nome se escreve na própria linha.
func partidas(volta := fechar, recado := "PARTIDAS_META") -> void:
	_abrir("PARTIDAS_SALVAS", recado, volta)
	%Tabela.columns = 2
	for i in range(1, Gravacao.LUGARES + 1):
		_lugar(i, partidas.bind(volta))
	_botao("VOLTAR", volta)


func _lugar(i: int, de_novo: Callable) -> void:
	var r := Gravacao.resumo(i)
	var existe := Gravacao.existe(i)
	var textos := VBoxContainer.new()
	textos.add_theme_constant_override("separation", 0)
	textos.custom_minimum_size = Vector2(330, 54)
	textos.alignment = BoxContainer.ALIGNMENT_CENTER
	%Tabela.add_child(textos)
	var nome := LineEdit.new()
	nome.name = "Nome%d" % i
	nome.max_length = Gravacao.LETRAS_DO_NOME
	nome.text = r.get("nome", "")
	nome.placeholder_text = tr("PARTIDA_N").format({n = i}) if em_disputa else tr("LUGAR_VAZIO")
	nome.editable = em_disputa or not r.is_empty()
	nome.focus_mode = Control.FOCUS_ALL if nome.editable else Control.FOCUS_NONE
	nome.tooltip_text = "MUDAR_NOME" if nome.editable else ""
	nome.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	nome.tooltip_auto_translate_mode = Node.AUTO_TRANSLATE_MODE_ALWAYS
	textos.add_child(nome)
	if existe:
		var sobre := Label.new()
		sobre.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		sobre.text = "  " + (_sobre(r) if r else tr("PARTIDA_DE_OUTRA_VERSAO"))
		sobre.add_theme_font_size_override("font_size", 13)
		sobre.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
		textos.add_child(sobre)

	var salvar := func() -> void:
		var n := nome.text.strip_edges()
		pediu_salvar.emit(i, n if n else tr("PARTIDA_N").format({n = i}))
		de_novo.call()
	var renomear := func() -> void:
		var n := nome.text.strip_edges()
		if r and n:
			Gravacao.renomear(i, n)
	nome.focus_exited.connect(renomear)
	nome.text_submitted.connect(func(_t: String) -> void:
		if r:
			nome.release_focus()
		elif not existe:
			salvar.call())

	var botoes := HBoxContainer.new()
	botoes.name = "Lugar%d" % i
	botoes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	botoes.custom_minimum_size.x = 384 if em_disputa else 256 # a janela não muda de largura entre um clique e outro
	%Tabela.add_child(botoes)
	if em_disputa:
		_botao_do_lugar(botoes, "SUBSTITUIR" if existe else "SALVAR", salvar, existe)
	if not r.is_empty():
		_botao_do_lugar(botoes, "CARREGAR", pediu_carregar.emit.bind(i), em_disputa)
	if existe:
		_botao_do_lugar(botoes, "APAGAR", func() -> void:
			Gravacao.apagar(i)
			de_novo.call(), true)


## Povos, tempo de jogo e quando foi salva.
func _sobre(r: Dictionary) -> String:
	var d := Time.get_datetime_dict_from_unix_time(int(r.quando) + int(Time.get_time_zone_from_system().bias) * 60)
	return "%s · %s" % [resumo_da_partida(r), tr("DATA_E_HORA").format({d = "%02d" % d.day, m = "%02d" % d.month, h = "%02d:%02d" % [d.hour, d.minute]})]


## O que não tem volta só acontece no segundo clique.
func _botao_do_lugar(onde: Node, texto: String, acao: Callable, com_duvida: bool) -> void:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(125, 36)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(Sons.tocar.bind("click"))
	b.pressed.connect(func() -> void:
		var decidiu := b == _duvida or not com_duvida
		if _duvida:
			_duvida.text = _duvida.get_meta("texto")
			_duvida = null
		if decidiu:
			acao.call()
		else:
			b.set_meta("texto", texto)
			b.text = "TEM_CERTEZA"
			_duvida = b)
	onde.add_child(b)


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


## "Varograd × Velachia · 12:34"
static func resumo_da_partida(r: Dictionary) -> String:
	var t := TranslationServer.translate
	return t.call("PARTIDA_GUARDADA").format({a = t.call("POVO_" + r.povos[0]), b = t.call("POVO_" + r.povos[1]), t = relogio(r.tempo)})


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
	_duvida = null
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
