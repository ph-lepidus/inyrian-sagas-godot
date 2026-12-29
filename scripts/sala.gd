class_name Sala
extends Control
## Sala do Skirmish: os dois times, com até quatro IAs em cada um, e o mapa da próxima partida. As escolhas ficam
## em Preferencias, que a tela principal lê ao começar.

signal comecou
signal voltou
signal mudou_povo
signal mudou_paisagem

const RETRATOS := {h = "H_radomir", a = "H_naevys", o = "H_grukh", v = "H_dmitar"} ## A pé, para o rosto caber no quadro.
const NA_TELA := 0.5 ## Segundos que o painel leva para descer.
const CENA_DA_VAGA := preload("res://vaga.tscn")

var semente := 0 ## Do mapa que aparece, e que a partida vai usar.
var _jogado := false ## A partida seguinte ganha outro mapa.
var _mapa: GeradorMapa.Mapa
var _vagas: Array[VagaDaSala] = [] ## A do jogador e, depois, as de Preferencias.
var _retratos := {}
var _tarefa: Thread ## O mapa é feito à parte, para a tela não parar.
var _descida: Tween


func _ready() -> void:
	for p in RETRATOS:
		_retratos[p] = Icones.fotografar(RETRATOS[p], Tropas.COR_DO_POVO[p], self)
	for i in Preferencias.POR_TIME * 2 + 1:
		var v: VagaDaSala = CENA_DA_VAGA.instantiate()
		(%Aliados if i <= Preferencias.POR_TIME else %Inimigos).add_child(v)
		v.preparar(i + 1, i == 0)
		v.mudou.connect(_mudar_vaga.bind(i - 1))
		_vagas.append(v)
	%Inimigos.move_child(%CadaUmPorSi, -1)
	for i in Paisagens.LISTA.size():
		%Paisagem.add_item("MAPA_%d" % i)
	%Paisagem.item_selected.connect(func(i: int) -> void:
		Preferencias.mudar("paisagem", i)
		_mostrar_mapa()
		mudou_paisagem.emit())
	Preferencias.listar_velocidades(%Velocidade)
	%Teste.toggled.connect(func(v: bool) -> void: Preferencias.mudar("teste", v))
	%CadaUmPorSi.toggled.connect(func(v: bool) -> void:
		Preferencias.mudar("cada_um_por_si", v)
		mostrar())
	%OutroMapa.pressed.connect(sortear_mapa)
	%Voltar.pressed.connect(voltou.emit)
	%Comecar.pressed.connect(func() -> void:
		_jogado = true
		comecou.emit())
	sortear_mapa()
	visibility_changed.connect(_ao_mudar)
	_ao_mudar()


func _ao_mudar() -> void:
	set_process(is_visible_in_tree())
	if is_visible_in_tree():
		if _jogado:
			_jogado = false
			sortear_mapa()
		mostrar()
		_descer()


## Relê as escolhas.
func mostrar() -> void:
	var lados := Preferencias.lados()
	var cores := _cores(lados)
	var vazias := range(_vagas.size())
	for i in lados.size():
		var q := lados[i]
		var n: int = q.vaga + 1
		vazias.erase(n)
		_vagas[n].mostrar(q.povo + str(q.dificuldade), tr("EU") if i == 0 else tr("IA_N").format({n = i}), cores[i], _retratos.get(q.povo))
	for n: int in vazias:
		_vagas[n].mostrar("", "", Vector3.ZERO, null)
	var inimigos := lados.filter(func(q: Dictionary) -> bool: return q.time != 0).size()
	%Conta.text = tr("CONTA_DOS_TIMES").format({a = lados.size() - inimigos, b = inimigos})
	%SobrePovo.text = "POVO_%s_D" % lados[0].povo
	%Paisagem.select(Preferencias.ler("paisagem"))
	%Velocidade.select(Preferencias.ler("velocidade"))
	%Teste.set_pressed_no_signal(Preferencias.ler("teste"))
	%CadaUmPorSi.set_pressed_no_signal(Preferencias.ler("cada_um_por_si"))
	%CadaUmPorSi.modulate.a = 1.0 if inimigos > 1 else 0.0 # o lugar dele fica, para as vagas não pularem
	%CadaUmPorSi.disabled = inimigos < 2
	%Comecar.disabled = inimigos == 0
	%FaltaInimigo.visible = inimigos == 0
	_mostrar_mapa()


func _mudar_vaga(valor: String, vaga: int) -> void:
	if vaga >= 0:
		Preferencias.mudar_vaga(vaga, valor)
	else:
		Preferencias.mudar("povo", valor[0])
		mudou_povo.emit()
	mostrar()


func _cores(lados: Array[Dictionary]) -> Array[Vector3]:
	return Tropas.cores_dos_povos(lados.map(func(q: Dictionary) -> String: return q.povo))


# ---- mapa ----

func sortear_mapa() -> void:
	semente = randi_range(1, 100000)
	_mostrar_mapa()


## O mapa muda com o número de lados, porque cada um tem a sua base.
func _serve(m: GeradorMapa.Mapa) -> bool:
	return m != null and m.semente == semente and m.lados == maxi(3, Preferencias.lados().size())


func _mostrar_mapa() -> void:
	if not is_visible_in_tree():
		return
	var lados := Preferencias.lados()
	var pronto := _serve(_mapa)
	%Mapa.mostrar(_mapa if pronto else null, Preferencias.ler("paisagem"), lados, _cores(lados))
	%Fazendo.visible = not pronto
	%SobreMapa.text = tr("SOBRE_O_MAPA").format({b = lados.size(), m = _mapa.minas.size() + _mapa.expansoes.size() + _mapa.meios.size() + 1,
		c = _mapa.pequenos.size() + _mapa.expansoes.size() + _mapa.meios.size() + _mapa.distantes.size() + 1}) if pronto and lados.size() > 1 else ""


func _process(_dt: float) -> void:
	if _tarefa and not _tarefa.is_alive():
		_mapa = _tarefa.wait_to_finish()
		_tarefa = null
		_mostrar_mapa()
	if not _tarefa and not _serve(_mapa):
		_tarefa = Thread.new()
		_tarefa.start(GeradorMapa.gerar.bind(semente, Preferencias.lados().size()))


func _exit_tree() -> void:
	if _tarefa:
		_tarefa.wait_to_finish()


# ---- tela ----

## O painel desce pelas correntes e balança ao parar.
func _descer() -> void:
	if _descida:
		_descida.kill()
	%Pendurada.position.y = -900.0
	_descida = create_tween()
	_descida.tween_property(%Pendurada, "position:y", 0.0, NA_TELA).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _notification(o_que: int) -> void:
	if o_que == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		mostrar()
