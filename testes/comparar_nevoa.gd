extends SceneTree
## Põe tropas e construções onde estavam no jogo web (nevoa_web.json), minuto a minuto, e confere casa
## por casa o que o primeiro lado vê, de dia e de noite. Também mede o custo da névoa.
## Uso: godot --headless --path . -s testes/comparar_nevoa.gd


func _init() -> void:
	for e: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://testes/nevoa_web.json")):
		_comparar(e)
	quit()


func _comparar(e: Dictionary) -> void:
	var mapa := GeradorMapa.gerar(int(e.semente))
	var ruins := 0
	var noites := 0
	var gasto := 0
	var maior := 0
	for f: Dictionary in e.fotos:
		var n := Nevoa.new(0)
		n.recomecar(true)
		var s := Partida.new(mapa, 1)
		s.jogadores[0].povo = e.povos[0]
		s.jogadores[1].povo = e.povos[1]
		var vistas := {}
		for t: Array in f.tropas:
			var u: Unidade = s.criar_construcao(t[0], int(t[1]), t[2], t[3], 1.0 if t[4] else 0.5) if t[0].begins_with("b_") else s.criar(t[0], int(t[1]), t[2], t[3])
			u.x = t[2]
			u.z = t[3]
			vistas[u] = t[5] == 1.0
		s.tempo = f.tempo
		var t0 := Time.get_ticks_usec()
		n.atualizar(s)
		gasto += Time.get_ticks_usec() - t0
		maior = maxi(maior, f.tropas.size())
		noites += int(Nevoa.e_noite(s.tempo))
		var casas := _diferentes(n._a_vista, f.vista)
		# Construção rival que está à vista tem de constar como já vista no jogo web.
		var outras := vistas.keys().filter(func(u: Unidade) -> bool: return u.dono == 1 and n.ve(u) and not vistas[u]).size()
		if casas or outras:
			ruins += 1
			print("  %d s: %d casas e %d construções diferentes" % [s.tempo, casas, outras])
		s.encerrar()
	print("névoa %d %s: %d de %d fotos diferentes (%d de noite); até %d tropas e construções, %.2f ms por vez" % [e.semente, e.povos, ruins, e.fotos.size(), noites, maior, gasto / 1000.0 / e.fotos.size()])


func _diferentes(l: PackedInt64Array, web: String) -> int:
	var n := 0
	for i in Nevoa.N * Nevoa.N:
		n += int((l[i >> 6] >> (i & 63) & 1) != (web.substr(i >> 2, 1).hex_to_int() >> (i & 3) & 1))
	return n
