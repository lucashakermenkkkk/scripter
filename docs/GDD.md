# ⛏️ Pixel Mines: Documento de Design do Jogo (GDD)

> **Gênero:** simulador de mineração + coleção de pets + "caça à palavra"
> **Estilo:** plástico clássico com studs (mapa) e retrô *pixel-art* (minérios, UI): blocos, fonte pixel, chiptune
> **Plataformas:** celular (prioridade), PC, console e tablet
> **Público:** 8–16 anos no núcleo, com progressão exponencial para quem joga por meses
> **Título sugerido na página:** `⛏️ Pixel Mines 🐾 [THE WORD]`

---

## 1. Por que este jogo

| Observação de mercado | Resposta do Pixel Mines |
| --- | --- |
| Simuladores com coleção ("collect-'em-all") dominam o CCU e a lista de mais curtidos | Loop clássico de minerar → vender → evoluir, com 89 pets, índice e fusão |
| Celular é a maioria dos jogadores | UI de toque com escala automática, botões grandes e auto-mineração no servidor |
| Mistérios e segredos comunitários viralizam (TikTok, YouTube, Discord) | **A Palavra**: um prêmio que só uma pessoa no mundo pode ganhar, e dezenas de segredos ligados ao número 46 |
| As maiores receitas vêm de produtos integrados ao loop | Gemas, Sorte do Servidor, poções e pacotes de moedas que escalam com o progresso |
| Creator Rewards premia tempo de sessão e retorno | Presentes por tempo de jogo, diária com sequência, missões e eventos a cada 12 min |

## 2. Fantasia central

"Eu começo com uma picareta de madeira numa ilha pixelada. Choco pets, junto
letras e renasço dezenas de vezes até chegar ao Apeiron Rift. Tento montar a
palavra de 46 letras antes de qualquer outra pessoa no mundo."

## 3. Loops

```text
30 s   Minerar ──▶ Mochila cheia ──▶ SELL ──▶ Moedas ──▶ Picareta/Mochila melhores ─┐
         ▲                                                                         │
         └─────────────────────────────────────────────────────────────────────────┘

10 min  Ovos ──▶ melhores pets ──▶ minerar mais rápido ──▶ próximo mundo
        Minérios soltam LETRAS ──▶ Forja ──▶ inscrever um pet com raridade grega

semanas Rebirth (+0,5× por rebirth) ──▶ pontos de habilidade ──▶ ovos de rebirth
        46 runas, segredos do 46, índice completo, fusão arco-íris, A Palavra
```

## 4. Mundos

O Hub é a praça central. Ele tem venda, lojas, ovo de gemas, Forja, Altar de
Rebirth, Santuário de Habilidades, quadro de códigos, placares e o
**Templo de Rebirth** com os ovos especiais. Os 8 mundos são ilhas voxel
flutuantes ligadas por portais.

| # | Mundo | Custo | Rebirths mín. | Tema / música |
| --- | --- | --- | --- | --- |
| 1 | Pixel Meadows | grátis | 0 | grama e flores; maior, 120 BPM |
| 2 | Dusty Dunes | 2,5K | 0 | areia e ruínas; mixolídio com swing |
| 3 | Frosty Peaks | 150K | 1 | neve e gelo; menor, sinos |
| 4 | Magma Core | 12M | 3 | basalto com rachaduras de lava; menor harmônica, 144 BPM |
| 5 | Cosmic Void | 1,5B | 6 | estrelas; dórico |
| 6 | Crystal Caverns | 250B | 10 | facetas de cristal; lídio |
| 7 | Mount Olympus | 50T | 20 | mármore e ouro; marcha régia |
| 8 | Apeiron Rift | **46 Qa** | **46** | glitch e vazio; frígio |

A dificuldade cresce de forma **exponencial**. Cada mundo custa entre 60× e
200× o anterior e exige mais rebirths. Os valores dos minérios e das
picaretas sobem na mesma proporção, então cada mundo novo parece um salto
grande.

## 5. Minérios (48)

São 6 por mundo, em 7 graus: Comum, Incomum, Raro, Épico, Lendário, Mítico e
**Secreto**.

- Cada minério tem textura própria (`ore_<id>`). Os mais raros brilham e soltam
  partículas.
- Quebrar um minério pode dar **gemas** (de 0,2 % no Comum a 100 % no Secreto)
  e **letras** (de 2 % a 100 %).
- Quem causar pelo menos 15 % do dano recebe o drop. Isso torna a mineração
  cooperativa.

## 6. Ferramentas

- **Picaretas** definem o poder (dano por golpe) e a velocidade (golpes por
  segundo). O modelo voxel aparece na mão do personagem.
- **Mochilas** definem a capacidade. A árvore de habilidades e o pet único
  aumentam essa capacidade.

## 7. Pets (89) e ovos (14)

- **8 ovos de mundo**, pagos em moedas.
- **Ovo Mítico**, pago em gemas. Fica bloqueado onde o `PolicyService` restringe
  itens aleatórios pagos.
- **5 ovos de rebirth**, no Templo:
  - Ascended: 2 rebirths
  - Heroic: 5 rebirths
  - Titan: 10 rebirths
  - Chaos: 20 rebirths
  - **Omega: 46 rebirths**

As chances aparecem **antes** de cada compra. A sorte de choque sobe com:

- Lucky Paws;
- poção de sorte;
- passe Lucky Hatch;
- Sorte do Servidor e Hora da Sorte;
- ressonância do minuto :46 (×1,46).

Os pets são modelos voxel procedurais de 9 arquétipos: quadrúpede, pássaro,
blob, dragão, golem, inseto, peixe, humanoide e morcego. Eles seguem o jogador
em formação: os voadores flutuam e os terrestres pulam.

### 7.1 Multiplicador do pet

```text
boost = base da espécie
      × 1,5 ^ (nível inscrito − nível base da espécie)   ← palavra
      × fusão (Normal 1 · Dourado 2,5 · Arco-íris 6)
      × (1 + 0,10 × rebirths)                            ← rebirth
      × (1 + Pet Trainer)                                ← habilidade
```

O multiplicador de cada pet cresce com **a palavra** (nível) e com **o
rebirth**, como pede o design. A fusão junta 5 pets iguais em 1 do nível
seguinte (Normal → Dourado → Arco-íris).

## 8. A Forja das Palavras ✨

- Cada minério quebrado pode soltar uma **letra**. Os pesos acompanham a
  frequência de cada letra na palavra-alvo:
  - o: 8, c: 7, i: 6, …
  - **ó** nunca cai ao acaso. Ela só vem de minérios secretos e de achar as 46 runas.
- No altar da Forja (Hub), o jogador monta uma palavra com as letras que tem e
  escolhe um pet.
- A **proximidade** é `1 − distância de edição / 46`. A distância de edição
  conta inserções, remoções e trocas de letra até chegar à palavra.
- O nível inscrito vale `1 + ⌊44 × proximidade²⌋`, limitado a 45. A curva é
  quadrática: as últimas letras certas valem muito mais que as primeiras.

| Letras erradas | Proximidade | Nível | Boost extra (pet base 1) |
| --- | --- | --- | --- |
| 1 | 98 % | 43 Uranus | ×24.878.998 |
| 2 | 96 % | 41 Kronos | ×11.057.332 |
| 3 | 93 % | 39 Hera | ×4.914.370 |
| 5 | 89 % | 35 Ares | ×970.740 |
| 8 | 83 % | 31 Hermes | ×191.751 |
| 10 | 78 % | 27 San | ×37.877 |
| 15 | 67 % | 20 Upsilon | ×2.217 |
| 23 | 50 % | 12 Mu | ×86 |
| 30 | 35 % | 6 Zeta | ×8 |

Bônus de nível:

- **Etymology**, na árvore de habilidades: até +3.
- **Ressonância**: forjar no minuto :46 de qualquer hora dá +1.

### 8.1 A Palavra e o pet único

- A primeira pessoa do **jogo inteiro** que forjar exatamente
  `pneumoultramicroscopicossilicovulcanoconiótico` ganha o pet **nível 46:
  Apeiron**.
- A garantia é global e atômica: `UpdateAsync` em um DataStore dedicado, com o
  UserId de quem ganhou. Dois servidores ao mesmo tempo não conseguem os dois
  vencer.
- O vencedor é anunciado em **todos os servidores** via MessagingService. O
  nome dele aparece na Forja e no banner do Hub.
- O pet único:
  - tem multiplicador **10^46 em todos os status** (moedas, dano, capacidade,
    sorte e gemas);
  - é **soulbound**: nunca pode ser trocado, vendido, deletado nem fundido;
  - nasce trancado.
- Quem digitar a palavra exata **depois** recebe o nível 45 (Chaos), o máximo
  possível para todos os outros.

## 9. As 46 raridades gregas

| Faixa | Níveis |
| --- | --- |
| Alfabeto clássico | 1 Alpha · 2 Beta · 3 Gamma · 4 Delta · 5 Epsilon · 6 Zeta · 7 Eta · 8 Theta · 9 Iota · 10 Kappa · 11 Lambda · 12 Mu · 13 Nu · 14 Xi · 15 Omicron · 16 Pi · 17 Rho · 18 Sigma · 19 Tau · 20 Upsilon · 21 Phi · 22 Chi · 23 Psi · 24 Omega |
| Letras arcaicas | 25 Digamma · 26 Heta · 27 San · 28 Koppa · 29 Sampi · 30 Stigma |
| Olimpianos | 31 Hermes · 32 Artemis · 33 Apollo · 34 Athena · 35 Ares · 36 Hephaestus · 37 Poseidon · 38 Hades · 39 Hera · 40 Zeus |
| Primordiais | 41 Kronos · 42 Gaia · 43 Uranus · 44 Nyx · 45 Chaos |
| Único | **46 Apeiron**, o ilimitado |

- A partir do nível 18, os pets ganham partes em neon e etiqueta de raridade.
- Os níveis mais altos ganham etiqueta arco-íris animada.
- O pet único tem uma aura arco-íris.

## 10. Rebirth

- **Custo:** 50K × 2,5^rebirths. Fica em 4,9M no rebirth 5, 477M no 10 e
  10^23 no 46.
- **O que você ganha:**
  - **+0,5× de ganhos por rebirth** (`1 + 0,5·r`);
  - +10 % de boost em todos os pets por rebirth;
  - gemas: 25 + 10·r;
  - **1 ponto de habilidade por rebirth**, com bônus de marco: +1 no 5, +2 no
    10, +3 no 20 e **+46 no 46**;
  - espaços de pet extras nos rebirths 2, 5 e 10;
  - acesso a ovos novos.
- **O que você perde:** moedas, picareta, mochila e mundos.
- **O que você mantém:** pets, letras, gemas, habilidades e segredos.

## 11. Árvore de habilidades (pontos = rebirths)

| Ramo | Nós |
| --- | --- |
| ⛏️ Mineração | Sharp Edge (+15 % dano/nv, 10) → Swift Swing (+4 % velocidade) · Critical Hit (+4 % crítico) · Deep Pockets (+20 % mochila) → Double Ore (+3 %) |
| 💰 Riqueza | Merchant (+15 % moedas) → Gem Finder (+20 % gemas) · Haggler (−5 % preços) → Jackpot (+2 % de chance de venda ×5) |
| 🐾 Pets | Pet Trainer (+10 % boost) → Lucky Paws (+10 % sorte) · Pack Leader (+1 espaço, custa 5) · Big Kennel (+25 armazenamento) |
| 🔤 Forja | Scribe (+15 % letras) → Echo (10 % de chance de manter as letras) · **Etymology (+1 nível inscrito, custa 8)** |
| 🔢 Secreto | **Forty-Six: +46 % em TUDO** (custa 4; exige 46 rebirths) |

O respec custa gemas: 100 × 2^n, com teto de 6.400.

## 12. Segredos do 46

Veja [SEGREDOS_46.md](SEGREDOS_46.md) (contém spoilers). Resumo: 46 runas
escondidas, o minuto :46, a venda de exatamente 46 minérios (×4,6), 46 ovos,
46 inscrições, a palavra de 46 letras, 46 minutos de sessão, 46 rebirths, o
Apeiron Rift (46 Qa e 46 rebirths) e o código `FORTYSIX`.

## 13. Economia

- **Moedas (soft):** vêm da venda. São gastas em ferramentas, mundos, ovos e rebirth.
- **Gemas (hard, ganhas ou compradas):** vêm de minérios, missões, diária,
  presentes, runas, segredos e códigos. São gastas no Ovo Mítico, em poções e
  no respec.
- **Letras:** vêm de minérios. São gastas na Forja. A habilidade Echo pode
  devolvê-las.

Multiplicador de moedas:

```text
(1 + pets) × (1 + 0,5·rebirths) × (1 + índice)
  × (1 + Merchant + VIP 25 % + Premium 10 % + Grupo 10 %)
  × (1 + Forty-Six) × omni(10^46)
  × 2× passe × 2× poção × 2× Hora Dourada
```

Os números são formatados com sufixos: K, M, B, T, Qa, Qi, Sx, Sp, Oc, No, Dc…

## 14. Retenção

| D1 | D7 | D30+ |
| --- | --- | --- |
| Tutorial de 7 passos com seta 3D; primeiro pet em menos de 3 min; presentes por tempo de jogo | Diária de 7 dias com sequência, 3 missões por dia, mundos 2 a 4, eventos | Rebirths, árvore, ovos de rebirth, 46 runas, índice, fusão arco-íris, placares, A Palavra |

Eventos de servidor acontecem a cada 12 minutos:

- Chuva de Meteoros
- Hora Dourada (2× moedas)
- Corrida de Gemas
- Hora da Sorte (2× sorte)

## 15. Direção de arte e áudio

Detalhes em [ASSETS.md](ASSETS.md).

- **Mapa no visual clássico do Roblox (2007-2008):** plástico com studs e cores
  primárias da paleta BrickColor (`Worlds.PALETTE`):
  - ilhas em degraus, com topo de baseplate com studs e laterais lisas;
  - cada ilha mantém a sua cor (Prado verde, Dunas areia, Gelo branco e azul,
    Magma cinza e vermelho, Cosmos preto e violeta, Cristal violeta, Olimpo
    branco e areia, Apeiron preto);
  - os minérios continuam em pixel art.
- **Hub:**
  - plaza de baseplate cinza;
  - muretas baixas verdes e azuis;
  - canal de água azul com passagens;
  - 8 torres verdes altas entre os portais;
  - spawn amarelo com uma estrela preta própria (sem usar o decal original).
  - As peças novas entram depois das runas e dos meteoros, então nenhuma
    posição de gameplay mudou.
- **Iluminação dura de pôr do sol:**
  - `ShadowMap`, `ClockTime 17.6`, `Brightness 2`;
  - ambiente cinza 0,5 e reflexos de ambiente desligados;
  - bloom fraco e sem correção de cor.
  - O céu é um skybox procedural "sunset" (vermelho e laranja, com nuvens
    densas), e "night" no Cosmos e no Apeiron. Sem céu enviado, uma
    `Atmosphere` avermelhada faz o papel.
- A UI usa Press Start 2P, bordas pixeladas, botões com bisel e números
  animados.
- Juice:
  - detritos voxel ao quebrar;
  - tremor de câmera em críticos;
  - chuva de moedas;
  - revelação de ovo com flash e sunburst;
  - texto flutuante de dano.
- O áudio é chiptune original: 19 efeitos e 9 músicas em loop, uma por zona.

## 16. Requisitos técnicos

- **Servidor autoritativo:** moedas, inventário, RNG de ovos e da forja,
  alcance de mineração e venda.
- **Remotos:** cada um tem rate limit e valida tipo → faixa → permissão →
  plausibilidade, dentro de `pcall`.
- **DataStore:** session lock, retry com backoff, autosave a cada 90 s,
  `BindToClose`, schema versionado e replicação por chaves sujas.
- **`ProcessReceipt` idempotente:** o id da compra é gravado no perfil antes de
  confirmar.
- **Telemetria:** `AnalyticsService` registra funil de onboarding, economia e
  progressão.
- **Testes:** 87 testes no Lune. Eles cobrem fórmulas puras e uma simulação
  completa de servidor e cliente.
