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
| 15 | Construir | O app cortava o detalhe de cada passo do roteiro em 600 caracteres e regravava cortado ao marcar um passo; o agente recebeu "Jogar junto" terminando em "Que fofo". | bug | corrigido em 98dd55a (3000 caracteres) |
| 16 | Construir | O salvamento não pôde ser testado no Studio: a place nova vem com "Enable Studio Access to API Services" desligado, e nada no app avisa ou liga isso. | informação faltando | aberto |
| 17 | Release | A release exige o servidor de dev fechado; com a fila do roteiro vivendo no app, não dá para soltar versão no meio de uma rodada. | atrito (nosso fluxo) | release depois da fila |
| 18 | Medir | Ligar a telemetria pede criar um Secret no Creator Hub à mão (nome, token, domínio). A chave Open Cloud do usuário não tem o escopo de Secrets (403), e o app não oferece fazer isso por ela. Para um iniciante é o passo mais técnico até aqui. | informação faltando | aberto (pendência do usuário) |
| 19 | Construir | Sons: o agente deixa 6 slots em `Config.sounds` com o que procurar, e a pessoa precisa achar ids na Toolbox. Achei pela busca de assets do Studio (MCP) sons grátis que carregam; o app não tem um passo de sons. | informação faltando | aberto (U27) |
| 20 | Construir | A fila do roteiro rodou 16 execuções no plano do Claude sem parar sozinha por erro: passos grandes foram divididos pelo agente, e o limite de turnos novo bastou. | — | ok |
| 21 | Lançar | Imagens no Codex pela galeria nova (U29) no app real: 1 ícone e 3 miniaturas ótimas, a galeria escolheu, apagou e enviou 4 imagens. O seletor "Ícone/Miniatura" tem o mesmo texto que o passo "2 Ícone e miniaturas" da barra, fácil de errar (fiz um ícone a mais). | atrito de UI | aberto |
| 22 | Lançar | Produtos: "Conferir no Roblox" → "Criar 20 produtos" funcionou de primeira. Passes (2) não têm lugar no Lançar, e a chave do usuário não tem o escopo de passes (403); o agente tinha posto "Abre em breve" no lugar. | informação faltando | aberto (U27) |
| 23 | Medir | Os arquivos da telemetria que o PilotBlox instala (`Core.luau`, `Telemetry.luau`) falhavam na verificação de formatação do jogo, e o agente não pode mexer neles. | bug | corrigido: a verificação de formatação deixa o kit de fora |
| 24 | Publicar | **Segurança:** no app, o plugin de diálogo do Tauri troca `window.confirm` por uma versão assíncrona (devolve Promise), então todo `if (!window.confirm(...)) return` seguia sem esperar: publicar ao vivo, anúncios, mudar de plano, enviar imagens, criar produtos, tornar público, desfazer e apagar imagem. Visto ao publicar o Critter Trail ao vivo sem nenhuma confirmação. | bug | corrigido: `confirmed()` espera a resposta |
| 25 | Publicar | **Segurança (cont.):** a capability só permitia `dialog:allow-open`, então o `confirm` era recusado sem mostrar nada; com a correção anterior as ações ficavam travadas. Liberado `dialog:allow-message`; diálogo nativo confirmado no app. | bug | corrigido em 1584576 |
| 26 | Lançar | "Enviar nome, descrição e traduções" pelo login do Roblox no app (U28) funcionou ao vivo: "Texto da página enviado. Idiomas: pt, es, zh-hans." | — | ok |
| 27 | Lançar | "Jogadores por servidor" (8, um por lote) só tem o caminho manual; a chave não tem escopo de places (403) e os scripts não tratam. Um 9º jogador ficaria sem lote. | informação faltando | pedido ao agente (mandar para outro servidor); tamanho 8 fica com o usuário |

## Resultado

Critter Trail (`C:\Users\vitor\Documents\PilotBlox\critter-trail`, slot 08, experiência 10778699093, place 79757526004438) está **público**: "Critter Trail: Pet Run & Farm", https://www.roblox.com/games/79757526004438. Versão 4 ao vivo, questionário enviado (Minimal, 5+), página com nome, descrição e traduções (pt, es, zh-hans), ícone e 3 miniaturas feitos no Codex, 20 produtos (sacos de trevos, Festa na Fazenda, 16 skins).

Tudo pelo PilotBlox no plano do Claude: 1 ideia nova + 2 revisões, a primeira versão e 25 execuções do agente (roteiro e pedidos), sem nenhum crédito gasto depois da correção das ideias. O jogo tem corrida em 3 faixas com pet de apoio (8 pets, cada um com habilidade e níveis), fila de bichinhos que foge no tropeço (sem violência), Clareira para guardar ou arriscar, 4 zonas, fazenda que gera trevos, loja por trevos e por Robux, decorações compradas e ganhas na trilha com lugar escolhido, álbum com 40 bichos, Bicho da Semana, visitas, carinho e selos, salvamento, inglês com pt e es, sons e efeitos, telemetria com funil.

Conferido: verificações (build, formatação, lint, 300 testes), Play no Studio pelo MCP (corrida, fila, loja, idioma, 6 sons carregando), API pública do Roblox mostrando o jogo. Não conferido: compra real, salvamento real (Studio sem acesso às APIs), carinho e visita com dois jogadores, celular de verdade, telemetria chegando (falta o Secret).
