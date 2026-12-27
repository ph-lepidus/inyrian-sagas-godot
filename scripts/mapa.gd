class_name MapaVisual
extends Node3D
## Transforma os dados do GeradorMapa em cena: chão, água, árvores, enfeites e minas.

const NIVEL_AGUA := -0.12
const BLOCO := 32 ## Árvores e enfeites são agrupados em blocos deste lado, para só desenhar os visíveis.
const COR_NEUTRA := Vector3(0.55, 0.5, 0.38)
const TERRENO := preload("res://materiais/terreno.tres")
const AGUA := preload("res://materiais/agua.tres")

var dados: GeradorMapa.Mapa
var paisagem := 0


func montar(novos: GeradorMapa.Mapa, qual: int) -> void:
	dados = novos
	paisagem = qual
	for f in get_children():
		remove_child(f)
		f.queue_free()
	_chao()
	_agua()
	_arvores()
	_enfeites()
	_minas()


func altura(x: float, z: float) -> float:
	return dados.altura(x, z) if dados else 0.0


func _chao() -> void:
	const N := GeradorMapa.N
	const V := GeradorMapa.V
	var h := dados.alturas
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	var uv := PackedVector2Array()
	for z in V:
		for x in V:
			var i := z * V + x
			pos.append(Vector3(x, h[i], z))
			nor.append(Vector3(h[z * V + maxi(x - 1, 0)] - h[z * V + mini(x + 1, N)], 2.0, h[maxi(z - 1, 0) * V + x] - h[mini(z + 1, N) * V + x]).normalized())
			uv.append(Vector2(dados.estrada[i], dados.floresta[i]))
	var ind := PackedInt32Array()
	for z in N:
		for x in N:
			var a := z * V + x
			var b := a + 1
			var c := a + V
			var d := c + 1
			# O Godot desenha a face cujos vértices estão em sentido horário.
			ind.append_array([a, b, c, b, d, c] if (x + z) & 1 else [a, d, c, a, b, d])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nor
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ind
	var malha := ArrayMesh.new()
	malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var cores := PackedVector3Array()
	for c in Paisagens.LISTA[paisagem].cores:
		cores.append(Paisagens.rgb(c))
	TERRENO.set_shader_parameter("cores", cores)
	var mi := MeshInstance3D.new()
	mi.name = "Chao"
	mi.mesh = malha
	mi.material_override = TERRENO
	add_child(mi)


func _agua() -> void:
	const N := GeradorMapa.N
	const V := GeradorMapa.V
	var h := dados.alturas
	var meio := PackedFloat32Array()
	for z in N:
		for x in N:
			var i := z * V + x
			meio.append((h[i] + h[i + 1] + h[i + V] + h[i + V + 1]) / 4.0)
	var img := Image.create_from_data(N, N, false, Image.FORMAT_RF, meio.to_byte_array())
	var p := Paisagens.LISTA[paisagem]
	AGUA.set_shader_parameter("alturas", ImageTexture.create_from_image(img))
	AGUA.set_shader_parameter("lado", float(N))
	AGUA.set_shader_parameter("rasa", Paisagens.rgb(p.agua_rasa))
	AGUA.set_shader_parameter("funda", Paisagens.rgb(p.agua_funda))
	AGUA.set_shader_parameter("lava", p.lava)
	var plano := PlaneMesh.new()
	plano.size = Vector2(N, N)
	var mi := MeshInstance3D.new()
	mi.name = "Agua"
	mi.mesh = plano
	mi.material_override = AGUA
	mi.position = Vector3(N / 2.0, NIVEL_AGUA, N / 2.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _arvores() -> void:
	const N := GeradorMapa.N
	var grupos := {}
	for z in N:
		for x in N:
			if dados.arvores[z * N + x] == 0:
				continue
			# Variação fixa por casa, igual à do jogo web.
			var h := sin(x * 127.1 + z * 311.7) * 43758.5453
			var r := h - floorf(h)
			var r2 := fmod(r * 97.0, 1.0)
			_juntar(grupos, "tree%d%s" % [paisagem, "" if r < 0.62 else "b"], x + 0.5 + (r - 0.5) * 0.3, z + 0.5 + (r2 - 0.5) * 0.3, 0.82 + r2 * 0.5, r * 6.28)
	_plantar_grupos("Arvores", grupos, true)


func _enfeites() -> void:
	var grupos := {}
	for e in dados.enfeites:
		_juntar(grupos, ["pr%d" % paisagem, "pr%db" % paisagem, "rock"][e.tipo], e.x, e.z, e.escala, e.angulo)
	_plantar_grupos("Enfeites", grupos, false)


func _juntar(grupos: Dictionary, nome: String, x: float, z: float, escala: float, angulo: float) -> void:
	var ch := [nome, int(x) / BLOCO, int(z) / BLOCO]
	if not grupos.has(ch):
		grupos[ch] = []
	grupos[ch].append(Transform3D(Basis(Vector3.UP, angulo).scaled(Vector3.ONE * escala), Vector3(x, altura(x, z), z)))


func _plantar_grupos(titulo: String, grupos: Dictionary, sombra: bool) -> void:
	var pai := Node3D.new()
	pai.name = titulo
	add_child(pai)
	for ch in grupos:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Modelos.malha(ch[0])
		mm.instance_count = grupos[ch].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, grupos[ch][i])
		var no := MultiMeshInstance3D.new()
		no.multimesh = mm
		if not sombra:
			no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pai.add_child(no)


## Centro de cada mina, já alinhado às casas do mapa. Cada uma ocupa 4 x 4.
func lugares_das_minas() -> Array:
	const C := GeradorMapa.CENTRO
	return (dados.minas + dados.expansoes + dados.meios + [[C, C]]).map(func(p: Array) -> Array: return [roundf(p[0]), roundf(p[1])])


func _minas() -> void:
	const C := GeradorMapa.CENTRO
	for p in lugares_das_minas():
		var x: float = p[0]
		var z: float = p[1]
		var giro := 0.0 if Vector2(x - C, z - C).length() < 2.0 else atan2(C - x, C - z)
		add_child(Modelos.criar("b_mine", Vector3(x, assento(x, z, 2.0), z), giro, COR_NEUTRA), true)


## Altura em que uma construção de raio r assenta sem afundar em nenhum canto.
func assento(x: float, z: float, r: float) -> float:
	var s := -9.0
	for a in [-0.6, 0.0, 0.6]:
		for b in [-0.6, 0.0, 0.6]:
			s = maxf(s, altura(x + a * r, z + b * r))
	return s - 0.05
