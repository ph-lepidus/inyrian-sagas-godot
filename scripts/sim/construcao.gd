class_name Construcao
extends Unidade
## Uma construção. Vale como alvo e, se for torre ou fortaleza, também atira.

var obra := 1.0 ## Quanto já foi erguido, de 0 a 1.
var operarios := 0 ## Trabalhadores que ajudaram neste passo.
## Produção em andamento: k (tropa, melhoria ou nivel), o_que, tempo, total, ouro, madeira.
var producao: Array[Dictionary] = []
var reuniao := {} ## Para onde vão as tropas novas: x, z e talvez id (mina ou tropa) ou casa (árvore).


func pronta() -> bool:
	return obra >= 1.0
