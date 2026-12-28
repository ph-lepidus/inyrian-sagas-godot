extends SceneTree
## Repete em GDScript as lutas que o jogo web simulou (testes/lutas_web.json).
## 1. Lutas com o mesmo sorteio: posição e vida de cada tropa, segundo a segundo.
## 2. Placares de muitos sorteios: vitórias e saldo médio de sobreviventes.
## Uso: godot --headless --path . -s testes/comparar_lutas.gd [-- lutas ou placares]

var mapa: GeradorMapa.Mapa


func _init() -> void:
	mapa = GeradorMapa.gerar(42)
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://testes/lutas_web.json"))
	var erros := 0
	var o_que := OS.get_cmdline_user_args()
	for l in j.lutas if "placares" not in o_que else []:
		var s := _montar(int(l.semente), l.a, l.b, int(l.melhoria), int(l.acampamento), l.itens)
		var quando := 0
		var maior := 0.0
		for seg in l.fotos.size():
			_segundo(s)
			var foto: Array = l.fotos[seg]
			var igual: bool = foto.size() == s.unidades.size()
			for e in foto:
				var u := s.pegar(int(e[0]))
				if u:
					maior = maxf(maior, maxf(absf(u.x - e[1]), maxf(absf(u.z - e[2]), absf(u.vida - e[3]))))
			if not igual or maior > 1e-4:
				quando = seg + 1
				break
		if l.acampamento >= 0 and s.itens.map(func(i: Simulacao.ItemNoChao) -> String: return i.tipo) != l.caiu:
			quando = l.fotos.size()
			print("  caiu outro item")
		print("luta %d: %s" % [l.semente, "igual por %d s (maior diferença %.7f)" % [l.fotos.size(), maior] if not quando else "DIVERGE no segundo %d (%.4f)" % [quando, maior]])
		erros += 1 if quando else 0
	for p in j.placares if "lutas" not in o_que else []:
		var v := 0
		var saldo := 0.0
		for k in int(p.partidas):
			var s := _montar(100 + k, p.a, p.b, int(p.melhoria))
			for i in 60:
				_segundo(s)
			var na := s.unidades.values().filter(func(u: Unidade) -> bool: return u.dono == 0).size()
			var nb := s.unidades.size() - na
			v += 1 if na > nb else 0
			saldo += float(na - nb) / p.partidas
		var ok := absf(saldo - p.saldo_medio) < 0.75
		print("placar: %d/%d, saldo %.2f; no jogo web %d/%d, saldo %.2f %s" % [v, p.partidas, saldo, p.vitorias_a, p.partidas, p.saldo_medio, "" if ok else "DIFERENTE"])
		erros += 0 if ok else 1
	quit(erros)


## Heróis entram no nível 6, com a suprema.
func _preparar(s: Simulacao, h: Heroi) -> void:
	s.ganhar_experiencia(h, Habilidade.experiencia(5))
	for i: int in [0, 1, 2, 0, 1, 3]:
		h.aprender(h.f.habilidades[i])
	h.mana = h.mana_max


## Vinte passos e a vez dos heróis: a primeira habilidade que puderem, no inimigo mais antigo.
func _segundo(s: Simulacao) -> void:
	for i in 20:
		s.passo()
	for u: Unidade in s.unidades.values():
		if not u.f.heroi or u.ordem.get("t") == "usar":
			continue
		var h := u as Heroi
		var alvos := s.unidades.values().filter(func(e: Unidade) -> bool: return e.dono != h.dono)
		var podem := h.f.habilidades.filter(func(k: String) -> bool: return Habilidade.de(k).modo != "aura" and h.mana >= Habilidade.de(k).mana and not h.recarga_de(k, s.tempo))
		if alvos.is_empty() or podem.is_empty():
			continue
		var t: Unidade = alvos[0]
		var modo := Habilidade.de(podem[0]).modo
		var o := {t = "usar", habilidade = podem[0], x = u.x if modo == "propria" else t.x, z = u.z if modo == "propria" else t.z}
		if modo == "alvo":
			o.id = t.id
		s.ordenar(u, o)
		u.fila = [{t = "avancar", x = t.x, z = t.z}]


func _montar(semente: int, a: Array, b: Array, melhoria: int, acampamento := -1, itens := []) -> Simulacao:
	var s := Simulacao.new(mapa, semente)
	for lado in 2:
		s.jogadores[lado].povo = Ficha.de([a, b][lado][0]).povo if [a, b][lado] else "h"
		s.jogadores[lado].melhorias[2] = melhoria
	var bx: float = mapa.bases[0][0]
	var bz: float = mapa.bases[0][1]
	var times: Array[Array] = []
	for lado in 2:
		var l: Array[Unidade] = []
		var tipos: Array = [a, b][lado]
		for i in tipos.size():
			l.append(s.criar(tipos[i], lado, bx + (i - (tipos.size() - 1) / 2.0) * 1.3, bz + [-5.0, 5.0][lado]))
		times.append(l)
	for u: Unidade in s.unidades.values():
		if u.f.heroi:
			_preparar(s, u as Heroi)
			for k: String in itens:
				(u as Heroi).guardar(k, Item.de(k).cargas)
	if acampamento >= 0:
		s.por_acampamento(bx, bz + 5.0, acampamento)
	s.ordenar_grupo(times[0], "avancar", bx, bz + 5.0)
	s.ordenar_grupo(times[1], "avancar", bx, bz - 5.0)
	return s
