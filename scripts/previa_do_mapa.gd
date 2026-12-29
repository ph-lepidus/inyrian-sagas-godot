class_name PreviaDoMapa
extends TextureRect
## O mapa da próxima partida, na sala: o relevo, as minas de ouro e onde cada lado começa.

const OURO := Color(1.0, 0.82, 0.3)
const BORDA := Color(0.05, 0.04, 0.1)

var _mapa: GeradorMapa.Mapa
var _bases: Array[int] = []
var _cores: Array[Vector3] = []


## Sem mapa, fica vazia até ele ficar pronto.
func mostrar(mapa: GeradorMapa.Mapa, paisagem: int, lados: Array[Dictionary], cores: Array[Vector3]) -> void:
	_mapa = mapa
	_cores = cores
	texture = null
	if mapa:
		var times: Array[int] = []
		times.assign(lados.map(func(q: Dictionary) -> int: return q.time))
		_bases = Partida.sortear_bases(mapa.semente, mapa.lados, times)
		texture = ImageTexture.create_from_image(Minimapa.pintar(mapa, paisagem))
	queue_redraw()


func _draw() -> void:
	if not _mapa:
		return
	var k := size / GeradorMapa.N
	for m: Array in _mapa.minas + _mapa.expansoes + _mapa.meios + [[GeradorMapa.CENTRO, GeradorMapa.CENTRO]]:
		_quadrado(Vector2(m[0], m[1]) * k, 8.0, OURO)
	for i in _cores.size():
		var b: Array = _mapa.bases[_bases[i]]
		var p := Vector2(b[0], b[1]) * k
		if i == Tropas.JOGADOR:
			_quadrado(p, 24.0, Color.WHITE)
		_quadrado(p, 18.0, Color(_cores[i].x, _cores[i].y, _cores[i].z))


func _quadrado(p: Vector2, lado: float, cor: Color) -> void:
	draw_rect(Rect2(p - Vector2.ONE * (lado / 2.0 + 2.0), Vector2.ONE * (lado + 4.0)), BORDA)
	draw_rect(Rect2(p - Vector2.ONE * lado / 2.0, Vector2.ONE * lado), cor)
