class_name Menu
extends Control
## Tela inicial. As escolhas ficam em Preferencias, que a tela principal lê ao começar a partida.

signal comecou
signal mudou_paisagem
signal pediu_ajuda
signal pediu_tela_cheia

const DIFICULDADES := ["FACIL", "NORMAL", "DIFICIL"]


func _ready() -> void:
	for d in DIFICULDADES:
		%Dificuldade.add_item(d)
	for i in Paisagens.LISTA.size():
		%Paisagem.add_item("MAPA_%d" % i)
	%Dificuldade.item_selected.connect(_mudar_dificuldade)
	%Paisagem.item_selected.connect(_mudar_paisagem)
	Preferencias.listar_velocidades(%Velocidade)
	Preferencias.listar_idiomas(%Idioma)
	%Teste.toggled.connect(func(v: bool) -> void: Preferencias.mudar("teste", v))
	%Comecar.pressed.connect(comecou.emit)
	%ComoJogar.pressed.connect(pediu_ajuda.emit)
	%TelaCheia.pressed.connect(pediu_tela_cheia.emit)
	%Sair.pressed.connect(func() -> void: get_tree().quit())
	visibility_changed.connect(_mostrar_escolhas)
	_mostrar_escolhas()


## Na pausa dá para mudar a velocidade e o idioma, então o menu relê tudo quando volta.
func _mostrar_escolhas() -> void:
	%Dificuldade.select(Preferencias.ler("dificuldade"))
	%Paisagem.select(Preferencias.ler("paisagem"))
	%Velocidade.select(Preferencias.ler("velocidade"))
	%Idioma.select(Preferencias.IDIOMAS.keys().find(StringName(Preferencias.ler("idioma"))))
	%Teste.set_pressed_no_signal(Preferencias.ler("teste"))
	%SobreDificuldade.text = DIFICULDADES[Preferencias.ler("dificuldade")] + "_D"


func _mudar_dificuldade(i: int) -> void:
	Preferencias.mudar("dificuldade", i)
	_mostrar_escolhas()


func _mudar_paisagem(i: int) -> void:
	Preferencias.mudar("paisagem", i)
	mudou_paisagem.emit()
