# Rodada Wobble Movers — 2026-11-24/25

Pedido do usuário: terminar o jogo "Wobble Movers" (`C:\Users\vitor\Documents\PilotBlox\wobble-movers`, já com 33 de 36 passos do roteiro) até publicar, tudo pela plataforma, com as ações dentro do app automatizadas; o que faltar na plataforma, implementar e contar.

Como: app real dirigido por CDP (depuração remota do WebView2, driver `cdp.mjs`), código no plano do Claude, imagens no Codex, confirmações nativas aceitas pelo script de diálogo. Primeiro com `cargo tauri dev`; depois de um reinício acidental (abaixo), com cópias compiladas fixas (`tauri build --debug --no-bundle`, `CARGO_TARGET_DIR` próprio por cópia).

## Caminho no app

1. Construir: "Executar tudo" → fila com os 3 passos abertos (celular, sons e efeitos, página e lançamento), todos marcados; roteiro 36/36.
2. Testar: verificações (build, formatação, lint, 117 testes) passaram; "Criar a experiência" pela conta do Roblox criou "Wobble Movers" (10778942903, place 137450221592458), privada, com o nome certo; "Publicar versão salva" (versão 2); "Jogar" abriu o Studio no jogo e rodou o teste: só avisos esperados (asset do modelo vazio; APIs bloqueadas no Studio).
3. Lançar: o agente escreveu `page.json` (nome, descrição, pt/es/zh-hans, 8 por servidor) e `passes.json`; ícone e 3 miniaturas no Codex e enviados; 10 produtos criados; **3 passes criados (recurso novo)**; o agente ligou os ids no `Config`; **questionário (recurso novo)**: 232 perguntas, respostas do agente, classificação "Minimal", enviado; texto da página enviado; **jogadores por servidor = 8 (recurso novo)**.
4. Publicar: "Publicar ao vivo" → versão 3 no ar. A experiência continua privada: tornar pública é um clique em Lançar › Colar no Creator Hub › "Tornar o jogo público", deixado para o usuário decidir.

## Achados

| # | Etapa | Achado | Tipo | Situação |
|---|---|---|---|---|
| 1 | Construir | Mudar Rust com o `tauri dev` aberto recompila e reinicia o app, matando a execução local do agente (no plano próprio ela roda dentro do app). | atrito (nosso fluxo) | rodadas usam cópia compilada fixa |
| 2 | Construir | "Parar" numa execução do plano próprio cujo app saiu não parava: o pedido de parada só chega no próximo relato, que não vem. | bug | corrigido: calada há 1 min para na hora |
| 3 | Lançar | Passes de jogo não tinham lugar no app (U27 (1)). | falta | feito (U37) |
| 4 | Lançar | Ids dos produtos e passes criados não chegavam ao código sem pedido explícito. | falta | regra na skill `base` + botão "ligar os ids" |
| 5 | Lançar | Questionário só existia como texto para colar (U27 (2)). | falta | feito (U38) |
| 6 | Lançar | O questionário e "tornar público" só apareciam depois do texto da página. | atrito de UI | corrigido |
| 7 | Lançar | Jogadores por servidor só pelo Creator Hub, à mão; com 8 quintais, um 9º jogador ficaria sem quintal. | falta | feito: botão com a conta do Roblox |
| 8 | Testar | Experiência nova sem "Enable Studio Access to API Services": salvar não dá para testar no Studio (achado 16 da rodada 2). | falta | feito: ligado ao criar e botão "Ligar para mim" no aviso |
| 9 | Lançar | O seletor Ícone/Miniatura não mostrava qual estava ativo e "Thumbnail" casa com o passo "Icon and thumbnails"; saiu um segundo ícone. | atrito de UI | corrigido: "Ícone quadrado"/"Miniatura larga", `aria-pressed`, troca para miniatura depois de um ícone |
| 10 | Testar | Um clique meu desligou "Aprovar testes automaticamente" (o rótulo contém "play"); o classificador de permissões não deixou religar. | — | o usuário religa em Testar |
| 11 | Testar | A cópia compilada abre em inglês e com o armazenamento local separado (outra origem): fila e conceito do jogo não vêm junto. | atrito (nosso fluxo) | anotado |
