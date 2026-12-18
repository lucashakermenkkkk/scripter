# 🚀 Lançamento, live-ops e histórico

## 1. Checklist de publicação

### No Studio

- [ ] `rojo build default.project.json -o build/PixelMines.rbxlx` e abrir o
      arquivo no Studio. Outra opção é usar `rojo serve` com o plugin.
- [ ] **File → Publish to Roblox** (criar a experiência).
- [ ] **Game Settings → Security**:
  - [ ] *Enable Studio Access to API Services*
  - [ ] *Allow HTTP Requests* não é necessário
- [ ] Jogar uma sessão completa com 2 jogadores (**Test → Clients and Servers**):
  - [ ] minerar, vender, comprar, chocar, equipar
  - [ ] forjar (comando `letters`)
  - [ ] rebirth (comando `rebirths 5`)
  - [ ] sair e voltar: os dados devem persistir

### Assets

- [ ] Criar a API key Open Cloud e preencher `tools/.env`. Ver [ASSETS.md](ASSETS.md).
- [ ] Rodar `python3 tools/upload_assets.py` e commitar `src/shared/AssetIds.luau`.
- [ ] Esperar a moderação dos áudios. Conferir que as músicas tocam em cada zona.
- [ ] Conferir no Play que os pets 3D (Blender) olham para a frente. Se não, use
      `MeshLibrary.YAW`. Ver [MODELOS_3D.md](MODELOS_3D.md).
- [ ] Enviar `assets/art/icon_512.png` como ícone.
- [ ] Enviar `thumb_mining.jpg` e `thumb_forge.jpg` como thumbnails.

### Monetização

- [ ] Criar os 8 passes e os 8 produtos em **Monetization**, com os preços de
      [MONETIZACAO.md](MONETIZACAO.md).
- [ ] Colocar os ids em `src/shared/Config/Shop.luau`.
- [ ] Criar o grupo e colocar o id em `Shop.GROUP_ID` (+10 % moedas para membros).
- [ ] Adicionar o seu UserId em `ADMIN_IDS` (`AdminService.luau`) para QA ao vivo.

### Página do jogo

- [ ] **Título:** `⛏️ Pixel Mines 🐾 [THE WORD]`
- [ ] **Descrição** (PT/EN): o loop, os pets, A Palavra (sem revelar segredos)
      e os códigos `RELEASE` e `PIXEL`.
- [ ] **Gênero:** Simulator. **Classificação de maturidade:** questionário
      (sem violência, sem chat de voz).
- [ ] **Dispositivos:** celular, tablet, PC e console.
- [ ] **Servidores:** máximo de 12 jogadores. Isso deixa o servidor cheio de
      pets e anúncios sem pesar no celular.

### Pós-lançamento (primeiras 48 h)

- [ ] **Analytics → Funnels:** acompanhar o funil de onboarding (os 7 passos do tutorial)
      e a queda em cada passo.
- [ ] **Economy:** conferir as fontes e os gastos de gemas e moedas.
      Ajustar `Ores.luau` e `Tools.luau` se um mundo estiver lento demais.
- [ ] **Errors:** checar o Error Report (**Creator Dashboard → Analytics → Errors**).

## 2. Divulgação

- **Gancho viral:** "Só UMA pessoa no Roblox pode ter este pet."
  - Vídeos curtos mostrando a Forja e a barra de proximidade subindo.
  - "Quem vai ser o primeiro?"
- **Monumento vazio no Hub:** ele cria curiosidade até alguém forjar a
  palavra. Depois vira um marco ("FORGED BY …").
- **Comunidade (Discord):**
  - canal de caça às runas (as posições são fixas, então dá para fazer mapa);
  - dicas de segredos;
  - códigos novos a cada marco de likes: 1K, 5K, 10K, 46K.
- **Anúncios Roblox (Sponsored):** usar `thumb_mining.jpg`. Ele mostra o loop
  com pets fofos, o que funciona melhor para o público de 8 a 16 anos.

## 3. Calendário de live-ops (sugestão)

| Semana | Atualização |
| --- | --- |
| 1 | Correções e ajuste de economia; código `MINES` |
| 2 | **Ovo de evento** por tempo limitado (pets cosméticos novos) + passe de temporada |
| 3 | Missões semanais; placar "mais rebirths da semana" |
| 4 | Ilha 9 (novo bioma, 6 minérios e 1 ovo); código novo |
| 6 | **Evento "Hora 46"**: sorte ×4,6 por 46 minutos em horário marcado |
| 8 | Trocas entre jogadores (pets normais; o único e o Rune Warden continuam soulbound) |
| contínuo | Eventos de servidor a cada 12 minutos já vêm no jogo |

## 4. Histórico de desenvolvimento (etapas)

| Etapa | Commit | Entrega |
| --- | --- | --- |
| 0 | `b56f140` | Pesquisa de mercado e GDD |
| 1 | `e477614` | Toolchain: Rojo, Selene, StyLua, Lune e CI no GitHub Actions |
| 2 | `6fa340b` | Conteúdo inicial em config e fórmulas puras testadas |
| 2b | `a50f227` | Forja das Palavras, 46 raridades gregas, árvore de habilidades, ovos de rebirth, 8 mundos, segredos do 46 |
| 3 | `c611343` | Núcleo do servidor: rede validada, rate limit, DataService com session lock, recibos idempotentes |
| 4 | `80adca4` | Mundo procedural: Hub + 8 ilhas voxel, cerca de 6.600 partes |
| 5–8 | `3b8106a` | 21 sistemas de gameplay: mineração, pets, ovos, forja, rebirth, habilidades, missões, recompensas, eventos, segredos, admin |
| 9 | `e584dc9` | Cliente: UI retrô, HUD, 13 telas, mineração, pets seguidores, VFX, tutorial, áudio |
| 10 | `f9b5e13` | Assets originais: 66 texturas, 20 ícones, 28 áudios chiptune, arte-chave, upload Open Cloud |
| 11–12 | 515db91 | QA final, tag VIP no chat, documentação completa |

### Como o projeto foi validado

O jogo não pode ser aberto no Studio dentro do ambiente de desenvolvimento.
Por isso, toda a validação é feita com o **Lune**, que reproduz o motor do
Roblox (`tests/lib/Engine.luau`):

- instâncias reais do formato Roblox, com propriedades checadas contra o banco
  de reflexão (um erro de digitação em propriedade quebra o teste);
- remotes, sinais, atributos, `task`, TweenService, CollectionService,
  ProximityPromptService e uma câmera falsa;
- o servidor real (`src/server`) e o cliente real (`src/client`) rodando lado a
  lado, com jogadores que entram, mineram, abrem todas as telas, clicam em
  botões, chocam ovos, forjam, fazem rebirth e saem;
- qualquer erro em thread ou handler é registrado e reprova o teste.

Resultado atual: **96 testes passando**, 0 de z-fighting, 0 avisos do Selene e build do Rojo OK.

### Ferramentas e sites usados

| Ferramenta | Uso |
| --- | --- |
| Rojo 7.8, Selene, StyLua, Lune | build, lint, formatação e simulação/testes |
| Python + Pillow + numpy | geração das texturas, ícones e composição da arte |
| numpy + ffmpeg (libvorbis) | síntese e codificação do áudio chiptune |
| Higgsfield | arte-chave do ícone e das thumbnails, gerada sem texto |
| Google Fonts (Press Start 2P, OFL) | fonte pixel do título |
| Roblox Open Cloud | upload automatizado de assets |
| GitHub + GitHub Actions | versionamento por etapa e CI |
