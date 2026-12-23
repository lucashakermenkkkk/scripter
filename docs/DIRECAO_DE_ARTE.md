# Pixel Mines — Direção de arte: "Ilhas-Diorama de Brinquedo"

Guia do visual do mapa. Serve para manter tudo coerente quando alguém
adicionar uma ilha, uma estrutura ou um enfeite novo.

## 1. O que aprendemos com o gênero

Jogos de simulador com ilhas e zonas (mineração, pets, cliques) repetem a
mesma estrutura. Ela funciona porque o jogador sempre sabe para onde ir e
sempre tem algo bonito para olhar:

| Padrão do gênero | Por que funciona | Como aplicamos (do nosso jeito) |
|---|---|---|
| Zona = tema forte e único | O jogador sente progresso só de olhar | Cada ilha tem paleta, hora do dia, céu, ponto de referência e queda d'água próprios |
| Mapa nunca é plano | Plano cansa e parece inacabado | Ilhas em "bolo" com camadas (grama → terra → rocha), platôs, bordas com grama escorrendo |
| Caminhos levam às atividades | Ninguém se perde; o olho segue o caminho | Trilhas de pedra ligam a chegada à venda, lojas, ovo e campo de minério |
| Um marco visível de longe | Dá identidade e orienta | Um marco grande no fundo de cada ilha (moinho, arco, farol, vulcão...) |
| Espaço entre ilhas não é vazio | Vazio parece "não terminado" | Mar de nuvens embaixo, ilhotas flutuantes e rochas soltas |
| Algo sempre se mexendo | Mundo parece vivo | Pás girando, quedas d'água com névoa, cristais flutuando, luzes piscando |
| Enfeites em grupos, não espalhados | Grupos parecem pensados; espalhado parece aleatório | "Cachos": 1 peça grande + 2–4 pequenas ao redor |

## 2. Nossa identidade (o que nos diferencia)

- **Brinquedo de montar**: tudo é bloco de plástico com pinos. Nada de
  terreno realista nem malhas orgânicas no cenário.
- **Diorama flutuante**: cada ilha parece uma maquete em cima de um "bolo"
  de camadas, flutuando sobre um mar de nuvens.
- **Contornos fortes e legíveis**: peças grandes e simples. Funciona bem no
  celular (tela pequena) e é leve.
- **Luz de "hora do dia" por zona**: a ilha muda de hora quando você chega.

## 3. Regras de cor (60 / 30 / 10)

- **60%**: cor do chão da ilha (com manchas suaves de ±7% para não ficar liso).
- **30%**: cor secundária (terra, pedra, madeira, caminhos).
- **10%**: cor de destaque (neon) **só** onde há algo para fazer ou ver:
  lojas, portal, ovo, marco, minérios raros.
- Nunca deixar o céu/vazio de uma cor só saturada (o antigo vermelho-sangue).

## 4. Hora do dia e clima por zona

| Zona | Hora | Clima | Queda (borda) | Marco |
|---|---|---|---|---|
| Hub | meio-dia | céu azul limpo | — | estátua da picareta + torres coloridas |
| Pixel Meadows | 13h | azul claro, ensolarado | água | moinho com pás girando |
| Dusty Dunes | 16h | dourado, quente | areia | arco de rocha em camadas |
| Frosty Peaks | 9h30 | manhã fria, branca | gelo | farol com feixe girando |
| Magma Core | 17h40 | fim de tarde alaranjado | lava | vulcão com fumaça e lava |
| Cosmic Void | noite | estrelas, roxo | poeira estelar | observatório com planeta |
| Crystal Caverns | 19h | crepúsculo lilás | cristal líquido | torre de cristal brilhando |
| Mount Olympus | 7h | amanhecer dourado | nuvens | portão dourado com orbe |
| Apeiron Rift | noite | escuro absoluto | vazio | cubo partido flutuando |

## 5. Composição de cada ilha

```
   colinas        MARCO 2x na plataforma        colinas   (fundo)
                       placa "NEXT"
   queda d'água <== rio   [  CAMPO DE MINÉRIO  ]   ilhota
                               |
     loja picareta — venda — trilha — ovo — loja mochila
                               |
                         CHEGADA / portal     (frente)
```

- **Frente**: chegada, portal, estações. Área aberta, trilhas.
- **Meio**: campo de minério (foco principal).
- **Fundo**: marco grande (escala 2x) numa plataforma própria atrás do campo,
  sempre no eixo da chegada.
- **Colinas**: terraços em volta da borda, fora da área de jogo, com degraus
  que dá para pular. Nunca cobrem runas nem ficam na frente da queda.
- **Nuvens**: um anel logo abaixo da borda, tingido pelo céu da zona.
- **Borda**: grama escorrendo, camadas de terra, rochas soltas embaixo.

## 6. Densidade

- Áreas de jogo (campo, trilhas, estações): **limpas**.
- Bordas e fundo: **densas** (cachos).
- Ilhotas: 1 enfeite cada, para não pesar.

## 7. Orçamento (PC e celular)

- Peças pequenas e simples; nada de malha pesada no cenário.
- Pinos (studs) só na face de cima; a face de baixo não leva textura.
- Luzes (PointLight) só em lugares-chave (postes da trilha, marcos).
- Partículas com taxa baixa (névoa da queda, fumaça do vulcão).
- O streaming entrega só o que está perto do jogador.
- Animações de cenário só rodam até 260 studs da câmera.
