# 💰 Monetização do Pixel Mines

Princípios do projeto:

- **Nada que trave o progresso atrás de pagamento.** Tudo o que se compra
  também se consegue jogando, só que mais devagar. A única exceção é o
  conforto (passes de automação).
- **Chances sempre visíveis.** A tela de cada ovo mostra a porcentagem de cada
  pet antes da compra, já com a sua sorte aplicada.
- **Respeito ao `PolicyService`.** O Ovo Mítico, que é pago em gemas
  (compráveis), fica bloqueado para quem tem `ArePaidRandomItemsRestricted`.
- **Compras idempotentes.** Em `ProcessReceipt`, o `PurchaseId` é gravado no
  perfil e salvo **antes** de retornar `PurchaseGranted`. Uma compra nunca é
  entregue duas vezes e nunca se perde.
- **A Palavra não está à venda.** Não existe produto que dê letras raras, a
  letra **ó** ou níveis de forja. O pet único só pode ser conquistado.

## Game passes (compra única)

| Passe | Robux | Efeito |
| --- | --- | --- |
| VIP | 399 | +25 % moedas, tag no chat e baú VIP diário grátis no Hub |
| 2x Coins | 249 | dobra toda moeda ganha, para sempre |
| Lucky Hatch | 349 | ×1,5 de sorte em todo ovo |
| +3 Pet Slots | 299 | equipar 3 pets a mais |
| Auto Mine | 199 | minera o minério mais próximo sozinho, inclusive AFK |
| Triple Hatch | 149 | choca 3 ovos de uma vez |
| Auto Sell | 149 | vende sozinho quando a mochila enche |
| +100 Pet Storage | 99 | +100 vagas no inventário de pets |

## Developer products (consumíveis)

| Produto | Robux | Entrega |
| --- | --- | --- |
| Pile of Gems | 49 | 100 gemas |
| Bag of Gems | 199 | 550 gemas (+10 %) |
| Chest of Gems | 399 | 1.200 gemas (+20 %) |
| Vault of Gems | 899 | 3.200 gemas (+40 %) |
| Server Luck x2 | 99 | 2× sorte para **todo o servidor** por 15 min, com anúncio do comprador |
| Coin Stack | 29 | 10 minutos da sua melhor renda de mineração |
| Coin Mountain | 129 | 60 minutos da sua melhor renda de mineração |
| Potion Kit | 79 | 3 unidades de cada poção |

- Os pacotes de moedas **escalam com o progresso**: o valor entregue vem de
  `Formulas.incomePerMinute`. Por isso eles continuam valendo a pena no fim do
  jogo.
- A **Sorte do Servidor** é o produto mais "social": todo mundo ganha, todo
  mundo vê quem pagou, e os outros jogadores costumam retribuir.

## Poções (gemas)

| Poção | Gemas | Efeito (15 min) |
| --- | --- | --- |
| Coin Potion | 60 | 2× moedas |
| Luck Potion | 80 | 2× sorte de ovo e de gemas |
| Power Potion | 60 | 2× dano de mineração |

## Bônus sem custo direto

- **Roblox Premium:** +10 % moedas. Também aumenta os pagamentos de
  *engagement* para o criador.
- **Grupo do jogo:** +10 % moedas para membros. Ajuda a crescer a comunidade.
- **Códigos:** `RELEASE`, `PIXEL`, `MINES`, `FORTYSIX`, `PNEUMO`. Eles ficam
  só no servidor e cada um pode ser resgatado uma vez por conta.

## Como configurar os ids

1. Crie os passes e produtos em **Creator Dashboard → seu jogo → Monetization**.
2. Copie cada id para o campo `id` correspondente em `src/shared/Config/Shop.luau`.

Enquanto o `id` for `0`:

- no Studio, a compra é **simulada** (comando `simulate`), então dá para
  testar tudo;
- ao vivo, o botão mostra "SOON".

## Estimativa de receita (ordem de grandeza)

Referências públicas de simuladores médios no Roblox:

- conversão de pagantes: 0,5 % a 2 % dos usuários ativos por dia;
- ARPPU de 150 a 400 Robux por mês.

Com 1.000 usuários ativos por dia, 1 % de conversão e 250 Robux de ARPPU, a
receita fica em cerca de **75 mil Robux por mês**. A isso se somam os
pagamentos por engajamento Premium.

A alavanca principal é **retenção**: diária, missões, eventos, rebirths e A
Palavra. Preço vem em segundo lugar.

## Ideias para o futuro

- **Passe de temporada** com trilha de recompensas cosméticas (auras, trilhas,
  chapéus de pet).
- **Ovos de evento** por tempo limitado, como um Ovo de Halloween em novembro.
- **Anúncios imersivos** no Hub, com outdoors retrô e o Roblox Immersive Ads.
- **Assinaturas** (Roblox Subscriptions): VIP mensal com gemas diárias.
