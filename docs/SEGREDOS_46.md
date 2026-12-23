# 🔢 Os segredos do 46

> ⚠️ **Spoilers.** Este documento é para a equipe de desenvolvimento e para
> moderadores da comunidade. No jogo, a tela **Secrets** mostra só as **dicas**.
> O nome de cada segredo fica "???" até alguém descobri-lo.

Por que 46? A palavra
**pneumoultramicroscopicossilicovulcanoconiótico** tem exatamente **46
letras**. Tudo no jogo ecoa esse número.

## Segredos nomeados

Cada segredo paga **46 gemas** na primeira vez.

| Segredo | Dica exibida | Como se descobre |
| --- | --- | --- |
| Rune Reader | "Some stones whisper when you get close." | Ler a primeira runa |
| **The 46 Runes** | "6 in the hub, 5 on every island." | Ler todas as 46 runas. Prêmio extra: a letra **ó** e o pet **Rune Warden** (nível 39 Hera, boost 46.000, soulbound) |
| Forty-Six | "Sell a bag holding a very specific number of ores." | Vender com **exatamente 46 minérios** na mochila: venda ×4,6 ("46! LUCKY SALE") |
| Resonance | "The forge hums louder at a certain minute of every hour." | Inscrever na Forja durante o **minuto :46** de qualquer hora: **+1 nível** |
| Lucky Minute | "Eggs feel it too." | Chocar no minuto :46: sorte ×1,46 |
| Hatchling Horde | "Keep hatching. Count carefully." | Chegar a **46 ovos chocados** |
| Scribe of 46 | "Inscribe again, and again, and again..." | Fazer **46 inscrições** |
| Full Length | "Forge a word as long as the real one." | Forjar qualquer palavra com **46 letras** |
| Devoted | "Stay a while. A specific while." | Ficar **46 minutos** numa mesma sessão |
| Reborn 46 | "The Omega Egg waits for the patient." | Chegar a **46 rebirths**. Isso libera o Ovo Omega (Omega Titan, nível 43) |
| **THE WORD** | "Only one may ever find this." | Forjar a palavra exata **antes de todo mundo** |

## As 46 runas

- São tábuas de pedra com um glifo brilhante: **6 no Hub** e **5 em cada uma
  das 8 ilhas** (6 + 8 × 5 = 46).
- As posições saem de uma semente fixa (`RUNE_SEED = 46`), então todo servidor
  tem as runas nos mesmos lugares. Isso permite que a comunidade monte mapas.
- O prompt aparece a até 8 studs e exige linha de visão. O servidor confere
  a distância de novo, com tolerância de 12 studs para lag.
- Cada runa lida paga 46 gemas e faz uma revelação com o efeito "Rune".
- Ao completar as 46, o servidor inteiro recebe um anúncio:
  "*X deciphered all 46 runes and awakened the Rune Warden!*"

## A letra ó

O **ó** é a única letra que nunca cai por sorte comum. Ela é a "chave" da
palavra, e existem só dois caminhos para consegui-la:

1. **Minérios secretos**: 1 por ilha. Sempre soltam 3 letras aleatórias + **ó**.
2. **As 46 runas**: completar todas dá um **ó** garantido.

## A Palavra

- O primeiro jogador do mundo que inscrever a palavra exata ganha o pet
  **Pneumoultramicroscopicossilicovulcanoconiótico**:
  - nível 46, Apeiron;
  - **×10^46** em moedas, dano, capacidade, sorte e gemas;
  - soulbound: nunca pode ser trocado, vendido, deletado ou fundido.
- O **monumento** do Hub se revela com o texto "FORGED BY \<NOME>", e todos os
  servidores recebem o anúncio em arco-íris.
- A trava é global e atômica, com `UpdateAsync` no DataStore
  `PixelMines_Unique_v1`. Para testes no Studio, use o comando `resetunique`.
- Depois disso, quem digitar a palavra exata recebe **nível 45 (Chaos)**.

## Outros 46 espalhados

- **Apeiron Rift**, o último mundo: custa **46 Qa** (46 × 10^15) e exige **46 rebirths**.
- O **rebirth 46** dá **+46 pontos de habilidade** de bônus e libera o nó
  **Forty-Six** (+46 % em TUDO).
- O código **`FORTYSIX`** dá 46 gemas.
- A forja aceita no máximo 46 letras por inscrição.
- A grafia em inglês, `pneumonoultramicroscopicsilicovolcanoconiosis` (45
  letras, sem acento), também vale como palavra exata e ganha o pet único.
- Em português sem o acento, a forja avisa que falta a peça rara **Ó**.
- Os anúncios de rebirth também disparam no rebirth 46.

## Ideias para eventos futuros (live-ops)

- **Dia 4/6**: evento "Hora 46" com sorte ×4,6 por 46 minutos.
- Runas sazonais: trocar a semente em um evento e premiar quem achar as 46
  novas posições primeiro.
- Placar "mais próximo da palavra": mostrar a menor distância de edição já
  forjada por servidor, sem revelar a palavra completa.
