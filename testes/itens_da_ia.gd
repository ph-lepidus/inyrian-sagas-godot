extends SceneTree
## O que a IA faz com os itens que as criaturas neutras deixam: quantos caem, quantos os heróis pegam e
## em quanto tempo, quantos usam, e com o que caem mortos sem ter usado.
## Uso: godot --headless --path . -s testes/itens_da_ia.gd -- dificuldade [semente inicial] [quantas] [povos]

const LIMITE := 30 * 60.0


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var inicio := int(a[1]) if a.size() > 1 else 1
	for semente in range(inicio, inicio + (int(a[2]) if a.size() > 2 else 1)):
		for povos: String in [a[3]] if a.size() > 3 else ["ha", "ov"]:
			_jogar(semente * 101, povos, int(a[0]))
	quit()


func _jogar(semente: int, povos: String, dificuldade: int) -> void:
	var s := Partida.new(GeradorMapa.gerar(semente), semente)
	var l: Array[String] = []
	l.assign(povos.split(""))
	s.povoar(l, semente)
	for i in s.lados:
		s.por_ia(i, dificuldade)
	s.em_disputa = true
	var caiu := {} # id -> quando
	var espera := []
	var usados := {}
	var pegos := {}
	var perdidos := [0] # poções e pergaminhos na bolsa de quem morreu
	var quedas := [0]
	s.caiu_item.connect(func(i: Simulacao.ItemNoChao) -> void:
		caiu[i.id] = s.tempo
		quedas[0] += 1)
	s.recolheu.connect(func(h: Heroi, i: Simulacao.ItemNoChao) -> void:
		espera.append(s.tempo - caiu[i.id])
		pegos[h.dono] = pegos.get(h.dono, 0) + 1)
	s.usou_item.connect(func(_h: Heroi, tipo: String) -> void: usados[tipo] = usados.get(tipo, 0) + 1)
	s.morreu.connect(func(u: Unidade) -> void:
		if u.f.heroi:
			perdidos[0] += (u as Heroi).itens.filter(func(i: Variant) -> bool: return Item.de(i.tipo).cura > 0.0).size())
	while s.vencedor < 0 and s.tempo < LIMITE:
		s.passo()
	espera.sort()
	print("itens %d %s %d: caíram %d, pegos %d %s, no chão %d; espera do meio %.0f s, maior %.0f s; usados %s; mortes com cura na bolsa %d; %d s, limpos %d" % [semente / 101, povos, dificuldade, quedas[0], espera.size(), pegos,
		s.itens.size(), espera[espera.size() / 2] if espera else 0.0, espera[-1] if espera else 0.0, usados, perdidos[0], s.tempo, s.acampamentos.filter(func(a: Simulacao.Acampamento) -> bool: return a.restam <= 0).size()])
	s.encerrar()
