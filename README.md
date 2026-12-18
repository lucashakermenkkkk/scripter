# ⛏️ Pixel Mines 🐾

Simulador de mineração com coleção de pets, em estilo **clássico de plástico com studs** para
Roblox. Você minera ilhas de blocos, choca ovos e evolui pets. Depois, com as
letras que encontra, tenta forjar a palavra de 46 letras:
**pneumoultramicroscopicossilicovulcanoconiótico**.

![arte](docs/img/art.jpg)

> Só **uma pessoa** no jogo inteiro pode forjar a palavra exata. Essa pessoa
> ganha o pet secreto *Pneumoultramicroscopicossilicovulcanoconiótico*:
> multiplicador de **10^46 em todos os status**, impossível de trocar, vender
> ou fundir. Os demais jogadores chegam perto e ganham uma das outras
> **45 raridades gregas**.

## Destaques

| | |
| --- | --- |
| 🌍 **Hub + 8 ilhas** | Prado, Dunas, Gelo, Magma, Cosmos, Cristal, Olimpo e Apeiron; o Hub tem o Templo de Rebirth com os ovos especiais |
| 💎 **48 minérios** | 6 por ilha, incluindo 1 secreto; mineração cooperativa |
| 🐾 **89 pets** em **14 ovos** | 8 de mundo, 1 de gemas e 5 de rebirth (2, 5, 10, 20 e 46 rebirths) |
| 🔤 **Forja das Palavras** | Proximidade com a palavra (distância de edição) define o nível de 1 a 45. O nível 46 é único no jogo |
| 🏛️ **46 raridades gregas** | Alpha → Omega → letras arcaicas → deuses → primordiais → **Apeiron** |
| ♻️ **Rebirth** | +0,5× de ganhos por rebirth, novos ovos e pontos de habilidade |
| 🌳 **Árvore de habilidades** | 17 nós em 5 ramos (mineração, riqueza, pets, forja e secreto), comprados com pontos de rebirth |
| 🔢 **Segredos do 46** | 46 runas, minuto :46, venda de 46 minérios ×4,6, 46 choques, 46 inscrições… |
| 💰 **Monetização ética** | 8 game passes e 8 produtos, chances sempre visíveis, PolicyService respeitado |
| 🎨 **100 % original** | Texturas, ícones, músicas e efeitos gerados por script. Arte-chave sem texto, gerada por IA |

## Como rodar

```bash
rokit install                    # Rojo 7.8, Selene, StyLua, Lune (versões em rokit.toml)
rojo serve                       # e conecte o plugin Rojo no Roblox Studio
# ou gere um arquivo de place:
rojo build default.project.json -o build/PixelMines.rbxlx
```

No Studio, ative **Game Settings → Security → Enable Studio Access to API
Services** para o DataStore funcionar. Sem isso, o jogo roda com dados em
memória e avisa no Output.

### Qualidade

```bash
stylua --check src tests   # formatação
selene src                 # lint (padrão Roblox)
lune run tests/run         # 96 testes: lógica pura, servidor e cliente simulados, z-fighting, malhas
```

A suíte do Lune sobe **o jogo inteiro sem o Studio**:

- constrói o mapa (cerca de 6.600 partes);
- conecta jogadores;
- abre todas as telas, minera, choca, equipa, forja, faz rebirth e compra;
- falha se aparecer qualquer erro de script.

O CI (`.github/workflows/ci.yml`) roda tudo isso e publica o `.rbxlx` como
artefato.

### Comandos de admin (QA)

No Studio, todo jogador é admin. Em servidores ao vivo, só o dono e quem
estiver em `ADMIN_IDS` (`src/server/Systems/AdminService.luau`). O botão
**ADMIN** no HUD abre atalhos para os comandos:

| Comando | Efeito |
| --- | --- |
| `coins N`, `gems N` | dá moedas ou gemas |
| `rebirths N` | define o número de rebirths |
| `letters [palavra]` | dá as letras da palavra (padrão: a palavra-alvo) |
| `pet id tier nível` | cria um pet |
| `unlockall` | libera todos os mundos |
| `tp zona` | teleporta |
| `event id` | inicia um evento |
| `simulate passe` | simula uma compra (somente no Studio) |
| `reset` | zera seus dados (somente no Studio) |
| `resetunique` | libera o pet único de novo (somente no Studio) |

## Estrutura

```text
src/
  shared/   → ReplicatedStorage.Shared
    Config/      dados do jogo (mundos, minérios, pets, ovos, raridades, forja, árvore, loja, segredos)
    Util/        Formulas (toda a matemática, pura e testada), NumberFormat, Signal, ProfileSchema
    Models/      construtores voxel (pets, ovos, picaretas, minérios)
    Net.luau     definição única dos remotes
    AssetIds.luau  ids enviados ao Roblox (gerado por tools/upload_assets.py)
  server/   → ServerScriptService.Server
    Systems/     21 serviços (dados, economia, mineração, pets, ovos, forja, rebirth, habilidades, …)
    World/       gerador procedural do mapa e estruturas
  client/   → StarterPlayerScripts.Client
    Controllers/ HUD, mineração, pets, mundo, efeitos, áudio, tutorial, notificações
    UI/          kit retrô, janelas, ícones, revelação de ovos, 13 telas
tests/      Lune: specs + engine que simula o Roblox
tools/      geradores de assets (texturas, céus, ícones, áudio, arte) e upload Open Cloud
assets/     arquivos gerados (51 texturas, 12 faces de céu, 20 ícones, 28 áudios, ícone e thumbnails)
docs/       design, monetização, segredos, assets e lançamento
```

## Documentação

- [docs/GDD.md](docs/GDD.md): documento de design completo
- [docs/MONETIZACAO.md](docs/MONETIZACAO.md): passes, produtos, preços e ética
- [docs/SEGREDOS_46.md](docs/SEGREDOS_46.md): todos os segredos. ⚠️ Contém spoilers
- [docs/ASSETS.md](docs/ASSETS.md): pipeline de texturas, áudio, arte e upload
- [docs/MODELOS_3D.md](docs/MODELOS_3D.md): pets, picaretas e ovos modelados no Blender
- [docs/LANCAMENTO.md](docs/LANCAMENTO.md): checklist de publicação, live-ops e histórico das etapas

## Créditos e licenças

- Código, texturas, ícones, músicas e efeitos: originais deste projeto.
- Arte-chave do ícone e das thumbnails: gerada com Higgsfield (sem texto). O
  título é aplicado por `tools/build_art.py`.
- Fonte [Press Start 2P](https://fonts.google.com/specimen/Press+Start+2P),
  de CodeMan38, sob SIL Open Font License. Ela é baixada na hora do build e não
  fica versionada.
