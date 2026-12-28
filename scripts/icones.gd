class_name Icones
extends Node
## Retratos das tropas e construções, fotografados uma vez dos próprios modelos.

const LADO := 128
var _prontos := {}


func de(tipo: String, dono: int) -> Texture2D:
	var ch := "%s%d" % [tipo, dono]
	if not _prontos.has(ch):
		_prontos[ch] = _fotografar(tipo, dono)
	return _prontos[ch]


func _fotografar(tipo: String, dono: int) -> Texture2D:
	var v := SubViewport.new()
	v.size = Vector2i(LADO, LADO)
	v.own_world_3d = true
	v.transparent_bg = true
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(v)
	var peca := Modelos.criar(tipo, Vector3.ZERO, 0.45, Tropas.CORES[dono] if dono >= 0 else MapaVisual.COR_NEUTRA)
	v.add_child(peca)
	var sol := DirectionalLight3D.new()
	v.add_child(sol)
	sol.look_at_from_position(Vector3(0.5, 0.75, 0.6), Vector3.ZERO)
	var c := Camera3D.new()
	c.fov = 24.0
	v.add_child(c)
	# Gente aparece do peito para cima; montaria e máquina, inteiras.
	var caixa := peca.mesh.get_aabb()
	var inteira := tipo in ["h_vityaz", "h_porok"] or tipo.begins_with("b_")
	var alto := caixa.size.y * 1.1 if inteira else 1.15
	if inteira:
		alto = maxf(alto, maxf(caixa.size.z, caixa.size.x) * (1.15 if tipo.begins_with("b_") else 0.8))
	var topo := caixa.end.y if inteira else minf(caixa.end.y, 1.95) # cajados passam da cabeça
	var olho := Vector3(0, topo - alto * 0.47, 0)
	c.look_at_from_position(olho + Vector3(0, alto * 0.25, alto / (2.0 * tan(deg_to_rad(12.0)))), olho)
	return v.get_texture()
