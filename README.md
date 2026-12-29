# Inyrian Sagas em Godot

Versão do jogo *Inyrian Sagas* para Windows e Linux, feita no [Godot 4.8](https://godotengine.org/). O jogo web, em [inyrian-sagas](https://github.com/ph-lepidus/inyrian-sagas), serve de referência.

O trabalho anda por etapas, e cada uma só começa depois que a anterior é testada e aprovada.

1. **Mapa:** terreno, câmera e os primeiros modelos (aprovada)
2. **Tropas de Varograd:** seleção, movimento e combate (aprovada)
3. **Economia:** trabalhadores, recursos e construções (aprovada)
4. **Partida completa:** IA inimiga, vitória e derrota (aprovada)
5. **Os quatro povos:** Dorchaion, Nogoons e Velachia, ainda sem heróis (aprovada)
6. **Heróis e altar:** dois heróis por povo, com experiência, níveis e habilidades (aprovada)
7. **Criaturas neutras e itens:** acampamentos pelo mapa e uma bolsa para cada herói (aprovada)
8. **Névoa de guerra:** só aparece o que as suas tropas e construções veem (aprovada)
9. **Sons e música:** os efeitos e as quatro músicas do jogo web (aprovada)
10. **Partida salva:** sair e continuar depois de onde parou (aprovada)
11. **Configurações e teclas:** trocar os atalhos e ajustar a qualidade gráfica (aprovada)
12. **Dois inimigos:** todos contra todos entre três facções (aprovada)
13. **Rebalanceamento da IA:** o Normal um pouco mais forte (aprovada)
14. **Modelos low poly:** Varograd e as paisagens refeitos no estilo do Nintendo 64 (aprovada)
15. **Resto dos modelos em low poly:** Dorchaion, Nogoons, Velachia, criaturas, itens e grama (aprovada)
16. **Menu principal:** Campanha, Multijogador e Skirmish, com uma cena 3D ao fundo (aprovada)
17. **Sala do Skirmish:** até quatro IAs aliadas e quatro inimigas na mesma partida (esta etapa)

## O que há na etapa 17

- **Skirmish** abre uma sala inspirada na de *Warcraft III*, com as vagas dos dois times. Cabem até quatro IAs aliadas e quatro inimigas, em qualquer combinação que tenha ao menos um inimigo.
- Cada IA tem a sua facção, que pode ser sorteada, e a sua dificuldade. Uma chave faz os inimigos lutarem também entre si.
- A sala mostra o mapa da partida, com as minas de ouro e a base de cada lado, e deixa pedir outro.
- Aliados não se ferem, dividem a visão do mapa, recebem as curas e auras uns dos outros e vencem juntos. Se o jogador perde a última construção, é derrota, mesmo com aliados de pé.
- Com quatro lados ou mais, o mapa tem uma base para cada um, com os times lado a lado. Com dois ou três, os mapas são os mesmos de antes.
- O menu e a sala têm uma música própria. Durante as partidas tocam outras três, em ordem sorteada, no lugar das músicas das facções.
- Cada lado tem uma cor só dele. Círculos e barras de vida são verdes para o jogador, azuis para aliados e vermelhos para inimigos.

## Controles

As teclas abaixo são as padrão.

| Ação | Comando |
| --- | --- |
| Selecionar | Clique, ou arraste um retângulo. Shift soma à seleção |
| Selecionar o tipo todo à vista | Dois cliques, ou Ctrl + clique |
| Selecionar todo o exército | A tecla à esquerda do 1 |
| Mover, atacar ou seguir | Botão direito, no mapa ou no minimapa |
| Coletar, consertar ou entregar a carga | Botão direito na mina, na árvore ou na construção, com trabalhadores |
| Construir | Q, a letra da construção e clique. Shift põe outra na fila |
| Treinar, melhorar e evoluir | A letra que aparece no botão. Shift treina cinco |
| Cancelar o último da fila, ou a obra | V |
| Marcar o ponto de reunião | Botão direito, com a construção selecionada |
| Próximo trabalhador parado | . |
| Selecionar o herói | F1 e F2, ou o retrato. Duas vezes leva a câmera |
| Usar habilidade do herói | Q, W, E e R; se ela pede alvo, clique nele |
| Aprender habilidade | V e a letra da habilidade |
| Alternar entre os heróis selecionados | Tab |
| Pegar um item do chão | Botão direito no item, com um herói selecionado |
| Usar um item da bolsa | Clique nele, ou 1 a 6 do teclado numérico |
| Atacar um acampamento | Botão direito na criatura, ou A e clique no acampamento |
| Avançar atacando | A e clique |
| Parar / manter posição | S / D |
| Patrulhar | F e clique |
| Enfileirar ordens | Shift com qualquer ordem |
| Guardar grupo | Alt, Shift ou Ctrl + 1 a 9, ou o botão + |
| Chamar grupo | 1 a 9; duas vezes leva a câmera |
| Mostrar todas as barras de vida | Alt |
| Cancelar ou tirar a seleção | Esc |
| Pausar | P, F10, o botão Menu, ou Esc sem nada selecionado |
| Mover a câmera | Setas, borda da tela ou clique no minimapa |
| Arrastar o mapa | Botão do meio do mouse |
| Aproximar e afastar | Roda do mouse |
| Voltar à base | Espaço |
| Tela cheia | F11 |

## Abrir o projeto

Baixe o Godot 4.8, importe `project.godot` e aperte F5. Para gerar os executáveis, use Projeto > Exportar, ou:

```sh
mkdir -p builds/linux builds/windows
godot --headless --path . --export-release Linux
godot --headless --path . --export-release Windows
```

O jogo usa Vulkan (Forward+). Sem Vulkan, o Godot passa sozinho para OpenGL, e os shaders tratam os dois casos. Para forçar o OpenGL, abra com `--rendering-method gl_compatibility`.

## Pastas

- `scripts/`: o código. `gerador_mapa.gd` faz as contas do mapa e `mapa.gd` monta a cena. `menu.gd` cuida do menu e `palco.gd`, da cena 3D atrás dele. `teclas.gd` guarda os atalhos e `qualidade.gd`, os níveis gráficos.
- `scripts/sim/`: as regras do jogo, separadas da cena. `simulacao.gd` cuida de movimento e combate; `partida.gd`, da economia e do fim da partida; `ia.gd`, do inimigo. `gravacao.gd` salva e lê a partida. A névoa, em `scripts/nevoa.gd`, só muda o que o jogador vê.
- `dados/`: os números das tropas, construções, habilidades e itens, copiados do jogo web pela mesma ferramenta que gera os modelos.
- `shaders/` e `materiais/`: chão, água, modelos e efeitos.
- `icones/` e `texturas/`: gerados do jogo web por `node ferramentas/exportar_do_jogo_web.js`. As de `texturas/menu/` são fotos de peças modeladas no NoctAssetForge3D.
- `fontes/`: [Lilita One](https://fonts.google.com/specimen/Lilita+One), de Juan Montoreano, sob a SIL Open Font License 1.1 (`LilitaOne-licenca.txt`).
- `modelos/`: listados em `ferramentas/modelos.json`. Foram gerados no NoctAssetForge3D, que não faz parte deste repositório, e trazidos por `node ferramentas/converter_modelos.mjs <pasta com os .glb>`. Cada um tem a malha (`.glb`), a pintura (`_cor.png`), a máscara de cor do time, brilho e metal (`_mascara.png`) e as animações (`.ossos`). `testes/vitrine.gd` fotografa qualquer modelo.
- `sons/`: gravados do jogo web por `node ferramentas/exportar_sons.js`. `scripts/sons.gd` os toca. A música do menu é [90s game music](https://pixabay.com/music/video-games-90s-game-music-no-copyright-352850/), de Ribhav Agrawal (PoorArtistt), sob a [licença do Pixabay](https://pixabay.com/service/license-summary/). Ela permite o uso no jogo, mas não a distribuição da música solta, então `sons/musica_menu.ogg` não está aqui, só dentro dos executáveis. Sem o arquivo, o menu toca a música da facção escolhida. O mesmo vale para as três músicas das partidas, `sons/partida_*.ogg`: Dragons Calling: Legacy of the Ancients, Royalty Free Music by [Phat Phrog Studio](http://www.PhatPhrogStudio.com) ([YouTube](https://www.youtube.com/c/PhatPhrogStudios)), e [Cosmic Pond Of Arcane Waterfowl](https://pixabay.com/music/build-up-scenes-cosmic-pond-of-arcane-waterfowl-135465/) e [Market town of Turelli](https://pixabay.com/music/fantasy-dreamy-childrens-market-town-of-turelli-135459/), de SunspellAuditory. Sem elas, a partida toca a música da facção do jogador, com os tambores nas lutas.
- `textos/textos.csv`: todos os textos, nos três idiomas.
- `testes/`: comparação dos mapas, das lutas, da economia, da névoa e de partidas inteiras da IA com o jogo web (`node ferramentas/exportar_partidas.js` refaz as partidas de referência), partidas salvas e lidas no meio (`comparar_gravacao.gd`), controles simulados, a sala do Skirmish e o que ela monta (`sala.gd`, sem jogar), fotos da cena, vitórias por povo em partidas da IA (`equilibrio.gd`), o que a IA faz com os itens (`itens_da_ia.gd`) e o quanto cada dificuldade cobra de um jogador simulado (`acessivel.gd`). O modo de usar está no começo de cada arquivo.
