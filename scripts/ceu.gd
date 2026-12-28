class_name Ceu
extends WorldEnvironment
## Sol, céu, neblina e o ciclo de dia e noite de 8 minutos, como em sky(), em view.js.

const DIA := 480.0
const DURACAO_DO_ECLIPSE := 6.0

@export var sol: DirectionalLight3D
@export var camera: CameraRTS
var paisagem := 0
var ritmo := 1.0 ## Velocidade do jogo: a noite, que encurta a visão, chega junto com a da simulação.
var fundo_preto := false ## Com névoa, o que fica além da borda do mapa é preto como o que nunca foi visto.
var tempo := 0.0 ## Segundos desde o começo da partida, que começa de manhã.


var _eclipse_ate := -99.0
var _escuro := 0.0 ## De 0 a 1, quanto o eclipse já tomou o céu.


func recomecar() -> void:
	tempo = 0.0
	_eclipse_ate = -99.0
	_escuro = 0.0


## Escurece o campo por alguns segundos.
func eclipse() -> void:
	_eclipse_ate = tempo + DURACAO_DO_ECLIPSE


func _faixa(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x)


func _process(dt: float) -> void:
	tempo += dt * ritmo
	_escuro = lerpf(_escuro, 1.0 if tempo < _eclipse_ate else 0.0, minf(1.0, dt * 2.5))
	atualizar()


func atualizar() -> void:
	var p := Paisagens.LISTA[paisagem]
	var t := fmod(tempo / DIA + 0.12, 1.0)
	var noite := _faixa(.58, .66, t) * (1.0 - _faixa(.93, 1.0, t))
	var tarde := _faixa(.48, .58, t) * (1.0 - _faixa(.6, .68, t))
	var cor_sol: Vector3 = p.sol.lerp(Vector3(.42, .52, .95), noite * .85).lerp(Vector3(1.9, 1.05, .55), tarde * .6)
	var ceu: Vector3 = p.ceu.lerp(Vector3(.2, .25, .46), noite * .75)
	var chao: Vector3 = p.chao.lerp(Vector3(.09, .1, .16), noite * .7)
	var nev: Vector3 = p.neblina.lerp(Vector3(.05, .07, .15), noite * .85)
	nev *= nev
	cor_sol = cor_sol.lerp(Vector3(.2, .16, .5), _escuro * .85)
	ceu = ceu.lerp(Vector3(.16, .13, .34), _escuro * .75)
	nev = nev.lerp(Vector3(.004, .003, .014), _escuro * .8)
	var a := -.9 + t * 1.2
	var dir := Vector3(sin(a) * .7 + .25, .85, .45).normalized()

	RenderingServer.global_shader_parameter_set("sol_dir", dir)
	RenderingServer.global_shader_parameter_set("sol_cor", cor_sol)
	RenderingServer.global_shader_parameter_set("ceu_cor", ceu)
	RenderingServer.global_shader_parameter_set("chao_cor", chao)
	sol.look_at_from_position(dir, Vector3.ZERO)
	# As cores acima são lineares e podem passar de 1; o Godot espera cor em sRGB mais energia.
	var forca := maxf(cor_sol.x, maxf(cor_sol.y, cor_sol.z))
	sol.light_energy = forca
	sol.light_color = _srgb(cor_sol / forca)
	sol.directional_shadow_max_distance = camera.dist * 2.0 + 14.0

	environment.fog_light_color = _srgb(nev)
	environment.background_color = Color.BLACK if fundo_preto else _srgb(nev)
	environment.fog_depth_begin = camera.dist * 1.7 + 14.0
	environment.fog_depth_end = camera.dist * 3.4 + 50.0


func _srgb(v: Vector3) -> Color:
	return Color(v.x, v.y, v.z).linear_to_srgb()
