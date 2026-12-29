class_name Jogador
## O que um lado tem.

const LIMITE_MAXIMO := 100

var povo := "h"
var time := 0 ## Quem é do mesmo time não se fere, divide a visão e vence junto.
var cor := Vector3.ZERO ## Só para a tela.
var ouro := 500.0
var madeira := 180.0
var suprimento := 0 ## Ocupado pelas tropas, contando as que estão em treino.
var limite := 0
var nivel := 1 ## Nível da fortaleza, de 1 a 3.
var melhorias := [0, 0, 0] ## Armas, armaduras (até 3) e a que é própria do povo (1).
var casa := Vector2.ZERO ## Onde ficava a primeira fortaleza.
var renda := 1.0 ## Quanto rende cada carga entregue.
var vivo := true ## Cai quando perde a última construção.
var caidos: Array[Heroi] = [] ## Heróis que esperam a volta pelo altar.
var ia: IA ## Nula para quem joga com as mãos.

# Para o resumo do fim da partida.
var treinadas := 0
var abates := 0
var perdas := 0
var destruidas := 0
var ouro_colhido := 0.0
var madeira_colhida := 0.0
