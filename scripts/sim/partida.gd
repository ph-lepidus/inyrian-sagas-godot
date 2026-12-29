class_name Partida
extends Simulacao
## A economia por cima do combate: minas, árvores, obras, produção e melhorias. Também chama a IA e
## decide quando a partida acaba. Segue a parte de
## economia de sim.js, do jogo web, e testes/comparar_economia.gd confere uma com a outra.

signal avisou(dono: int, chave: String, dados: Dictionary, bom: bool) ## Mensagem para a tela.
signal mina_acabou(m: Mina)
signal arvore_caiu(casa: int)
signal obra_comecou(b: Construcao)
signal trabalhou(u: Unidade, alvo: Unidade) ## Uma martelada, em obra ou conserto.
signal cortou(u: Unidade, casa: int)
signal sob_ataque(t: Unidade)
signal entregou(u: Unidade, ouro: bool) ## Um trabalhador deixou ouro ou madeira em casa.
signal treinou(u: Unidade) ## Saiu pronta de uma construção.
signal terminou(vencedor: int)
signal chegou(h: Heroi) ## Convocado ou de volta pelo altar.

const POR_VIAGEM := 10
const FILA_MAXIMA := 6
const DEVOLUCAO_DE_OBRA := 0.75
const OURO_PARA_RENASCER := 150.0 ## Mais 50 por nível do herói.

var lados := 2 ## Quantos jogam, de dois a nove. O time de cada um está em Jogador.
var minas := {} ## id -> Mina
var em_disputa := false ## Quem ficar sem construções perde, e vence o último time de pé.
var vencedor := -1 ## O primeiro lado do time que venceu. Fica assim se o jogador cai enquanto os outros ainda lutam.


func passo() -> void:
	super()
	for j in jogadores:
		if j.ia and j.vivo:
			j.ia.passo()
	if em_disputa and passo_n % 20 == 0:
		_conferir_fim()


## Quem perdeu a última construção sai da partida, com tudo o que ainda tinha.
func _conferir_fim() -> void:
	var cairam: Array[int] = []
	for i in lados:
		if not jogadores[i].vivo or not construcoes(i).is_empty():
			continue
		jogadores[i].vivo = false
		cairam.append(i)
		for u: Unidade in unidades.values():
			if u.dono == i:
				matar(u)
	var vivos := range(lados).filter(func(i: int) -> bool: return jogadores[i].vivo)
	var times := {}
	for i: int in vivos:
		times[jogadores[i].time] = true
	if times.size() < 2 or not (jogadores[0].vivo or jogadores[0].ia): # sem o jogador, não há o que ver
		em_disputa = false
		vencedor = vivos[0] if times.size() == 1 else -1
		terminou.emit(vencedor)
		return
	for i in cairam:
		for outro: int in vivos:
			var aliado := jogadores[i].time == jogadores[outro].time
			avisou.emit(outro, "ALIADO_ELIMINADO" if aliado else "ELIMINADO", {n = reino(i)}, not aliado)


## Um lado por povo, cada um com sua base, e as minas e criaturas do mapa. Sem times, é cada um por si.
func povoar(povos: Array[String], semente: int, times: Array[int] = []) -> void:
	lados = povos.size()
	por_minas()
	for i in times.size():
		jogadores[i].time = times[i]
	var bases := sortear_bases(semente, mapa.bases.size(), times)
	for i in lados:
		jogadores[i].povo = povos[i]
		por_base(i, bases[i])
	por_acampamentos()


## Entrega um lado à IA. A dificuldade vai de 0, fácil, a 2, difícil.
func por_ia(dono: int, dificuldade: int) -> void:
	jogadores[dono].ia = IA.new(self, dono, dificuldade)


## A IA e a partida apontam uma para a outra; sem isto, nenhuma das duas sai da memória.
func encerrar() -> void:
	for j in jogadores:
		j.ia = null


## Em qual das bases do mapa cada lado começa. Com mais de três, quem é do mesmo time fica lado a lado.
static func sortear_bases(semente: int, quantas := 3, times: Array[int] = []) -> Array[int]:
	var r := GeradorMapa.Sorteio.new(semente + 5)
	if quantas > 3:
		return _bases_por_time(r, times)
	var l: Array[int] = [0, 1, 2]
	for i in [2, 1]:
		var k := int(r.prox() * (i + 1))
		var a := l[i]
		l[i] = l[k]
		l[k] = a
	return l


## Dá a volta no mapa a partir de uma base sorteada, um time depois do outro, em ordem sorteada.
static func _bases_por_time(r: GeradorMapa.Sorteio, times: Array[int]) -> Array[int]:
	var ordem := range(times.size())
	var peso := ordem.map(func(_i: int) -> float: return r.prox())
	ordem.sort_custom(func(a: int, b: int) -> bool: return times[a] < times[b] if times[a] != times[b] else peso[a] < peso[b])
	var primeira := int(r.prox() * times.size())
	var l: Array[int] = []
	l.resize(times.size())
	for i in ordem.size():
		l[ordem[i]] = (primeira + i) % times.size()
	return l


func criar_mina(x: float, z: float, ouro: int) -> Mina:
	var m := Mina.new()
	m.id = _prox_id
	_prox_id += 1
	m.x = x
	m.z = z
	m.ouro = ouro
	minas[m.id] = m
	caminhos.ocupar(x, z, 4, m.id)
	return m


func criar_construcao(tipo: String, dono: int, x: float, z: float, obra := 1.0) -> Construcao:
	var b := Construcao.new()
	b.id = _prox_id
	_prox_id += 1
	b.tipo = tipo
	b.f = Ficha.de(tipo)
	b.dono = dono
	b.time = jogadores[dono].time
	b.x = x
	b.z = z
	b.ax = x
	b.az = z
	b.obra = obra
	b.vida_max = b.f.vida
	b.vida = b.vida_max * (1.0 if obra >= 1.0 else 0.1)
	unidades[b.id] = b
	caminhos.ocupar(x, z, b.f.lado, b.id)
	contar_suprimento()
	nasceu.emit(b)
	return b


func criar(tipo: String, dono: int, x: float, z: float) -> Unidade:
	var u := super(tipo, dono, x, z)
	if not u.f.invocada:
		jogadores[dono].treinadas += 1
	contar_suprimento()
	return u


## As minas do mapa: ao lado das bases, das expansões, do meio do caminho e a grande do centro.
func por_minas() -> void:
	for l in [mapa.minas, mapa.expansoes, mapa.meios, [[GeradorMapa.CENTRO, GeradorMapa.CENTRO]]]:
		for p in l:
			criar_mina(roundf(p[0]), roundf(p[1]), 9000 if l == mapa.meios else 11000 if l.size() > 1 else 20000)


## Criaturas neutras perto das bases, nas expansões, no meio do caminho, nos cantos e no centro. Vem
## depois das bases, como no jogo web.
func por_acampamentos() -> void:
	var lugares := [mapa.pequenos, mapa.expansoes, mapa.meios, mapa.distantes, [[GeradorMapa.CENTRO, GeradorMapa.CENTRO]]]
	for tipo in lugares.size():
		for p in lugares[tipo]:
			por_acampamento(p[0], p[1], tipo)


## Começo de um lado: a fortaleza e cinco trabalhadores, quatro no ouro e um na madeira.
func por_base(dono: int, qual: int) -> Construcao:
	var c: Array = mapa.bases[qual]
	var povo := jogadores[dono].povo
	var casa := criar_construcao("b_%s_hall" % povo, dono, floorf(c[0]) + 0.5, floorf(c[1]) + 0.5)
	jogadores[dono].casa = Vector2(casa.x, casa.z)
	var lugar: Array = mapa.minas[qual]
	var a := atan2(lugar[1] - c[1], lugar[0] - c[0])
	var mina := mina_perto(lugar[0], lugar[1])
	for i in 5:
		var an := a + (i - 2) * 0.35
		var u := criar(povo + "_worker", dono, casa.x + cos(an) * 4.0, casa.z + sin(an) * 4.0)
		u.ordem = {t = "coletar", id = mina.id} if i < 4 else {t = "coletar", id = 0, casa = caminhos.arvore_perto(casa.x, casa.z, 18, casa)}
	return casa


# ---- consultas ----

## Quantos outros lados são do time deste.
func aliados_de(dono: int) -> int:
	return jogadores.slice(0, lados).filter(func(j: Jogador) -> bool: return j.time == jogadores[dono].time).size() - 1


## Nome do reino de um lado. O segundo do mesmo povo é outro reino dele, e os demais levam um número.
func reino(dono: int) -> String:
	var antes := 0
	for i in dono:
		if jogadores[i].povo == jogadores[dono].povo:
			antes += 1
	var nome := str(TranslationServer.translate("POVO_%s_%d" % [jogadores[dono].povo, mini(antes, 1)]))
	return "%s %d" % [nome, antes] if antes > 1 else nome


func mina_perto(x: float, z: float) -> Mina:
	var melhor: Mina = null
	for m: Mina in minas.values():
		if not melhor or _dist(m.x, m.z, x, z) < _dist(melhor.x, melhor.z, x, z):
			melhor = m
	return melhor


## Todas as de um lado, ou só as de um tipo ou de um papel, como "hall".
func construcoes(dono: int, qual := "") -> Array[Construcao]:
	var l: Array[Construcao] = []
	for e: Unidade in unidades.values():
		if e.f.predio and e.dono == dono and (qual.is_empty() or e.tipo == qual or e.f.papel == qual):
			l.append(e)
	return l


func tem_pronta(dono: int, tipo: String) -> bool:
	return construcoes(dono, tipo).any(func(b: Construcao) -> bool: return b.pronta())


## O que ainda impede algo de ser feito: a chave de texto da construção ou do nível que falta, ou "".
func falta(dono: int, f: Ficha) -> String:
	if f.nivel > jogadores[dono].nivel:
		return nome_do_nivel(dono, f.nivel)
	for r: String in f.requer:
		if not tem_pronta(dono, r):
			return r
	return ""


## Chave de texto e modelo da fortaleza em um nível.
func nome_do_nivel(dono: int, nivel: int) -> String:
	return "b_%s_hall%s" % [jogadores[dono].povo, str(nivel) if nivel > 1 else ""]


func nome_da_melhoria(dono: int, i: int) -> String:
	return "MELHORIA_%s_%d" % [jogadores[dono].povo, i]


func na_producao(dono: int, k: String, o_que: Variant = null) -> bool:
	for b in construcoes(dono):
		for p in b.producao:
			if p.k == k and (o_que == null or p.o_que == o_que):
				return true
	return false


## Heróis vivos, caídos, em convocação e renascendo. Cada nível da fortaleza dá lugar a mais um.
func herois_de(dono: int) -> int:
	var n := jogadores[dono].caidos.size()
	for e: Unidade in unidades.values():
		if e.dono != dono:
			continue
		if e.f.heroi:
			n += 1
		elif e.f.predio:
			n += (e as Construcao).producao.filter(_traz_heroi).size()
	return n


func _traz_heroi(p: Dictionary) -> bool:
	return p.k == "renascer" or (p.k == "tropa" and Ficha.de(p.o_que).heroi)


## Já está em campo, caído ou a caminho? Cada herói é único.
func tem_heroi(dono: int, tipo: String) -> bool:
	return caido(dono, tipo) != null or na_producao(dono, "tropa", tipo) or na_producao(dono, "renascer", tipo) \
		or unidades.values().any(func(e: Unidade) -> bool: return e.dono == dono and e.tipo == tipo)


func caido(dono: int, tipo: String) -> Heroi:
	for h in jogadores[dono].caidos:
		if h.tipo == tipo:
			return h
	return null


## O primeiro herói vem de graça.
func preco_da_tropa(dono: int, f: Ficha) -> Vector2i:
	return Vector2i.ZERO if f.heroi and not herois_de(dono) else Vector2i(f.ouro, f.madeira)


func preco_para_renascer(h: Heroi) -> float:
	return OURO_PARA_RENASCER + h.nivel * 50.0


func tempo_para_renascer(h: Heroi) -> float:
	return 18.0 + h.nivel * 3.0


func contar_suprimento() -> void:
	for j in jogadores:
		j.suprimento = 0
		j.limite = 0
	for e: Unidade in unidades.values():
		var j := jogadores[e.dono]
		if not e.f.predio:
			j.suprimento += e.f.suprimento
			continue
		var b := e as Construcao
		if b.pronta():
			j.limite = mini(Jogador.LIMITE_MAXIMO, j.limite + b.f.suprimento)
		for p in b.producao:
			if p.k in ["tropa", "renascer"]:
				j.suprimento += Ficha.de(p.o_que).suprimento


func _pagar(dono: int, ouro: float, madeira: float) -> bool:
	var j := jogadores[dono]
	if j.ouro < ouro or j.madeira < madeira:
		avisou.emit(dono, "FALTA_OURO" if j.ouro < ouro else "FALTA_MADEIRA", {}, false)
		return false
	j.ouro -= ouro
	j.madeira -= madeira
	return true


func _devolver(dono: int, ouro: float, madeira: float, parte := 1.0) -> void:
	jogadores[dono].ouro += ouro * parte
	jogadores[dono].madeira += madeira * parte


## Centro da construção alinhado às casas do mapa: lado ímpar tem o centro no meio de uma casa.
static func alinhar(tipo: String, x: float, z: float) -> Vector2:
	return Vector2(floorf(x) + 0.5, floorf(z) + 0.5) if Ficha.de(tipo).lado % 2 else Vector2(roundf(x), roundf(z))


func pode_construir(tipo: String, dono: int, x: float, z: float) -> bool:
	var f := Ficha.de(tipo)
	var a := int(roundf(x - f.lado / 2.0))
	var b := int(roundf(z - f.lado / 2.0))
	var baixo := 99.0
	var alto := -99.0
	for j in f.lado:
		for i in f.lado:
			var cx := a + i
			var cz := b + j
			if cx < 2 or cz < 2 or cx > N - 3 or cz > N - 3 or mapa.bloqueio[cz * N + cx]:
				return false
			var h := mapa.alturas[cz * GeradorMapa.V + cx]
			baixo = minf(baixo, h)
			alto = maxf(alto, h)
	if alto - baixo > 1.3 or baixo < 0.02:
		return false
	if f.papel == "hall":
		for m: Mina in minas.values():
			if maxf(absf(m.x - x), absf(m.z - z)) < 7.0:
				return false
	if itens.any(func(i: ItemNoChao) -> bool: return absf(i.x - x) < f.lado / 2.0 and absf(i.z - z) < f.lado / 2.0):
		return false
	return not perto(x, z, f.lado / 2.0 + 0.2).any(func(e: Unidade) -> bool: return not e.f.predio and e.dono != dono and not e.f.voa)


# ---- mortes e avisos ----

func ferir(t: Unidade, a: float, tipo_dano: String, de: Unidade, aos_poucos := false) -> float:
	if de and de.time != t.time and t.vida > 0.0:
		sob_ataque.emit(t)
		if jogadores[t.dono].ia and de.dono != NEUTRO:
			jogadores[t.dono].ia.apanhou(t, de)
	return super(t, a, tipo_dano, de, aos_poucos)


func matar(t: Unidade, de: Unidade = null) -> void:
	if not t.f.invocada:
		jogadores[t.dono].perdas += 1
	if de and de.time != t.time:
		jogadores[de.dono].abates += 1
		if t.f.predio:
			jogadores[de.dono].destruidas += 1
			avisou.emit(t.dono, "DESTRUIDA", {n = t.tipo}, false)
	if t.f.predio:
		caminhos.ocupar(t.x, t.z, t.f.lado, 0)
		for p in (t as Construcao).producao:
			_desistir(t.dono, p)
	super(t, de)
	if t.f.heroi:
		avisou.emit(t.dono, "HEROI_CAIU", {n = t.tipo, altar = "b_%s_altar" % jogadores[t.dono].povo}, false)
		if de and de.time != t.time:
			avisou.emit(de.dono, "HEROI_INIMIGO_CAIU", {n = t.tipo}, true)
	contar_suprimento()


# ---- produção ----

## Põe na fila uma tropa ou um herói novo ("tropa", tipo), a volta de um herói ("renascer", tipo), uma melhoria ("melhoria", 0 a 2) ou o próximo nível
## ("nivel"). Devolve falso, com aviso, se não der.
func produzir(b: Construcao, k: String, o_que: Variant = null) -> bool:
	if not b.pronta() or b.producao.size() >= FILA_MAXIMA:
		return false
	var j := jogadores[b.dono]
	var ouro: float
	var madeira: float
	var tempo_total: float
	var de: Heroi = null
	if k in ["tropa", "renascer"]:
		var f := Ficha.de(o_que)
		if k == "renascer":
			de = caido(b.dono, o_que)
			if not de:
				return false
		else:
			var r := falta(b.dono, f)
			if r:
				avisou.emit(b.dono, "REQUER", {n = r}, false)
				return false
			if f.heroi and tem_heroi(b.dono, o_que):
				return false
			if f.heroi and herois_de(b.dono) >= j.nivel:
				avisou.emit(b.dono, "LIMITE_DE_HEROIS", {}, false)
				return false
		if j.suprimento + f.suprimento > j.limite:
			avisou.emit(b.dono, "SUPRIMENTO_MAXIMO" if j.limite >= Jogador.LIMITE_MAXIMO else "FALTA_SUPRIMENTO", {n = "b_%s_house" % j.povo}, false)
			return false
		var preco := preco_da_tropa(b.dono, f)
		ouro = preco_para_renascer(de) if de else float(preco.x)
		madeira = 0.0 if de else float(preco.y)
		tempo_total = tempo_para_renascer(de) if de else f.tempo
	else:
		var r := falta_para_melhoria(b.dono, o_que) if k == "melhoria" else falta_para_nivel(b.dono)
		if r:
			if r != "PRONTO":
				avisou.emit(b.dono, "REQUER" if r.begins_with("b_") else r, {n = r}, false)
			return false
		var c := preco_da_melhoria(b.dono, o_que) if k == "melhoria" else Ficha.preco("niveis", j.nivel - 1)
		ouro = c.ouro
		madeira = c.madeira
		tempo_total = c.tempo
	if not _pagar(b.dono, ouro, madeira):
		return false
	j.caidos.erase(de)
	b.producao.append({k = k, o_que = o_que, tempo = 0.0, total = tempo_total, ouro = ouro, madeira = madeira, de = de})
	contar_suprimento()
	return true


func preco_da_melhoria(dono: int, i: int) -> Dictionary:
	return Ficha.preco("propria") if i == 2 else Ficha.preco("forja", mini(2, jogadores[dono].melhorias[i]))


## "" se dá para pesquisar, "PRONTO" se já está no máximo, ou a chave do que falta.
func falta_para_melhoria(dono: int, i: int) -> String:
	var j := jogadores[dono]
	if j.melhorias[i] >= (1 if i == 2 else 3):
		return "PRONTO"
	if na_producao(dono, "melhoria", i):
		return "PESQUISANDO"
	var n: int = 2 if i == 2 else j.melhorias[i] + 1
	return nome_do_nivel(dono, n) if n > j.nivel else ""


func falta_para_nivel(dono: int) -> String:
	var j := jogadores[dono]
	if j.nivel >= 3:
		return "PRONTO"
	if na_producao(dono, "nivel"):
		return "EVOLUINDO"
	var r := "b_%s_%s" % [j.povo, "barr" if j.nivel == 1 else "forge"]
	return "" if tem_pronta(dono, r) else r


func cancelar_producao(b: Construcao, i: int) -> void:
	if i < 0 or i >= b.producao.size():
		return
	_desistir(b.dono, b.producao.pop_at(i))
	contar_suprimento()


func _desistir(dono: int, p: Dictionary) -> void:
	_devolver(dono, p.ouro, p.madeira)
	if p.de:
		jogadores[dono].caidos.append(p.de)


func cancelar_obra(b: Construcao) -> void:
	if not b.pronta():
		_devolver(b.dono, b.f.ouro, b.f.madeira, DEVOLUCAO_DE_OBRA)
		matar(b)


func _passo_construcao(b: Construcao) -> void:
	if not b.pronta():
		var n := b.operarios
		b.operarios = 0
		if n:
			var k := DT / b.f.tempo * (1.0 + (mini(n, 5) - 1) * 0.5)
			b.obra += k
			b.vida = minf(b.vida_max, b.vida + b.vida_max * 0.9 * k)
			if b.obra >= 1.0:
				b.obra = 1.0
				contar_suprimento()
				terminou_construcao.emit(b)
				avisou.emit(b.dono, "OBRA_PRONTA", {n = b.tipo}, true)
	elif b.producao:
		var p := b.producao[0]
		p.tempo += DT
		if p.tempo >= p.total:
			b.producao.pop_front()
			_entregar(b, p)
			contar_suprimento()
	super(b)


func _entregar(b: Construcao, p: Dictionary) -> void:
	var j := jogadores[b.dono]
	match p.k:
		"tropa":
			var u := _sair(b, p.o_que)
			treinou.emit(u)
			if u.f.heroi:
				chegou.emit(u as Heroi)
				avisou.emit(b.dono, "HEROI_CHEGOU", {n = u.tipo}, true)
		"renascer":
			var h := _sair(b, p.o_que) as Heroi
			h.herdar(p.de)
			treinou.emit(h)
			chegou.emit(h)
			avisou.emit(b.dono, "HEROI_VOLTOU", {n = h.tipo}, true)
		"melhoria":
			j.melhorias[p.o_que] += 1
			if p.o_que == 2:
				for e: Unidade in unidades.values():
					if e.dono == b.dono and not e.f.predio:
						var antes := e.vida_max
						melhoria_propria(e)
						e.vida += e.vida_max - antes
			avisou.emit(b.dono, "PESQUISA_PRONTA", {n = nome_da_melhoria(b.dono, p.o_que)}, true)
		"nivel":
			j.nivel += 1
			b.vida_max += 500.0
			b.vida += 500.0
			terminou_construcao.emit(b)
			avisou.emit(b.dono, "NOVO_NIVEL", {n = nome_do_nivel(b.dono, j.nivel)}, true)


## A tropa nova sai do lado do ponto de reunião e segue para ele.
func _sair(b: Construcao, tipo: String) -> Unidade:
	var r := b.reuniao
	var a := atan2(r.x - b.x, r.z - b.z) if r else 0.2
	var p := caminhos.livre_perto(b.x + sin(a) * (b.f.raio + 0.8), b.z + cos(a) * (b.f.raio + 0.8))
	var u := criar(tipo, b.dono, p[0], p[1])
	u.giro = a
	if not r:
		return u
	var id: int = r.get("id", 0)
	var alvo := pegar(id)
	if u.f.trabalhador and (minas.has(id) or r.has("casa")):
		u.ordem = {t = "coletar", id = id if minas.has(id) else 0, casa = r.get("casa", -1)}
	elif alvo and alvo.dono == b.dono:
		u.ordem = {t = "seguir", id = id}
	else:
		u.ordem = {t = "mover" if u.f.trabalhador else "avancar", x = r.x, z = r.z}
	return u


# ---- trabalho ----

func ordenar(u: Unidade, o: Dictionary, na_fila := false) -> void:
	if u.f.predio:
		return
	if u.f.trabalhador:
		if u.ordem.get("t") == "coletar" and o.t != "coletar":
			u.ultima_coleta = u.ordem.duplicate()
		if o.t in ["coletar", "mover", "parar", "manter"]:
			u.ultima_coleta = {}
	if u.escondida: # sai da mina de mãos vazias
		u.escondida = false
		var m: Mina = minas.get(u.ordem.id)
		if m:
			_pular(u, caminhos.livre_perto(m.x, m.z + 2.5))
	super(u, o, na_fila)


func _pular(u: Unidade, p: Array[float]) -> void:
	u.x = p[0]
	u.ax = p[0]
	u.z = p[1]
	u.az = p[1]


func _ocioso(u: Unidade) -> void:
	if u.ultima_coleta and tempo - (u.ociosa_desde if u.ociosa_desde else tempo) > 0.6:
		u.ordem = u.ultima_coleta
		u.ultima_coleta = {}
		u.entregando = false
	if not u.ociosa_desde:
		u.ociosa_desde = tempo


func _ordem_de_trabalho(u: Unidade) -> void:
	match u.ordem.get("t"):
		"coletar": _coletar(u)
		"construir": _construir(u)
		"reparar": _reparar(u)
		_:
			u.escondida = false
			_proxima_ordem(u)


func _construir(u: Unidade) -> void:
	var o := u.ordem
	var f := Ficha.de(o.tipo)
	if maxf(absf(u.x - o.x), absf(u.z - o.z)) - f.raio > 0.9 and not _ir(u, o.x, o.z, f.raio + 0.4):
		return
	if not pode_construir(o.tipo, u.dono, o.x, o.z):
		avisou.emit(u.dono, "TERRENO_BLOQUEADO", {}, false)
		_proxima_ordem(u)
		return
	if not _pagar(u.dono, f.ouro, f.madeira):
		_proxima_ordem(u)
		return
	var b := criar_construcao(o.tipo, u.dono, o.x, o.z, 0.0)
	obra_comecou.emit(b)
	for w: Unidade in unidades.values(): # quem estava no terreno sai para a beira
		if not w.f.predio and not w.f.voa and mapa.bloqueio[Caminhos.casa(w.x, w.z)] == b.id:
			var a := atan2(w.x - b.x, w.z - b.z)
			_pular(w, caminhos.livre_perto(b.x + sin(a) * (f.raio + 0.7), b.z + cos(a) * (f.raio + 0.7)))
			w.tem_caminho = false
	u.ordem = {t = "reparar", id = b.id}
	u.tem_caminho = false


func precisa_de_reparo(t: Unidade) -> bool:
	if t == null or t.vida <= 0.0 or not (t.f.predio or t.f.maquina):
		return false
	return t.vida < t.vida_max or (t.f.predio and not (t as Construcao).pronta())


func _reparar(u: Unidade) -> void:
	var t := pegar(u.ordem.id)
	if not precisa_de_reparo(t):
		_proxima_ordem(u)
		return
	if vao(u, t) > 0.75:
		_ir(u, t.x, t.z, 0.1, t.id if t.f.predio else 0)
		return
	u.tem_caminho = false
	_virar(u, atan2(t.x - u.x, t.z - u.z), 10.0)
	if u.golpe == 0.0:
		u.golpe = 0.001
		u.duracao_golpe = 0.9
		u.alvo_golpe = 0
		trabalhou.emit(u, t)
	if t.f.predio and not (t as Construcao).pronta():
		(t as Construcao).operarios += 1
	elif jogadores[u.dono].ouro >= 0.1:
		jogadores[u.dono].ouro -= 0.0033 * t.f.ouro * DT
		curar(t, t.vida_max / 45.0 * DT)


func _fortaleza_perto(u: Unidade) -> Construcao:
	var melhor: Construcao = null
	var menor := 1e9
	for b in construcoes(u.dono, "hall"):
		var d := _dist(b.x, b.z, u.x, u.z)
		if b.pronta() and d < menor:
			menor = d
			melhor = b
	return melhor


func _coletar(u: Unidade) -> void:
	var o := u.ordem
	u.trabalhando = true
	if u.escondida:
		if tempo >= u.pronta_em:
			_sair_da_mina(u, minas.get(o.id))
		return
	if u.carga and not u.entregando and u.carga_ouro != (o.id != 0):
		u.carga = 0 # mudou de recurso: larga o que trazia
	if u.carga:
		u.entregando = true
	if u.entregando:
		_entregar_carga(u)
	elif o.id:
		_ir_minerar(u)
	else:
		_ir_cortar(u)


func _sair_da_mina(u: Unidade, m: Mina) -> void:
	u.escondida = false
	u.entregando = true
	u.tem_caminho = false
	if not m:
		return
	u.carga = mini(POR_VIAGEM, m.ouro)
	u.carga_ouro = true
	m.ouro -= u.carga
	var b := _fortaleza_perto(u)
	var a := atan2(b.x - m.x, b.z - m.z) if b else atan2(u.x - m.x, u.z - m.z)
	_pular(u, caminhos.livre_perto(m.x + sin(a) * 2.5, m.z + cos(a) * 2.5, 4.0))
	if m.ouro <= 0:
		caminhos.ocupar(m.x, m.z, 4, 0)
		minas.erase(m.id)
		mina_acabou.emit(m)
		avisou.emit(u.dono, "MINA_ACABOU", {}, false)


func _entregar_carga(u: Unidade) -> void:
	var b := pegar(u.sede) if u.sede else null
	if not b:
		b = _fortaleza_perto(u)
	if not b:
		u.ordem = {}
		return
	u.sede = b.id
	if vao(u, b) >= 0.55:
		_ir(u, b.x, b.z, 0.1, b.id)
		return
	var j := jogadores[u.dono]
	var ganho := u.carga * j.renda
	if u.carga_ouro:
		j.ouro += ganho
		j.ouro_colhido += ganho
	else:
		j.madeira += ganho
		j.madeira_colhida += ganho
	entregou.emit(u, u.carga_ouro)
	u.carga = 0
	u.sede = 0
	u.entregando = false
	u.tem_caminho = false
	if u.fila:
		_proxima_ordem(u)


func _ir_minerar(u: Unidade) -> void:
	var o := u.ordem
	var m: Mina = minas.get(o.id)
	if not m: # acabou: procura outra por perto e, se não houver, vai cortar madeira
		var menor := 16.0
		for outra: Mina in minas.values():
			var d := _dist(outra.x, outra.z, u.x, u.z)
			if d < menor:
				menor = d
				m = outra
		o.id = m.id if m else 0
		if not m:
			o.casa = caminhos.arvore_perto(u.x, u.z, 20)
			if o.casa < 0:
				_proxima_ordem(u)
		return
	if ate_quadrado(u.x, u.z, m.x, m.z, 2.0) - u.f.raio >= 0.55:
		_ir(u, m.x, m.z, 0.1, m.id)
		return
	u.tem_caminho = false
	if m.livre_em <= tempo:
		m.livre_em = tempo + 0.62
		u.escondida = true
		u.pronta_em = tempo + 2.2


func _ir_cortar(u: Unidade) -> void:
	var o := u.ordem
	var j: int = o.get("casa", -1)
	if j < 0 or mapa.arvores[j] <= 0:
		o.casa = caminhos.arvore_perto(u.x, u.z, 16, _fortaleza_perto(u), u.arvores_recusadas)
		u.tem_caminho = false
		u.pronta_em = 0.0
		if o.casa < 0:
			_proxima_ordem(u)
		return
	var x := j % N + 0.5
	var z := j / N + 0.5
	if _dist(x, z, u.x, u.z) >= 1.35:
		u.pronta_em = 0.0
		if _ir(u, x, z, 0.9, 0, j):
			u.x += (x - u.x) * 0.1
			u.z += (z - u.z) * 0.1
			u.tentativas += 1 if _dist(x, z, u.x, u.z) < 2.2 else 5
			if u.tentativas > 20:
				u.tentativas = 0
				u.arvores_recusadas[j] = true # senão escolheria a mesma, cercada por outras árvores
				o.casa = -1
		return
	u.tem_caminho = false
	_virar(u, atan2(x - u.x, z - u.z), 10.0)
	if not u.pronta_em:
		u.pronta_em = tempo + 4.2
	if u.golpe == 0.0:
		u.golpe = 0.001
		u.duracao_golpe = 0.8
		u.alvo_golpe = 0
		cortou.emit(u, j)
	if tempo >= u.pronta_em:
		u.pronta_em = 0.0
		mapa.arvores[j] -= POR_VIAGEM
		if mapa.arvores[j] <= 0:
			mapa.arvores[j] = 0
			caminhos.liberar(j)
			arvore_caiu.emit(j)
		u.carga = POR_VIAGEM
		u.carga_ouro = false
		u.entregando = true
