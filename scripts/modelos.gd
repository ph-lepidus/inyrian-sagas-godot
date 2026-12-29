class_name Modelos
## Carrega as malhas de modelos/*.glb com o shader do jogo. Há dois tipos: os de cor por vértice, que
## vieram do jogo web e usam todos o mesmo material, e os pintados, cada um com a textura e as poses dele.

const PASTA := "res://modelos/"
const SHADERS := {
	"": [preload("res://shaders/modelo.gdshader"), preload("res://shaders/modelo_pintado.gdshader")],
	"em_obra": [preload("res://shaders/modelo_em_obra.gdshader"), preload("res://shaders/modelo_pintado_em_obra.gdshader")],
	"sem_nevoa": [preload("res://shaders/modelo.gdshader"), preload("res://shaders/modelo_pintado.gdshader")],
}
static var _materiais := {} ## "nome/uso" -> ShaderMaterial; os de cor por vértice têm nome vazio
static var _malhas := {}
static var _nevoa: Texture2D


static func malha(nome: String) -> Mesh:
	if not _malhas.has(nome):
		var cena: Node = load(PASTA + nome + ".glb").instantiate()
		var mi: MeshInstance3D = cena.find_children("*", "MeshInstance3D", true, false)[0]
		var m: Mesh = mi.mesh
		m.surface_set_material(0, _material(nome, ""))
		# Folga para as partes animadas não sumirem na beira da tela.
		m.custom_aabb = m.get_aabb().grow(0.6)
		_malhas[nome] = m
		cena.free()
	return _malhas[nome]


## Cria uma peça parada no mundo: construção ou mina.
static func criar(nome: String, pos: Vector3, giro: float, cor: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nome
	mi.mesh = malha(nome)
	mi.position = pos
	mi.rotation.y = giro
	mi.set_instance_shader_parameter("cor_time", cor)
	return mi


## Material de construção sendo erguida, que corta o modelo em altura_da_obra.
static func em_obra(nome: String) -> ShaderMaterial:
	return _material(nome, "em_obra")


## Material que a névoa de guerra não escurece.
static func sem_nevoa(nome: String) -> ShaderMaterial:
	return _material(nome, "sem_nevoa")


## O mapa do que o jogador vê, para todos os modelos, os de agora e os que ainda vão carregar.
static func usar_nevoa(imagem: Texture2D) -> void:
	_nevoa = imagem
	for m: ShaderMaterial in _materiais.values():
		m.set_shader_parameter("nevoa_mapa", imagem)


static func _material(nome: String, uso: String) -> ShaderMaterial:
	var pintado := ResourceLoader.exists(PASTA + nome + "_cor.png")
	var ch := (nome if pintado else "") + "/" + uso
	if _materiais.has(ch):
		return _materiais[ch]
	var m := ShaderMaterial.new()
	m.shader = SHADERS[uso][1 if pintado else 0]
	m.set_shader_parameter("nevoa_mapa", _nevoa)
	m.set_shader_parameter("sem_nevoa", uso == "sem_nevoa")
	if pintado:
		m.set_shader_parameter("cor_pintada", load(PASTA + nome + "_cor.png"))
		m.set_shader_parameter("mascara", load(PASTA + nome + "_mascara.png"))
		_por_ossos(m, PASTA + nome + ".ossos")
	_materiais[ch] = m
	return m


## As poses prontas de um modelo. O formato está em ferramentas/converter_modelos.mjs.
static func _por_ossos(m: ShaderMaterial, arquivo: String) -> void:
	if not FileAccess.file_exists(arquivo):
		return
	var b := FileAccess.get_file_as_bytes(arquivo)
	var imagem := Image.create_from_data(b.decode_u32(0), b.decode_u32(4), false, Image.FORMAT_RGBAH, b.slice(24))
	var clipes: Array[Vector2] = []
	for i in 3:
		clipes.append(Vector2(b.decode_u16(8 + i * 4), b.decode_u16(10 + i * 4)))
	m.set_shader_parameter("ossos", ImageTexture.create_from_image(imagem))
	m.set_shader_parameter("parado_e_andando", Vector4(clipes[0].x, clipes[0].y, clipes[1].x, clipes[1].y))
	m.set_shader_parameter("atacando", clipes[2])
	m.set_shader_parameter("articulado", true)
