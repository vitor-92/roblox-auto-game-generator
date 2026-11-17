# Star Garden — estado

Marco atual: **M1 (horta e chuva) com código completo em 2026-11-16, aguardando teste no Studio**. Critério do M1: dá vontade de ficar até a próxima chuva e voltar quando a loja renovar. Plano fechado pelo usuário em 2026-11-16 (`PLAN.md`).

## Histórico do slot

- Até 2026-11-16 o slot-01 era o Meteor Rush (simulador de mineração). O usuário achou raso e trocou o conceito. O código de mineração saiu; a queda de meteoro virou a base do `ShowerService`.

## Tarefas

- [x] M1: `Config` (12 plantas em 6 raridades, 6 mutações, loja, chuva, mapa de 10 terrenos), regras puras testadas em Lune: `GardenRules` (crescer, colher, rebrotar, peso, mutações somadas com teto de 3, vizinhos), `ShopRules` (estoque igual em todos os servidores por janela de 5 min, compra), `ShowerRules` (janela da chuva a partir da abertura do servidor, alvos), `PlotLayout` (terrenos e canteiros sem sobreposição), `Hints`. Spec `StarGarden` garante lucro de toda planta e que planta mais rara rende mais por canteiro
- [x] M1 servidor: `MapBuilder` (praça com Loja de Sementes e Mercado com ProximityPrompt, 10 terrenos com 60 canteiros, área da casa reservada), `PlotService` (terreno ao carregar o perfil, nome do dono, canteiros liberados), `GardenService` (Plant, Harvest, HarvestAll, crescimento por `os.time` inclusive offline, 3 sementes iniciais, funil de onboarding salvo), `ShopService` (BuySeed e SellAll no balcão), `ShowerService` (chuva a cada 12 min, 6 impactos por terreno com dono online, mutação e vizinhos, aviso ao dono)
- [x] M1 cliente: `ClientState`, `Hud` (moedas, sacola, contagem da chuva, barra de sementes, Harvest All, dica), `GardenClient` (planta desenhada pelos atributos do canteiro, cresce, "Ready!", brilho e partículas da mutação; toque planta e colhe), `ShopClient` (janela da loja com estoque, preço e contagem até renovar; Mercado vende tudo)
- [ ] Teste no Studio do M1 (usuário)
- [ ] M2: salvamento validado com crescimento offline, modo construção com blocos, materiais da horta e da chuva, bancada com 20 receitas, expansão de canteiros, simulação de economia

## Experimentos

Nenhum.

## Métricas

Sem dados.

## Bugs

- Publish saved do slot-01 falha com `409 Server is busy` desde 2026-11-16 (3 tentativas de 4 retries cada), enquanto o slot-02 publica normal no mesmo minuto. Hipótese: place do slot-01 aberto no Studio com edição colaborativa, que trava o Open Cloud. Pedir ao usuário para fechar esse place no Studio (ou testar com `rojo serve` num Baseplate local) e repetir.

## Não verificado no Studio

- Nada do Star Garden rodou ainda. Pontos de risco: personagem levado ao terreno ao nascer (`PivotTo` adiado), toque nos canteiros (raycast só em canteiros liberados e nas plantas), prompts das lojas, relógio do cliente (`GetServerTimeNow`) contra `os.time` do servidor, chuva visível e mutação aplicada.
- Primeira chuva começa 3 min depois de o servidor abrir; no Studio, aos 30 s (`ShowerService`).
