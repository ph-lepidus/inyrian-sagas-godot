class_name Jogador
## O que um lado tem.

const LIMITE_MAXIMO := 100

var ouro := 500.0
var madeira := 180.0
var suprimento := 0 ## Ocupado pelas tropas, contando as que estão em treino.
var limite := 0
var nivel := 1 ## Nível da fortaleza, de 1 a 3.
var melhorias := [0, 0, 0] ## Armas, armaduras (até 3) e celeiros (1).
