class_name FaixaDeHerois
extends HBoxContainer
## Retratos dos heróis do jogador, embaixo do botão do menu: vida, mana, nível e aviso de ponto para
## gastar. A posição é a tecla: de início, F1 e F2.

const LADO := 54.0
const DOURADO := Color(1, 0.85, 0.4)

@export var comando: Comando
@export var icones: Icones
var _mostrados := []


func _process(_dt: float) -> void:
	if not is_visible_in_tree() or not comando.tropas.sim:
		return
	var l := comando.meus_herois()
	var agora := l.map(func(h: Heroi) -> Array: return [h.tipo, h.vida > 0.0])
	if agora != _mostrados:
		_mostrados = agora
		_refazer(l)
	for i in l.size():
		_atualizar(get_child(i), l[i])


## As teclas mudaram: refaz no próximo quadro.
func refazer() -> void:
	_mostrados = []


func _refazer(l: Array[Heroi]) -> void:
	for f in get_children():
		remove_child(f)
		f.queue_free()
	for i in l.size():
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(LADO, LADO + 13.0)
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.pressed.connect(comando.chamar_heroi.bind(i))
		var borda := StyleBoxFlat.new()
		borda.bg_color = Color(0.08, 0.09, 0.13, 0.85)
		borda.set_corner_radius_all(4)
		for s in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(s, borda)
		add_child(b)
		var rosto := TextureRect.new()
		rosto.name = "Rosto"
		rosto.texture = icones.de(l[i].tipo, Tropas.JOGADOR)
		rosto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rosto.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rosto.position = Vector2(2, 2)
		rosto.size = Vector2.ONE * (LADO - 4.0)
		b.add_child(rosto)
		_barra(b, "Vida", LADO, Color(0.25, 0.8, 0.25))
		_barra(b, "Mana", LADO + 6.0, Color(0.3, 0.5, 1))
		for t in [["Tecla", Teclas.nome("h%d" % (i + 1)), false], ["Nivel", "", true]]:
			var r := Label.new()
			r.text = t[1]
			BotaoOrdem.por_etiqueta(b, r, t[2])
			r.name = t[0]
			r.offset_bottom = -14.0


func _barra(b: Button, nome: String, y: float, cor: Color) -> void:
	var fundo := ColorRect.new()
	fundo.color = Color(0, 0, 0, 0.7)
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fundo.position = Vector2(3, y)
	fundo.size = Vector2(LADO - 6.0, 4)
	b.add_child(fundo)
	var cheio := ColorRect.new()
	cheio.name = nome
	cheio.color = cor
	cheio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cheio.position = fundo.position
	cheio.size = fundo.size
	b.add_child(cheio)


func _atualizar(b: Button, h: Heroi) -> void:
	var vivo := h.vida > 0.0
	b.get_node("Vida").size.x = (LADO - 6.0) * h.vida / h.vida_max if vivo else 0.0
	b.get_node("Mana").size.x = (LADO - 6.0) * h.mana / h.mana_max if vivo else 0.0
	b.get_node("Nivel").text = str(h.nivel)
	b.get_node("Rosto").modulate = Color.WHITE if vivo else Color(0.35, 0.35, 0.4)
	b.tooltip_text = tr("HEROI_DICA" if vivo else "HEROI_CAIDO_DICA").format({n = tr(h.tipo), nivel = h.nivel})
	var borda: StyleBoxFlat = b.get_theme_stylebox("normal")
	var gastar := vivo and h.pontos > 0
	var escolhido := h.id in comando.tropas.selecao
	borda.border_color = Color(DOURADO, 0.55 + 0.45 * sin(Time.get_ticks_msec() / 160.0)) if gastar else Color(0.35, 1, 0.4) if escolhido else Color(0.35, 0.38, 0.5)
	borda.set_border_width_all(2 if gastar or escolhido else 1)
