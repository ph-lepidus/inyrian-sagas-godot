class_name Cartao
## Monta as 12 ordens do cartão, conforme o que está selecionado. A posição é a tecla:
## em Teclas, "c0" a "c11", que de início são as três fileiras do teclado, de Q a V.
##
## Cada ordem é um dicionário: icone (textura), nome, dica, custo {ouro, madeira, suprimento,
## tempo}, numeros (Ficha), falta (chave ou texto do que impede), ligado, etiqueta, mana [mana,
## recarga], espera (parte da recarga que falta) e acao, que recebe se o Shift está apertado.

const VAGAS := 12

const ICONES := {
	atacar = preload("res://icones/atacar.svg"), parar = preload("res://icones/parar.svg"), manter = preload("res://icones/manter.svg"),
	patrulhar = preload("res://icones/patrulhar.svg"), construir = preload("res://icones/construir.svg"), reparar = preload("res://icones/reparar.svg"),
	aprender = preload("res://icones/aprender.svg"), cancelar = preload("res://icones/cancelar.svg"), voltar = preload("res://icones/voltar.svg"), nivel = preload("res://icones/nivel.svg"),
	melhoria0 = preload("res://icones/melhoria0.svg"), melhoria1 = preload("res://icones/melhoria1.svg"), melhoria2_h = preload("res://icones/melhoria2_h.svg"),
	melhoria2_a = preload("res://icones/melhoria2_a.svg"), melhoria2_o = preload("res://icones/melhoria2_o.svg"), melhoria2_v = preload("res://icones/melhoria2_v.svg"),
	heal = preload("res://icones/heal.svg"), frost = preload("res://icones/frost.svg"), wisp = preload("res://icones/wisp.svg"), starchain = preload("res://icones/starchain.svg"),
	raise = preload("res://icones/raise.svg"), frenzy = preload("res://icones/frenzy.svg"), imp = preload("res://icones/imp.svg"), alch = preload("res://icones/alch.svg"),
}


## Desenho de uma melhoria da forja. A terceira é diferente para cada povo.
static func icone_da_melhoria(povo: String, i: int) -> Texture2D:
	return ICONES["melhoria2_" + povo if i == 2 else "melhoria%d" % i]


static func de(c: Comando, icones: Icones) -> Array:
	var l := []
	l.resize(VAGAS)
	var meus := c.minhas()
	if meus.is_empty():
		return l
	if meus[0].f.predio:
		_construcao(l, c, icones)
	elif c.aprendendo and c.heroi():
		_aprender(l, c)
	elif c.erguendo:
		_lista_de_obras(l, c, icones)
	else:
		_tropas(l, c)
	return l


static func _custo(f: Ficha) -> Dictionary:
	return {ouro = f.ouro, madeira = f.madeira, suprimento = 0 if f.predio else f.suprimento, tempo = f.tempo}


static func _tropas(l: Array, c: Comando) -> void:
	var us := c.minhas()
	l[4] = {icone = ICONES.atacar, nome = "ATACAR", dica = "ATACAR_DICA", ligado = c.modo == "avancar", acao = func(_s: bool) -> void: c.escolher("avancar")}
	l[5] = {icone = ICONES.parar, nome = "PARAR", dica = "PARAR_DICA", acao = func(_s: bool) -> void: c.parar()}
	l[6] = {icone = ICONES.manter, nome = "MANTER", dica = "MANTER_DICA", acao = func(_s: bool) -> void: c.manter()}
	l[7] = {icone = ICONES.patrulhar, nome = "PATRULHAR", dica = "PATRULHAR_DICA", ligado = c.modo == "patrulhar", acao = func(_s: bool) -> void: c.escolher("patrulhar")}
	var heroi := c.heroi()
	if heroi:
		_habilidades(l, c, heroi)
	elif us.any(func(u: Unidade) -> bool: return u.f.trabalhador):
		l[0] = {icone = ICONES.construir, nome = "CONSTRUIR", dica = "CONSTRUIR_DICA", acao = func(_s: bool) -> void: c.erguendo = true}
		l[1] = {icone = ICONES.reparar, nome = "REPARAR", dica = "REPARAR_DICA", ligado = c.modo == "reparar", acao = func(_s: bool) -> void: c.escolher("reparar")}
	var i := 8
	for h: String in Simulacao.MAGIAS:
		var magos := us.filter(func(u: Unidade) -> bool: return u.f.habilidade == h)
		if magos.is_empty() or i > (10 if heroi else 11):
			continue
		var ligada: bool = magos[0].magia_ligada
		l[i] = {icone = ICONES[h], nome = "MAGIA_" + h, dica = "MAGIA_%s_D" % h, automatica = ligada, mana = Simulacao.MAGIAS[h],
			acao = func(_s: bool) -> void:
				for u: Unidade in magos:
					u.magia_ligada = not ligada}
		i += 1


## As quatro habilidades do herói e, se há pontos, o botão de aprender.
static func _habilidades(l: Array, c: Comando, h: Heroi) -> void:
	for i in 4:
		var k: String = h.f.habilidades[i]
		var q := Habilidade.de(k)
		var nivel := h.nivel_de(k)
		var o := {icone = icone_da_habilidade(k), nome = _nome_da_habilidade(c, k, nivel), dica = "HAB_%s_D%d" % [k, maxi(1, nivel)], acao = func(_s: bool) -> void: pass}
		if q.modo != "aura":
			o.mana = [q.mana, Herois.recarga(k, maxi(1, nivel))]
		if not nivel:
			o.falta = c.tr("PEDE_NIVEL").format({n = h.nivel_pedido(k)}) if h.nivel < h.nivel_pedido(k) else "NAO_APRENDIDA"
		elif q.modo == "aura":
			o.dica = "%s %s" % [c.tr(o.dica), c.tr("SEMPRE_ATIVA")]
			o.ligado = true
		else:
			var resta := h.recarga_de(k, c.tropas.sim.tempo)
			o.espera = resta / Herois.recarga(k, nivel)
			o.etiqueta = str(ceili(resta)) if resta > 0.0 else ""
			o.caro = h.mana < q.mana
			o.ligado = c.modo == "usar" and c.habilidade == k
			o.acao = func(na_fila: bool) -> void: c.usar(k, na_fila)
		l[i] = o
	if h.pontos > 0:
		l[11] = {icone = ICONES.aprender, nome = "APRENDER", dica = c.tr("APRENDER_DICA").format({n = h.pontos}), etiqueta = str(h.pontos), ligado = true, acao = func(_s: bool) -> void:
			c.modo = ""
			c.aprendendo = true}


static func _aprender(l: Array, c: Comando) -> void:
	var h := c.heroi()
	for i in 4:
		var k: String = h.f.habilidades[i]
		var nivel := h.nivel_de(k) + 1
		if nivel > Habilidade.de(k).niveis():
			continue
		var falta := ""
		if h.nivel < h.nivel_pedido(k):
			falta = c.tr("PEDE_NIVEL").format({n = h.nivel_pedido(k)})
		elif not h.pontos:
			falta = "SEM_PONTOS"
		l[i] = {icone = icone_da_habilidade(k), nome = _nome_da_habilidade(c, k, nivel), dica = "HAB_%s_D%d" % [k, nivel], falta = falta, etiqueta = str(nivel),
			acao = func(_s: bool) -> void:
				h.aprender(k)
				Sons.tocar("level", 0.5)
				c.aprendendo = h.pontos > 0}
		if Habilidade.de(k).modo != "aura":
			l[i].mana = [Habilidade.de(k).mana, Herois.recarga(k, nivel)]
	l[11] = {icone = ICONES.voltar, nome = "VOLTAR", dica = "", acao = func(_s: bool) -> void: c.aprendendo = false}


static func icone_da_habilidade(k: String) -> Texture2D:
	return load("res://icones/%s.svg" % k)


static func _nome_da_habilidade(c: Comando, k: String, nivel: int) -> String:
	return "HAB_" + k if Habilidade.de(k).suprema or not nivel else c.tr("NOME_E_NIVEL").format({h = c.tr("HAB_" + k), n = nivel})


static func _lista_de_obras(l: Array, c: Comando, icones: Icones) -> void:
	var i := 0
	for t: String in Ficha.construcoes(c.tropas.sim.jogadores[Tropas.JOGADOR].povo):
		var f := Ficha.de(t)
		l[i] = {icone = icones.de(t, Tropas.JOGADOR), nome = t, dica = t + "_D", custo = _custo(f), falta = c.tropas.sim.falta(Tropas.JOGADOR, f), ligado = c.modo == "erguer" and c.obra == t,
			acao = func(_s: bool) -> void: c.preparar_obra(t)}
		i += 1
	l[11] = {icone = ICONES.voltar, nome = "VOLTAR", dica = "", acao = func(_s: bool) -> void: c.erguendo = false}


static func _construcao(l: Array, c: Comando, icones: Icones) -> void:
	var s := c.tropas.sim
	var j := s.jogadores[Tropas.JOGADOR]
	var b := c.minhas()[0] as Construcao
	if not b.pronta():
		l[11] = {icone = ICONES.cancelar, nome = "CANCELAR_OBRA", dica = "CANCELAR_OBRA_DICA", acao = func(_s: bool) -> void: s.cancelar_obra(b)}
		return
	var iguais := c.minhas().filter(func(u: Unidade) -> bool: return u.tipo == b.tipo and (u as Construcao).pronta())
	# Com várias iguais selecionadas, cada pedido vai para a de fila mais curta.
	var treinar := func(tipo: String, cinco: bool) -> void:
		for k in 5 if cinco else 1:
			var livre: Construcao = iguais.reduce(func(p: Construcao, q: Construcao) -> Construcao: return q if q.producao.size() < p.producao.size() else p)
			if not s.produzir(livre, "tropa", tipo):
				break
	var i := 0
	for t: String in b.f.treina:
		var f := Ficha.de(t)
		if f.heroi:
			l[i] = _do_altar(c, icones, b, t)
			i += 1
			continue
		l[i] = {icone = icones.de(t, Tropas.JOGADOR), nome = t, dica = t + "_D", custo = _custo(f), numeros = f, falta = s.falta(Tropas.JOGADOR, f),
			acao = func(cinco: bool) -> void: treinar.call(t, cinco)}
		i += 1
	if b.f.papel == "hall" and j.nivel < 3:
		l[4] = {icone = ICONES.nivel, nome = s.nome_do_nivel(Tropas.JOGADOR, j.nivel + 1), dica = _dica_do_nivel(c, j.povo, j.nivel + 1), custo = Ficha.preco("niveis", j.nivel - 1), falta = s.falta_para_nivel(Tropas.JOGADOR),
			acao = func(_s: bool) -> void: s.produzir(b, "nivel")}
	if b.f.papel == "forge":
		for m in 3:
			var falta := s.falta_para_melhoria(Tropas.JOGADOR, m)
			if falta != "PRONTO":
				l[m] = {icone = icone_da_melhoria(j.povo, m), nome = s.nome_da_melhoria(Tropas.JOGADOR, m), dica = "MELHORIA_%s_2_DICA" % j.povo if m == 2 else "MELHORIA_%d_DICA" % m, custo = s.preco_da_melhoria(Tropas.JOGADOR, m), falta = falta,
					etiqueta = "" if m == 2 else "I".repeat(j.melhorias[m] + 1), acao = func(_s: bool) -> void: s.produzir(b, "melhoria", m)}
	if b.producao:
		l[11] = {icone = ICONES.cancelar, nome = "CANCELAR_FILA", dica = "CANCELAR_FILA_DICA", acao = func(_s: bool) -> void: s.cancelar_producao(b, b.producao.size() - 1)}


## Convocar ou reviver um herói.
static func _do_altar(c: Comando, icones: Icones, b: Construcao, t: String) -> Dictionary:
	var s := c.tropas.sim
	var f := Ficha.de(t)
	var nome := "%s, %s" % [c.tr(t), c.tr(t + "_T")]
	var o := {icone = icones.de(t, Tropas.JOGADOR), nome = c.tr("CONVOCAR").format({n = nome}), dica = t + "_D", custo = _custo(f), numeros = f,
		acao = func(_s: bool) -> void: s.produzir(b, "tropa", t)}
	var preco := s.preco_da_tropa(b.dono, f)
	o.custo.ouro = preco.x
	o.custo.madeira = preco.y
	var caido := s.caido(b.dono, t)
	if caido:
		o.nome = c.tr("RENASCER").format({n = nome})
		o.dica = c.tr("RENASCER_DICA").format({n = caido.nivel})
		o.custo = {ouro = int(s.preco_para_renascer(caido)), madeira = 0, suprimento = f.suprimento, tempo = s.tempo_para_renascer(caido)}
		o.etiqueta = str(caido.nivel)
		o.erase("numeros")
		o.acao = func(_s: bool) -> void: s.produzir(b, "renascer", t)
	elif s.na_producao(b.dono, "tropa", t) or s.na_producao(b.dono, "renascer", t):
		o.falta = "HEROI_A_CAMINHO"
	elif s.tem_heroi(b.dono, t):
		o.falta = "HEROI_EM_CAMPO"
	elif s.herois_de(b.dono) >= s.jogadores[b.dono].nivel:
		o.falta = "LIMITE_DE_HEROIS"
	elif preco == Vector2i.ZERO:
		o.dica = "%s %s" % [c.tr(o.dica), c.tr("HEROI_GRATIS")]
	return o


## O que o próximo nível da fortaleza libera, já traduzido.
static func _dica_do_nivel(c: Comando, povo: String, nivel: int) -> String:
	var texto := c.tr("NIVEL_DICA").format({n = nivel})
	var novas := Ficha.liberadas(povo, nivel).map(func(t: String) -> String: return c.tr(t))
	if nivel == 2: # cada povo só tem dois
		texto += " " + c.tr("OUTRO_HEROI")
	return texto + (" " + c.tr("LIBERA").format({n = ", ".join(novas)}) if novas else "")
