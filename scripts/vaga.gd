class_name VagaDaSala
extends MarginContainer
## Uma linha da sala do Skirmish: quem joga ali, com o povo e a dificuldade, ou o botão que põe uma IA nela.

signal mudou(valor: String) ## O que vai para Preferencias: "" ou, por exemplo, "a2".

const DIFICULDADES := ["FACIL", "NORMAL", "DIFICIL"]

var _povos: Array[String] = [] ## Na ordem da lista.
var _do_jogador := false


func preparar(numero: int, do_jogador: bool) -> void:
	_do_jogador = do_jogador
	_povos.assign(Preferencias.POVOS)
	if not do_jogador:
		_povos.push_front(Preferencias.SORTEADO)
	%Numero.text = str(numero)
	for d in DIFICULDADES:
		%Dificuldade.add_item(d)
	%Dificuldade.visible = not do_jogador
	%Tirar.visible = not do_jogador
	%Vazia.pressed.connect(mudou.emit.bind(Preferencias.SORTEADO + "1"))
	%Tirar.pressed.connect(mudou.emit.bind(""))
	for lista: OptionButton in [%Povo, %Dificuldade]:
		lista.item_selected.connect(func(_i: int) -> void: mudou.emit(_povos[%Povo.selected] + str(maxi(0, %Dificuldade.selected))))


## Com "valor" vazio, a vaga está livre. "retrato" é nulo para o povo que ainda vai ser sorteado.
func mostrar(valor: String, nome: String, cor: Vector3, retrato: Texture2D) -> void:
	%Vazia.visible = valor == ""
	%Cheia.visible = valor != ""
	if not valor:
		return
	%Nome.text = nome
	%Cor.color = Color(cor.x, cor.y, cor.z)
	%Retrato.texture = retrato
	%Duvida.visible = not retrato
	%Povo.clear()
	for p in _povos: # de novo a cada vez, para trocar de idioma
		%Povo.add_item("SORTEAR" if p == Preferencias.SORTEADO else "POVO_" + p)
	%Povo.select(_povos.find(valor[0]))
	if not _do_jogador:
		%Dificuldade.select(int(valor[1]))
