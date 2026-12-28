class_name Cartao
## Monta as 12 ordens do cartão, conforme o que está selecionado. A posição é a tecla: as três
## fileiras do teclado, de Q a R, de A a F e de Z a V.
##
## Cada ordem é um dicionário: icone (textura), nome, dica, custo {ouro, madeira, suprimento,
## tempo}, numeros (Ficha), falta (chave do que impede), ligado, etiqueta e acao, que recebe se o
## Shift está apertado.

const TECLAS := "QWERASDFZXCV"

const ICONES := {
	atacar = preload("res://icones/atacar.svg"), parar = preload("res://icones/parar.svg"), manter = preload("res://icones/manter.svg"),
	patrulhar = preload("res://icones/patrulhar.svg"), construir = preload("res://icones/construir.svg"), reparar = preload("res://icones/reparar.svg"),
	cancelar = preload("res://icones/cancelar.svg"), voltar = preload("res://icones/voltar.svg"), nivel = preload("res://icones/nivel.svg"),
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
	l.resize(12)
	var meus := c.minhas()
	if meus.is_empty():
		return l
	if meus[0].f.predio:
		_construcao(l, c, icones)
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
	if us.any(func(u: Unidade) -> bool: return u.f.trabalhador):
		l[0] = {icone = ICONES.construir, nome = "CONSTRUIR", dica = "CONSTRUIR_DICA", acao = func(_s: bool) -> void: c.erguendo = true}
		l[1] = {icone = ICONES.reparar, nome = "REPARAR", dica = "REPARAR_DICA", ligado = c.modo == "reparar", acao = func(_s: bool) -> void: c.escolher("reparar")}
	var i := 8
	for h: String in Simulacao.MAGIAS:
		var magos := us.filter(func(u: Unidade) -> bool: return u.f.habilidade == h)
		if magos.is_empty() or i > 11:
			continue
		var ligada: bool = magos[0].magia_ligada
		l[i] = {icone = ICONES[h], nome = "MAGIA_" + h, dica = "MAGIA_%s_D" % h, automatica = ligada, mana = Simulacao.MAGIAS[h],
			acao = func(_s: bool) -> void:
				for u: Unidade in magos:
					u.magia_ligada = not ligada}
		i += 1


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


## O que o próximo nível da fortaleza libera, já traduzido.
static func _dica_do_nivel(c: Comando, povo: String, nivel: int) -> String:
	var texto := c.tr("NIVEL_DICA").format({n = nivel})
	var novas := Ficha.liberadas(povo, nivel).map(func(t: String) -> String: return c.tr(t))
	return texto + (" " + c.tr("LIBERA").format({n = ", ".join(novas)}) if novas else "")
