class_name Pinguins
extends RefCounted
## Folhas de sprites dos pinguins, geradas por tools/sprites/importar.py a partir da exportação
## do PixelLab. Cada folha tem células de 64x64: uma linha por direção (na ordem de DIRECOES),
## coluna 0 parado e colunas 1 a 8 a caminhada. Os pés ficam em (32, 60) em toda célula.

const PASTA := "res://assets/personagens/"
const CELULA := 64
const PES := Vector2(32, 60)
const QUADROS_CAMINHADA := 8
const FPS_CAMINHADA := 10.0
## Mesma ordem das linhas da folha (a do PixelLab): do sul, de frente para a câmera, girando para o leste.
const DIRECOES := ["sul", "sudeste", "leste", "nordeste", "norte", "noroeste", "oeste", "sudoeste"]
const PERSONAGENS := {
	"peng-000": "Shell Wanderer",
	"peng-001": "Kernel Monk",
	"peng-002": "Package Smuggler",
	"peng-003": "Ghost of the Daemon",
	"peng-npc": "Pinguim da estação",
}

static var _cache := {}


## SpriteFrames com "parado_<direção>" (1 quadro) e "andar_<direção>" (8 quadros, em laço).
static func quadros(personagem: String) -> SpriteFrames:
	if _cache.has(personagem):
		return _cache[personagem]
	var folha: Texture2D = load(PASTA + personagem + ".png")
	var repouso: Texture2D
	if personagem == "peng-kernel":
		repouso = preload("res://assets/personagens/kernel-idle.png")
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for linha in DIRECOES.size():
		var direcao: String = DIRECOES[linha]
		frames.add_animation("parado_" + direcao)
		frames.set_animation_loop("parado_" + direcao, repouso != null)
		if repouso:
			frames.set_animation_speed("parado_" + direcao, 5.0)
			for coluna in 8:
				frames.add_frame("parado_" + direcao, _recorte(repouso, linha, coluna))
		else:
			frames.add_frame("parado_" + direcao, _recorte(folha, linha, 0))
		frames.add_animation("andar_" + direcao)
		frames.set_animation_speed("andar_" + direcao, FPS_CAMINHADA)
		for coluna in range(1, QUADROS_CAMINHADA + 1):
			frames.add_frame("andar_" + direcao, _recorte(folha, linha, coluna))
	_cache[personagem] = frames
	return frames


## Direção (índice em DIRECOES) mais próxima de um vetor de movimento na tela (y para baixo).
static func direcao_de(vetor: Vector2) -> int:
	# Com y para baixo, o ângulo é 0 no leste, 90° no sul e -90° no norte. A folha vai do sul (90°)
	# para o leste (0°): o índice cresce enquanto o ângulo diminui.
	var oitavos := roundi(vetor.angle() / (PI / 4.0))
	return posmod(2 - oitavos, DIRECOES.size())


static func _recorte(folha: Texture2D, linha: int, coluna: int) -> AtlasTexture:
	var recorte := AtlasTexture.new()
	recorte.atlas = folha
	recorte.region = Rect2(coluna * CELULA, linha * CELULA, CELULA, CELULA)
	return recorte
