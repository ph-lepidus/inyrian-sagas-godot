class_name Nevoa
## Névoa de guerra do jogador, como vision(), em sim.js, do jogo web: o que as tropas dele e dos aliados veem
## agora, o que já viram do mapa e as construções e minas de que se lembra. Só muda o que aparece na
## tela e o que se pode clicar; as regras da luta e a IA não dependem dela.
##
## Cada linha do mapa, de 128 casas, cabe em dois inteiros de 64 bits, um bit por casa. Assim, juntar
## o que cem tropas veem custa pouco.

const N := GeradorMapa.N
const PASSOS := 4 ## A visão é refeita a cada tantos passos da simulação.
const DE_TROPA := 11.0
const DE_QUEM_VOA := 12.0
const DE_HEROI := 12.5
const DE_OBRA := 5.0
const A_NOITE := 0.78 ## Só o povo da Lua enxerga à noite como de dia.
const BEIRA := [Vector2(0, 0), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]

static var _antes_do_bit := PackedInt64Array() ## Na posição k, os k primeiros bits ligados.
static var _oito_casas := PackedInt64Array() ## Para cada byte de bits, 8 bytes que valem 127 ou 0.

var ativa := true:
	set(v):
		ativa = v
		mostrar(0.0)
var imagem: ImageTexture ## Metade de cima: a névoa de antes; de baixo: a de agora. 0 nunca visto, 127 já visto, 254 à vista.
var _dono: int
var _time := 0 ## O do jogador: o que os aliados veem também aparece.
var _a_vista := PackedInt64Array()
var _explorado := PackedInt64Array()
var _lembrados := {} ## id das construções dos outros e das minas já vistas -> true
var _bytes := PackedByteArray()
var _passo := -PASSOS


func _init(dono: int) -> void:
	_dono = dono
	if _antes_do_bit.is_empty():
		for k in 64:
			_antes_do_bit.append((1 << k) - 1)
		_antes_do_bit.append(-1)
		for b in 256:
			var v := 0
			for i in 8:
				if b >> i & 1:
					v |= 127 << (i * 8)
			_oito_casas.append(v)
	imagem = ImageTexture.create_from_image(Image.create_empty(N, N * 2, false, Image.FORMAT_L8))
	recomecar(false)


## Esquece tudo ou volta à lembrança que veio de guardar().
func recomecar(ligada: bool, lembranca := {}) -> void:
	_a_vista = PackedInt64Array()
	_a_vista.resize(N * 2)
	_explorado = lembranca.explorado if lembranca else _a_vista.duplicate()
	_lembrados = lembranca.lembrados if lembranca else {}
	_bytes = PackedByteArray()
	_bytes.resize(N * N)
	_passo = -PASSOS
	ativa = ligada


func guardar() -> Dictionary:
	return {explorado = _explorado, lembrados = _lembrados}


## Refaz a visão se já passou tempo bastante e acerta quanto da nova aparece na tela.
func acompanhar(s: Partida, sobra: float) -> void:
	if not ativa:
		return
	_time = s.jogadores[_dono].time
	if s.passo_n - _passo >= PASSOS:
		atualizar(s)
	mostrar(clampf((s.passo_n - _passo + sobra) / PASSOS, 0.0, 1.0))


## Entrega aos shaders quanto já se passou da névoa de antes para a de agora; -1 é sem névoa.
func mostrar(parte: float) -> void:
	RenderingServer.global_shader_parameter_set("nevoa", parte if ativa else -1.0)


func atualizar(s: Partida) -> void:
	var primeira := _passo < 0
	_passo = s.passo_n
	_a_vista.fill(0)
	var noite := e_noite(s.tempo)
	for u: Unidade in s.unidades.values():
		if u.time == _time:
			_iluminar(u.x, u.z, alcance(u) * (A_NOITE if noite and s.jogadores[u.dono].povo != "a" else 1.0))
	for i in N * 2:
		_explorado[i] |= _a_vista[i]
	for u: Unidade in s.unidades.values():
		if u.f.predio and u.time != _time and not _lembrados.has(u.id) and _beira_a_vista(u.x, u.z, u.f.raio):
			_lembrados[u.id] = true
	for m: Mina in s.minas.values():
		if not _lembrados.has(m.id) and _beira_a_vista(m.x, m.z, 2.0):
			_lembrados[m.id] = true
	_pintar(primeira)


static func e_noite(tempo: float) -> bool:
	var t := fmod(tempo / Ceu.DIA + 0.12, 1.0)
	return t > 0.62 and t < 0.97


## Até onde uma tropa ou construção enxerga de dia.
static func alcance(u: Unidade) -> float:
	if u.f.predio:
		return u.f.visao if (u as Construcao).pronta() else DE_OBRA
	return DE_HEROI if u.f.heroi else DE_QUEM_VOA if u.f.voa else DE_TROPA


## Liga os bits das casas cujo meio está a menos de r do ponto.
func _iluminar(x: float, z: float, r: float) -> void:
	for l in range(maxi(0, int(z - r)), mini(N - 1, int(z + r)) + 1):
		var resta := r * r - (l + 0.5 - z) * (l + 0.5 - z)
		if resta <= 0.0:
			continue
		var meia := sqrt(resta)
		var a := maxi(0, floori(x - meia - 0.5) + 1)
		var b := mini(N, ceili(x + meia - 0.5)) # a primeira casa que já fica de fora
		if a < 64:
			_a_vista[l * 2] |= _antes_do_bit[mini(b, 64)] & ~_antes_do_bit[a]
		if b > 64:
			_a_vista[l * 2 + 1] |= _antes_do_bit[b - 64] & ~_antes_do_bit[maxi(a - 64, 0)]


func _pintar(sem_passagem: bool) -> void:
	var l := PackedInt64Array()
	l.resize(N * N / 8)
	var k := 0
	for i in N * 2:
		var v := _a_vista[i]
		var e := _explorado[i]
		if e:
			for b in 8:
				l[k + b] = _oito_casas[e >> (b * 8) & 255] + _oito_casas[v >> (b * 8) & 255]
		k += 8
	var novos := l.to_byte_array()
	imagem.update(Image.create_from_data(N, N * 2, false, Image.FORMAT_L8, (novos if sem_passagem else _bytes) + novos))
	_bytes = novos


# ---- consultas ----

func _ligado(l: PackedInt64Array, x: float, z: float) -> bool:
	var i := clampi(int(x), 0, N - 1)
	return l[clampi(int(z), 0, N - 1) * 2 + (i >> 6)] >> (i & 63) & 1 == 1


## Este ponto está à vista agora?
func ve_ponto(x: float, z: float) -> bool:
	return not ativa or _ligado(_a_vista, x, z)


func explorou(x: float, z: float) -> bool:
	return not ativa or _ligado(_explorado, x, z)


func _beira_a_vista(x: float, z: float, raio: float) -> bool:
	return BEIRA.any(func(d: Vector2) -> bool: return _ligado(_a_vista, x + d.x * (raio + 0.4), z + d.y * (raio + 0.4)))


## A tropa ou construção está à vista agora?
func ve(u: Unidade) -> bool:
	if not ativa or u.time == _time:
		return true
	return _beira_a_vista(u.x, u.z, u.f.raio) if u.f.predio else _ligado(_a_vista, u.x, u.z)


## Aparece na tela? As construções já vistas continuam aparecendo.
func mostra(u: Unidade) -> bool:
	return ve(u) or (u.f.predio and _lembrados.has(u.id))


func conhece_mina(m: Mina) -> bool:
	return not ativa or _lembrados.has(m.id)
