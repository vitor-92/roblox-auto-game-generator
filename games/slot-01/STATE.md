# Star Garden — estado

Marco atual: **M1 (horta e chuva) com código completo em 2026-11-16, aguardando teste no Studio**. Critério do M1: dá vontade de ficar até a próxima chuva e voltar quando a loja renovar. Plano fechado pelo usuário em 2026-11-16 (`PLAN.md`).

## Histórico do slot

- Até 2026-11-16 o slot-01 era o Meteor Rush (simulador de mineração). O usuário achou raso e trocou o conceito. O código de mineração saiu; a queda de meteoro virou a base do `ShowerService`.

## Tarefas

- [x] M1: `Config` (12 plantas em 6 raridades, 6 mutações, loja, chuva, mapa de 10 terrenos), regras puras testadas em Lune: `GardenRules` (crescer, colher, rebrotar, peso, mutações somadas com teto de 3, vizinhos), `ShopRules` (estoque igual em todos os servidores por janela de 5 min, compra), `ShowerRules` (janela da chuva a partir da abertura do servidor, alvos), `PlotLayout` (terrenos e canteiros sem sobreposição), `Hints`. Spec `StarGarden` garante lucro de toda planta e que planta mais rara rende mais por canteiro
- [x] M1 servidor: `MapBuilder` (praça com Loja de Sementes e Mercado com ProximityPrompt, 10 terrenos com 60 canteiros, área da casa reservada), `PlotService` (terreno ao carregar o perfil, nome do dono, canteiros liberados), `GardenService` (Plant, Harvest, HarvestAll, crescimento por `os.time` inclusive offline, 3 sementes iniciais, funil de onboarding salvo), `ShopService` (BuySeed e SellAll no balcão), `ShowerService` (chuva a cada 12 min, 6 impactos por terreno com dono online, mutação e vizinhos, aviso ao dono)
- [x] M1 cliente: `ClientState`, `Hud` (moedas, sacola, contagem da chuva, barra de sementes, Harvest All, dica), `GardenClient` (planta desenhada pelos atributos do canteiro, cresce, "Ready!", brilho e partículas da mutação; toque planta e colhe), `ShopClient` (janela da loja com estoque, preço e contagem até renovar; Mercado vende tudo)
- [x] Primeiro teste no Studio (2026-11-16, usuário): dica mandava comprar sementes, mas não havia moedas nem loja à vista. Causas: (1) bug no `PlayerData` compartilhado: `onLoaded` usava `BindableEvent`, que copia tabelas, então as 3 sementes iniciais iam para uma cópia; trocado por lista de funções; (2) loja longe do terreno. Adicionados: botões Seeds / Sell / Garden no HUD que levam até a loja (e abrem a janela), ao Mercado (e vendem) e de volta ao terreno (remote `GoTo`); terrenos do meio entregues primeiro; semente de resgate para quem entrar sem moedas, sementes, plantas e frutas
- [x] Segundo teste no Studio (2026-11-16, usuário, com print): nasce no terreno, sementes iniciais chegam, plantas crescem com contagem, dica e contagem da chuva aparecem. Corrigidos: botões Seeds/Sell/Garden sobrepostos (UIKit aumenta botões ao mínimo de toque; agora em coluna com UIListLayout), chão piscando por z-fighting (área da casa era placa fina sobre o chão; agora chão da horta e da casa são blocos lado a lado), placas "Empty plot" poluindo a praça (só aparecem em terreno com dono)
- [ ] Terceiro teste no Studio: colher, vender, comprar semente, chuva e mutação (usuário)
- [ ] M2: salvamento validado com crescimento offline, modo construção com blocos, materiais da horta e da chuva, bancada com 20 receitas, expansão de canteiros, simulação de economia

## Experimentos

Nenhum.

## Métricas

Sem dados.

## Bugs

Nenhum aberto.

- Resolvido em 2026-11-16: publish saved do slot-01 falhava com `409 Server is busy` porque o place estava aberto no Studio. Com o place fechado, publicou (versão 27). Regra: testar com `rojo serve` num Baseplate local, não no place publicado.

## Não verificado no Studio

- Nada do Star Garden rodou ainda. Pontos de risco: personagem levado ao terreno ao nascer (`PivotTo` adiado), toque nos canteiros (raycast só em canteiros liberados e nas plantas), prompts das lojas, relógio do cliente (`GetServerTimeNow`) contra `os.time` do servidor, chuva visível e mutação aplicada.
- Primeira chuva começa 3 min depois de o servidor abrir; no Studio, aos 30 s (`ShowerService`).
