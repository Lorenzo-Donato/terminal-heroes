# Tiles e objetos da estação

Os tilesets e objetos foram gerados no PixelLab e são importados por dois scripts. O jogo nunca lê as folhas originais: lê o atlas e o manifesto que os importadores escrevem em `apps/godot/assets/`.

```sh
python3 tools/tiles/importar_tiles.py <pasta tilemap> apps/godot/assets/tiles
python3 tools/sprites/importar_objetos.py <pasta objects> apps/godot/assets/objetos
```

## Formatos de origem

Cada tileset vem em três folhas com dois terrenos, um baixo e um alto:

| Folha | Tamanho | Uso |
| --- | --- | --- |
| `-godot-` (modelo 3x3 mínimo da Godot) | 384x128, 12x4 peças de 32 px | Fonte das peças do jogo |
| `-wang-` (Wang de 2 cantos) | 80x64, peças de 16 px | Guardada e mapeada no manifesto (`wang.cantos`), para mapas em meia célula no futuro |
| folha 15x15 de pré-visualização | | Não importada |

O modelo 3x3 tem 47 máscaras de vizinhança mais 1 peça só de terreno baixo. Os bits são NO=1, N=2, NE=4, O=8, L=16, SO=32, S=64, SE=128, e um canto só conta quando as duas arestas vizinhas estão ligadas. A posição de cada máscara na folha foi lida nos pixels da folha da água (o mar escuro é o terreno alto). As máscaras 126 e 219 faltam nas folhas e são montadas com quadrantes de outras peças.

## O que o importador faz

- Recorta as 45 máscaras presentes e monta as 2 que faltam.
- Gera variações do terreno alto cheio e do terreno baixo girando e espelhando as peças (até 8, sem repetir imagens), para o chão não ficar repetitivo.
- Escreve um atlas de 8 colunas por tileset e `tilesets.json`, com a máscara de cada peça e o tipo de cada terreno.

No jogo, `GerenciadorTiles` monta o `TileSet` a partir do manifesto. As peças altas de tipo `parede` ou `agua` recebem colisão: um retângulo que encosta nos vizinhos ligados e recua 4 px nos lados soltos. Cada célula sorteia uma variação de forma estável pela posição.

## O que cada terreno é no jogo

`chao` não colide; `parede` e `agua` colidem.

| Tileset | Terreno baixo | Terreno alto | Tipo do alto | Onde aparece |
| --- | --- | --- | --- | --- |
| antartic-field | neve | monte de neve | parede | Ilha |
| cold-blue-grey | piso de aço | bloco de aço | parede | Sala de entrada e paredes do prédio |
| dark-frozen | chão da caverna | gelo elevado | parede | Caverna (quando o prédio tem 6 salas) |
| dark-green | piso do laboratório | bancada | parede | Laboratório |
| dark-violet | piso de pedra | parede de pedra | parede | Servidor |
| deep-dark-blue | gelo da beira | mar | agua | Mar em volta da ilha |
| dirty-antartic-industrial | neve suja | concreto rachado | parede | Depósito |
| warm-dark-brown | piso do arquivo | estante | parede | Arquivo |

## Objetos

85 objetos em 8 categorias. O PixelLab entrega todos em quadros de 48x48, então o importador reduz cada categoria para uma proporção que faça sentido ao lado do pinguim (cerca de 34 px de altura, ~1 m no jogo) e da célula de 32 px. O lugar decide a colisão.

Pixel art não se reduz bem por fração: a média borra e o vizinho mais próximo come linhas inteiras, e o objeto fica "esmagado". Os objetos pequenos usam uma redução exata 2:1, em que cada bloco 2x2 vira um pixel com a cor que mais aparece nele (no empate, a mais escura, para o contorno não sumir). Assim a paleta continua a mesma e nada borra. Cofre, terminal e portão ainda usam fração (média por área com alfa binário), porque precisam de tamanhos entre a metade e o original; o ideal para eles é gerar de novo no PixelLab já no tamanho final.

| Categoria | Quantos | Escala | Altura no jogo | Lugar | Colisão |
| --- | --- | --- | --- | --- | --- |
| alarme | 16 | 1/2 exata | ~20 px | parede | nenhuma |
| painel | 1 | 1/2 exata | ~18 px | parede | nenhuma |
| camera | 16 | 1/2 exata | ~20 px | parede | nenhuma |
| radio | 1 | 1/2 exata | ~20 px | chao | na base |
| crt | 1 | 1/2 exata | ~20 px | chao | na base |
| cofre | 16 | 0,68 | ~31 px | chao | na base |
| terminal | 16 | 0,72 | ~32 px | chao | na base |
| portao | 18 | 0,75 | ~32 px, a largura da porta | porta | a célula inteira |

Objetos de parede ficam 10 px acima do pé da célula, no alto da parede.

Alguns portões trazem a animação de abrir, guardada em tira (`<id>-abrir.png`) para o M5.

## Gerador de mapas

`GeradorMapa.gerar(semente)` devolve um `Mapa` determinístico: a mesma semente gera sempre a mesma estação.

1. Ilha de neve no mar, com ruído e dois passos de autômato celular, uma borda de mar de 2 células e montes de neve.
2. Prédio de 26x16 no centro, cortado em salas por partição binária. Os papéis vão de baixo para cima: entrada, laboratório, arquivo, servidor, depósito e caverna.
3. Portas: uma árvore liga todas as salas abertas a partir da entrada sem passar pelo servidor. Se trancar o servidor isolaria alguma sala, ele troca de papel com uma sala que fica numa ponta. O servidor ganha uma porta trancada (portão) e um painel ao lado.
4. Objetos encostados nas paredes de cima, longe das portas, sem fechar caminho: o CRT na entrada, terminais e rádio no laboratório, cofres no arquivo, câmeras e alarmes nas paredes.

Os testes (`testes/rodar.gd`) conferem, para várias sementes, que toda sala aberta é alcançável, que o CRT e o NPC são alcançáveis e que nenhum objeto de chão fica em parede.
