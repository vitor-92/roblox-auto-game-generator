# Rodada 4 — um jogo do zero até público, só pelo PilotBlox (2026-11-25)

Jogo: **Sail the Rain Gutter** (pasta `Documents/PilotBlox/sail-the-rain-gutter`), experiência 10778951606, lugar 124612069893091.
Link: https://www.roblox.com/games/124612069893091

## Caminho feito no app

1. Ideias: ideia nova "Gutter Boats" (nota 53, execução fraca) → "Change this idea" pedindo para simplificar → "Sail the Rain Gutter" (58).
2. Novo jogo a partir da ideia; experiência criada pelo app com a conta Roblox (acesso do Studio às APIs ligado junto).
3. Construir: primeira versão + "Run all" no roteiro: 22 passos seguidos sozinhos (fila no app todo), parou no passo de criador "First play test".
4. Testar: checks (build, formatação, lint, 418 testes) → Play abriu o Studio com o jogo e começou o teste → loop, save, loja e passes conferidos → 5 de 5 marcados.
5. Publicar: versão salva 2, depois ao vivo (versão 3).
6. Lançar: página pelo agente → ícone + 3 miniaturas (plano ChatGPT) → 5 produtos e 3 passes criados → agente ligou os ids → texto da página em 4 línguas enviado → questionário (232 perguntas, agente respondeu, "Minimal") enviado → **tornado público**.

## Achados

| # | Etapa | Achado | Tipo | Situação |
|---|---|---|---|---|
| 1 | Ideias | Enquanto a ideia nova é escrita, a ideia anterior continua aberta embaixo, como se fosse o resultado. | atrito de UI | corrigido em 0.1.33: a anterior some enquanto a nova é escrita |
| 2 | Ideias | "Players" abre na última escolha (17+ ficou de outra ideia); quem não percebe gera para o público errado. | atrito de UI | mantido: lembrar a última escolha é de propósito |
| 3 | Ideias | Nota 53 com execução 1: "Change this idea" com um pedido de simplificar subiu para 58 (execução 2). Funcionou bem. | — | ok |
| 4 | Novo jogo | Formulário veio preenchido (nome, pasta padrão) e abriu a tela Construir com a ideia e o roteiro. | — | ok |
| 5 | Construir | O cartão "A ideia" mostra a ação principal inteira (um bloco de 20 linhas). | atrito de UI | corrigido em 0.1.33: texto longo corta em 3 linhas com "Mostrar tudo" |
| 6 | Construir | O roteiro inicial copia seções inteiras da ideia em cada passo: a lista vira parede de texto. | atrito de UI | corrigido em 0.1.33: idem, nos detalhes de cada passo |
| 7 | Construir | A fila só avançava com a tela Construir aberta; em outra tela ela parava em silêncio entre uma execução e outra. | bug | corrigido: executor da fila no app todo, com um spinner ao lado do jogo no menu |
| 8 | Visão geral | Com o agente trabalhando, "Agora" pedia "Revisar e salvar" as alterações que ele ainda estava fazendo, e não dizia que havia uma execução. | atrito de UI | corrigido: "O agente está trabalhando" + "Acompanhar" |
| 9 | Construir | O Wobble Movers foi publicado sem som: o agente deixa os ids de áudio em 0 e manda a pessoa achar sons na loja (achado 19 da rodada 2). | falta | feito: ferramenta `find_sound` (loja de criadores do Roblox, só efeitos grátis) e regra de nunca deixar id 0 |
| 10 | Construir | A fila "Executar tudo" fez 22 passos seguidos sozinha e parou no passo de criador ("Primeiro teste"), como devia. Sons com ids reais da loja. | — | ok |
| 11 | Testar | Com o Studio aberto em OUTRO jogo (Wobble Movers), o app dizia "Este jogo está aberto no Studio"; o Play copiaria os scripts deste jogo para dentro do outro. | bug grave | corrigido em 0.1.34: uma janela única com outro jogo não conta como este |
| 12 | Testar | Checks: build, formatação, lint e 418 testes passaram em 2 s. | — | ok |
| 13 | Lançar | "Ask the agent" leva à tela Construir e já inicia a rodada, enquanto "ligar ids" e "questionário" só preenchem o pedido e esperam Run: três comportamentos para o mesmo tipo de botão. | atrito de UI | corrigido em 0.1.35: os pedidos escritos pelo app começam direto |
| 14 | Lançar | Ao criar os produtos, a parte 3 se marcava feita e a tela pulava para a parte 4, deixando os passes sem criar e os ids fora do código. | bug | corrigido em 0.1.35: a parte só fecha com passes no Roblox e ids ligados; a tela fica na parte 3 |
| 15 | Lançar | Texto da parte 4 dizia "o questionário continua na página dele, abaixo", mas ele mudou para a parte 5. | texto | corrigido em 0.1.35 |
| 16 | Menu | "Lançar" ficava verde com página e ícone prontos, antes do jogo ser público. | bug de estado | corrigido em 0.1.35: só fica verde quando público |
| 17 | Testar | A linha do template do Roblox (203785492) contava como "1 problema" e oferecia "Pedir ao agente para corrigir". | atrito de UI | corrigido em 0.1.35: não conta; vira só uma nota |
| 18 | Lançar | Só a 1ª miniatura feita entrava na página; as outras pediam "Adicionar à página" uma a uma. | atrito de UI | corrigido em 0.1.35: as 3 primeiras entram sozinhas |
| 19 | Lançar | board.json perdia a marca "questionário enviado" ao ser lido de novo. | bug | corrigido em 0.1.35 |
| 20 | Testar | "Abrindo o Studio…" aparecia duas vezes. | texto | corrigido em 0.1.35 |
| 21 | Lançar | Depois de tornar público, a tela voltava para a parte 1 (Preparar a página). | atrito de UI | corrigido em 0.1.35: abre em "Tornar público", com "O jogo é público" |
| 22 | Testar | Play abriu o Studio com o jogo, esperou carregar e começou o teste sozinho; Parar leu a saída. Save, loja e loop conferidos. | — | ok |
| 23 | Lançar | Questionário: 232 perguntas, respostas do agente com 3 pontos para confirmar, classificação Minimal, enviado; jogo tornado público pelo app. | — | ok |
| 24 | Construir | Marcar à mão o passo "Primeiro teste" deixa roadmap.json como alteração não salva. | atrito pequeno | aberto |
| 25 | Jogo | Depois de público, o criador jogou: barco a 12 studs/s (mais lento que andar, 16) e HOP só livrava grades; folha, tampinha e graveto batiam com o barco no ar. Os números vieram da ideia (servidor) e o agente seguiu. | falta de regra | corrigido: `ROBLOX_CRAFT.md` e `idea-new.md` ganham velocidades contra o avatar (montaria começa em 24+, topo 40-50), espaçamento que cresce com a velocidade e "o que parece pulável é pulável"; o jogo foi corrigido por um pedido ao agente no app (24→50 studs/s, HOP livra lixo baixo, lata alta com dica) e publicado como versão 4 |
| 26 | Cabeçalho | "Alterações não salvas: 12" ficou no topo depois que o agente salvou (git limpo): a contagem só era lida ao abrir o jogo. | bug de estado | corrigido em 0.1.36: relê quando a execução do agente termina |
| 27 | Lançar | O agente mudou o texto da página, mas "Página no Roblox" continuava "Tudo colado": nada avisava que o Roblox tinha o texto antigo. | bug de estado | corrigido em 0.1.36: o app guarda uma impressão do texto enviado; se `page.json` muda, a parte reabre com "O texto da página mudou: envie de novo" |
| 28 | Servidor | `npm test` do servidor falha inteiro ("reading 'config'") quando o terminal está em `c:\` minúsculo: o vitest carrega duas cópias. | ambiente | anotado: rodar pelo caminho `C:\` |
| 29 | Paralelo | Pedido do criador: fazer vários jogos ao mesmo tempo. Antes: uma execução por computador e o agente agindo no jogo aberto na tela. | falta | feito (0.1.37 + servidor): cada execução carrega o jogo dela (`project` em cada chamada, só para apps que avisam `parallel`), trava por jogo, aprovações em fila, fila "Executar tudo" de cada jogo anda sozinha. Conferido com 3 jogos construindo juntos, cada commit no seu jogo |
| 30 | Paralelo | Execuções na conta Claude própria tinham limite de 2 por conta. | limite | subido para 3 (sem custo nosso); o jogo de cada execução fica no banco, então reiniciar o servidor não manda o commit para o jogo errado |
| 31 | Ideias | Um deploy do servidor no meio da escrita perdeu a ideia sem aviso (o trabalho vive na memória do servidor). | bug | corrigido em 0.1.39: a tela diz que a ideia se perdeu e pede de novo |
| 32 | Construir | O passo "Page and launch" do roteiro rodou duas vezes sem fechar (depende do Lançar) e parou a fila; o agente criou produtos nesse passo. | atrito | aberto: o passo deveria fechar quando o Lançar termina, ou não estar no roteiro do agente |
| 33 | Lançar | A marca "ids para ligar" não saía depois de pedir ao agente: a marca era gravada dentro do estado do React e a tela trocava antes. | bug | corrigido em 0.1.38: grava direto no board.json |
| 34 | Construir | Marcar à mão "Primeiro teste" deixava roadmap.json sem salvar, e o cartão "Alterações" dizia "Tudo salvo". | bug | corrigido em 0.1.38 (fecha o achado 24): salva sozinho quando é a única alteração |
| 35 | Testar | "Pedir ao agente para corrigir" só preenchia o pedido, diferente dos outros botões. | atrito | corrigido em 0.1.39: começa a execução direto |
| 36 | Jogos | Checks verdes, mas jogar achou 3 bugs: loja do Torre vazia (ZIndex Global), Sock sem obstáculos (`ClearChildren` derrubava o carregamento), Pancake sem pagar a rodada (servidor recusava toda virada: hora 1,7e9 > limite 1e9). | qualidade | os 3 corrigidos pelo agente via app e publicados; regras novas no ROBLOX_CRAFT (ZIndex Sibling, faixas reais, servidor sempre responde) |
| 37 | Construir | O passo "Page and launch" do roteiro gastava duas execuções e parava a fila (achado 32). | atrito | corrigido em 0.1.40: a fila pula esse passo, ele leva ao Lançar e se marca sozinho quando o jogo fica público |
| 38 | App | "Update now" com execuções em andamento reiniciou o app, matou as 3 execuções e o servidor seguiu achando que rodavam: as filas ficaram 40 min paradas. | bug | servidor encerra execuções silenciosas ao consultar o andamento (no ar); a janela de atualização avisa quantas execuções vão parar (0.1.41) |
| 39 | Lançar | O Roblox recusou o questionário do Noodle (400) por uma resposta a uma pergunta fora do caminho escolhido. | bug | corrigido em 0.1.41: o app só envia as respostas do caminho; reenviado e aceito |
| 40 | Lançar | "Tornar público" bateu no limite do Roblox (429, 6 jogos públicos no mesmo dia) e a mensagem mandava responder o questionário. | texto | corrigido em 0.1.41: mensagem própria do limite; tentativa automática a cada 30 min até os 3 ficarem públicos |
| 41 | Jogos | FPS para crianças (Duck Blasters): blasters de brinquedo, gosma, quem é atingido vira pato; nenhuma palavra de violência no código; classificação Mild (impacto de desenho). | — | ok |
