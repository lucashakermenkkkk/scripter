# Pipeline de assets

Todo asset do Pixel Mines é **original** e gerado por script, então qualquer um
pode refazer, ajustar e reenviar tudo com poucos comandos. Nada depende de
pacotes da Toolbox nem de marcas de terceiros.

| Tipo | Quantidade | Ferramenta | Saída |
| --- | --- | --- | --- |
| Texturas pixel 16×16 (×16 = 256 px) | 66 | `tools/build_textures.py` | `assets/textures/` |
| Ícones de UI 32×32 (×8 = 256 px) | 20 | `tools/build_icons.py` | `assets/images/` |
| Efeitos sonoros chiptune | 19 | `tools/build_audio.py` | `assets/audio/sfx_*.ogg` |
| Músicas em loop (1 por zona) | 9 | `tools/build_audio.py` | `assets/audio/music_*.ogg` |
| Ícone do jogo e thumbnails | 1 + 2 | Higgsfield + `tools/build_art.py` | `assets/art/` |

![texturas](img/textures.png)
![ícones](img/icons.png)
![arte](img/art.jpg)

## 1. Gerar

```bash
lune run tools/dump_config      # exporta mundos, minérios e pets para build/config.json
python3 tools/build_textures.py # precisa de Pillow e numpy
python3 tools/build_icons.py
python3 tools/build_audio.py    # precisa de ffmpeg com libvorbis
python3 tools/build_art.py      # título em fonte pixel sobre a arte de assets/art/raw
```

Os scripts são determinísticos: rodar de novo produz os mesmos arquivos.

### Texturas

- O jogo desenha em 16×16 e amplia ×16 com *nearest neighbour*. O `Texture` do
  Roblox filtra de forma bilinear, e a ampliação mantém os pixels nítidos.
- As texturas são **overlays RGBA**: a cor da `Part` aparece por baixo, então
  um mesmo arquivo serve para variações de cor.
- Cada zona tem um estilo próprio de topo e uma lateral estratificada:
  - `top_<zona>`: grama, areia, neve, basalto com rachaduras brilhantes,
    estrelas, facetas de cristal, mármore com ouro, glitch.
  - `side_<zona>`: a lateral estratificada.
- Cada minério (`ore_<id>`) ganha mais veios, aglomerados e pixels arco-íris
  conforme a raridade sobe.
- Todas emendam sem costura (tileable). Isso foi conferido em `docs/img/textures.png`.

### Áudio

- Síntese no estilo de console 8-bit, feita do zero com numpy:
  - pulso com duty de 12,5 / 25 / 50 %
  - triângulo de 4 bits no baixo
  - ruído LFSR na bateria
- Cada zona tem uma ficha de estilo, e a melodia vem de um gerador de motivos
  com semente fixa:

  | Zona | Escala | BPM |
  | --- | --- | --- |
  | Hub | maior | 112 |
  | Prado | maior | 120 |
  | Cânion | mixolídio, com swing | 100 |
  | Gelo | menor, com sinos em triângulo | 84 |
  | Magma | menor harmônica | 144 |
  | Cosmos | dórico | 108 |
  | Cristal | lídio | 116 |
  | Olimpo | maior, marcha | 92 |
  | Apeiron | frígio, com glitch | 128 |

- As músicas são renderizadas num buffer circular: ecos e caudas dão a volta
  para o início, então o `Looped = true` não tem clique na emenda.
- Um passa-baixa FIR (11 kHz) limita a banda antes do Vorbis. Isso evita que a
  onda quadrada estoure (efeito Gibbs). O pico máximo decodificado é 0,94.

### Arte promocional

- A arte-chave foi gerada **sem texto** no Higgsfield, nos formatos 1:1 e 16:9.
- O título é aplicado depois em *Press Start 2P* (SIL OFL), baixada em `build/`
  na primeira execução. Isso mantém o texto nítido e fácil de traduzir:
  `python3 tools/build_art.py --lang en`.
- Arquivos gerados:
  - `icon_512.png`: ícone do jogo, sem texto (o Roblox já
    mostra o nome ao lado).
  - `thumb_mining.jpg`: 1920×1080, mineração e pets.
  - `thumb_forge.jpg`: 1920×1080, a Forja das Palavras e as 46 raridades.

## 2. Enviar para o Roblox (Open Cloud)

1. Crie uma API key em <https://create.roblox.com/dashboard/credentials>:
   - API System **Assets**, com permissões `asset:read` e `asset:write`
   - opcionalmente `legacy-asset:manage`, para resolver o id da imagem dentro
     de um Decal
2. Crie `tools/.env`. Esse arquivo está no `.gitignore` e **nunca** vai para o git.

   ```env
   ROBLOX_API_KEY=coloque_sua_chave_aqui
   ROBLOX_CREATOR_ID=123456789
   ROBLOX_CREATOR_TYPE=user   # ou group
   ```

3. Rode:

   ```bash
   python3 tools/upload_assets.py --dry-run   # lista o que seria enviado (114 arquivos)
   python3 tools/upload_assets.py             # envia e gera src/shared/AssetIds.luau
   ```

   No Windows, use `python` (ou `py`) no lugar de `python3`: o `python3`
   costuma abrir o atalho da Microsoft Store. O `.env` pode ser salvo em
   UTF-8, UTF-8 com BOM ou UTF-16 (o padrão do `>` no PowerShell 5.1).

O script sobe PNGs como `Decal` e OGGs como `Audio`. Depois, ele:

- acompanha cada *Operation* até ela terminar;
- guarda um hash por arquivo em `build/asset_cache.json`, então rodar de novo
  só envia o que mudou;
- reescreve `src/shared/AssetIds.luau`. Faça commit desse arquivo.

Sem ids, o jogo continua 100 % jogável:

- materiais nativos no lugar das texturas;
- emoji ou letras no lugar dos ícones;
- silêncio no lugar do áudio.

Os testes cobrem os dois cenários, sem ids e com todos os 114 ids.

> O Roblox modera todo upload. Áudios podem levar alguns minutos para serem
> aprovados, e há uma cota mensal de uploads de áudio por conta.

O ícone e as thumbnails são enviados manualmente, em
**Creator Dashboard → seu jogo → Places → Thumbnails / Icon**.

Referências:

- [Usage guide: Assets](https://create.roblox.com/docs/cloud/guides/usage-assets)
- [Assets API v1](https://create.roblox.com/docs/reference/cloud/assets/v1)
