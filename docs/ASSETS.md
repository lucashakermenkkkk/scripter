# Pipeline de assets

Todo asset do Pixel Mines é **original** e gerado por script, então qualquer um
pode refazer, ajustar e reenviar tudo com poucos comandos. Nada depende de
pacotes da Toolbox nem de marcas de terceiros.

| Tipo | Quantidade | Ferramenta | Saída |
| --- | --- | --- | --- |
| Texturas de minério 16×16 (×16 = 256 px) | 48 | `tools/build_textures.py` | `assets/textures/ore_*` |
| Studs, inlets e estrela do spawn (256 px, suaves) | 3 | `tools/build_textures.py` | `assets/textures/` |
| Skyboxes "sunset" e "night" (6 faces de 512 px) | 12 | `tools/build_sky.py` | `assets/skies/` |
| Ícones de UI 32×32 (×8 = 256 px) | 20 | `tools/build_icons.py` | `assets/images/` |
| Efeitos sonoros chiptune | 19 | `tools/build_audio.py` | `assets/audio/sfx_*.ogg` |
| Músicas em loop (1 por zona) | 9 | `tools/build_audio.py` | `assets/audio/music_*.ogg` |
| Ícone do jogo e thumbnails | 1 + 2 | Higgsfield + `tools/build_art.py` | `assets/art/` |

![texturas](img/textures.png)
![céus](img/skies.png)
![ícones](img/icons.png)
![arte](img/art.jpg)

## 1. Gerar

```bash
lune run tools/dump_config      # exporta mundos, minérios e pets para build/config.json
python3 tools/build_textures.py # precisa de Pillow e numpy
python3 tools/build_sky.py      # numpy + Pillow, cerca de 45 s
python3 tools/build_icons.py
python3 tools/build_audio.py    # precisa de ffmpeg com libvorbis
python3 tools/build_art.py      # título em fonte pixel sobre a arte de assets/art/raw
```

Os scripts são determinísticos: rodar de novo produz os mesmos arquivos.

### Texturas

- O mapa usa o visual clássico de plástico com studs (2007-2008): cores
  BrickColor (`Worlds.PALETTE`), topo com studs e laterais lisas.
- As texturas são **overlays RGBA**: a cor da `Part` aparece por baixo, então
  um mesmo arquivo serve para qualquer cor.
- `studs.png` e `inlet.png` têm 2×2 studs por tile (`StudsPerTileU/V = 2`).
  São desenhados 4× maiores e reduzidos, então as bordas saem suaves, com luz
  em cima à esquerda e sombra embaixo à direita.
  - `Voxel.studs` aplica `studs` no topo e `inlet` embaixo, com as superfícies
    lisas. É o caminho que a Roblox recomenda.
  - Sem os ids enviados, usa `SurfaceType.Studs/Inlet` como reserva.
- `spawn_star.png` é a marca própria do spawn: uma estrela preta de 10 pontas
  num anel. Sem o id, o spawn ganha uma estrela de 8 pontas feita de peças.
- Os minérios (`ore_<id>`) continuam em pixel art 16×16, ampliados ×16 com
  *nearest neighbour* para continuarem nítidos com o filtro bilinear do
  Roblox. Eles ganham mais veios, aglomerados e pixels arco-íris conforme a
  raridade sobe.
- Todas emendam sem costura (tileable). Isso foi conferido em `docs/img/textures.png`.

### Céus

- Cada pixel vem da sua direção 3D. Por isso as faces emendam sem costura.
- A orientação das faces foi medida no Studio com faces de teste rotuladas:
  - olhando para −Z aparece `Ft`, para +Z `Bk`, para +X `Lf` e para −X `Rt`;
  - o topo da imagem de `Up` aponta para +X, e o de `Dn` para −X.
- `sunset`: zênite vermelho escuro, horizonte laranja e amarelo, nuvens fbm
  densas e avermelhadas e um brilho na direção do sol às 17h36
  (`ClockTime 17.6`).
- `night`: violeta escuro com estrelas e uma nebulosa leve. É usado no Cosmic
  Void e no Apeiron Rift.
- O `WorldController` monta um `Sky` por zona a partir de `AssetIds.skies`.
  Sem os ids, uma `Atmosphere` avermelhada (`Color 255,120,60`,
  `Decay 120,20,10`, `Density 0.3`) pinta o pôr do sol.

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
   python3 tools/upload_assets.py --dry-run   # lista o que seria enviado (111 arquivos)
   python3 tools/upload_assets.py             # envia e gera src/shared/AssetIds.luau
   ```

   No Windows, use `python` (ou `py`) no lugar de `python3`: o `python3`
   costuma abrir o atalho da Microsoft Store. O `.env` pode ser salvo em
   UTF-8, UTF-8 com BOM ou UTF-16 (o padrão do `>` no PowerShell 5.1).

O script sobe PNGs (texturas, ícones e céus) como `Decal` e OGGs como `Audio`.
Depois, ele:

- acompanha cada *Operation* até ela terminar;
- guarda um hash por arquivo em `build/asset_cache.json`, então rodar de novo
  só envia o que mudou;
- reescreve `src/shared/AssetIds.luau`. Faça commit desse arquivo.

Sem ids, o jogo continua 100 % jogável:

- studs nativos (`SurfaceType`) no lugar das texturas de studs;
- `Atmosphere` avermelhada no lugar do skybox;
- emoji ou letras no lugar dos ícones;
- silêncio no lugar do áudio.

Os testes do mapa cobrem os dois cenários: sem ids e com ids nas texturas de
studs, no decal do spawn e nos céus (`Shim.isolated` em `tests/lib/RobloxShim.luau`).

> O Roblox modera todo upload. Áudios podem levar alguns minutos para serem
> aprovados, e há uma cota mensal de uploads de áudio por conta.

O ícone e as thumbnails são enviados manualmente, em
**Creator Dashboard → seu jogo → Places → Thumbnails / Icon**.

Referências:

- [Usage guide: Assets](https://create.roblox.com/docs/cloud/guides/usage-assets)
- [Assets API v1](https://create.roblox.com/docs/reference/cloud/assets/v1)
