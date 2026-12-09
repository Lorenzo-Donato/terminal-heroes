# Auditoria dos sprites existentes

Feita em 2026-12-09 sobre a pasta local `pixellab/my_games/terminal_heroes`, exportada do PixelLab em 2026-12-08 (formato de exportação 3.1). Os arquivos foram só lidos; nenhum foi copiado para o repositório neste marco.

## Personagens

| Pasta | Personagem (pelo visual) | Rotações | Caminhada |
| --- | --- | --- | --- |
| `peng-000` | Shell Wanderer / System Mechanic (óculos, jaqueta, mochila) | 8 × 48×48 | 8 direções × 8 frames, canvas de 48 a 56 px conforme a direção |
| `peng-001` | Kernel Monk (capuz verde, cajado) | 8 × 48×48 | 8 × 8, canvas 60×60 |
| `peng-002` | Package Smuggler (penacho amarelo, mochila gigante) | 8 × 48×48 | 8 × 8, canvas 56×56 |
| `peng-003` | Ghost of the Daemon (azul espectral, cachecol) | 8 × 48×48 | 8 × 8, canvas de 48 a 56 px conforme a direção |
| `peng-npc` | Town Penguin (cachecol vermelho) | 8 × 48×48 | 8 × 8, canvas de 48 a 52 px |

Cada pasta também tem o `.aseprite` do idle, uma spritesheet do idle com JSON e o `metadata.json` do PixelLab (personagem 48×48, 8 direções, vista "low top-down").

## Achados

1. **São 5 personagens, não 4.** O NPC civil já existe.
2. **O canvas da caminhada muda de tamanho por direção e por personagem.** A importação precisa alinhar pelos pés (âncora inferior central) para o pinguim não "pular" ao virar.
3. **Não há animação de idle**, só um frame parado por direção. Para o M3 isso basta; uma respiração de 2 frames pode vir depois.
4. **A vista é "low top-down"**, não os ~75° do documento de visão. Os cenários devem seguir os sprites.
5. Os cinco são coerentes entre si em paleta, contorno e proporção.

## Para o M3

- Script de importação que lê o `metadata.json`, gera um `SpriteFrames` por personagem com as animações `idle_<dir>` e `walk_<dir>` e aplica o deslocamento de âncora.
- Filtro nearest-neighbor e escala inteira (já configurados no projeto Godot).
- Registrar em `THIRD_PARTY_ASSETS.md` que os sprites são próprios, gerados no PixelLab, e conferir os termos de uso da ferramenta antes de distribuir.
