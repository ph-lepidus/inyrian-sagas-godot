extends SceneTree
## Quanto uma dificuldade cobra de quem joga: a IA contra um jogador simulado, de renda cheia, decisões
## lentas e construções atrasadas, ou contra outra dificuldade. Cada facção do jogador enfrenta as
## outras três. Os perfis dos jogadores são os de testes/bal.js, do jogo web.
## Uso: godot --headless --path . -s testes/acessivel.gd -- jogador inimigo [semente inicial] [quantas] [facção] [ajuste]
##      jogador: casual, iniciante, facil, normal ou dificil; inimigo: uma das três dificuldades
##      facção: só essa, como "h"; sem isto ou com "-", as quatro
##      ajuste: troca valores do inimigo para experimentar, como "renda=1,teto=400:80"

const LIMITE := 35 * 60.0
static var PERFIS := {
	casual = IA.Nivel.new([1.0, 90, 1.7, 9, [600.0, 135.0], 720.0, 90.0, [1600.0, 2300.0, 3000.0, 3800.0], 0, 2, 1e9, 2, 0.7, false, 60.0]),
	iniciante = IA.Nivel.new([1.0, 160, 2.3, 7, [400.0, 85.0], 900.0, 120.0, [1300.0, 1800.0, 2400.0, 3000.0], 0, 1, 1e9, 1, 0.85, false, 120.0]),
	facil = IA.NIVEIS[0], normal = IA.NIVEIS[1], dificil = IA.NIVEIS[2],
}


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var inicio := int(a[2]) if a.size() > 2 else 1
	var conta := [0, 0, 0]
	var ajuste := a[5] if a.size() > 5 else ""
	for semente in range(inicio, inicio + (int(a[3]) if a.size() > 3 else 1)):
		for meu: String in [a[4]] if a.size() > 4 and a[4] != "-" else Preferencias.POVOS:
			for dele: String in Preferencias.POVOS:
				if dele != meu:
					conta[_jogar(semente * 101, meu, dele, a[0], a[1], ajuste)] += 1
	print("total: %d vitórias, %d derrotas, %d sem vencedor" % conta)
	quit()


## 0 se o jogador vence, 1 se perde, 2 se o tempo acaba.
func _jogar(semente: int, meu: String, dele: String, jogador: String, inimigo: String, ajuste: String) -> int:
	var s := Partida.new(GeradorMapa.gerar(semente), semente)
	s.povoar([meu, dele] as Array[String], semente)
	s.por_ia(0, 1)
	s.jogadores[0].ia.nivel = PERFIS[jogador]
	s.jogadores[0].renda = PERFIS[jogador].renda
	s.por_ia(1, IA.NIVEIS.find(PERFIS[inimigo]))
	var ia := s.jogadores[1].ia
	for t in ajuste.split(",", false):
		var q := t.split("=")
		var v := q[1].split(":")
		if q[0] == "renda":
			s.jogadores[1].renda = float(q[1])
		else:
			ia.nivel.set(q[0], Array(v).map(func(x: String) -> float: return float(x)) if v.size() > 1 else float(q[1]))
	s.em_disputa = true
	var ondas := []
	var poder := []
	while s.vencedor < 0 and s.tempo < LIMITE:
		s.passo()
		if ia.onda > ondas.size():
			ondas.append("%d:%02d" % [int(s.tempo / 60.0), int(s.tempo) % 60])
		if s.passo_n % 6000 == 0 and s.passo_n <= 24000:
			poder.append("%d/%d" % [_poder(s, 0), _poder(s, 1)])
	print("partida %d %s contra %s: %s em %d s; ondas do inimigo %s; poder %s" % [semente / 101, meu, dele, ["vence", "perde", "tempo"][s.vencedor], s.tempo, " ".join(ondas), " ".join(poder)])
	s.jogadores[0].renda = 1.0
	var r := s.vencedor if s.vencedor >= 0 else 2
	s.encerrar()
	return r


func _poder(s: Partida, dono: int) -> float:
	return s.jogadores[dono].ia.poder(s.jogadores[dono].ia._olhar().tropas)
