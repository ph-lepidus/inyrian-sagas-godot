extends Node3D
## Gera o mapa, monta a cena e liga os botões.

const IDIOMAS := ["en", "pt_BR", "es"]
const PREFS := "user://preferencias.cfg"

@onready var mapa: MapaVisual = $Mapa
@onready var cenario: Cenario = $Cenario
@onready var tropas: Tropas = $Tropas
@onready var comando: Comando = %Comando
@onready var camera: CameraRTS = $Camera
@onready var ceu: Ceu = $Ceu
@onready var avisos: Avisos = %Avisos
@onready var minimapa: Minimapa = %Minimapa
@onready var carregando: Control = %Carregando

var paisagem := 0
var semente := 1
var _dados: GeradorMapa.Mapa
## Thread própria: gerar() já divide as linhas do relevo pelo WorkerThreadPool e, se também
## rodasse nele, esperaria por vagas que ela mesma ocupa.
var _tarefa: Thread


func _ready() -> void:
	var c := ConfigFile.new()
	c.load(PREFS)
	var idioma: String = c.get_value("jogo", "idioma", "en")
	if idioma not in IDIOMAS:
		idioma = "en"
	TranslationServer.set_locale(idioma)
	%Idioma.select(IDIOMAS.find(idioma))
	for i in Paisagens.LISTA.size():
		%Paisagem.add_item("MAPA_%d" % i)
	%Idioma.item_selected.connect(_trocar_idioma)
	%Paisagem.item_selected.connect(_trocar_paisagem)
	%Novo.pressed.connect(func(): gerar(randi_range(1, 100000)))
	%Base.pressed.connect(ir_para_base)
	%Reforcos.pressed.connect(cenario.reforcar)
	%Ataque.pressed.connect(cenario.atacar)
	%Recursos.pressed.connect(cenario.dar_recursos)
	%Ociosos.pressed.connect(comando.proximo_ocioso)
	%Nomes.toggled.connect(func(v: bool): tropas.nomes_visiveis = v)
	%TelaCheia.pressed.connect(_tela_cheia)
	%Sair.pressed.connect(func(): get_tree().quit())
	randomize()
	gerar(randi_range(1, 100000))


func gerar(nova: int) -> void:
	if _tarefa:
		return
	semente = nova
	camera.ativa = false
	carregando.show()
	_tarefa = Thread.new()
	_tarefa.start(GeradorMapa.gerar.bind(nova))


func _process(_dt: float) -> void:
	%Quadros.text = "%d FPS" % Engine.get_frames_per_second()
	if tropas.sim:
		_mostrar_recursos()
	if _tarefa and not _tarefa.is_alive():
		_dados = _tarefa.wait_to_finish()
		_tarefa = null
		mapa.montar(_dados, paisagem)
		tropas.comecar(_dados)
		cenario.comecar()
		comando.comecar()
		avisos.comecar(tropas)
		_vestir()
		ir_para_base()
		camera.dist = 34.0
		camera.alvo_dist = 25.0
		camera.ativa = true
		carregando.hide()


func _exit_tree() -> void:
	if _tarefa:
		_tarefa.wait_to_finish()


func _mostrar_recursos() -> void:
	var j := tropas.sim.jogadores[Tropas.JOGADOR]
	%Ouro.text = str(int(j.ouro))
	%Madeira.text = str(int(j.madeira))
	%Suprimento.text = "%d/%d" % [j.suprimento, j.limite]
	%Suprimento.modulate = Color(1, 0.45, 0.35) if j.suprimento >= j.limite else Color.WHITE
	var n := comando.ociosos().size()
	%Ociosos.visible = n > 0
	%Ociosos.text = tr("OCIOSOS").format({n = n})


## O que depende só da paisagem, fora o mapa.
func _vestir() -> void:
	ceu.paisagem = paisagem
	minimapa.montar(_dados, paisagem)
	_escrever()


func _escrever() -> void:
	%Semente.text = tr("SEMENTE").format({n = semente})


func ir_para_base() -> void:
	if _dados:
		camera.pular(Vector2(_dados.bases[0][0], _dados.bases[0][1] + 3.0))


func _trocar_paisagem(i: int) -> void:
	paisagem = i
	%Paisagem.select(i)
	if _dados and not _tarefa: # a partida continua de onde estava
		mapa.montar(_dados, paisagem)
		tropas.reassentar()
		_vestir()


func _trocar_idioma(i: int) -> void:
	%Idioma.select(i)
	TranslationServer.set_locale(IDIOMAS[i])
	_escrever()
	var c := ConfigFile.new()
	c.load(PREFS)
	c.set_value("jogo", "idioma", IDIOMAS[i])
	c.save(PREFS)


func _tela_cheia() -> void:
	var j := get_window()
	j.mode = Window.MODE_MAXIMIZED if j.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN


func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo:
		return
	match e.keycode:
		KEY_F11: _tela_cheia()
		KEY_SPACE: ir_para_base()
