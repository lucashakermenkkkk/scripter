# ⛏️ Pixel Mines — Documento de Design do Jogo (GDD)

> **Gênero:** Simulador de mineração + coleção de pets (híbrido "collect-'em-all")
> **Estilo visual:** Retrô *pixel-art / voxel* (blocos com studs clássicos, texturas 16×16, fonte pixelada)
> **Plataformas:** Celular (prioridade), PC, Console, Tablet
> **Público-alvo:** 8–16 anos (núcleo), com profundidade de progressão para jogadores mais velhos
> **Título sugerido para a página do Roblox:** `⛏️ Pixel Mines Simulator 🐾 [PETS]`

---

## 1. Por que este jogo (pesquisa de mercado)

| Observação de mercado (2026) | Como o Pixel Mines responde |
| --- | --- |
| Simuladores e gêneros híbridos estão entre as maiores oportunidades para novos devs; jogos de coleção ("brainrot") dominam o CCU | Loop clássico de simulador (minerar → vender → evoluir) + coleção de 36 pets com raridades, índice e fusão |
| Celular é a maioria dos jogadores | UI pensada primeiro para toque, botões grandes, **auto-mineração no servidor** (funciona AFK) |
| Os maiores faturamentos vêm de *developer products* integrados ao loop | Gemas, Sorte do Servidor, poções e pacotes de moedas que escalam com o progresso |
| Recompensas de engajamento (Creator Rewards) premiam tempo de sessão e retorno | Presentes por tempo de jogo, recompensa diária com sequência, missões diárias, eventos de servidor a cada 12 min |
| Estilo retrô/voxel é barato de produzir e muito reconhecível em miniaturas | Toda a arte é feita de blocos: consistente, leve no celular e "lê bem" em ícones pequenos |

## 2. Fantasia central

"Eu começo com uma picareta de madeira numa ilha pixelada e, com meus pets, chego até o vazio cósmico minerando a **Singularidade**."

## 3. Loop principal (30 segundos)

```text
Minerar blocos de minério ──▶ Mochila enche ──▶ Pisar no SELL ──▶ Moedas
        ▲                                                       │
        └──── Picareta/Mochila melhores ◀── Loja ◀──────────────┘
```

## 4. Loop de médio prazo (sessão)

- Chocar ovos → equipar os melhores pets → minerar mais rápido e vender por mais
- Completar missões diárias e presentes de tempo de jogo → gemas e poções
- Desbloquear o próximo mundo (custa moedas + renascimentos)
- Participar de eventos de servidor (Chuva de Meteoros, Hora Dourada, Corrida de Gemas, Hora da Sorte)

## 5. Loop de longo prazo (semanas)

- **Renascimento (Rebirth):** zera moedas, picareta e mochila → multiplicador permanente de moedas (+50% por renascimento), gemas e espaços extras de pet (renascimentos 2, 5 e 10)
- **Índice de Pets:** completar todos os pets de um ovo dá +5% de moedas permanente
- **Fusão:** 5 pets iguais → Dourado (×2,5); 5 dourados → Arco-íris (×6)
- **Placar global:** moedas da vida inteira, renascimentos, minérios minerados

## 6. Conteúdo

### 6.1 Mundos

| # | Mundo | Desbloqueio | Renasc. mín. | Tema |
| --- | --- | --- | --- | --- |
| 1 | Pixel Meadows | grátis | 0 | Campos verdes, árvores de blocos, flores |
| 2 | Dusty Dunes | 2,5K moedas | 0 | Deserto, cactos, ruínas de arenito |
| 3 | Frosty Peaks | 150K | 1 | Neve, pinheiros, gelo |
| 4 | Magma Core | 12M | 3 | Basalto, lava, cristais de fogo |
| 5 | Cosmic Void | 1,5B | 6 | Ilhas flutuantes no espaço, estrelas |

Cada mundo tem 6 minérios (5 + 1 **secreto**), um ovo, um ponto de venda, lojas e um portal.

### 6.2 Minérios (30)

Meadows: Pedra, Carvão, Cobre, Ferro, Esmeralda, *Sunstone (secreto)*
Dunes: Arenito, Ouro, Topázio, Rubi, Safira, *Scarab Opal (secreto)*
Peaks: Gelo, Prata, Água-marinha, Diamante Gélido, Núcleo Glacial, *Cristal Aurora (secreto)*
Magma: Obsidiana, Magmita, Opala de Fogo, Pedra-Dragão, Infernium, *Brasa de Fênix (secreto)*
Cosmic: Poeira Estelar, Pedra da Lua, Nebulita, Pedra do Vazio, Galaxita, *Singularidade (secreto)*

Os minérios surgem em 36 pontos fixos por mundo com pesos de raridade; minérios raros brilham e soltam partículas. Quem causar ≥15% do dano em um bloco recebe o drop (mineração cooperativa = social).

### 6.3 Ferramentas

- **10 picaretas** (Madeira → Mítica): poder (dano por golpe) e velocidade (golpes/s)
- **10 mochilas** (Bolsinha 15 → Infinita 100K): capacidade

### 6.4 Pets (36) e ovos (6)

Raridades: Comum, Incomum, Raro, Épico, Lendário, Mítico, Secreto.
Ovos de moeda em cada mundo + **Ovo Mítico** (gemas). Chances são **sempre exibidas** antes da compra (política de *paid random items* do Roblox) e o Ovo Mítico é bloqueado automaticamente em regiões onde o `PolicyService` restringe itens aleatórios pagos.

Os pets são modelos voxel procedurais (9 arquétipos: quadrúpede, pássaro, blob, dragão, golem, inseto, peixe/baleia, humanoide, morcego) seguindo o jogador.

## 7. Economia

- **Moedas** (soft): vender minérios. Gastas em picaretas, mochilas, mundos, ovos e renascimento.
- **Gemas** (hard, ganhas e compráveis): drop raro de minério, missões, diária, presentes, códigos, renascimento. Gastas no Ovo Mítico e em poções.
- Multiplicador de moedas = `(1 + pets) × (1 + 0,5·renasc.) × índice × passes × poções × eventos × premium`
- Dano = `poder da picareta × (1 + pets) × poção de força`
- Números grandes formatados com sufixos (K, M, B, T, Qa, Qi…).

## 8. Monetização (ver `docs/MONETIZACAO.md`)

Game passes: VIP, 2× Moedas, Auto Mineração, +3 Espaços de Pet, Sorte no Ovo, Choque Triplo, Venda Automática, +100 Armazenamento.
Developer products: pacotes de gemas, Sorte do Servidor ×2 (anuncia o comprador para todo o servidor), pacotes de moedas que escalam com o progresso, kit de poções.
Benefício Premium (+10% moedas) para estimular pagamentos por engajamento de assinantes Premium.

## 9. Retenção

| D1 | D7 | D30 |
| --- | --- | --- |
| Tutorial guiado com seta 3D, primeiro pet em < 3 min, presentes por tempo de jogo | Recompensa diária de 7 dias com sequência, missões diárias, mundos 2–3 | Renascimentos, índice de pets, fusão arco-íris, placares, atualizações semanais |

## 10. Direção de arte (retrô)

- Peças com **studs** clássicos no topo (SurfaceType.Studs) e cores primárias saturadas
- Texturas **pixel-art 16×16 próprias** (geradas por `tools/build_textures.py`), ampliadas com *nearest neighbor*
- Fonte **Press Start 2P** / Arcade na interface, bordas pixeladas, sombras duras
- Ilhas flutuantes em degraus (voxel), céu com névoa colorida por mundo
- Áudio **chiptune original** (efeitos e músicas sintetizados por `tools/build_audio.py`)

## 11. Requisitos técnicos

- Servidor autoritativo: todo estado (moedas, inventário, RNG de ovos) vive no servidor
- Remotos validados (tipo → faixa → permissão → plausibilidade) e com rate limit
- DataStore com **session lock**, retry com backoff, autosave escalonado, `BindToClose`, versionamento de schema
- `ProcessReceipt` idempotente (ID da compra gravado no perfil antes de confirmar)
- Sem `StreamingEnabled` (mapa compacto, ~3K partes) para simplificar o cliente
- Telemetria com `AnalyticsService` (funil de onboarding, economia, progressão)
