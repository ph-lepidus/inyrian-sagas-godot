extends SceneTree
## Guarda partidas da IA em vários momentos, lê de volta e joga as duas lado a lado: a que foi lida tem
## de seguir igual, campo por campo, à que não parou.
## Uso: godot --headless --path . -s testes/comparar_gravacao.gd [-- semente povos]

const SEGUNDOS := 40 ## Quanto as duas andam depois de cada leitura.
const MOMENTOS := [5, 95, 260, 420, 600, 780]


func _init() -> void:
	Gravacao.arquivo = "user://testes.sav"
	var a := OS.get_cmdline_user_args()
	_comparar(int(a[0]) if a else 42, a[1] if a.size() > 1 else "hv")
	Gravacao.apagar()
	quit()


func _comparar(semente: int, povos: String) -> void:
	var l: Array[String] = []
	l.assign(povos.split(""))
	var s := Cenario.preparar(GeradorMapa.gerar(semente), l, true)
	for i in s.lados:
		s.por_ia(i, 2 - i)
	s.em_disputa = true
	var falhas := 0
	for t: int in MOMENTOS:
		while s.tempo < t:
			s.passo()
		var t0 := Time.get_ticks_usec()
		var d := Gravacao.guardar(s, semente)
		var bytes := var_to_bytes(d)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		Gravacao.escrever({}, d)
		var lido := Gravacao.ler()
		var tamanho := FileAccess.get_file_as_bytes(Gravacao.arquivo).size() / 1024
		var r := Gravacao.refazer(lido)
		var igual := var_to_bytes(Gravacao.guardar(r, semente)) == bytes
		var ate := "o fim"
		for i in SEGUNDOS * 20:
			s.passo()
			r.passo()
			if i % 100 == 99 and ate == "o fim":
				var x := Gravacao.guardar(s, semente)
				var y := Gravacao.guardar(r, semente)
				if var_to_bytes(x) != var_to_bytes(y):
					ate = "%d s" % ((i + 1) / 20)
					_diferenca("", x, y)
		falhas += 0 if igual and ate == "o fim" else 1
		print("%d %s, %d s: %s; juntas até %s. %d unidades, %d heróis caídos, %d projéteis, %d zonas; %.1f ms, %d KB" % [semente, povos, t, "lida igual" if igual else "LIDA DIFERENTE", ate,
			d.unidades.size(), s.jogadores.reduce(func(n: int, j: Jogador) -> int: return n + j.caidos.size(), 0), d.projeteis.size(), d.zonas.size(), ms, tamanho])
		r.encerrar()
	s.encerrar()
	print("%d falha(s)" % falhas)


## Mostra o primeiro campo diferente.
func _diferenca(onde: String, x: Variant, y: Variant) -> bool:
	if x is Dictionary or x is Array:
		if x.size() != y.size():
			print("  %s: tamanhos %d e %d" % [onde, x.size(), y.size()])
			return true
		for k in x if x is Dictionary else range(x.size()):
			if _diferenca("%s/%s" % [onde, k], x[k], y[k] if y is Array or y.has(k) else null):
				return true
		return false
	if x != y:
		print("  %s: %s e %s" % [onde, str(x).left(60), str(y).left(60)])
		return true
	return false
