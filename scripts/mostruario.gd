class_name Mostruario
extends Node3D
## Vila de Varograd montada na primeira base, só para conferir os modelos na etapa 1.
## Sai na etapa 2, quando as tropas passarem a existir de verdade.

const COR_VAROGRAD := Vector3(0.17, 0.4, 0.9)
const CONSTRUCOES := {b_h_forge = 3, b_h_tower = 2, b_h_barr = 4, b_h_ally1 = 4, b_h_house = 3, b_h_altar = 3, b_h_ally2 = 4, b_h_magic = 4}
const TROPAS := ["h_worker", "h_druz", "h_archer", "h_vityaz", "h_porok", "h_volkhv", "h_vedun", "w_axe", "w_gun", "l_scout", "l_witch"]

var nomes_visiveis := false:
	set(v):
		nomes_visiveis = v
		for r: Label3D in _nomes:
			r.visible = v
var _nomes: Array[Label3D] = []


func montar(mapa: MapaVisual) -> void:
	_nomes.clear()
	for f in get_children():
		remove_child(f)
		f.queue_free()
	var b: Array = mapa.dados.bases[0]
	var cx := floorf(b[0]) + 0.5
	var cz := floorf(b[1]) + 0.5
	_por(mapa, "b_h_hall", cx, cz, 0.0, 2.5)
	# Construções em roda. A mina fica na direção a0 e há um bosque a 1,35 rad de cada lado dela:
	# duas construções pequenas cabem entre a mina e os bosques, as outras ocupam o lado livre.
	var mina: Array = mapa.dados.minas[0]
	var a0 := atan2(mina[1] - cz, mina[0] - cx)
	var i := 0
	for nome in CONSTRUCOES:
		var a: float = a0 + ([-0.68, 0.68][i] if i < 2 else 1.78 + (TAU - 3.56) * (i - 2) / 5.0)
		_por(mapa, nome, cx + cos(a) * 9.6, cz + sin(a) * 9.6, 0.0, CONSTRUCOES[nome] / 2.0)
		i += 1
	# Tropas em arco diante da fortaleza, do lado da câmera.
	for k in TROPAS.size():
		var a := lerpf(-1.75, 1.75, k / float(TROPAS.size() - 1))
		_por(mapa, TROPAS[k], cx + sin(a) * 5.3, cz + cos(a) * 5.3, a, 0.0)


func _por(mapa: MapaVisual, nome: String, x: float, z: float, giro: float, raio: float) -> void:
	var y := mapa.assento(x, z, raio) if raio > 0.0 else mapa.altura(x, z)
	var peca := Modelos.criar(nome, Vector3(x, y, z), giro, COR_VAROGRAD, raio > 0.0)
	add_child(peca)
	var r := Label3D.new()
	r.text = nome # a chave de tradução; o Label3D traduz sozinho
	r.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	r.no_depth_test = true
	r.fixed_size = true
	r.pixel_size = 0.0011
	r.font_size = 26
	r.outline_size = 10
	r.position.y = peca.mesh.get_aabb().end.y + 0.25
	r.visible = nomes_visiveis
	peca.add_child(r)
	_nomes.append(r)
