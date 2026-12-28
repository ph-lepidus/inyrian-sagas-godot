class_name Preferencias
## O que o jogador escolhe e o jogo lembra de uma vez para a outra.

const IDIOMAS := {en = "English", pt_BR = "Português (Brasil)", es = "Español"}
const VELOCIDADES := {LENTA = 0.8, NORMAL = 1.0, RAPIDA = 1.35, MUITO_RAPIDA = 2.0}

static var arquivo := "user://preferencias.cfg" ## Os testes usam outro, para não mexer nas do jogador.
static var _valores := {idioma = "en", dificuldade = 1, paisagem = 0, velocidade = 1, teste = false}


static func carregar() -> void:
	var c := ConfigFile.new()
	c.load(arquivo)
	for q in _valores:
		var v: Variant = c.get_value("jogo", q, _valores[q])
		if typeof(v) == typeof(_valores[q]):
			_valores[q] = v
	if not IDIOMAS.has(StringName(_valores.idioma)):
		_valores.idioma = "en"
	_valores.dificuldade = clampi(_valores.dificuldade, 0, 2)
	_valores.paisagem = clampi(_valores.paisagem, 0, Paisagens.LISTA.size() - 1)
	_valores.velocidade = clampi(_valores.velocidade, 0, VELOCIDADES.size() - 1)
	TranslationServer.set_locale(_valores.idioma)


static func ler(qual: String) -> Variant:
	return _valores[qual]


static func mudar(qual: String, v: Variant) -> void:
	_valores[qual] = v
	if qual == "idioma":
		TranslationServer.set_locale(v)
	var c := ConfigFile.new()
	for q in _valores:
		c.set_value("jogo", q, _valores[q])
	c.save(arquivo)


## Quantas vezes o tempo do jogo anda mais rápido que o do relógio.
static func ritmo() -> float:
	return VELOCIDADES.values()[_valores.velocidade]


## Preenche uma lista com os idiomas e troca o idioma quando o jogador escolhe.
static func listar_idiomas(b: OptionButton) -> void:
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for i in IDIOMAS:
		b.add_item(IDIOMAS[i])
	b.select(IDIOMAS.keys().find(StringName(_valores.idioma)))
	b.item_selected.connect(func(i: int) -> void: mudar("idioma", str(IDIOMAS.keys()[i])))


static func listar_velocidades(b: OptionButton) -> void:
	for v in VELOCIDADES:
		b.add_item(v)
	b.select(_valores.velocidade)
	b.item_selected.connect(func(i: int) -> void: mudar("velocidade", i))

