# Tarefas para o Claude Code local (Windows + Roblox Studio)

Este é o roteiro completo para o Claude Code rodando no PC do dono do
projeto. Esse ambiente tem acesso ao **Roblox Studio** pelo MCP `Roblox_Studio`
(arquivo `.mcp.json`).

Faça **todas as partes, na ordem**. Ao terminar cada parte:

1. Rode as checagens da Parte 10.
2. Faça um commit no branch `claude/loving-gauss-aux7jh`.
3. Dê `git push`.

Não abra pull request.

## Regras do projeto

- **Idioma:** responda e documente em português (PT-BR).
- **Assets próprios:** todo asset é original, gerado por script ou no Blender.
- **Sem marcas de terceiros:**
  - nada de logo, nome ou estilo copiado de outros jogos ou marcas;
  - nada de decal ou logo do Roblox;
  - o visual "Roblox clássico" é feito com recursos próprios.
- **Segredos:** a API key do Open Cloud fica só em `tools/.env`, que está no
  `.gitignore`. Nunca coloque a chave no chat, no código ou em commits.
- **Fallback:** o jogo precisa continuar 100 % jogável sem nenhum asset enviado:
  - voxel no lugar das malhas;
  - emoji no lugar dos ícones;
  - silêncio no lugar dos sons.
- **Desempenho:** tudo que for efeito respeita a opção **Low Graphics**
  (`profile.settings.lowGraphics`) e roda bem no celular:
  - pool de objetos;
  - limite de partículas;
  - culling por distância.
- **Validação headless:** a validação sem Studio é feita no Lune
  (`tests/lib/Engine.luau` simula o Roblox). Toda lógica nova tem teste.

---

## Parte 0: ferramentas no Windows

1. `git pull` no branch `claude/loving-gauss-aux7jh`.
2. Instale a toolchain:
   - `rokit install`. Ele instala Rojo, Selene, StyLua e Lune pelo `rokit.toml`.
     Se o Rokit não existir, instale-o antes.
   - Para os geradores de assets:

     ```bat
     winget install -e --id Python.Python.3.13
     winget install -e --id Gyan.FFmpeg
     py -3.13 -m pip install numpy pillow
     ```

   - Blender como módulo, opcional, para regenerar modelos e ícones 3D:

     ```bat
     py -3.13 -m venv .blendenv
     .blendenv\Scripts\pip install bpy==5.3.1 pillow
     ```

3. Rode as checagens da Parte 10 uma vez. Tudo deve passar antes de você mudar
   qualquer coisa.

## Parte 1: montar o jogo no Studio

1. Rode `rojo serve` e conecte o plugin Rojo no Studio. Se preferir, use
   `rojo build default.project.json -o build/PixelMines.rbxlx` e abra o arquivo.
2. Confira que a árvore bate com o `default.project.json`:
   - `ReplicatedStorage.Shared`
   - `ServerScriptService.Server`
   - `StarterPlayerScripts.Client`
3. Em **Game Settings**:
   - **Security → Enable Studio Access to API Services**;
   - **Avatar → R6**, para o corpo de bloco clássico.
4. Pelo MCP, aperte Play e confira:
   - se o mapa é gerado (Hub + 8 ilhas);
   - se o **Output** fica sem erros.

   Corrija qualquer erro antes de seguir.

## Parte 2: visual "Roblox clássico" (se ainda não foi feito)

A referência é o Roblox de 2007/2008:

- baseplate cinza com studs;
- muretas verdes e azuis;
- torres verdes;
- água azul;
- spawn amarelo com estrela preta própria;
- céu vermelho/laranja de pôr do sol;
- plástico com cores primárias e iluminação dura.

O que fazer:

1. **Studs.** Textura própria `studs.png` (2×2 studs, overlay RGBA suave) no
   Top e `inlet.png` no Bottom. Crie em `tools/build_textures.py` e aplique em
   `Voxel.block`. Use o `SurfaceType.Studs` só como reserva enquanto a textura
   não for enviada.
2. **Céu.** `tools/build_sky.py` gera skyboxes procedurais de 6 faces:
   - "sunset" vermelho com nuvens;
   - "night" para as zonas cosmic e apeiron.

   Grupo `skies` no `upload_assets.py`. O `WorldController` aplica o Sky por
   zona.
3. **Paleta.** Cores BrickColor clássicas em `Worlds.luau`: Medium stone grey,
   Bright green, Bright blue, Bright yellow, Bright red etc.
4. **Hub.** Refaça no estilo da referência sem mudar as posições de gameplay:
   anchors, portais, forja e runas.
5. **Iluminação.**
   - Lighting: ShadowMap, ClockTime perto de 17.6, EnvironmentDiffuse e
     Specular em 0, Ambient médio.
   - Bloom e ColorCorrection discretos.
6. **Validação.** O teste de z-fighting (`lune run tools/zfight`) precisa
   continuar em **0**.

## Parte 3: enviar assets e ligar as malhas 3D

1. Crie `tools/.env`:

   ```env
   ROBLOX_API_KEY=...
   ROBLOX_CREATOR_ID=...
   ROBLOX_CREATOR_TYPE=user
   ```

   - A key precisa de `asset:read`, `asset:write` e, opcionalmente,
     `legacy-asset:manage`.
   - O criador tem que ser **o mesmo dono do jogo**. O `InsertService` só
     carrega modelos do dono.
   - Peça ao usuário para criar esse arquivo. **Não peça a chave no chat.**
2. Rode `python tools/upload_assets.py --dry-run`. Ele deve listar cerca de 230
   arquivos.
3. Rode `python tools/upload_assets.py`.
4. Faça commit de `src/shared/AssetIds.luau`.
5. Dê Play e confira:
   - pets, picaretas e ovos em 3D. Ver `docs/MODELOS_3D.md`;
   - que os pets olham para a frente. Se estiverem de costas, use
     `MeshLibrary.YAW = math.pi`;
   - texturas nas ilhas;
   - ícones no HUD;
   - música e efeitos sonoros. Os áudios podem levar alguns minutos na
     moderação.

## Parte 4: trilha sonora variada

O jogo hoje tem 1 música por zona (`tools/build_audio.py`, chiptune
procedural determinístico).

### 4.1 Gerar mais música

Amplie o `tools/build_audio.py` com estas faixas:

- **3 variações por zona** (`music_<zona>_1`, `_2`, `_3`):
  - 1: exploração calma;
  - 2: mineração animada;
  - 3: ambiente/noturna.

  Mude progressão, BPM (±15 %), timbre, groove de bateria e tonalidade. Faça
  loops de 40 a 70 s com intro e fim que emendam.
- **Músicas de evento:**
  - `music_event_meteor`
  - `music_event_golden`
  - `music_event_gemrush`
  - `music_event_lucky`
- **Músicas de tela e momento:**
  - `music_shop`, para menus de loja;
  - `music_forge`, mística, para a Forja;
  - `music_rebirth`, curta e épica;
  - `music_theword`, hino triunfal para quando alguém forja A Palavra.
- **Stingers curtos** (2 a 4 s):
  - `stinger_rebirth`
  - `stinger_legendary`
  - `stinger_secret`
  - `stinger_unlock`
  - `stinger_quest`
- **Instrumentos novos:**
  - sino FM;
  - pulso com sweep de duty;
  - baixo com slide;
  - arpejos de 3 e 4 notas;
  - viradas de bateria;
  - eco estéreo opcional.

  Continue 100 % sintetizado e determinístico.

### 4.2 Tocar a música certa

No `AudioController`:

- **Playlist por zona:** embaralha sem repetir a última e faz crossfade de 2 s
  ao trocar de faixa ou de zona.
- **Eventos:** durante um evento de servidor (`ServerState`), a música do evento
  entra no lugar e volta depois.
- **Ducking:** a música abaixa durante a revelação de ovos raros e os stingers.
- **Fallback:** sem id, fica em silêncio.
- **Teste:** a lógica de playlist e escolha de faixa vira uma função pura
  testada no Lune (não repete, respeita evento e zona).

## Parte 5: animações de mineração

Hoje só a Grip da ferramenta gira (`MiningController.swingTool`). Faça o golpe
ter peso:

1. **Golpe do personagem**
   - Animação procedural no cliente via Motor6D:
     - R6: `Right Shoulder` / `Left Shoulder` / `RootJoint`;
     - R15: os equivalentes.
   - Fases: preparo → golpe → recuperação, com duração presa a
     `stats.swingRate`.
   - Tronco inclina um pouco. Restaure os C0 originais no fim.
   - Funciona em R6 e R15.
2. **Rastro da picareta:** `Trail` entre 2 Attachments na cabeça da picareta,
   só durante o golpe. A cor vem do tier, e os tiers `glow` brilham mais.
3. **Impacto**
   - Hit-stop de cerca de 40 ms: micro-zoom ou pausa da animação.
   - Squash & stretch no minério, só visual no cliente.
   - Faíscas (ParticleEmitter em burst) na cor do minério, no ponto de impacto.
   - Lascas voxel (já existem em `EffectsController.debris`).
4. **Rachaduras:** texturas `crack_1..3` (66 %, 33 %, 10 % de HP), geradas em
   `build_textures.py` e aplicadas no minério conforme o HP.
5. **Combo:** golpes seguidos em menos de 1,2 s mostram "COMBO x2, x3…" com
   pitch subindo no som.
   - Críticos: tremor de câmera, texto grande e flash.
   - Teste a lógica do combo.
6. **Quebra**
   - Explosão maior: anel de choque, flash de luz e pedaços.
   - O ícone do minério voa até a barra da mochila no HUD, e a barra pulsa.

## Parte 6: venda com moedas voando até o ícone de moedas

Hoje o `EffectsController.coinShower` joga emojis para uma posição fixa. Troque
por uma animação de verdade:

1. **Alvo e origem**
   - Exponha `HudController.coinTarget()`, que devolve o centro em tela do
     ícone de moedas do HUD (`AbsolutePosition + AbsoluteSize / 2`). Faça o
     mesmo para gemas e para a mochila.
   - A origem é a posição do personagem (ou da placa SELL) na tela, via
     `Camera:WorldToViewportPoint`.
2. **Trajeto de cada moeda**
   - Use o ícone `icon_coin`, com emoji como reserva.
   - Burst: as moedas espalham em leque por 0,15 a 0,2 s.
   - Depois voam por uma curva Bézier quadrática até o alvo, com atraso de
     cerca de 0,03 s entre elas.
   - Giram e encolhem perto do alvo.
   - Quantidade: `clamp(log10(moedas) * 3, 6, 24)`, ou no máximo 8 com Low
     Graphics. Vira uma função pura e testada.
3. **Chegada de cada moeda**
   - O ícone/pill do HUD pulsa (UIScale 1 → 1,18 → 1).
   - Toca um "tick" com pitch subindo.
   - Aparece um brilho no ícone.
   - O contador sobe **sincronizado** com as chegadas, até o valor final.
4. **Vendas especiais**
   - Venda de 46 (sorte): moedas arco-íris e um "x4.6" grande.
   - Jackpot: chuva dourada na tela inteira e moedas maiores.
5. **Implementação:** um sistema único de "partículas de UI" com pool de
   ImageLabels, animado num só `RenderStepped`. Nada de um tween por moeda.
6. **Mesmo efeito em outros lugares**
   - Gemas que caem → ícone de gemas.
   - Letras → botão da Forja.
   - Minérios → barra da mochila.

## Parte 7: ícones melhores

1. **Ícones 3D renderizados**
   - Adicione o modo `--icons` no `tools/blender/build_models.py`: renderiza
     cada pet, ovo e picareta em 256×256 com fundo transparente.
     - Vista 3/4, luz de recorte, sombra suave e contorno escuro de 2 px
       (pós-processo no Pillow).
     - Saída: `assets/images/pet_<id>.png`, `egg_<id>.png`, `pick_<tier>.png`.
   - O `Icons.pet` / `Icons.egg` usa ImageLabel quando houver id; isso é mais
     leve que ViewportFrame no celular. Sem id, usa o viewport atual.
2. **Ícones de UI**
   - Refaça o `tools/build_icons.py` em 64×64 com sombreado em degraus,
     highlight, contorno grosso e brilho, mantendo os nomes atuais.
   - Adicione `icon_trophy`, `icon_star`, `icon_lock`, `icon_check`,
     `icon_letters`, `icon_fire` e `icon_crown`.
3. **Molduras por raridade**
   - 6 faixas: clássico, arcaico, olimpiano, primordial, Apeiron, único.
   - Moldura e fundo próprios, com brilho animado (UIGradient girando) nas
     faixas altas.

## Parte 8: tudo com muitos efeitos e chamativo

Sempre com pool, limites e Low Graphics. Meta: no máximo cerca de 300
partículas ativas no celular.

- **UI**
  - Botões com hover e clique "elásticos".
  - Brilho que passa (UIGradient animado) nos botões principais.
  - Badges "!" pulsando.
  - Janelas abrindo com overshoot.
  - Números que estouram ao mudar.
  - Arco-íris animado nos textos de raridade alta.
  - Confete em ovo raro, conquista e segredo.
  - Brilho nas bordas da tela durante eventos.
- **Mundo**
  - Minérios raros pulsam luz e soltam brilhos.
  - Placa SELL com fonte de moedas.
  - Portais girando com partículas.
  - Bancas de ovo com brilho e giro.
  - Pets com rastro, bob e squash ao andar, e aura de anéis (ParticleEmitter)
    a partir do nível 30.
  - Poeira nos passos.
- **Momentos**
  - Revelação de ovo: suspense maior para raridades altas (tremor, rachaduras,
    luz por baixo). Para nível ≥ 40: câmera lenta e raio de luz.
  - Rebirth: órbita de câmera, pilar de luz, onda de choque e confete.
  - **A Palavra:** quando alguém forja o pet único, o céu de todos os
    servidores fica arco-íris por 46 s, com fogos e anúncio gigante.

## Parte 9: documentação

Atualize:

- `docs/ASSETS.md`: áudio, ícones e texturas novas;
- `docs/MODELOS_3D.md`: modo `--icons`;
- `docs/GDD.md`: seção 15, direção de arte e áudio;
- `README.md`: contagem de testes;
- `docs/LANCAMENTO.md`: histórico com os commits novos.

## Parte 10: checagens (sempre, antes de cada commit)

```bat
stylua --check src tests
selene src
lune run tests/run
lune run tools/zfight
rojo build default.project.json -o build/PixelMines.rbxlx
```

- Todos os testes passam e o z-fighting fica em **0**.
- No fim de cada parte visual:
  - dê Play no Studio pelo MCP;
  - tire screenshots (Hub, mineração, venda, revelação de ovo, rebirth);
  - confira que o Output está sem erros;
  - ajuste o que estiver feio ou fraco.
- Termine com um resumo para o usuário em português: o que mudou, como testar
  e o que ficou pendente.
