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
var jogando := false ## Falso no menu, onde a IA joga sozinha ao fundo.
const ENTRE_GRAVACOES := 45.0 ## Segundos de jogo, pelo relógio.

var _paisagem := 0
var _guardada := {} ## Partida que veio do arquivo e está sendo refeita, ou vazio.
var _desde_a_gravacao := 0.0
var _dados: GeradorMapa.Mapa
## Thread própria: gerar() já divide as linhas do relevo pelo WorkerThreadPool e, se também
## rodasse nele, esperaria por vagas que ela mesma ocupa.
var _tarefa: Thread
var _depois := false ## Pediram outro mapa enquanto um era gerado: o que está vindo já não serve.


func _enter_tree() -> void:
	Preferencias.carregar() # antes de o menu ficar pronto e ler as escolhas


func _ready() -> void:
	menu.comecou.connect(comecar_partida)
	menu.continuou.connect(continuar_partida)
	menu.mudou_paisagem.connect(_mudar_paisagem)
	menu.mudou_povo.connect(_trocar_demonstracao)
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


func abrir_menu() -> void:
	gerar(randi_range(1, 100000), false)


func comecar_partida() -> void:
	gerar(randi_range(1, 100000), true)


## Volta à partida guardada. Se o arquivo não serve, o menu tira o botão.
func continuar_partida() -> void:
	var d := Gravacao.ler()
	if d:
		gerar(d.partida.semente, true, d)
	else:
		Gravacao.apagar()
		menu._mostrar_escolhas()


## Abre uma das partidas com nome. Se o arquivo não serve, avisa e deixa como está.
func carregar_partida(lugar: int) -> void:
	var d := Gravacao.ler(lugar)
	if d:
		janela.hide()
		gerar(d.partida.semente, true, d)
	else:
		janela.partidas(janela._ao_voltar, "PARTIDA_ESTRAGADA")


## Escreve a partida em andamento: sem lugar, na gravação automática. Com "ja", só volta quando ela está no disco.
func salvar(ja := false, lugar := 0, nome := "") -> void:
	if lugar == 0:
		_desde_a_gravacao = 0.0
	var s := tropas.sim
	if not jogando or carregando.visible or not s or not s.em_disputa:
		return
	Gravacao.escrever({povos = s.jogadores.slice(0, s.lados).map(func(j: Jogador) -> String: return j.povo), tempo = s.tempo, nome = nome}, {
		partida = Gravacao.guardar(s, semente), lembranca = tropas.guardar_lembranca(), nevoa = tropas.nevoa.ativa, paisagem = _paisagem,
		grupos = comando.grupos, selecao = tropas.selecao, centro = camera.centro, dist = camera.alvo_dist}, ja, lugar)


func _sair_para_o_menu() -> void:
	salvar()
	abrir_menu()


func gerar(nova: int, para_jogar: bool, guardada := {}) -> void:
	if carregando.visible and _tarefa:
		return
	_guardada = guardada
	semente = nova
	jogando = para_jogar
	camera.ativa = false
	tropas.velocidade = 0.0
	carregando.show()
	_preparar()


## Outros povos no menu: a luta de trás muda quando a nova estiver pronta, sem tela de espera.
func _trocar_demonstracao() -> void:
	if not carregando.visible:
		_preparar()


func _preparar() -> void:
	_depois = _tarefa != null
	if _depois:
		return
	_tarefa = Thread.new()
	_tarefa.start(_preparar_partida.bind(semente, Preferencias.povos(), jogando, _guardada))


static func _preparar_partida(qual: int, povos: Array[String], para_jogar: bool, guardada: Dictionary) -> Partida:
	if guardada:
		return Gravacao.refazer(guardada.partida)
	return Cenario.preparar(GeradorMapa.gerar(qual), povos, para_jogar)


func _process(dt: float) -> void:
	%Quadros.text = "%d FPS" % Engine.get_frames_per_second()
	if _tarefa and not _tarefa.is_alive():
		var partida: Partida = _tarefa.wait_to_finish()
		_tarefa = null
		if _depois:
			partida.encerrar()
			_preparar()
		else:
			_montar(partida)
	elif carregando.visible:
		pass
	elif jogando:
		_mostrar_recursos()
		if tropas.velocidade > 0.0:
			_desde_a_gravacao += dt
			if _desde_a_gravacao > ENTRE_GRAVACOES:
				salvar()
	else:
		_passear(dt)


func _exit_tree() -> void:
	Gravacao.esperar()
	if _tarefa:
		(_tarefa.wait_to_finish() as Partida).encerrar()


func _montar(partida: Partida) -> void:
	_dados = partida.mapa
	_vestir(_guardada.get("paisagem", Preferencias.ler("paisagem")))
	sons.campo_mudo = not jogando
	if _guardada:
		%Nevoa.set_pressed_no_signal(_guardada.nevoa)
	tropas.comecar(partida, jogando and (%Nevoa.button_pressed or not Preferencias.ler("teste")), _guardada.get("lembranca", {}))
	ceu.fundo_preto = tropas.nevoa.ativa
	if _guardada:
		cenario.retomar()
		tropas.sim.terminou.connect(_terminou)
	elif jogando:
		cenario.comecar(Preferencias.ler("dificuldade"))
		tropas.sim.terminou.connect(_terminou)
	else:
		cenario.demonstrar()
	ceu.recomecar()
	if jogando:
		ceu.tempo = partida.tempo
	comando.comecar(_guardada.get("grupos", {}))
	avisos.comecar(tropas)
	tropas.sim.usou.connect(func(_u: Heroi, k: String, _de: Vector2, _x: float, _z: float, _t: Unidade) -> void:
		if k == "eclipse":
			ceu.eclipse())
	sons.musica(partida.jogadores[Tropas.JOGADOR].povo)
	menu.visible = not jogando
	get_tree().call_group("jogo", "set_visible", jogando)
	%PainelTeste.visible = jogando and Preferencias.ler("teste")
	%Semente.text = tr("SEMENTE").format({n = semente})
	if carregando.visible: # senão é o menu trocando de povo, e a câmera fica onde está
		ir_para_base()
		camera.dist = 34.0
		camera.alvo_dist = 25.0
	_retomar()
	carregando.hide()
	if jogando:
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


func _mudar_paisagem() -> void:
	if _dados and not _tarefa:
		_vestir(Preferencias.ler("paisagem"))
		tropas.reassentar()


## A câmera do menu ronda a base, deixada à direita do texto.
func _passear(dt: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var ponto := cenario.base + Vector2(sin(t * 0.07) * 6.0 - 9.0, cos(t * 0.05) * 5.0 + 2.0)
	camera.centro = camera.centro.lerp(ponto, minf(1.0, dt))
	camera.dist = lerpf(camera.dist, 27.0, minf(1.0, dt * 0.5))
	camera.posicionar()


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
	tropas.velocidade = Preferencias.ritmo() if jogando else 1.0
	camera.ativa = jogando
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
