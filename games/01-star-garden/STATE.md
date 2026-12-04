# Star Garden — estado

Marco atual: **M2 (salvar e construir)**. M1 (horta e chuva) validado no Studio pelo usuário em 2026-11-16: plantar, colher, vender, comprar sementes e chuva com mutação funcionando. Plano fechado pelo usuário em 2026-11-16 (`PLAN.md`).

## Histórico do slot

- Até 2026-11-16 o 01-star-garden era o Meteor Rush (simulador de mineração). O usuário achou raso e trocou o conceito. O código de mineração saiu; a queda de meteoro virou a base do `ShowerService`.

## Tarefas

- [x] M1: `Config` (12 plantas em 6 raridades, 6 mutações, loja, chuva, mapa de 10 terrenos), regras puras testadas em Lune: `GardenRules` (crescer, colher, rebrotar, peso, mutações somadas com teto de 3, vizinhos), `ShopRules` (estoque igual em todos os servidores por janela de 5 min, compra), `ShowerRules` (janela da chuva a partir da abertura do servidor, alvos), `PlotLayout` (terrenos e canteiros sem sobreposição), `Hints`. Spec `StarGarden` garante lucro de toda planta e que planta mais rara rende mais por canteiro
- [x] M1 servidor: `MapBuilder` (praça com Loja de Sementes e Mercado com ProximityPrompt, 10 terrenos com 60 canteiros, área da casa reservada), `PlotService` (terreno ao carregar o perfil, nome do dono, canteiros liberados), `GardenService` (Plant, Harvest, HarvestAll, crescimento por `os.time` inclusive offline, 3 sementes iniciais, funil de onboarding salvo), `ShopService` (BuySeed e SellAll no balcão), `ShowerService` (chuva a cada 12 min, 6 impactos por terreno com dono online, mutação e vizinhos, aviso ao dono)
- [x] M1 cliente: `ClientState`, `Hud` (moedas, sacola, contagem da chuva, barra de sementes, Harvest All, dica), `GardenClient` (planta desenhada pelos atributos do canteiro, cresce, "Ready!", brilho e partículas da mutação; toque planta e colhe), `ShopClient` (janela da loja com estoque, preço e contagem até renovar; Mercado vende tudo)
- [x] Primeiro teste no Studio (2026-11-16, usuário): dica mandava comprar sementes, mas não havia moedas nem loja à vista. Causas: (1) bug no `PlayerData` compartilhado: `onLoaded` usava `BindableEvent`, que copia tabelas, então as 3 sementes iniciais iam para uma cópia; trocado por lista de funções; (2) loja longe do terreno. Adicionados: botões Seeds / Sell / Garden no HUD que levam até a loja (e abrem a janela), ao Mercado (e vendem) e de volta ao terreno (remote `GoTo`); terrenos do meio entregues primeiro; semente de resgate para quem entrar sem moedas, sementes, plantas e frutas
- [x] Segundo teste no Studio (2026-11-16, usuário, com print): nasce no terreno, sementes iniciais chegam, plantas crescem com contagem, dica e contagem da chuva aparecem. Corrigidos: botões Seeds/Sell/Garden sobrepostos (UIKit aumenta botões ao mínimo de toque; agora em coluna com UIListLayout), chão piscando por z-fighting (área da casa era placa fina sobre o chão; agora chão da horta e da casa são blocos lado a lado), placas "Empty plot" poluindo a praça (só aparecem em terreno com dono)
- [x] Terceiro teste no Studio (2026-11-16, usuário): colher, vender, comprar sementes e chuva funcionando. Lojas abrem pelo HUD sem teleporte (pedido do usuário). **M1 fechado**
- [x] M2: expansão de canteiros (+6 por compra até 60, custo 150 × 2,5ⁿ; botão Expand no HUD após a primeira colheita) e simulação de economia (`EconomySim` + `lune run tools/economy-sim/stargarden`). Jogador ativo simulado (2026-11-16): primeira colheita 30 s, incomum 1,5 min, rara 12,5 min, épica 57 min, 34 mil moedas/h com 1 h e 146 mil/h com 4 h, horta cheia em ~4 h. Lendária e mítica não aparecem em 4 h (estoque raro e estratégia simples do simulador); aceitável, rever com dados reais. Spec `StarGardenEconomy` trava as metas
- [x] M2: materiais (7 em `Config.materials`). Da horta: Algodão da Lua dá fibra, Cogumelo Brilhante dá esporo, Árvore Casca-Estelar dá 2 madeiras, com aviso "+2 Star Wood" na colheita. Da chuva: 60% dos impactos deixam um fragmento brilhante ao lado do canteiro (rocha 60, ferro 25, cristal 12, vazio 3), coletado pelo dono ao encostar, some em 2 min. Inventário em `data.materials`, enviado nos stats; tela de inventário entra com o modo construção
- [x] M2: modo construção. Grade de 16×16 células de 4 studs na área da casa, 12 andares (`BuildRules`, testado). 10 tipos de bloco (madeira, tijolo e vidro vendidos em pacotes de 10 na Build Shop; tábua estelar, tecido lunar, rocha, ferro, cristal, brilho e vazio virão das receitas), cada unidade vira qualquer forma (cubo, meio bloco, placa, rampa), giro de 90°, remover devolve o bloco, limite de 400. Servidor valida tudo (`BuildService`) e desenha a casa para todos. Cliente (`BuildClient`): botão Build no HUD, paleta com Shape/Rotate/Remove/Shop/Exit e blocos, fantasma translúcido (segue o mouse no PC, mostra o último toque no celular), só toque curto coloca para não confundir com girar a câmera. Simplificação: decoração também em células de 4 studs por enquanto (plano previa grade de 1 stud)
- [x] M2: bancada com 20 receitas (`CraftRules`, testado; `CraftService`; janela Workbench pelo botão Craft no HUD): 7 de blocos especiais a partir de materiais, 11 móveis (cadeira, mesa, cama, luminária, vaso, cerca, porta, tapete, estante, sofá, luminária de cristal) e 2 especiais que pedem fruta mutada (Fonte Dourada: fruta Golden; Lanterna do Vazio: fruta Void; usa a fruta com menos mutações). Receita aparece como "???" até o jogador ter tido todos os ingredientes (`data.discovered`). Móveis desenhados a partir de caixas do `Config.items`, colocados no modo construção (uma célula, giram, alguns atravessáveis: porta e tapete). Simplificação: fabricar é instantâneo no M2; fila com tempo entra no M3 com o produto "terminar agora"
- Studio sem DataStore começa com 5.000 moedas e 10 de cada material, para testar construção e bancada na hora (`GardenService`, só perfil descartável).
- [ ] M2: salvamento validado (precisa de "Enable Studio Access to API Services" no Studio) com crescimento offline e casa salva

- [ ] Antes do lançamento: traduções para português e espanhol de todo texto do jogo, pelo módulo compartilhado de textos; inglês continua o idioma base (`portfolio/MARKET.md`)

- [ ] Antes do lançamento: motivo para jogar junto (ponto fraco nos critérios v2, jogar com amigos = 1): adiantar do M3 visitas e curtidas, e avaliar regar a horta do amigo, chuva cooperativa ou trocas

## Experimentos

Nenhum.

## Cenas do PilotBlox (clipes TikTok, 2026-12-04)

`pilotblox/showcase.luau` (driver v2) e `pilotblox/stage.server.luau` (palco). Rojo não mapeia a pasta; nada em `src/` mudou. Provadas no Studio com `devloop/tools/showcase-scenes.mjs --critique`.

- Mantidas:
  - `nebula`: o palco planta a horta madura e chama `ShowerService.triggerNow` com o sorteio respondido (alvo = abóbora galáctica, mutação = nebula). A câmera fica baixa junto à planta, segue o meteoro de teleobjetiva e abre na abóbora quando ele cai. Marcadores `strike` em ~2,2 s e payoff `nebula` em ~2,4 s. Últimas notas 3 e 3; o crítico oscila entre 2 e 4 com a mesma montagem.
  - `build`: o palco dá os blocos que a bancada faz com o perfil de Studio (10 Star Wood e 10 Star Crystal viram 40 tábuas e 40 cristais) e o driver coloca uma casinha de 45 blocos pelo remote `Place`, no ritmo que o limite do remote aceita. Ela tem paredes de tábua, porta, janelas de cristal e telhado de rampas de cristal. A câmera recua enquanto a casa sobe, e o avatar entra pela porta no fim. Marcadores `build` em 0,2 s e payoff `house` em ~5,6 s. Últimas notas 3 e 4.
- Deixadas de fora:
  - `triple`: três meteoros na mesma planta, com até 3 mutações. Ficou com nota 2 em todas as tomadas depois de 4 ajustes: três quedas seguidas ficam confusas no quadro vertical.
  - `storm`: chuva inteira na horta, com payoff no 6º impacto. Nota 2 em todas as tomadas depois de 4 ajustes; os meteoros longe ficam pequenos demais.
  - `voidshard`: meteoro deixa um fragmento do vazio e o avatar o pega. As notas alternaram entre 2 e 3 depois de 5 ajustes, então a cena não é confiável.
  - `sell`: vender a abóbora nebulosa. Nota 2, porque o único retorno visível é um aviso pequeno no HUD.
- Problema do Studio que aparece em toda tomada e não vem destes arquivos: `ContentId: rbxassetid://203785492 failed due to: Asset type does not match requested type`.

## Métricas

Sem dados.

## Bugs

Nenhum aberto.

- Resolvido em 2026-11-16: publish saved do 01-star-garden falhava com `409 Server is busy` porque o place estava aberto no Studio. Com o place fechado, publicou (versão 27). Regra: testar com `rojo serve` num Baseplate local, não no place publicado.

## Não verificado no Studio

- Nada do Star Garden rodou ainda. Pontos de risco: personagem levado ao terreno ao nascer (`PivotTo` adiado), toque nos canteiros (raycast só em canteiros liberados e nas plantas), prompts das lojas, relógio do cliente (`GetServerTimeNow`) contra `os.time` do servidor, chuva visível e mutação aplicada.
- Primeira chuva começa 3 min depois de o servidor abrir; no Studio, aos 30 s (`ShowerService`).
