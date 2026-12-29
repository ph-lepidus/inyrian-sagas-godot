class_name Sons
extends Node
## Efeitos sonoros e música, com os volumes e as regras de audio.js, do jogo web. Os arquivos de
## sons/ saem de ferramentas/exportar_sons.js.

const GANHO_DA_MUSICA := 0.25 ## Os arquivos dela são gravados quatro vezes mais altos.
const INTERVALO := {clash = 0.05, arrow = 0.05, chop = 0.12, hit = 0.05} ## Segundos entre dois iguais.
const INTERVALO_COMUM := 0.04
## Os que mudam um pouco de tom a cada vez.
const VARIAM := ["clash", "thud", "arrow", "hit", "gun", "magic", "fire", "ice", "boom", "chop", "build", "die", "roar", "sel", "ord"]
const DO_MENU := "res://sons/musica_menu.ogg"
const VOLTA_DO_MENU := 0.55 ## Segundo em que ela recomeça: o começo já traz o eco do fim.
const DAS_PARTIDAS := ["res://sons/partida_dragoes.ogg", "res://sons/partida_lago.ogg", "res://sons/partida_mercado.ogg"]
const LADOS := 3 ## Posições entre o centro e o canto da tela.
const PARA_O_LADO := 0.8 ## O quanto um som do canto pende para ele.
const CENTRO := 0.707 ## O jogo web divide assim um som do meio entre as duas caixas.

@export var camera: CameraRTS
@export var tropas: Tropas

var campo_mudo := true ## No menu, a luta de trás não se ouve.
static var _este: Sons
var _efeitos := AudioStreamPlayer.new()
var _musica := AudioStreamPlayer.new()
var _arquivos := {}
var _ultimo := {} ## Som -> quando tocou, em milissegundos.
var _povo := "" ## De quem é a música: um povo, "menu" ou "partida".
var _fila := [] ## As músicas de partida que ainda não tocaram nesta volta.
var _anterior := ""
var _troca: Tween
var _calor := 0.0 ## De 0 a 1, o quanto o jogador está em luta. Chama os tambores.
var _tambores := [0.0, 0.0]


func _enter_tree() -> void:
	_este = self


func _exit_tree() -> void:
	_efeitos.stop()
	_musica.stop()
	if _este == self:
		_este = null


func _ready() -> void:
	_montar_mesa()
	var varios := AudioStreamPolyphonic.new()
	varios.polyphony = 64
	_efeitos.stream = varios
	_musica.bus = "Musica"
	_musica.volume_linear = GANHO_DA_MUSICA
	add_child(_efeitos)
	add_child(_musica)
	_musica.finished.connect(_acabou)
	_efeitos.play()
	ajustar_volumes()


## Um canal para a música, um para os efeitos e, dentro dele, um para cada posição entre as caixas.
static func _montar_mesa() -> void:
	if AudioServer.get_bus_index("Efeitos") >= 0:
		return
	_canal("Musica", "Master")
	_canal("Efeitos", "Master")
	for i in range(-LADOS, LADOS + 1):
		var p := AudioEffectPanner.new()
		p.pan = tan(i * PARA_O_LADO / LADOS * PI / 4.0)
		AudioServer.add_bus_effect(_canal("Lado%d" % i, "Efeitos"), p)
	# Mesma curva do compressor do navegador: sobe o que é baixo e segura as batalhas.
	var c := AudioEffectCompressor.new()
	c.threshold = -15.7
	c.ratio = 1.5
	c.gain = 2.3
	c.attack_us = 3000.0
	c.release_ms = 250.0
	AudioServer.add_bus_effect(0, c)
	var teto := AudioEffectHardLimiter.new()
	teto.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, teto)


static func _canal(nome: String, para: String) -> int:
	var i := AudioServer.bus_count
	AudioServer.add_bus(i)
	AudioServer.set_bus_name(i, nome)
	AudioServer.set_bus_send(i, para)
	return i


static func ajustar_volumes() -> void:
	for c in ["Efeitos", "Musica"]:
		var v: float = Preferencias.ler("volume_" + c.to_lower())
		var i := AudioServer.get_bus_index(c)
		if i >= 0:
			AudioServer.set_bus_volume_linear(i, v)
			AudioServer.set_bus_mute(i, v <= 0.0)


# ---- efeitos ----

## Som da interface, sem lugar no mapa.
static func tocar(som: String, volume := 1.0) -> void:
	if _este:
		_este._tocar(som, volume, 0)


## Verdade se a partida não deve ser ouvida.
static func calado() -> bool:
	return not _este or _este.campo_mudo


## Som de um ponto do mapa: mais baixo longe do centro da tela e calado sob a névoa.
static func no_mapa(som: String, x: float, z: float, volume := 1.0) -> void:
	if calado() or not _este.tropas.nevoa.ve_ponto(x, z):
		return
	var d := Vector2(x, z) - _este.camera.centro
	volume *= clampf(1.15 - d.length() / 34.0, 0.0, 1.0)
	if volume >= 0.03:
		_este._tocar(som, volume, roundi(clampf(d.x / 26.0, -PARA_O_LADO, PARA_O_LADO) / PARA_O_LADO * LADOS))


func _tocar(som: String, volume: float, lado: int) -> void:
	var agora := Time.get_ticks_msec()
	if agora - _ultimo.get(som, -1000) < INTERVALO.get(som, INTERVALO_COMUM) * 1000.0 or AudioServer.is_bus_mute(AudioServer.get_bus_index("Efeitos")):
		return
	_ultimo[som] = agora
	if not _arquivos.has(som):
		_arquivos[som] = load("res://sons/%s.wav" % som)
	volume *= CENTRO * cos(lado * PARA_O_LADO / LADOS * PI / 4.0)
	var mesa := _efeitos.get_stream_playback() as AudioStreamPlaybackPolyphonic
	mesa.play_stream(_arquivos[som], 0.0, linear_to_db(volume), randf_range(0.92, 1.08) if som in VARIAM else 1.0,
		AudioServer.PLAYBACK_TYPE_DEFAULT, "Lado%d" % lado)


## Clique em todos os botões e listas dentro de um nó.
static func nos_botoes(no: Node) -> void:
	for b in no.find_children("*", "BaseButton", true, false):
		if b is OptionButton:
			b.item_selected.connect(func(_i: int) -> void: tocar("click"))
		else:
			b.pressed.connect(tocar.bind("click"))


# ---- música ----

## A do menu. O arquivo dela não está no repositório (veja o README); sem ele, toca a do povo escolhido.
func musica_do_menu() -> void:
	musica("menu" if ResourceLoader.exists(DO_MENU) else Preferencias.ler("povo"))


## As das partidas, uma depois da outra. Também não estão no repositório; sem elas, toca a do povo, com os tambores.
func musica_da_partida(povo: String) -> void:
	musica(povo if _das_partidas().is_empty() else "partida")


static func _das_partidas() -> Array:
	return DAS_PARTIDAS.filter(func(a: String) -> bool: return ResourceLoader.exists(a))


## Sorteia a ordem a cada volta, sem tocar a mesma duas vezes seguidas.
func _proxima() -> AudioStream:
	if _fila.is_empty():
		_fila = _das_partidas()
		_fila.shuffle()
		if _fila.size() > 1 and _fila[0] == _anterior:
			_fila.append(_fila.pop_front())
	_anterior = _fila.pop_front()
	var m: AudioStreamOggVorbis = load(_anterior)
	m.loop = false
	return m


## Só as das partidas chegam ao fim; as outras se repetem.
func _acabou() -> void:
	if _povo == "partida":
		_musica.stream = _proxima()
		_musica.play()


## Passa à música de um povo, à do menu ou às das partidas. Se já é a dele, ela segue de onde está.
func musica(povo: String) -> void:
	if povo == _povo:
		return
	var primeira := _povo == ""
	_povo = povo
	if _troca:
		_troca.kill()
	_troca = create_tween()
	if not primeira:
		_troca.tween_property(_musica, "volume_linear", 0.0, 0.5)
	_troca.tween_callback(func() -> void:
		_musica.stream = _proxima() if povo == "partida" else _faixa(povo)
		_musica.volume_linear = GANHO_DA_MUSICA
		_musica.play())


## A melodia do povo e os dois tambores, que tocam sempre juntos e só mudam de volume. A do menu é uma só.
static func _faixa(povo: String) -> AudioStream:
	if povo == "menu":
		var unica: AudioStreamOggVorbis = load(DO_MENU)
		unica.loop = true
		unica.loop_offset = VOLTA_DO_MENU
		return unica
	var s := AudioStreamSynchronized.new()
	s.stream_count = 3
	var m: AudioStreamOggVorbis = load("res://sons/musica_%s.ogg" % povo)
	m.loop = true
	s.set_sync_stream(0, m)
	for i in [1, 2]:
		var t: AudioStreamWAV = load("res://sons/tambor%d_%s.wav" % [i, povo])
		t.loop_mode = AudioStreamWAV.LOOP_FORWARD
		t.loop_end = roundi(t.get_length() * t.mix_rate)
		s.set_sync_stream(i, t)
		s.set_sync_stream_volume(i, -80.0)
	return s


func _process(dt: float) -> void:
	_musica.stream_paused = AudioServer.is_bus_mute(AudioServer.get_bus_index("Musica"))
	if tropas.velocidade > 0.0:
		_calor += (_em_luta() - _calor) * minf(1.0, dt * tropas.velocidade * 0.4)
	var s := _musica.stream as AudioStreamSynchronized
	if not s:
		return
	var forca := (0.16 + _calor * 0.22) / 0.16
	_bater(s, 0, forca if _povo == "o" or _calor > 0.3 else 0.0, dt)
	_bater(s, 1, forca if _calor > 0.5 else 0.0, dt)


## Entra e sai aos poucos, para não estalar.
func _bater(s: AudioStreamSynchronized, i: int, forca: float, dt: float) -> void:
	_tambores[i] = move_toward(_tambores[i], forca, dt * 4.0)
	s.set_sync_stream_volume(i + 1, maxf(-80.0, linear_to_db(_tambores[i])))


## Parte do exército em combate; oito tropas já valem por inteiro.
func _em_luta() -> float:
	if campo_mudo or not tropas.sim:
		return 0.0
	var n := 0
	for u: Unidade in tropas.sim.unidades.values():
		if u.dono == Tropas.JOGADOR and not u.f.predio and not u.escondida and tropas.sim.em_combate(u):
			n += 1
	return minf(1.0, n / 8.0)
