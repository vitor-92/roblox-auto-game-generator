# Rodada de ponta a ponta 2 — 2026-11-23

Pedido do usuário: um jogo novo do zero até público, feito pelo PilotBlox, com todas as decisões tomadas sem perguntar. Corrida sem fim na floresta, com cara de Roblox. Os personagens são animais, com skins diferentes por animal. Nenhuma violência contra os personagens, para não pesar no questionário de idade. Uma fazendinha onde o jogador deixa os animais conquistados ou comprados, que geram renda para construir a própria fazenda. Outros jogadores podem visitar. Itens comprados e conquistados são postos na fazenda.

Como na rodada 1: app real (`cargo tauri dev` com depuração remota), em português, código na conta do Claude e imagens no Codex. Uma pessoa sem experiência pede com palavras simples; as decisões de design são minhas. Os passos que pedem o cookie (criar a experiência, texto da página, questionário, tornar público) vão pelos scripts, como no caso do usuário; o caminho de quem não tem cookie é a janela de login nova (U28), que precisa da senha do usuário e fica anotada.

Classificação dos achados: **bug**, **informação faltando**, **atrito de UI**, **agente errou o pedido**.

## Decisões de design

- Ação principal: a pessoa corre com o próprio avatar transformado em animal numa trilha da floresta com 3 faixas. Pula troncos, desvia de pedras e passa por baixo de galhos, juntando bolotas (moeda) e ovos/filhotes raros.
- Sem violência: bater num obstáculo só faz o animal tropeçar e rolar, sem dano. A corrida acaba e mostra o placar; nada sangra nem morre. Nenhum predador.
- Animais: começa com um (coelho). Outros se ganham na corrida (um ovo/filhote raro) ou se compram com bolotas. Cada animal tem skins por cor (bolotas) e algumas especiais (Robux, só cosméticas).
- Fazendinha: cada jogador ganha um terreno no servidor. Os animais conquistados ficam lá e geram bolotas por minuto, também com o jogador correndo. Itens (cercas, árvores, casinhas, flores) se compram e se ganham, e são postos no terreno em encaixes.
- Visitar: um botão mostra as fazendas do servidor e leva o jogador até elas; ele pode dar um "coração" (curtida) por dia a cada fazenda.
- Loja: botão sempre na tela, com abas Animais, Skins, Itens e Robux.
- Robux: só conforto e cosmético (ex.: bolotas em dobro para sempre, skin especial, mais encaixes na fazenda). Nada aleatório por Robux.

## Achados

| # | Etapa | Achado | Tipo | Situação |
|---|---|---|---|---|
| 1 | Ideia | "Nova ideia" cobra créditos mesmo com "Meu plano do Claude" escolhido; a tela de Conta de IA promete "nenhum crédito é cobrado". O usuário confirmou: ideias devem rodar na assinatura do Claude. | bug | corrigido em d5892bf (U30) |
| 2 | Ideia | Com o teto de testes do servidor gasto, a ideia para com "O limite de gasto foi atingido", que parece o limite da pessoa (o dela estava em 106 de 2.000). | informação faltando | texto de `error.spend_cap` trocado em d5892bf |
| 3 | Ideia | "Nova ideia" com o tema vazio já começa a escrever uma ideia aleatória (cobrada) sem botão de cancelar; cliquei sem querer antes de digitar o tema. | atrito de UI | aberto |
| 4 | Início | Anzol Orbital, já público, aparece como "Próximo: 3. Testar" no Início. | bug | aberto |
| 5 | Construir | "Executar fase"/"Executar tudo" num jogo novo não faz nada e não avisa: a fila só lia `roadmap.json`, que ainda não existe, e nunca pedia a primeira versão. | bug | corrigido em 4910a31 |
| 6 | Construir | O pedido de primeira versão cola a ideia inteira e passou de 4.000 caracteres ("Descreva a tarefa em até 4000 caracteres."): ideia longa não consegue começar nem pelo "Rodar". | bug | corrigido em bedb718 (16.000 para a primeira versão) |
| 7 | Construir | "Em andamento: Em andamento: o roadmap mostra o próximo passo" aparece com o rótulo repetido. | atrito de UI | aberto |
| 8 | Publicar | "Criar a experiência" (login do Roblox no app, U28) funcionou ao vivo: criou e ligou a experiência num clique. Mas cria na hora, sem confirmar, e com o nome da pasta ("critter-trail") em vez do nome do jogo ("Critter Trail"). | atrito de UI | aberto |
| 9 | Construir | A primeira versão não testou no Roblox porque não havia Studio aberto; o app só abre o Studio na place ligada, e ligar fica no passo 4, depois de Construir e Testar. | informação faltando | aberto |
| 10 | Testar | O jogo saiu todo em português (placas, botões), porque a pessoa escreveu em português; nada nas instruções pedia texto em inglês com traduções. | agente errou o pedido | instrução nova em ROBLOX_CRAFT.md (153e157); o jogo ainda precisa trocar |
| 11 | Testar | "Jogar" abriu o Studio na place ligada, sincronizou o código e começou o teste sozinho; funcionou de primeira. Console: um asset (203785492) com tipo errado. | — | ok |
| 12 | Construir | O passo da loja parou no limite de 40 turnos (102 chamadas) quando já escrevia o STATE.md: o trabalho ficou sem commit e a fila parou com "a última execução não terminou". | bug | corrigido: a fila segue após limite de turnos (767008b) e o plano próprio tem 4× os turnos (c0fabad) |
| 13 | Testar | Primeiro teste jogando (Studio via MCP): o lote, a Pipoca, o arco, a corrida com fila de coelhinhos, o riacho, o tropeço que leva metade da fila, os objetivos e a loja por trevos funcionam. A dica do tutorial fica em cima do avatar correndo. | atrito de UI (do jogo) | pedido ao agente |
| 14 | Testar | "Confira com os próprios olhos" pede salvar o progresso e celular antes de existirem no roteiro (salvar vem na fase "Evoluir"); o passo Testar fica como "Falta" mesmo com o teste feito. | informação faltando | aberto |
