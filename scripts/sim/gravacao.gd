class_name Gravacao
## Guarda uma partida inteira em um arquivo e a devolve igual, como pack() e unpack(), em sim.js, do
## jogo web. Copia todos os campos das classes da simulação, então um campo novo entra sozinho. O
## terreno não vai: sai de novo da semente. testes/comparar_gravacao.gd confere que a partida lida
## segue igual à que não parou.
##
## O lugar 0 é o da gravação automática. De 1 a LUGARES ficam as que o jogador salva, com nome.
## Cada arquivo tem uma marca, um cabeçalho, que o menu lê para dizer que partida é, e o corpo comprimido.

const MARCA := 0x534E5949 ## "IYNS"
const VERSAO := 3 ## Muda quando um jogo antigo não saberia ler a partida.
const MAIS_ANTIGA := 1 ## A partir desta, _atualizar sabe trazer para a versão de agora.
const LUGARES := 5
const LETRAS_DO_NOME := 28
## Campos que não se copiam: a ficha sai do tipo, e os da IA apontam para outras partes da partida.
const FORA := ["f", "ia"]
const FORA_DA_IA := ["s", "nivel", "jeito", "_teto", "_j", "_caca"]

static var arquivo := "user://partida.sav" ## Os testes usam outro, para não mexer na do jogador.
static var _campos := {} ## Classe -> nomes dos campos dela.
static var _tarefa := -1 ## Escrita em andamento em outra thread.


# ---- arquivo ----

## Escreve sem parar o jogo ou, com "ja", espera terminar. "resumo" é o que o menu mostra.
static func escrever(resumo: Dictionary, corpo: Dictionary, ja := false, lugar := 0) -> void:
	esperar()
	resumo.versao = VERSAO
	resumo.quando = Time.get_unix_time_from_system()
	var bytes := var_to_bytes(corpo) # aqui, enquanto nada muda
	if ja:
		_por_no_disco(caminho(lugar), resumo, bytes)
	else:
		_tarefa = WorkerThreadPool.add_task(_por_no_disco.bind(caminho(lugar), resumo, bytes))


static func esperar() -> void:
	if _tarefa >= 0:
		WorkerThreadPool.wait_for_task_completion(_tarefa)
		_tarefa = -1


static func caminho(lugar: int) -> String:
	return "%s-%d.sav" % [arquivo.get_basename(), lugar] if lugar else arquivo


static func _por_no_disco(onde: String, resumo: Dictionary, bytes: PackedByteArray) -> void:
	resumo.tamanho = bytes.size()
	resumo.soma = hash(bytes)
	_trocar(onde, resumo, bytes.compress(FileAccess.COMPRESSION_ZSTD))


## Escreve ao lado e só então troca: se o computador cair no meio, a partida anterior continua lá.
static func _trocar(onde: String, resumo: Dictionary, comprimido: PackedByteArray) -> void:
	var novo := onde + ".novo"
	var a := FileAccess.open(novo, FileAccess.WRITE)
	if not a:
		push_warning("não foi possível salvar a partida: %s" % error_string(FileAccess.get_open_error()))
		return
	a.store_32(MARCA)
	a.store_var(resumo)
	a.store_buffer(comprimido)
	var certo := a.get_error() == OK
	a.close()
	if certo:
		DirAccess.rename_absolute(novo, onde)


static func existe(lugar := 0) -> bool:
	esperar()
	return FileAccess.file_exists(caminho(lugar))


static func apagar(lugar := 0) -> void:
	if existe(lugar):
		DirAccess.remove_absolute(caminho(lugar))


## Muda só o nome; a partida fica como estava.
static func renomear(lugar: int, nome: String) -> void:
	esperar()
	var a := FileAccess.open(caminho(lugar), FileAccess.READ)
	var r := _ler_resumo(a) if a else {}
	if r.is_empty() or nome == "" or r.get("nome") == nome:
		return
	var corpo := a.get_buffer(a.get_length() - a.get_position())
	a.close() # no Windows, um arquivo aberto não pode ser trocado
	r.nome = nome
	_trocar(caminho(lugar), r, corpo)


## O resumo da partida guardada, ou vazio se não há nenhuma que sirva.
static func resumo(lugar := 0) -> Dictionary:
	esperar()
	var a := FileAccess.open(caminho(lugar), FileAccess.READ)
	return _ler_resumo(a) if a else {}


static func _ler_resumo(a: FileAccess) -> Dictionary:
	if a.get_length() < 16 or a.get_32() != MARCA:
		return {}
	var r: Variant = a.get_var()
	return r if r is Dictionary and r.get("versao") is int and r.versao >= MAIS_ANTIGA and r.versao <= VERSAO else {}


## O corpo da partida guardada, ou vazio se o arquivo falta ou está estragado.
static func ler(lugar := 0) -> Dictionary:
	esperar()
	var a := FileAccess.open(caminho(lugar), FileAccess.READ)
	var r := _ler_resumo(a) if a else {}
	if r.is_empty():
		return {}
	var bytes := a.get_buffer(a.get_length() - a.get_position()).decompress(r.tamanho, FileAccess.COMPRESSION_ZSTD)
	if bytes.size() != r.tamanho or hash(bytes) != r.soma:
		return {}
	var corpo: Variant = bytes_to_var(bytes)
	return corpo if corpo is Dictionary else {}


# ---- partida ----

static func guardar(s: Partida, semente: int) -> Dictionary:
	var m := s.mapa
	return {
		semente = semente, arvores = m.arvores, bloqueio = m.bloqueio, caminhos = s.caminhos.guardar(),
		tempo = s.tempo, passo_n = s.passo_n, prox_id = s._prox_id, sorteio = s.sorteio.a, lados = s.lados, em_disputa = s.em_disputa, vencedor = s.vencedor,
		unidades = s.unidades.values().map(_objeto), minas = s.minas.values().map(_objeto),
		jogadores = s.jogadores.map(_objeto), ias = s.jogadores.map(func(j: Jogador) -> Dictionary: return _da_ia(s, j.ia)),
		acampamentos = s.acampamentos.map(_objeto), itens = s.itens.map(_objeto), projeteis = s.projeteis.map(_objeto),
		cadaveres = s.cadaveres.map(_objeto), zonas = s.zonas.map(_objeto),
	}


## Refaz a partida. Não toca na cena, para poder rodar em outra thread.
static func refazer(d: Dictionary) -> Partida:
	_atualizar(d)
	var m := GeradorMapa.gerar(d.semente, d.lados)
	m.arvores = d.arvores
	m.bloqueio = d.bloqueio
	var s := Partida.new(m)
	s.caminhos.restaurar(d.caminhos)
	s.tempo = d.tempo
	s.passo_n = d.passo_n
	s._prox_id = d.prox_id
	s.sorteio.a = d.sorteio
	s.lados = d.lados
	s.em_disputa = d.em_disputa
	s.vencedor = d.vencedor
	for i in d.jogadores.size():
		_encher(s.jogadores[i], d.jogadores[i])
		for h in s.jogadores[i].caidos:
			h.time = s.jogadores[i].time
	for q in d.unidades:
		var u := _unidade(q)
		u.time = s.jogadores[u.dono].time
		s.unidades[u.id] = u
	for q in d.minas:
		s.minas[q.id] = _encher(Mina.new(), q)
	for q in d.acampamentos:
		s.acampamentos.append(_encher(Simulacao.Acampamento.new(), q))
	for q in d.itens:
		s.itens.append(_encher(Simulacao.ItemNoChao.new(), q))
	for q in d.projeteis:
		s.projeteis.append(_encher(Simulacao.Projetil.new(), q))
	for q in d.cadaveres:
		s.cadaveres.append(_encher(Simulacao.Cadaver.new(), q))
	for q in d.zonas:
		s.zonas.append(_encher(Simulacao.Zona.new(), q))
	for i in d.ias.size():
		var q: Dictionary = d.ias[i]
		if q:
			s.por_ia(i, q.dificuldade)
			_encher(s.jogadores[i].ia, q.campos)
			s.jogadores[i].ia._caca = s.acampamentos[q.caca] if q.caca >= 0 else null
	s._arrumar_grade()
	return s


## As criaturas neutras são o último lado: eram o de número 2 na versão 1, que só tinha dois lados, e o 3 na
## versão 2. Nas duas, era cada um por si.
static func _atualizar(d: Dictionary) -> void:
	var neutro: int = d.jogadores.size() - 1
	if neutro == Simulacao.NEUTRO:
		return
	if not d.has("lados"):
		d.lados = 2
	for i in range(neutro, Simulacao.NEUTRO):
		d.jogadores.insert(i, _objeto(Jogador.new()))
		d.ias.insert(i, {})
	for i in d.jogadores.size():
		d.jogadores[i].time = i
	for l: Array in [d.unidades, d.projeteis, d.zonas]:
		for q: Dictionary in l:
			if q.dono == neutro:
				q.dono = Simulacao.NEUTRO


static func _da_ia(s: Partida, ia: IA) -> Dictionary:
	if not ia:
		return {}
	return {dificuldade = IA.NIVEIS.find(ia.nivel), caca = s.acampamentos.find(ia._caca), campos = _objeto(ia)}


static func _unidade(d: Dictionary) -> Unidade:
	var f := Ficha.de(d.tipo)
	var u: Unidade = Construcao.new() if f.predio else Heroi.new() if f.heroi else Unidade.new()
	u.f = f
	return _encher(u, d)


static func _nomes(o: Object) -> PackedStringArray:
	var classe: Script = o.get_script()
	if not _campos.has(classe):
		var l := PackedStringArray()
		for p in o.get_property_list():
			if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.name not in (FORA_DA_IA if o is IA else FORA):
				l.append(p.name)
		_campos[classe] = l
	return _campos[classe]


static func _objeto(o: Object) -> Dictionary:
	var d := {}
	for k in _nomes(o):
		d[k] = _simples(o.get(k))
	return d


static func _encher(o: Object, d: Dictionary) -> Object:
	for k in d:
		var v: Variant = _de_volta(d[k])
		if v is Array: # a lista da classe pode ter tipo; a que vem do arquivo não tem
			(o.get(k) as Array).assign(v)
		else:
			o.set(k, v)
	return o


## Troca os heróis caídos, que ficam dentro de listas e da fila do altar, pelos campos deles.
static func _simples(v: Variant) -> Variant:
	if v is Array:
		return v.map(_simples) if v else []
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = _simples(v[k])
		return d
	if v is Heroi:
		return {heroi_guardado = _objeto(v)}
	assert(not v is Object, "não sei guardar %s" % v)
	return v


static func _de_volta(v: Variant) -> Variant:
	if v is Array:
		return v.map(_de_volta)
	if v is Dictionary:
		if v.has("heroi_guardado"):
			return _unidade(v.heroi_guardado)
		var d := {}
		for k in v:
			d[k] = _de_volta(v[k])
		return d
	return v
