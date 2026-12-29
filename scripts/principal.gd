extends Node3D
## Leva do menu à partida e de volta: gera o mapa, monta a cena e liga os botões.

@onready var mapa: MapaVisual = $Mapa
@onready var cenario: Cenario = $Cenario
@onready var tropas: Tropas = $Tropas
@onready var comando: Comando = %Comando
@onready var camera: CameraRTS = $Camera
@onready var ceu: Ceu = $Ceu
@onready var avisos: Avisos = %Avisos
@onready var minimapa: Minimapa = %Minimapa
@onready var carregando: Control = %Carregando
@onready var menu: Menu = %Menu
@onready var janela: Janela = %Janela
@onready var sons: Sons = $Sons

var semente := 1
var jogando := false ## Falso no menu.
const ENTRE_GRAVACOES := 45.0 ## Segundos de jogo, pelo relógio.

var _paisagem := 0
var _guardada := {} ## Partida que veio do arquivo e está sendo refeita, ou vazio.
var _desde_a_gravacao := 0.0
var _dados: GeradorMapa.Mapa
var _lados: Array[Dictionary] = [] ## Quem joga a partida que está sendo feita, como em Preferencias.lados().
## Thread própria: gerar() já divide as linhas do relevo pelo WorkerThreadPool e, se também
## rodasse nele, esperaria por vagas que ela mesma ocupa.
var _tarefa: Thread


func _enter_tree() -> void:
	Preferencias.carregar() # antes de o menu ficar pronto e ler as escolhas


func _ready() -> void:
	menu.comecou.connect(comecar_partida)
	menu.continuou.connect(continuar_partida)
	menu.mudou_povo.connect(func() -> void: sons.musica(Preferencias.ler("povo")))
	menu.pediu_ajuda.connect(janela.ajuda)
	menu.pediu_partidas.connect(func() -> void:
		janela.em_disputa = false
		janela.partidas())
	menu.pediu_configuracoes.connect(janela.configuracoes)
	menu.pediu_tela_cheia.connect(_tela_cheia)
	janela.fechou.connect(_retomar)
	janela.pediu_menu.connect(_sair_para_o_menu)
	janela.pediu_salvar.connect(func(lugar: int, nome: String) -> void: salvar(true, lugar, nome))
	janela.pediu_carregar.connect(carregar_partida)
	janela.mudou_qualidade.connect(_mudar_qualidade)
	janela.mudou_teclas.connect(_mostrar_teclas)
	janela.pediu_tela_cheia.connect(_tela_cheia)
	comando.pediu_pausa.connect(pausar)
	%Pausar.pressed.connect(pausar)
	%Reforcos.pressed.connect(cenario.reforcar)
	%Recursos.pressed.connect(cenario.dar_recursos)
	%Experiencia.pressed.connect(cenario.dar_experiencia)
	%Item.pressed.connect(cenario.dar_item)
	%Ataque.pressed.connect(cenario.atacar)
	%Nevoa.toggled.connect(func(v: bool) -> void:
		tropas.nevoa.ativa = v
		ceu.fundo_preto = v)
	%Nomes.toggled.connect(func(v: bool) -> void: tropas.nomes_visiveis = v)
	%Ociosos.pressed.connect(comando.proximo_ocioso)
	_mudar_qualidade()
	_mostrar_teclas()
	randomize()
	abrir_menu()


## A última partida fica parada e fora da vista até a próxima tomar o lugar dela.
func abrir_menu() -> void:
	jogando = false
	_parar()
	sons.campo_mudo = true
	sons.musica(Preferencias.ler("povo"))
	_mostrar_jogo(false)
	carregando.hide()


## Troca o mapa pelo menu, ou o menu pelo mapa, que nunca são desenhados juntos.
func _mostrar_jogo(sim: bool) -> void:
	menu.visible = not sim
	get_viewport().disable_3d = not sim
	get_tree().call_group("jogo", "set_visible", sim)
	%PainelTeste.visible = sim and Preferencias.ler("teste")


## No mapa que a sala mostrou.
func comecar_partida() -> void:
	gerar(menu.sala.semente)


## Volta à partida guardada. Se o arquivo não serve, o menu tira o botão.
func continuar_partida() -> void:
	var d := Gravacao.ler()
	if d:
		gerar(d.partida.semente, d)
	else:
		Gravacao.apagar()
		menu._mostrar_escolhas()


## Abre uma das partidas com nome. Se o arquivo não serve, avisa e deixa como está.
func carregar_partida(lugar: int) -> void:
	var d := Gravacao.ler(lugar)
	if d:
		janela.hide()
		gerar(d.partida.semente, d)
	else:
		janela.partidas(janela._ao_voltar, "PARTIDA_ESTRAGADA")


## Escreve a partida em andamento: sem lugar, na gravação automática. Com "ja", só volta quando ela está no disco.
func salvar(ja := false, lugar := 0, nome := "") -> void:
	if lugar == 0:
		_desde_a_gravacao = 0.0
	var s := tropas.sim
	if not jogando or carregando.visible or not s or not s.em_disputa:
		return
	Gravacao.escrever({povos = s.jogadores.slice(0, s.lados).map(func(j: Jogador) -> String: return j.povo), aliados = s.aliados_de(Tropas.JOGADOR), tempo = s.tempo, nome = nome}, {
		partida = Gravacao.guardar(s, semente), lembranca = tropas.guardar_lembranca(), nevoa = tropas.nevoa.ativa, paisagem = _paisagem,
		grupos = comando.grupos, selecao = tropas.selecao, centro = camera.centro, dist = camera.alvo_dist}, ja, lugar)


func _sair_para_o_menu() -> void:
	salvar()
	abrir_menu()


func gerar(nova: int, guardada := {}) -> void:
	if carregando.visible:
		return
	_guardada = guardada
	semente = nova
	jogando = true
	camera.ativa = false
	tropas.velocidade = 0.0
	carregando.show()
	_tarefa = Thread.new()
	_lados = Preferencias.lados()
	_tarefa.start(_preparar_partida.bind(semente, _lados, Preferencias.sortear(_lados), _guardada))


static func _preparar_partida(qual: int, lados: Array[Dictionary], povos: Array[String], guardada: Dictionary) -> Partida:
	if guardada:
		return Gravacao.refazer(guardada.partida)
	var times: Array[int] = []
	times.assign(lados.map(func(q: Dictionary) -> int: return q.time))
	var s := Cenario.preparar(GeradorMapa.gerar(qual, lados.size()), povos, times)
	Tropas.colorir(s, lados.map(func(q: Dictionary) -> String: return q.povo))
	return s


func _process(dt: float) -> void:
	%Quadros.text = "%d FPS" % Engine.get_frames_per_second()
	if _tarefa and not _tarefa.is_alive():
		var partida: Partida = _tarefa.wait_to_finish()
		_tarefa = null
		_montar(partida)
	elif jogando and not carregando.visible:
		_mostrar_recursos()
		if tropas.velocidade > 0.0:
			_desde_a_gravacao += dt
			if _desde_a_gravacao > ENTRE_GRAVACOES:
				salvar()


func _exit_tree() -> void:
	Gravacao.esperar()
	if _tarefa:
		(_tarefa.wait_to_finish() as Partida).encerrar()


func _montar(partida: Partida) -> void:
	_dados = partida.mapa
	_vestir(_guardada.get("paisagem", Preferencias.ler("paisagem")))
	sons.campo_mudo = false
	if _guardada:
		%Nevoa.set_pressed_no_signal(_guardada.nevoa)
	tropas.comecar(partida, (%Nevoa.button_pressed or not Preferencias.ler("teste")), _guardada.get("lembranca", {}))
	ceu.fundo_preto = tropas.nevoa.ativa
	if _guardada:
		cenario.retomar()
	else:
		cenario.comecar(_lados.map(func(q: Dictionary) -> int: return q.dificuldade))
	tropas.sim.terminou.connect(_terminou)
	ceu.recomecar()
	ceu.tempo = partida.tempo
	comando.comecar(_guardada.get("grupos", {}))
	avisos.comecar(tropas)
	tropas.sim.usou.connect(func(_u: Heroi, k: String, _de: Vector2, _x: float, _z: float, _t: Unidade) -> void:
		if k == "eclipse":
			ceu.eclipse())
	sons.musica(partida.jogadores[Tropas.JOGADOR].povo)
	_mostrar_jogo(true)
	%Semente.text = tr("SEMENTE").format({n = semente})
	ir_para_base()
	camera.dist = 34.0
	camera.alvo_dist = 25.0
	_retomar()
	carregando.hide()
	Sons.tocar("horn")
	if _guardada:
		camera.pular(_guardada.centro)
		camera.alvo_dist = _guardada.dist
		comando.selecionar(_guardada.selecao, true)
		avisos.mostrar(tr("PARTIDA_RETOMADA"), Avisos.BOM)
	else:
		comando.selecionar([cenario.fortaleza.id], true)
		avisos.mostrar(Teclas.texto("DICA_INICIAL"), Avisos.BOM)
	_guardada = {}
	_desde_a_gravacao = 0.0


## Chão, árvores, luz e minimapa da paisagem escolhida.
func _vestir(qual: int) -> void:
	_paisagem = qual
	mapa.montar(_dados, _paisagem)
	ceu.paisagem = _paisagem
	minimapa.montar(_dados, _paisagem)


# ---- partida ----

func pausar() -> void:
	if jogando and not janela.visible and not _tarefa:
		_parar()
		janela.em_disputa = tropas.sim.em_disputa
		janela.pausa()


func _parar() -> void:
	tropas.velocidade = 0.0
	camera.ativa = false
	comando.modo = ""
	ceu.set_process(false)


func _retomar() -> void:
	if not jogando:
		return
	tropas.velocidade = Preferencias.ritmo()
	camera.ativa = true
	ceu.ritmo = tropas.velocidade
	ceu.set_process(true)


func _terminou(_vencedor: int) -> void:
	Gravacao.apagar()
	_parar()
	janela.fim(tropas.sim)


func _mostrar_recursos() -> void:
	var j := tropas.sim.jogadores[Tropas.JOGADOR]
	%Ouro.text = str(int(j.ouro))
	%Madeira.text = str(int(j.madeira))
	%Suprimento.text = "%d/%d" % [j.suprimento, j.limite]
	%Suprimento.modulate = Color(1, 0.45, 0.35) if j.suprimento >= j.limite else Color.WHITE
	%Relogio.text = Janela.relogio(tropas.sim.tempo)
	var n := comando.ociosos().size()
	%Ociosos.visible = n > 0
	%Ociosos.text = tr("OCIOSOS").format({n = n})


func ir_para_base() -> void:
	camera.pular(cenario.base + Vector2(0, 3))


func _tela_cheia() -> void:
	var j := get_window()
	j.mode = Window.MODE_MAXIMIZED if j.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN


func _notification(o_que: int) -> void:
	if o_que == NOTIFICATION_WM_CLOSE_REQUEST:
		salvar(true)
	elif o_que == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		%Semente.text = tr("SEMENTE").format({n = semente})
		_mostrar_teclas()


func _mudar_qualidade() -> void:
	Qualidade.aplicar(get_viewport(), $Sol)
	Qualidade.aplicar(menu.get_node("%Palco").tela, menu.get_node("%Palco").sol)


## Refaz o que mostra o nome de alguma tecla.
func _mostrar_teclas() -> void:
	Teclas.esquecer_nomes()
	%Ajuda.text = Teclas.texto("AJUDA")
	%Ociosos.tooltip_text = Teclas.texto("OCIOSOS_DICA")
	$Interface/Esquerda/Herois.refazer()
	if tropas.sim:
		%PainelTropas.refazer()


func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo:
		return
	match e.keycode:
		KEY_F11: _tela_cheia()
		KEY_F10: pausar()
		_ when camera.ativa and Teclas.acao(e) == "base": ir_para_base()
