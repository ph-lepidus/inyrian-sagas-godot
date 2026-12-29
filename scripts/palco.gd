class_name Palco
extends SubViewportContainer
## Cena 3D do menu: os dois heróis do povo escolhido, com tropas e a fortaleza deles atrás, na paisagem escolhida.

const HEROIS := {h = ["H_radomir", "H_miroslava"], a = ["H_naevys", "H_ildrath"], o = ["H_grukh", "H_zharka"], v = ["H_ludmila", "H_dmitar"]}
## Os que cabem atrás dos heróis, do mais perto da câmera para o mais longe. O segundo é o grande.
const TROPAS := {
	h = ["w_axe", "h_vityaz", "h_druz", "h_archer", "l_scout"],
	a = ["g_raider", "a_elk", "a_blade", "a_archer", "a_mage"],
	o = ["t_spear", "y_hill", "o_grunt", "o_boar", "o_warlock"],
	v = ["v_pike", "v_strad", "v_strel", "v_cannon", "v_alch"],
}
const LUGARES := [Vector3(4.4, 0, 0.2), Vector3(5.6, 0, -3.2), Vector3(-2.0, 0, -2.6), Vector3(-0.2, 0, -4.4), Vector3(-3.6, 0, -4.6)]
## Céu de cada paisagem: alto, baixo, nuvem, sombra da nuvem, quanto há de nuvem e de estrelas.
const CEUS := [
	[Color(0.16, 0.42, 0.86), Color(0.72, 0.9, 1.0), Color(1, 1, 1), Color(0.72, 0.82, 0.96), 0.5, 0.0],
	[Color(0.06, 0.05, 0.24), Color(0.42, 0.36, 0.78), Color(0.46, 0.4, 0.76), Color(0.26, 0.22, 0.52), 0.42, 1.0],
	[Color(0.36, 0.1, 0.1), Color(1.0, 0.6, 0.26), Color(0.5, 0.26, 0.22), Color(0.26, 0.13, 0.14), 0.52, 0.0],
	[Color(0.38, 0.56, 0.82), Color(0.92, 0.96, 1.0), Color(1, 1, 1), Color(0.8, 0.86, 0.94), 0.56, 0.0],
]
## O que cai ou sobe no ar: cor, para onde vai e tamanho.
const AR := [
	[Color(1.0, 0.95, 0.6, 0.8), Vector3(0.5, 0.12, 0), 0.035],
	[Color(0.6, 1.0, 0.95, 0.95), Vector3(0.1, 0.25, 0), 0.05],
	[Color(1.0, 0.55, 0.15, 0.95), Vector3(0.4, 0.9, 0), 0.045],
	[Color(1, 1, 1, 0.95), Vector3(-0.4, -0.9, 0), 0.05],
]
const SOL := Vector3(-0.45, 0.72, 0.62)
const ENTRE_GESTOS := 5.0

var povo := ""
var paisagem := -1
var desvio := 0.0 ## De 0 a 1: com um painel aberto, a cena vai para a direita, para os heróis ficarem à vista.

var _herois: Array[MeshInstance3D] = []
var _figuras: Array[MeshInstance3D] = []
var _desvio := 0.0
var _espera := ENTRE_GESTOS
var _chamas: Array[MeshInstance3D] = []

@onready var tela: SubViewport = $Tela
@onready var sol: DirectionalLight3D = $Tela/Sol
@onready var _camera: Camera3D = $Tela/Camera
@onready var _ambiente: Environment = ($Tela/Ambiente as WorldEnvironment).environment
@onready var _ceu: ShaderMaterial = ($Tela/Ceu as MeshInstance3D).material_override
@onready var _ar: CPUParticles3D = $Tela/Ar


func _ready() -> void:
	sol.look_at_from_position(SOL, Vector3.ZERO)
	_acender()
	visibility_changed.connect(_ao_mudar)
	_ao_mudar()


func _ao_mudar() -> void:
	tela.render_target_update_mode = SubViewport.UPDATE_ALWAYS if is_visible_in_tree() else SubViewport.UPDATE_DISABLED
	set_process(is_visible_in_tree())
	if is_visible_in_tree():
		_iluminar()


## Monta o povo e a paisagem pedidos. Se só um deles mudou, o outro fica como está.
func mostrar(p: String, qual: int) -> void:
	if qual != paisagem:
		paisagem = qual
		_montar_paisagem()
	if p != povo:
		povo = p
		_montar_povo()


func _montar_paisagem() -> void:
	var onde := _limpar($Tela/Paisagem)
	_por(onde, "palco%d" % paisagem, Vector3.ZERO, 0.0, 1.5)
	_por(onde, "serra%d" % paisagem, Vector3(0, 0, -14), 0.0, 1.0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_por(onde, "fogueira", Vector3(-1.6, 0.14, 1.3), 0.3, 0.9)
	var r := RandomNumberGenerator.new()
	r.seed = 7 + paisagem
	# Árvores dos dois lados e atrás da fortaleza, sem tapar os heróis.
	for i in 34:
		var a := r.randf_range(-1.0, 1.0)
		var z := r.randf_range(-15.0, -6.0)
		var x := a * 17.0 + 2.0
		if absf(x - 3.0) < 6.0 and z > -13.5:
			x = 3.0 + signf(x - 3.0) * r.randf_range(6.0, 13.0)
		_por(onde, "tree%d%s" % [paisagem, "b" if i % 3 == 0 else ""], Vector3(x, 0, z), r.randf() * TAU, r.randf_range(1.0, 1.6))
	for p: Vector3 in [Vector3(7.6, 0, 1.0), Vector3(-6.4, 0, -1.6), Vector3(9.4, 0, -2.6)]:
		_por(onde, "tree%d" % paisagem, p, p.x, 1.35)
	for i in 70:
		var p := Vector3(r.randf_range(-8.0, 10.0), 0.08, r.randf_range(-6.0, 2.6))
		if Vector2(p.x - 1.4, p.z - 2.2).length() > 2.3 and Vector2(p.x + 1.6, p.z - 1.3).length() > 1.1:
			_por(onde, "pr%d%s" % [paisagem, "b" if i % 4 == 0 else ""], p, r.randf() * TAU, r.randf_range(0.8, 1.35))
	for p: Vector3 in [Vector3(-3.4, 0.1, 0.4), Vector3(3.6, 0.1, 2.6), Vector3(6.4, 0, -0.6)]:
		_por(onde, "rock", p, p.x * 2.0, r.randf_range(0.9, 1.4))
	var c: Array = CEUS[paisagem]
	for i in 6:
		_ceu.set_shader_parameter(["alto", "baixo", "nuvem", "sombra_da_nuvem", "nuvens", "estrelas"][i], c[i])
	_ambiente.fog_light_color = c[1]
	_ar.color = AR[paisagem][0]
	_ar.direction = AR[paisagem][1].normalized()
	_ar.initial_velocity_min = AR[paisagem][1].length() * 0.6
	_ar.initial_velocity_max = AR[paisagem][1].length() * 1.3
	(_ar.mesh as QuadMesh).size = Vector2.ONE * AR[paisagem][2]
	_ar.restart()
	_iluminar()


func _montar_povo() -> void:
	var onde := _limpar($Tela/Povo)
	_herois.clear()
	_figuras.clear()
	_por(onde, "b_%s_hall3" % povo, Vector3(3.0, 0, -10.0), -0.12, 1.3)
	for i in 2:
		_herois.append(_figura(onde, HEROIS[povo][i], Vector3([0.45, 2.45][i], 0.14, [2.5, 1.9][i]), [-0.12, -0.3][i], 1.0))
	for i in LUGARES.size():
		_figura(onde, TROPAS[povo][i], LUGARES[i] + Vector3(0, 0.1, 0), -LUGARES[i].x * 0.05, 1.0)
	for i in 2:
		_gesto(_herois[i], 0.25 + i * 0.7)
	_espera = ENTRE_GESTOS


func _figura(onde: Node3D, tipo: String, pos: Vector3, giro: float, escala: float) -> MeshInstance3D:
	var f := _por(onde, tipo, pos, giro, escala)
	f.set_meta("defasagem", _figuras.size() * 0.37)
	_por_gesto(0.0, f)
	_figuras.append(f)
	return f


func _por(onde: Node3D, nome: String, pos: Vector3, giro: float, escala: float) -> MeshInstance3D:
	var m := Modelos.criar(nome, pos, giro, Tropas.COR_DO_POVO.get(povo, Vector3.ONE))
	m.material_override = Modelos.sem_nevoa(nome)
	m.scale = Vector3.ONE * escala
	onde.add_child(m, true)
	return m


func _limpar(no: Node3D) -> Node3D:
	for f in no.get_children():
		no.remove_child(f)
		f.queue_free()
	return no


## O golpe de cada um, do começo ao fim.
func _gesto(f: MeshInstance3D, daqui_a := 0.0) -> void:
	var t := f.create_tween()
	t.tween_interval(daqui_a)
	t.tween_method(_por_gesto.bind(f), 0.0, 1.0, 1.3)
	t.tween_callback(_por_gesto.bind(0.0, f))


func _por_gesto(v: float, f: MeshInstance3D) -> void:
	f.set_instance_shader_parameter("movimento", Vector4(0, 0, v, f.get_meta("defasagem")))


## Chamas da fogueira: dois cones, um dentro do outro.
func _acender() -> void:
	for c: Array in [[0.3, 0.85, Color(1.0, 0.42, 0.08)], [0.17, 0.55, Color(1.0, 0.86, 0.3)]]:
		var m := CylinderMesh.new()
		m.top_radius = 0.0
		m.bottom_radius = c[0]
		m.height = c[1]
		m.radial_segments = 6
		m.rings = 1
		var cor := StandardMaterial3D.new()
		cor.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cor.albedo_color = c[2]
		m.material = cor
		var chama := MeshInstance3D.new()
		chama.mesh = m
		chama.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chama.position = Vector3(-1.6, 0.25 + c[1] / 2.0, 1.3 + (0.12 if _chamas else 0.0))
		tela.add_child(chama)
		_chamas.append(chama)


## O sol e o céu são globais do projeto: aqui valem os da paisagem do menu, sem o ciclo de dia e noite.
func _iluminar() -> void:
	if paisagem < 0:
		return
	var p := Paisagens.LISTA[paisagem]
	RenderingServer.global_shader_parameter_set("sol_dir", SOL.normalized())
	RenderingServer.global_shader_parameter_set("sol_cor", p.sol)
	RenderingServer.global_shader_parameter_set("ceu_cor", p.ceu * 1.15)
	RenderingServer.global_shader_parameter_set("chao_cor", p.chao * 1.25)
	var forca := maxf(p.sol.x, maxf(p.sol.y, p.sol.z))
	sol.light_energy = forca
	sol.light_color = Color(p.sol.x / forca, p.sol.y / forca, p.sol.z / forca).linear_to_srgb()


func _process(dt: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	_desvio = lerpf(_desvio, desvio, 1.0 - exp(-4.0 * dt))
	_camera.position = Vector3(-0.2 - _desvio * 2.3 + sin(t * 0.21) * 0.35, 1.75 + sin(t * 0.16) * 0.12, 9.6 + _desvio * 2.6)
	_camera.look_at(Vector3(0.35 - _desvio * 3.0 + sin(t * 0.21) * 0.1, 1.75, 0.0))
	for i in _chamas.size():
		_chamas[i].scale = Vector3(1.0 + sin(t * 9.0 + i * 2.0) * 0.1, 1.0 + sin(t * 13.0 + i) * 0.16 + sin(t * 7.0) * 0.1, 1.0)
		_chamas[i].rotation.y = t * (1.5 + i)
	_espera -= dt
	if _espera <= 0.0 and _figuras:
		_espera = ENTRE_GESTOS * randf_range(0.7, 1.3)
		_gesto(_figuras.pick_random())
