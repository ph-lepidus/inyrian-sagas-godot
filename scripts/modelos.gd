class_name Modelos
## Carrega as malhas de modelos/*.glb com o shader do jogo.

const MATERIAL := preload("res://materiais/modelo.tres")
static var _em_obra: ShaderMaterial
static var _sem_nevoa: ShaderMaterial
static var _malhas := {}


static func malha(nome: String) -> Mesh:
	if not _malhas.has(nome):
		var cena: Node = load("res://modelos/%s.glb" % nome).instantiate()
		var mi: MeshInstance3D = cena.find_children("*", "MeshInstance3D", true, false)[0]
		var m: Mesh = mi.mesh
		m.surface_set_material(0, MATERIAL)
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
static func em_obra() -> ShaderMaterial:
	if not _em_obra:
		_em_obra = ShaderMaterial.new()
		_em_obra.shader = preload("res://shaders/modelo_em_obra.gdshader")
	return _em_obra


## Material que a névoa de guerra não escurece.
static func sem_nevoa() -> ShaderMaterial:
	if not _sem_nevoa:
		_sem_nevoa = MATERIAL.duplicate()
		_sem_nevoa.set_shader_parameter("sem_nevoa", true)
	return _sem_nevoa
