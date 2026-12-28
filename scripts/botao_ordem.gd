class_name BotaoOrdem
extends Button
## Botão do cartão de ordens, com a dica que mostra preço, números e o que falta.

const OURO := preload("res://icones/ouro.svg")
const MADEIRA := preload("res://icones/madeira.svg")
const COMIDA := preload("res://icones/suprimento.svg")

var ordem := {}
var tecla := ""
var _letra := Label.new()
var _etiqueta := Label.new()
var _espera := 0.0 ## Parte da recarga que falta, de 0 a 1.


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(42, 42)
	expand_icon = true
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED


func _ready() -> void:
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var caixa: StyleBoxFlat = get_theme_stylebox("normal" if s == "disabled" else s, "Button").duplicate()
		caixa.set_content_margin_all(2)
		if s == "disabled":
			caixa.bg_color.a = 0.35
			caixa.border_color.a = 0.35
		add_theme_stylebox_override(s, caixa)
	por_etiqueta(self, _letra, false)
	por_etiqueta(self, _etiqueta, true)


## Texto pequeno num canto de um botão: embaixo à direita ou em cima à esquerda.
static func por_etiqueta(b: Button, r: Label, embaixo: bool) -> void:
	r.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	r.add_theme_font_size_override("font_size", 12)
	r.add_theme_color_override("font_color", Color.WHITE if embaixo else Color(1, 0.85, 0.4))
	r.add_theme_color_override("font_outline_color", Color.BLACK)
	r.add_theme_constant_override("outline_size", 5)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 3)
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if embaixo else HORIZONTAL_ALIGNMENT_LEFT
	r.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM if embaixo else VERTICAL_ALIGNMENT_TOP
	b.add_child(r)


func mostrar(o: Dictionary, letra: String) -> void:
	ordem = o
	tecla = o.get("atalho", letra)
	disabled = o.is_empty()
	icon = o.get("icone")
	var dica := tr(o.get("nome", ""))
	if tooltip_text != dica:
		tooltip_text = dica
	_letra.text = letra if o else ""
	_etiqueta.text = "A" if o.get("automatica", false) else o.get("etiqueta", "")
	self_modulate = Color(0.45, 0.45, 0.45) if o.get("falta", "") or o.get("caro", false) else Color.WHITE
	var borda: StyleBoxFlat = get_theme_stylebox("normal")
	var aceso: bool = o.get("ligado", false) or o.get("automatica", false)
	borda.border_color = Color(1, 0.85, 0.4) if aceso else Color(0.35, 0.38, 0.5, 0.35 if o.is_empty() else 1.0)
	borda.set_border_width_all(2 if aceso else 1)
	var espera: float = o.get("espera", 0.0)
	if espera != _espera:
		_espera = espera
		queue_redraw()


## A recarga é uma sombra que desce até sumir.
func _draw() -> void:
	if _espera > 0.0:
		draw_rect(Rect2(2, 2, size.x - 4, (size.y - 4) * _espera), Color(0, 0, 0, 0.65))


func _make_custom_tooltip(_texto: String) -> Object:
	if ordem.is_empty():
		return null
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 320
	v.add_theme_constant_override("separation", 5)
	_linha(v, tr(ordem.nome) + ("  [%s]" % tecla if tecla else ""), Color(0.95, 0.8, 0.45), 18)
	if ordem.has("custo"):
		var h := HBoxContainer.new()
		v.add_child(h)
		for q in [["ouro", OURO], ["madeira", MADEIRA], ["suprimento", COMIDA]]:
			var n := int(ordem.custo.get(q[0], 0))
			if n:
				_figura(h, q[1])
				_linha(h, str(n), Color.WHITE, 15)
		_linha(h, ("  " if h.get_child_count() else "") + "%d s" % ordem.custo.tempo, Color(0.75, 0.77, 0.82), 15)
	if ordem.has("mana"):
		_linha(v, tr("MANA_E_RECARGA").format({m = int(ordem.mana[0]), s = _segundos(ordem.mana[1])}), Color(0.6, 0.75, 1), 14)
	if ordem.dica:
		var d := _linha(v, tr(ordem.dica), Color(0.85, 0.87, 0.92), 14)
		d.custom_minimum_size.x = v.custom_minimum_size.x # sem largura, a dica nasce da altura da tela
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if ordem.has("numeros"):
		var f: Ficha = ordem.numeros
		_linha(v, "%s %d  ·  %s %d–%d (%s)" % [tr("VIDA"), f.vida, tr("DANO"), f.dano_min, f.dano_max, tr("DANO_" + f.tipo_dano)], Color(0.7, 0.75, 0.85), 13)
		_linha(v, "%s %d (%s)  ·  %s %s" % [tr("ARMADURA"), f.armadura, tr("ARMADURA_" + f.tipo_armadura), tr("ALCANCE"), str(int(f.alcance)) if f.a_distancia else tr("CURTO")] + ("  ·  " + tr("VOADORA") if f.voa else ""), Color(0.7, 0.75, 0.85), 13)
	var falta: String = ordem.get("falta", "")
	if falta:
		_linha(v, tr("REQUER").format({n = tr(falta)}) if falta.begins_with("b_") else tr(falta), Color(1, 0.45, 0.35), 14)
	return v


## Sem ".0" e, fora do inglês, com vírgula.
func _segundos(s: float) -> String:
	var t := str(snappedf(s, 0.1)).trim_suffix(".0")
	return t if TranslationServer.get_locale().begins_with("en") else t.replace(".", ",")


func _linha(pai: Node, texto: String, cor: Color, tam: int) -> Label:
	var r := Label.new()
	r.text = texto
	r.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	r.add_theme_color_override("font_color", cor)
	r.add_theme_font_size_override("font_size", tam)
	pai.add_child(r)
	return r


func _figura(pai: Node, t: Texture2D) -> void:
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.custom_minimum_size = Vector2(18, 18)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pai.add_child(r)
