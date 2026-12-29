class_name Teclas
## Teclas de atalho: as padrão, a troca pelo jogador e o nome delas na tela, como em keys.js, do
## jogo web. Cada ação guarda a posição física da tecla, que é a mesma em qualquer teclado; o nome
## mostrado é o que está escrito nela no teclado em uso.
##
## Esc, F10 e F11 são fixas, e Shift sempre enfileira ordens.

const PADRAO := {
	c0 = KEY_Q, c1 = KEY_W, c2 = KEY_E, c3 = KEY_R, c4 = KEY_A, c5 = KEY_S, c6 = KEY_D, c7 = KEY_F, c8 = KEY_Z, c9 = KEY_X, c10 = KEY_C, c11 = KEY_V,
	g1 = KEY_1, g2 = KEY_2, g3 = KEY_3, g4 = KEY_4, g5 = KEY_5, g6 = KEY_6, g7 = KEY_7, g8 = KEY_8, g9 = KEY_9,
	h1 = KEY_F1, h2 = KEY_F2, i1 = KEY_KP_1, i2 = KEY_KP_2, i3 = KEY_KP_3, i4 = KEY_KP_4, i5 = KEY_KP_5, i6 = KEY_KP_6,
	cima = KEY_UP, baixo = KEY_DOWN, esquerda = KEY_LEFT, direita = KEY_RIGHT, base = KEY_SPACE, exercito = KEY_QUOTELEFT,
	ocioso = KEY_PERIOD, trocar = KEY_TAB, barras = KEY_ALT, pausa = KEY_P,
}
const FIXAS := [KEY_ESCAPE, KEY_F10, KEY_F11]
const COMBINAM := [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META]
## Com que tecla segurada um grupo é trocado pelas tropas selecionadas.
const GUARDAR := ["QUALQUER", "ALT", "SHIFT", "CTRL"]
const DESENHOS := {KEY_UP: "↑", KEY_DOWN: "↓", KEY_LEFT: "←", KEY_RIGHT: "→", KEY_CTRL: "Ctrl", KEY_PAGEUP: "PgUp", KEY_PAGEDOWN: "PgDn",
	KEY_DELETE: "Del", KEY_INSERT: "Ins", KEY_CAPSLOCK: "Caps", KEY_BACKSPACE: "⌫", KEY_ENTER: "Enter",
	KEY_KP_ADD: "Num +", KEY_KP_SUBTRACT: "Num -", KEY_KP_MULTIPLY: "Num *", KEY_KP_DIVIDE: "Num /", KEY_KP_PERIOD: "Num .", KEY_KP_ENTER: "Num ↵"}

static var _mapa := PADRAO.duplicate()
static var _acoes := {} ## Tecla -> ação.
static var _nomes := {} ## Ação -> nome da tecla dela. Vazio quando algo mudou.


## Aplica as trocas guardadas. Se não fazem sentido juntas, valem as padrão.
static func carregar(trocas: Dictionary) -> void:
	_mapa = PADRAO.duplicate()
	for a: Variant in trocas:
		if PADRAO.has(a) and trocas[a] is int:
			_mapa[a] = trocas[a]
	var usadas := {}
	for a in _mapa:
		usadas[_mapa[a]] = a
	if usadas.size() < _mapa.size():
		_mapa = PADRAO.duplicate()
	_mudou()


static func _mudou() -> void:
	_acoes.clear()
	_nomes.clear()
	for a in _mapa:
		_acoes[_mapa[a]] = a


## As trocas feitas, para guardar.
static func trocas() -> Dictionary:
	var d := {}
	for a in _mapa:
		if trocada(a):
			d[a] = int(_mapa[a])
	return d


static func trocada(a: String) -> bool:
	return _mapa[a] != PADRAO[a]


static func _da(e: InputEventKey) -> Key:
	return e.physical_keycode if e.physical_keycode else e.keycode


## A ação da tecla apertada, ou "".
static func acao(e: InputEventKey) -> String:
	if _acoes.is_empty():
		_mudou()
	return _acoes.get(_da(e), "")


## O número de uma ação numerada com essa letra ("g3" é 3), ou -1.
static func numero(a: String, letra: String) -> int:
	return int(a.substr(1)) if a.begins_with(letra) and a.substr(1).is_valid_int() else -1


static func segurando(a: String) -> bool:
	var k: Key = _mapa[a]
	return Input.is_key_pressed(k) if k in COMBINAM else Input.is_physical_key_pressed(k)


## A tecla de um grupo foi apertada junto com a que o guarda?
static func guardando(e: InputEventKey) -> bool:
	match GUARDAR[Preferencias.ler("guardar_grupo")]:
		"ALT": return e.alt_pressed
		"SHIFT": return e.shift_pressed
		"CTRL": return e.ctrl_pressed
	return e.alt_pressed or e.shift_pressed or e.ctrl_pressed


## Dá a uma ação a tecla apertada. Se a tecla já tem uso, as duas ações trocam entre si. Devolve
## se deu certo e o que dizer ao jogador.
static func trocar(a: String, e: InputEventKey) -> Array:
	var k := _da(e)
	var velha: Key = _mapa[a]
	if k == KEY_NONE or k == KEY_UNKNOWN:
		return [false, _t("TECLA_ESTRANHA")]
	if k in FIXAS:
		return [false, _t("TECLA_FIXA").format({t = nome_da_tecla(k)})]
	if k in COMBINAM and not (a == "barras" and k in [KEY_ALT, KEY_CTRL]):
		return [false, _t("TECLA_COMBINA")]
	var outra: String = _acoes.get(k, "")
	if outra and outra != a and velha in COMBINAM:
		return [false, _t("TECLA_EM_USO").format({b = titulo(outra)})]
	_mapa[a] = k
	if outra and outra != a:
		_mapa[outra] = velha
	_mudou()
	Preferencias.mudar("teclas", trocas())
	var d := {a = titulo(a), t = nome(a), b = titulo(outra) if outra else "", u = nome(outra) if outra else ""}
	return [true, _t("TECLA_AS_DUAS" if outra and outra != a else "TECLA_TROCADA").format(d)]


static func restaurar() -> void:
	carregar({})
	Preferencias.mudar("teclas", {})
	Preferencias.mudar("guardar_grupo", 0)


# ---- nomes ----

static func _t(chave: String) -> String:
	return TranslationServer.translate(chave)


## O que a ação faz: "Grupo 3".
static func titulo(a: String) -> String:
	for q in [["g", "ACAO_GRUPO"], ["h", "ACAO_HEROI"], ["i", "ACAO_ITEM"]]:
		if numero(a, q[0]) >= 0:
			return _t(q[1]).format({n = numero(a, q[0])})
	var c := numero(a, "c")
	if c >= 4 and c < 8:
		return _t(["ATACAR", "PARAR", "MANTER", "PATRULHAR"][c - 4])
	return _t("ACAO_BOTAO").format({n = c + 1}) if c >= 0 else _t("ACAO_" + a.to_upper())


## O nome da tecla de uma ação.
static func nome(a: String) -> String:
	if _nomes.is_empty():
		for b in _mapa:
			_nomes[b] = nome_da_tecla(_mapa[b])
	return _nomes[a]


## O idioma ou o teclado podem ter mudado.
static func esquecer_nomes() -> void:
	_nomes.clear()


static func nome_da_tecla(k: Key) -> String:
	if k == KEY_SPACE:
		return _t("TECLA_ESPACO")
	if DESENHOS.has(k):
		return DESENHOS[k]
	if k >= KEY_KP_0 and k <= KEY_KP_9:
		return _t("TECLADO_NUMERICO").format({n = k - KEY_KP_0})
	if k < KEY_SPECIAL:
		var l := DisplayServer.keyboard_get_label_from_physical(k) if DisplayServer.get_name() != "headless" else k
		return String.chr(l if l > KEY_SPACE and l < KEY_SPECIAL else k).to_upper()
	return OS.get_keycode_string(k)


static func _varias(letra: String, de: int, ate: int) -> String:
	var l := range(de, ate + 1).map(func(n: int) -> String: return letra + str(n))
	if not l.any(trocada):
		return _t("DE_ATE").format({a = nome(l[0]), b = nome(l[-1])})
	return " ".join(l.map(nome))


## Texto traduzido, com as teclas de agora no lugar de {c0}, {grupos}, {base}...
static func texto(chave: String) -> String:
	nome("c0")
	return _t(chave).format(_nomes).format({cartao = _varias("c", 0, 11), grupos = _varias("g", 1, 9), itens = _varias("i", 1, 6),
		camera = " ".join(["cima", "baixo", "esquerda", "direita"].map(nome)), guardar = _t("GUARDAR_" + GUARDAR[Preferencias.ler("guardar_grupo")])})
