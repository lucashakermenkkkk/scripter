# Modelos 3D (Blender)

Pets, picaretas e ovos têm duas versões:

- **Voxel**: montada com blocos em `src/shared/Models/*Models.luau`. Funciona
  sempre e serve de reserva.
- **Malha 3D**: estilo "brinquedo de vinil", gerada no **Blender** por
  `tools/blender/build_models.py`. Tem cantos arredondados, olhos esféricos com
  brilho, chifres curvos, asas com membrana ou penas em leque, auréola e coroa
  de verdade.

O jogo usa a malha quando ela já foi carregada. Até lá, ou se nada tiver sido
enviado, usa o voxel. Nada quebra em nenhum dos dois casos.

![pets](img/models_pets.jpg)
![picaretas e ovos](img/models_items.jpg)

| Tipo | Quantidade | Arquivos |
| --- | --- | --- |
| Pets (9 arquétipos + 15 tipos de acessório) | 89 | `assets/models/pet_<id>.fbx` |
| Picaretas (uma forma por tier) | 13 | `assets/models/pick_<tier>.fbx` |
| Ovos (um padrão por mundo e por ovo de rebirth) | 14 | `assets/models/egg_<id>.fbx` |

## Como funciona

1. **Mesmos dados do jogo.** O `lune run tools/dump_config` exporta cores,
   arquétipos e acessórios de cada pet (`ears`, `tail`, `wings`, `horns`,
   `crown`, `halo`, `antenna`, `helmet`, `mane`, `pincers`…), além das
   picaretas e dos ovos.
2. **Mesmas proporções.** Cada arquétipo no Blender segue a planta do voxel
   (mesmas posições e tamanhos, em studs), então a malha ocupa exatamente o
   mesmo espaço.
3. **Cores por papel.** Cada modelo é dividido em uma malha por papel de cor:
   - pets: `primary`, `secondary`, `accent`, `glowAccent`, `eye`, `white`,
     `ink`, `gold`, `halo`;
   - picaretas: `handle`, `grip`, `head`, `headDark`, `glow`, `gem`, `metal`;
   - ovos: `shell`, `spots`, `glow`, `gold`.

   O jogo pinta cada MeshPart pelo nome. Isso mantém os tiers **Dourado** e
   **Arco-íris**, o neon das raridades altas e as cores de cada pet, com uma só
   malha por pet.
4. **Encaixe automático.** `src/shared/Config/MeshInfo.luau` (gerado) guarda o
   tamanho e o centro de cada modelo. O `MeshLibrary.fit` reescala e posiciona a
   malha importada para bater com esses números, qualquer que seja a unidade
   que o importador do Roblox usar.
5. **Eixos.** A modelagem é feita direto nas coordenadas do Roblox (Y para cima,
   frente = -Z) e convertida para o Blender só na exportação. O exportador FBX
   padrão (`-Z forward`, `Y up`) devolve as mesmas coordenadas.

## Gerar

```bash
uv venv -p python3.13 .blendenv
uv pip install --python .blendenv bpy==5.3.1 pillow   # Blender como módulo Python
lune run tools/dump_config
.blendenv/bin/python tools/blender/build_models.py           # FBX + MeshInfo + prévias
.blendenv/bin/python tools/blender/build_models.py --only pet_fox,pick_3 --no-render
```

A geração completa leva cerca de 40 s: 116 FBX e as duas prévias renderizadas
em Cycles.

## Enviar e carregar no jogo

1. Rode `python3 tools/upload_assets.py`. Ele envia `assets/models/*.fbx` como
   assets do tipo **Model**, junto com texturas, ícones e áudio, e grava os ids
   em `AssetIds.models`.
2. Ao iniciar, o servidor (`MeshService`) carrega todos os modelos **em
   paralelo** com `InsertService:LoadAsset`, sem travar nada, e coloca em
   `ReplicatedStorage.Meshes`.
3. Quando os modelos chegam:
   - os ovos das bancas trocam para a malha;
   - a picareta na mão é refeita;
   - os pets que seguem os jogadores e os ícones das telas se atualizam
     sozinhos.

> O `InsertService:LoadAsset` só carrega assets do **dono da experiência**.
> Envie com o mesmo usuário ou grupo dono do jogo (`ROBLOX_CREATOR_ID` e
> `ROBLOX_CREATOR_TYPE`).

## Conferir no Studio (uma vez)

Depois do primeiro upload, dê Play e confira se os pets olham para a mesma
direção que a versão voxel. Os olhos devem ficar virados para a frente do
personagem.

Se aparecerem de costas, mude `MeshLibrary.YAW = math.pi` em
`src/shared/Models/MeshLibrary.luau`. Isso gira todas as malhas de uma vez.

## Testes

`tests/specs/Meshes.spec.luau` cobre o caminho das malhas com modelos falsos:

- encaixe pelo MeshInfo e pintura por papel, incluindo o Dourado;
- solda das peças;
- picareta com Handle invisível;
- carregamento com falha que só gera aviso;
- troca dos ovos nas bancas, preservando a animação;
- volta para o voxel quando a malha some.
