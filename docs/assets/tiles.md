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

145 objetos em 8 categorias, vindos do PixelLab. O importador aceita tanto zips de um objeto só quanto os lotes do PixelLab (`objects/<Nome>_<n>/...`), e pula objetos repetidos entre lotes. Eles são fáceis de trocar: o jogo só lê `apps/godot/assets/objetos/` (PNG e `objetos.json`), que o importador apaga e escreve de novo a cada execução. Para trocar um objeto, gere de novo no PixelLab, ponha o zip na pasta de origem e rode o importador. O lugar de cada categoria decide a colisão.

### Tamanhos de referência para gerar no PixelLab

A referência é o pinguim, que tem quadro de 64 px e ~34 px de altura visível (~1 m no jogo), e a célula do mapa, de 32 px. Gere cada objeto com o quadro desta tabela: o importador usa a imagem como veio, sem reduzir, e ela fica nítida. Um quadro com o dobro do tamanho também fica nítido, porque é reduzido de forma exata 2:1 (cada bloco 2x2 vira a cor mais frequente). Qualquer outro tamanho é reduzido por fração, borra um pouco, e o importador avisa quais objetos gerar de novo.

| Categoria | Quadro para gerar | Altura visível esperada | Proporção do pinguim | Lugar | Colisão |
| --- | --- | --- | --- | --- | --- |
| alarme | 24x24 (ou 48x48) | ~20 px | ~0,6 | parede | nenhuma |
| painel | 24x24 (ou 48x48) | ~18 px | ~0,55 | parede | nenhuma |
| camera | 24x24 (ou 48x48) | ~20 px | ~0,6 | parede | nenhuma |
| radio | 24x24 (ou 48x48) | ~20 px | ~0,6 | chao | na base |
| crt | 28x28 (ou 56x56) | ~23 px | ~0,7 | chao | na base |
| cofre | 32x32 (ou 64x64) | ~30 px | ~0,9 | chao | na base |
| terminal | 28x28 (ou 56x56) | ~26 px | ~0,75 | chao | na base |
| portao | 32x32 (ou 64x64), de parede a parede | ~30 px, largura de 32 px | ~0,9 | porta | a célula inteira |

Alarmes, câmeras e painéis (24x24) e cofres (32x32) já vieram gerados no tamanho final e entram como vieram. O painel antigo e o rádio vieram em 48x48, e os terminais e CRTs em 56x56; todos entram nítidos pela redução 2:1. Só o portão ainda usa fração. O portão atual também fica um pouco mais estreito que a porta, porque o desenho não ocupa o quadro inteiro.

Os tamanhos ficam em `TAMANHOS`, em `tools/sprites/importar_objetos.py`.

Objetos de parede ficam 10 px acima do pé da célula, no alto da parede.

Alguns portões trazem a animação de abrir, guardada em tira (`<id>-abrir.png`) para o M5.

## Gerador de mapas

`GeradorMapa.gerar(semente)` devolve um `Mapa` determinístico: a mesma semente gera sempre a mesma estação.

1. Ilha de neve no mar, com ruído e dois passos de autômato celular, uma borda de mar de 2 células e montes de neve.
2. Prédio de 26x16 no centro, cortado em salas por partição binária. Os papéis vão de baixo para cima: entrada, laboratório, arquivo, servidor, depósito e caverna.
3. Portas: uma árvore liga todas as salas abertas a partir da entrada sem passar pelo servidor. Se trancar o servidor isolaria alguma sala, ele troca de papel com uma sala que fica numa ponta. O servidor ganha uma porta trancada (portão) e um painel ao lado.
4. Objetos encostados nas paredes de cima, longe das portas, sem fechar caminho: o CRT na entrada, terminais e rádio no laboratório, cofres no arquivo, câmeras e alarmes nas paredes.

Os testes (`testes/rodar.gd`) conferem, para várias sementes, que toda sala aberta é alcançável, que o CRT e o NPC são alcançáveis e que nenhum objeto de chão fica em parede.
