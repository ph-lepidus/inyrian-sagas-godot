class_name Heroi
extends Unidade
## Tropa que ganha experiência, aprende habilidades e pode voltar pelo altar depois de cair.

const NIVEL_MAXIMO := 10
const NIVEL_DA_SUPREMA := 6
const VIDA_POR_NIVEL := 85.0
const MANA_POR_NIVEL := 28.0
const DANO_POR_NIVEL := 4.0

var nivel := 1
var experiencia := 0.0
var pontos := 1 ## Para aprender habilidades.
var aprendidas := {} ## Habilidade -> nível, na ordem em que foram aprendidas.
var volta_em := {} ## Habilidade -> instante em que a recarga termina.
var vida_da_furia := 0.0 ## Vida a mais enquanto dura a Fúria do Khan.


func nivel_de(habilidade: String) -> int:
	return aprendidas.get(habilidade, 0)


## Nível de herói que o próximo nível da habilidade pede.
func nivel_pedido(habilidade: String) -> int:
	return NIVEL_DA_SUPREMA if Habilidade.de(habilidade).suprema else nivel_de(habilidade) * 2 + 1


func pode_aprender(habilidade: String) -> bool:
	return pontos > 0 and nivel_de(habilidade) < Habilidade.de(habilidade).niveis() and nivel >= nivel_pedido(habilidade)


func aprender(habilidade: String) -> bool:
	if not pode_aprender(habilidade):
		return false
	aprendidas[habilidade] = nivel_de(habilidade) + 1
	pontos -= 1
	return true


## Segundos que faltam para usar de novo.
func recarga_de(habilidade: String, agora: float) -> float:
	return maxf(0.0, volta_em.get(habilidade, 0.0) - agora)


## Passa a um herói recém-saído do altar o que o caído já tinha.
func herdar(de: Heroi) -> void:
	nivel = de.nivel
	experiencia = de.experiencia
	pontos = de.pontos
	aprendidas = de.aprendidas
	vida_max += (nivel - 1) * VIDA_POR_NIVEL
	vida = vida_max
	mana_max += (nivel - 1) * MANA_POR_NIVEL
	mana = mana_max * 0.6
