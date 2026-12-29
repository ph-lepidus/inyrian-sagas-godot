class_name Unidade
## Estado de uma tropa na simulação, e a base de Construcao. Quem mexe nela é a Simulacao; a cena
## só lê.

var id: int
var tipo: String
var f: Ficha
var dono: int
var time: int ## O do dono, para não procurar por ele a cada alvo.
var x: float
var z: float
var ax: float ## Posição no passo anterior, para a cena desenhar o movimento sem trancos.
var az: float
var giro: float
var vida: float
var vida_max: float
var mana: float
var mana_max: float
var forca := 1.0 ## Multiplica o dano. Só muda em algumas tropas invocadas por heróis.

## Ordem atual, ou vazia. "t" é mover, avancar, patrulhar, atacar, manter ou seguir; para
## trabalhadores, também coletar, construir ou reparar; para heróis, usar ou recolher.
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
var alcance_extra := 0.0 ## Da melhoria própria do povo.
var ritmo_extra := 0.0
var some_em := 0.0 ## Segundos que restam a uma tropa invocada; 0 para as outras.
var efeitos: Array[Dictionary] = [] ## nome, tipo (lento, atordoado, veloz, armadura, dano...), tempo, valor.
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

# Só para criaturas neutras.
var acampamento := -1 ## Posição na lista da Simulacao; -1 para as outras tropas.
var provocada := 0 ## Quem já bateu nela, um bit por lado. Só briga com esses.
var voltando := false ## Foi longe demais e voltou ao acampamento, sem ligar para ninguém.

# Só para trabalhadores.
var carga := 0 ## Quanto traz nas costas.
var carga_ouro := false ## Verdadeiro se for ouro, falso se for madeira.
var escondida := false ## Dentro da mina.
var trabalhando := false ## Coletando: passa pelos outros sem empurrar.
var entregando := false
var pronta_em := 0.0 ## Instante em que termina de minerar ou de cortar; 0 é não começou.
var sede := 0 ## Fortaleza em que vai entregar.
var ultima_coleta := {} ## Volta a ela depois de construir ou reparar.
var ociosa_desde := 0.0
var tentativas := 0
var arvores_recusadas := {} ## Casas de árvores a que não conseguiu chegar.


func soma(tipo_efeito: String) -> float:
	var s := 0.0
	for e in efeitos:
		if e.tipo == tipo_efeito:
			s += e.valor
	return s


func tem_efeito(nome: String) -> bool:
	return efeitos.any(func(e: Dictionary) -> bool: return e.nome == nome)


func atordoada() -> bool:
	return soma("atordoado") > 0.0


## Quanto os itens somam a um número. Só heróis carregam itens: ver Heroi.
func dos_itens(_campo: String) -> float:
	return 0.0


func velocidade() -> float:
	return f.velocidade * maxf(0.2, 1.0 + soma("veloz") * 0.5 - soma("lento") + dos_itens("velocidade")) if efeitos or f.heroi else f.velocidade


func ritmo_ataque() -> float:
	var r := 1.0 + soma("veloz") - soma("lento") * 0.8 + ritmo_extra
	if f.furia:
		r += 0.7 * (1.0 - vida / vida_max)
	return maxf(0.25, r)


func alcance() -> float:
	return f.alcance + soma("alcance") + alcance_extra if f.a_distancia else f.alcance + 0.25


func parar_caminho() -> void:
	tem_caminho = false
