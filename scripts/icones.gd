class_name Icones
extends Node
## Retratos das tropas e construções, fotografados uma vez dos próprios modelos.

const LADO := 128
const MONTADAS := ["h_vityaz", "a_elk", "a_serpe", "n_knight", "o_boar", "v_strad", "v_carab", "s_bear", "d_hound", "H_ludmila", "c_wolf", "c_spider", "c_wyrm"]
const ENQUADRES := {a_serpe = [Vector3(0, 1.05, 0.85), 1.35], c_wyrm = [Vector3(0, 2.3, 0.75), 2.3], d_lord = [Vector3(0, 3.35, 0), 2.5]} ## Meio e altura da foto de quem tem asas ou chifres demais para o quadro comum.

@export var tropas: Tropas
var _prontos := {}


func de(tipo: String, dono: int) -> Texture2D:
	var cor := tropas.cor(dono) if dono >= 0 else MapaVisual.COR_NEUTRA
	var ch := "%s%s" % [tipo, cor]
	if not _prontos.has(ch):
		_prontos[ch] = fotografar(tipo, cor, self)
	return _prontos[ch]


## A foto sai de uma cena à parte, que fica dentro de "onde".
static func fotografar(tipo: String, cor: Vector3, onde: Node) -> Texture2D:
	var v := SubViewport.new()
	v.size = Vector2i(LADO, LADO)
	v.own_world_3d = true
	v.transparent_bg = true
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	onde.add_child(v)
	var peca := Modelos.criar(tipo, Vector3.ZERO, 0.45, cor)
	peca.material_override = Modelos.sem_nevoa(tipo)
	v.add_child(peca)
	var sol := DirectionalLight3D.new()
	v.add_child(sol)
	sol.look_at_from_position(Vector3(0.5, 0.75, 0.6), Vector3.ZERO)
	var c := Camera3D.new()
	c.fov = 24.0
	v.add_child(c)
	# Gente aparece do peito para cima; montaria e máquina, inteiras.
	var caixa := peca.mesh.get_aabb()
	var predio := tipo.begins_with("b_")
	var inteira := predio or tipo in MONTADAS or Ficha.de(tipo).maquina
	var cabeca := 0.0 if inteira else Ficha.de(tipo).cabeca
	var escala := maxf(1.0, cabeca / 1.8) # gigantes
	var alto := caixa.size.y * 1.1 if inteira else 1.15 * escala
	if inteira:
		alto = maxf(alto, maxf(caixa.size.z, caixa.size.x) * (1.15 if predio else 0.8))
	var topo := minf(caixa.end.y, cabeca + 0.25 * escala * escala) # cajados passam da cabeça
	var olho := Vector3(0, caixa.get_center().y if inteira else topo - alto * 0.47, 0)
	if ENQUADRES.has(tipo):
		olho = ENQUADRES[tipo][0].rotated(Vector3.UP, 0.45)
		alto = ENQUADRES[tipo][1]
	c.look_at_from_position(olho + Vector3(0, alto * 0.25, alto / (2.0 * tan(deg_to_rad(12.0)))), olho)
	return v.get_texture()
