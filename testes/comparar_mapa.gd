extends SceneTree
## Confere se o gerador em GDScript dá os mesmos mapas do jogo web, em testes/mapas_web.json.
## Uso: godot --headless --path . -s testes/comparar_mapa.gd

func _init() -> void:
	var erros := 0
	for w in JSON.parse_string(FileAccess.get_file_as_string("res://testes/mapas_web.json")):
		var t := Time.get_ticks_msec()
		var m := GeradorMapa.gerar(int(w.semente))
		t = Time.get_ticks_msec() - t
		var maior := 0.0
		for i in 200:
			maior = maxf(maior, absf(m.alturas[i * 83] - w.alturas[i]))
		var arv := PackedByteArray() # o jogo web guarda as árvores em 16 bits
		arv.resize(m.arvores.size() * 2)
		for i in m.arvores.size():
			arv.encode_s16(i * 2, m.arvores[i])
		var ok: bool = maior < 1e-5 and _md5(m.bloqueio.to_byte_array()) == w.bloqueio and _md5(arv) == w.arvores and m.enfeites.size() == int(w.enfeites)
		print("semente %d: %s (maior diferença de altura %.7f, %d ms)" % [w.semente, "igual" if ok else "DIFERENTE", maior, t])
		erros += 0 if ok else 1
	quit(erros)


func _md5(b: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	h.update(b)
	return h.finish().hex_encode()
