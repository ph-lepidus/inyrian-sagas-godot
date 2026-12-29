class_name Avisos
extends VBoxContainer
## Mensagens curtas acima do painel: o que falta, o que ficou pronto e onde há ataque.

const DURACAO := 5.0
const ENTRE_ALERTAS := 14.0
const BOM := Color(0.65, 1, 0.6)
const RUIM := Color(1, 0.6, 0.45)

@export var minimapa: Minimapa
@export var camera: CameraRTS
var _tropas: Tropas
var _ultimo_alerta := -99.0


func comecar(tropas: Tropas) -> void:
	_tropas = tropas
	_ultimo_alerta = -99.0
	for f in get_children():
		f.queue_free()
	tropas.sim.avisou.connect(_avisou)
	tropas.sim.sob_ataque.connect(_sob_ataque)
	tropas.sim.subiu_de_nivel.connect(func(h: Heroi) -> void: _avisou(h.dono, "HEROI_SUBIU", {n = h.tipo, nivel = h.nivel}, true))
	tropas.sim.recolheu.connect(func(h: Heroi, i: Simulacao.ItemNoChao) -> void: _avisou(h.dono, "ITEM_RECEBIDO", {n = h.tipo, item = "ITEM_" + i.tipo}, true))
	tropas.sim.bolsa_cheia.connect(func(h: Heroi) -> void: _avisou(h.dono, "BOLSA_CHEIA", {n = h.tipo}, false))


func _avisou(dono: int, chave: String, dados: Dictionary, bom: bool) -> void:
	if dono == Tropas.JOGADOR:
		mostrar(Teclas.texto(chave).format({n = tr(dados.get("n", "")), altar = tr(dados.get("altar", "")), item = tr(dados.get("item", "")), nivel = dados.get("nivel", 0)}), BOM if bom else RUIM)
		if not bom:
			Sons.tocar("err")


func mostrar(texto: String, cor: Color) -> void:
	for f in get_children():
		if (f as Label).text == texto and not f.is_queued_for_deletion():
			remove_child(f)
			f.queue_free()
	var r := Label.new()
	r.text = texto
	r.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r.add_theme_font_size_override("font_size", 19)
	r.add_theme_color_override("font_color", cor)
	r.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	r.add_theme_constant_override("outline_size", 7)
	add_child(r)
	if get_child_count() > 4:
		var velha := get_child(0)
		remove_child(velha)
		velha.queue_free()
	var t := r.create_tween()
	t.tween_interval(DURACAO - 0.6)
	t.tween_property(r, "modulate:a", 0.0, 0.6)
	t.tween_callback(r.queue_free)


## Avisa da base e dos trabalhadores sempre; das tropas, só se a luta está fora da tela.
func _sob_ataque(t: Unidade) -> void:
	if t.dono != Tropas.JOGADOR or _tropas.sim.tempo - _ultimo_alerta < ENTRE_ALERTAS:
		return
	var p := _tropas.no_solo(t.x, t.z)
	var na_tela := not camera.is_position_behind(p) and get_viewport_rect().has_point(camera.unproject_position(p))
	if na_tela and not t.f.predio and not t.f.trabalhador:
		return
	_ultimo_alerta = _tropas.sim.tempo
	Sons.tocar("alert")
	minimapa.alertar(Vector2(t.x, t.z))
	mostrar(tr("BASE_ATACADA" if t.f.predio else "TRABALHADORES_ATACADOS" if t.f.trabalhador else "TROPAS_ATACADAS"), Color(1, 0.45, 0.3))
