class_name Preferencias
## O que o jogador escolhe e o jogo lembra de uma vez para a outra.

const IDIOMAS := {en = "English", pt_BR = "Português (Brasil)", es = "Español"}
const VELOCIDADES := {LENTA = 0.8, NORMAL = 1.0, RAPIDA = 1.35, MUITO_RAPIDA = 2.0}

static var arquivo := "user://preferencias.cfg" ## Os testes usam outro, para não mexer nas do jogador.
const POVOS := ["h", "a", "o", "v"]
const PARES := ["ha", "ho", "hv", "ao", "av", "ov"] ## Dois inimigos ao mesmo tempo.

static var _valores := {idioma = "en", povo = "h", rival = "", dificuldade = 1, paisagem = 0, velocidade = 1, teste = false,
	volume_efeitos = 0.6, volume_musica = 0.45, qualidade = 0, teclas = {}, guardar_grupo = 0}


static func carregar() -> void:
	var c := ConfigFile.new()
	c.load(arquivo)
	for q in _valores:
		var v: Variant = c.get_value("jogo", q, _valores[q])
		if typeof(v) == typeof(_valores[q]):
			_valores[q] = v
	if not IDIOMAS.has(StringName(_valores.idioma)):
		_valores.idioma = "en"
	if _valores.povo not in POVOS:
		_valores.povo = "h"
	if _valores.rival not in rivais():
		_valores.rival = "" # sorteado a cada partida
	_valores.dificuldade = clampi(_valores.dificuldade, 0, 2)
	_valores.paisagem = clampi(_valores.paisagem, 0, Paisagens.LISTA.size() - 1)
	_valores.velocidade = clampi(_valores.velocidade, 0, VELOCIDADES.size() - 1)
	_valores.volume_efeitos = clampf(_valores.volume_efeitos, 0.0, 1.0)
	_valores.volume_musica = clampf(_valores.volume_musica, 0.0, 1.0)
	_valores.qualidade = clampi(_valores.qualidade, 0, Qualidade.NIVEIS.size() - 1)
	_valores.guardar_grupo = clampi(_valores.guardar_grupo, 0, Teclas.GUARDAR.size() - 1)
	TranslationServer.set_locale(_valores.idioma)
	Teclas.carregar(_valores.teclas)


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


## O que se pode enfrentar: ninguém escolhido (sorteio), um povo, que pode ser o próprio, ou dois dos outros.
static func rivais() -> Array[String]:
	var l: Array[String] = [""]
	l.append_array(POVOS)
	l.append_array(PARES.filter(func(p: String) -> bool: return _valores.povo not in p))
	return l


## Troca o povo do jogador. Se era um dos dois inimigos, quem entra no lugar dele é o povo que o jogador deixou.
static func mudar_povo(p: String) -> void:
	var dois: String = _valores.rival
	if dois.length() == 2 and p in dois:
		dois = dois.replace(p, _valores.povo)
		_valores.rival = dois if dois in PARES else dois.reverse()
	mudar("povo", p)


## Povos de todos os lados, já com o do rival sorteado entre os outros, se for o caso.
static func povos() -> Array[String]:
	var l: Array[String] = [_valores.povo]
	if _valores.rival:
		l.append_array(_valores.rival.split(""))
		return l
	var outros := POVOS.filter(func(p: String) -> bool: return p != _valores.povo)
	l.append(outros.pick_random())
	return l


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


## Liga um controle deslizante a um dos volumes. O dos efeitos toca um deles, para dar a medida.
static func regular_volume(b: Slider, qual: String) -> void:
	b.max_value = 1.0
	b.step = 0.05
	b.value = _valores[qual]
	b.value_changed.connect(func(v: float) -> void:
		mudar(qual, v)
		Sons.ajustar_volumes()
		if qual == "volume_efeitos":
			Sons.tocar("done"))
