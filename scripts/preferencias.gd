class_name Preferencias
## O que o jogador escolhe e o jogo lembra de uma vez para a outra.

const IDIOMAS := {en = "English", pt_BR = "Português (Brasil)", es = "Español"}
const VELOCIDADES := {LENTA = 0.8, NORMAL = 1.0, RAPIDA = 1.35, MUITO_RAPIDA = 2.0}

static var arquivo := "user://preferencias.cfg" ## Os testes usam outro, para não mexer nas do jogador.
const POVOS := ["h", "a", "o", "v"]
const POR_TIME := 4 ## Vagas para a IA em cada time da sala do Skirmish.
const SORTEADO := "?"

## Cada vaga da sala é "" se está vazia ou o povo e a dificuldade da IA, como "a2" ou "?0". As quatro primeiras são
## as dos aliados. Com cada_um_por_si, os inimigos também lutam entre si.
static var _valores := {idioma = "en", povo = "h", vagas = ["", "", "", "", "?1", "", "", ""], cada_um_por_si = false, paisagem = 0, velocidade = 1, teste = false,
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
	if not c.has_section_key("jogo", "vagas") and c.has_section_key("jogo", "rival"): # de antes da sala
		var rivais := str(c.get_value("jogo", "rival"))
		escolher("", rivais if rivais else SORTEADO, clampi(int(c.get_value("jogo", "dificuldade", 1)), 0, 2))
	_valores.vagas = range(POR_TIME * 2).map(func(i: int) -> String: return _vaga_certa(_valores.vagas[i] if i < _valores.vagas.size() else ""))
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


static func _vaga_certa(v: Variant) -> String:
	return v if v is String and v.length() == 2 and (v[0] in POVOS or v[0] == SORTEADO) and v[1] in "012" else ""


## Enche as vagas, uma letra por IA, todas com a mesma dificuldade. Sem aliados e com mais de um inimigo, é cada um por si.
static func escolher(aliados: String, inimigos: String, dificuldade: int) -> void:
	_valores.vagas = range(POR_TIME * 2).map(func(i: int) -> String:
		var time := aliados if i < POR_TIME else inimigos
		return time[i % POR_TIME] + str(dificuldade) if i % POR_TIME < time.length() else "")
	_valores.cada_um_por_si = aliados == "" and inimigos.length() > 1


## Troca o que há em uma vaga, já conferido.
static func mudar_vaga(i: int, v: String) -> void:
	var vagas: Array = _valores.vagas.duplicate()
	vagas[i] = _vaga_certa(v)
	mudar("vagas", vagas)


## Quem joga: o jogador, os aliados e os inimigos, nesta ordem. De cada um, a vaga, o povo, que ainda pode ser
## SORTEADO, a dificuldade e o time. O jogador fica na vaga -1.
static func lados() -> Array[Dictionary]:
	var l: Array[Dictionary] = [{vaga = -1, povo = _valores.povo, dificuldade = -1, time = 0}]
	for i in POR_TIME * 2:
		var v: String = _valores.vagas[i]
		if v:
			l.append({vaga = i, povo = v[0], dificuldade = int(v[1]), time = 0 if i < POR_TIME else i - POR_TIME + 1 if _valores.cada_um_por_si else 1})
	return l


## Povos de todos os lados, já com os sorteados: primeiro os que ainda não estão na partida.
static func sortear(lados_da_sala: Array[Dictionary]) -> Array[String]:
	var l: Array[String] = []
	l.assign(lados_da_sala.map(func(q: Dictionary) -> String: return q.povo))
	for i in l.size():
		if l[i] == SORTEADO:
			var outros := POVOS.filter(func(p: String) -> bool: return p not in l)
			l[i] = (outros if outros else POVOS).pick_random()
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
