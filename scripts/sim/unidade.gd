class_name Unidade
## Estado de uma tropa na simulação. Quem mexe nela é a Simulacao; a cena só lê.

var id: int
var tipo: String
var f: Ficha
var dono: int
var x: float
var z: float
var ax: float ## Posição no passo anterior, para a cena desenhar o movimento sem trancos.
var az: float
var giro: float
var vida: float
var mana: float

## Ordem atual, ou vazia. "t" é mover, avancar, patrulhar, atacar, manter ou seguir.
var ordem := {}
var fila: Array[Dictionary] = []
var alvo := 0 ## Quem ela decidiu combater por conta própria.
var posto_x: float ## Lugar que ela guarda quando está sem ordens.
var posto_z: float

var golpe := 0.0 ## Andamento do golpe, de 0 a 1; 0 é parada.
var duracao_golpe := 1.0
var alvo_golpe := 0
var recarga := 0.0
var recarga_magia := 0.0 ## Instante em que a habilidade volta.
var magia_ligada := true
var efeitos: Array[Dictionary] = [] ## nome, tipo (lento ou atordoado), tempo, valor.
var ultimo_combate := -99.0
var clarao := 0.0 ## Brilho de quem acabou de apanhar.

var caminho := PackedFloat64Array() ## Pares x, z.
var tem_caminho := false
var ponto := 0
var destino_x := 0.0
var destino_z := 0.0
var recalcular := 0.0
var sem_mirar := 0.0
var dist_ponto := -1.0
var ultimo_ponto := -1
var preso := 0.0
var vezes_preso := 0.0
var andou := false


func soma(tipo_efeito: String) -> float:
	var s := 0.0
	for e in efeitos:
		if e.tipo == tipo_efeito:
			s += e.valor
	return s


func atordoada() -> bool:
	return soma("atordoado") > 0.0


func velocidade() -> float:
	return f.velocidade * maxf(0.2, 1.0 - soma("lento")) if efeitos else f.velocidade


func ritmo_ataque() -> float:
	return maxf(0.25, 1.0 - soma("lento") * 0.8) if efeitos else 1.0


func alcance() -> float:
	return f.alcance if f.a_distancia else f.alcance + 0.25


func parar_caminho() -> void:
	tem_caminho = false
