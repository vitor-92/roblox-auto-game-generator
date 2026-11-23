# Rodada de ponta a ponta — 2026-11-22

Objetivo: levar um jogo novo pelas 7 etapas do PilotBlox como uma pessoa sem experiência usaria, corrigindo o produto a cada problema. Jogo: ainda não escolhido (sai da tela Ideias).

Classificação dos achados: **bug**, **informação faltando**, **atrito de UI**, **agente errou o pedido**.

## Bloqueio no início

- Para dirigir o app real (`cargo tauri dev` com depuração remota do WebView2, driver CDP próprio), o app instalado (0.1.22) precisa estar fechado: as duas cópias usam o mesmo login no cofre ("PilotBlox") e brigariam pela conexão do aparelho, e o `single-instance` faz a cópia nova só focar a instalada. Fechar o app do usuário foi barrado pelo classificador de permissões; pedido ao usuário por notificação (fechar pela bandeja > Sair). Enquanto isso: fase 2 (Codex) adiantada e passada da persona pela demonstração (`?demo`, dados de exemplo; **não é o app real**).

## Fase 2 adiantada: Codex na conta do usuário

- Feito em `337086d` (U23 no STATE). Sondagem real do Codex 0.169: as ferramentas MCP passam pelo modo de código; sem aprovação automática do servidor MCP a chamada falha; com a sandbox somente leitura o modelo recusava `write_file` até as instruções esclarecerem. Teste real ignorado `real_codex_uses_pilotblox_tools` passou.
- Falta: repetir a etapa Construir do jogo com o Codex e comparar com o Claude.

## Passada da persona pela demonstração (UI, sem agente)

| # | Tela | Achado | Tipo | Situação |
|---|---|---|---|---|
| 1 | Novo jogo | Botão "Criar jogo" desligado até escolher uma pasta, sem dizer por quê; texto fala em "projeto Rojo" e "histórico próprio" | atrito de UI | corrigido: pasta padrão `Documentos\PilotBlox` (criada na hora), texto simples nas 4 línguas |
| 2 | Ideias | Critérios com rótulos misturados em inglês ("CORE ACTION") | bug (só na demo: ids velhos no `mock.ts`; o servidor usa os ids certos) | corrigido na demo |
| 3 | Visão geral | "Defina os ids da experiência e do lugar", "Os números estão desligados": jargão | atrito de UI | corrigido: "Ligue o jogo ao Roblox", "Ainda não coleta os números dos jogadores" |
| 4 | Construir > Roteiro | "Primeiro teste jogando" oferece "Pedir ao agente", mas só a pessoa pode jogar; a fila "Executar tudo" mandaria o agente para ele e travaria | atrito de UI / bug | corrigido: o passo vira "Jogar em Testar" (link) e a fila pula esse passo |
| 5 | Início | Lista de jogos mostra o caminho da pasta (`C:\Games\...`) e "2 alterações não salvas" | atrito de UI (leve) | anotado |
| 6 | Visão geral | "Última mudança: New game" em inglês (mensagem do primeiro commit vem do núcleo) | atrito de UI (leve) | anotado |
| 7 | Testar > Verificações | "Build, formatação, lint e testes": jargão, e não diz o que fazer se falhar | atrito de UI / informação faltando | corrigido: "Leva alguns segundos. Se algo falhar, peça ao agente para corrigir." |
| 8 | Publicar > Conecte | Passo 1 manda criar a experiência no Studio, mas o botão abre o Creator Hub; em Testar o mesmo passo abre o Studio | atrito de UI | corrigido: passo 1 abre o Roblox Studio; "Abrir minhas criações" foi para o passo 2, onde se copia o link |
| 9 | Lançar | "page.json", "products.json", "ids da experiência e do lugar inicial no cartão Roblox" | atrito de UI | corrigido nas 4 línguas: "texto da página", "lista de produtos", "Ligue o jogo ao Roblox antes, no passo Publicar" |
| 10 | Publicar | Cartão "Roblox" com "Id da experiência" e "Id da place inicial" aparece antes de ligar o jogo, repetindo o guia | atrito de UI | anotado |


## Rodada 2: jogo novo até público, no app real

Pedido do usuário (2026-11-22): um jogo novo do zero até público pelo PilotBlox, conferindo cada passo para quem não tem experiência. No caso dele, o que só o cookie faz (criar a experiência, página, questionário, público) pode ser feito pelos scripts; para os usuários, o passo a passo dessas partes tem que estar claro no app. App: `cargo tauri dev` com depuração remota (o instalado foi fechado), em português, Código no Claude (Max), Imagens no Codex (ChatGPT).

| # | Etapa | Achado | Tipo | Situação |
|---|---|---|---|---|
| 11 | Configurações > Conta de IA | Codex aparece "sem login" com login feito: `codex login status` responde no stderr e o app lia só o stdout. Travaria também as execuções e as imagens no Codex | bug | corrigido em `c286e70` (teste real `real_codex_status_reads_the_sign_in`) |
| 12 | Ideias | O veredito de nota boa ainda mandava "construir com blocos cinza", contra o pedido de avatar, mapa e loja | informação errada | corrigido em `9b7d4eb` |
| 13 | Ideias | Ideia nova "Anzol Orbital" (67) saiu em português, com avatar, mapa (Praça, torres) e a loja no mapa (Oficina do Seu Zé, itens por moedas e por Robux): os prompts novos (`dc7e039`) funcionaram | conferido | — |
| 14 | Novo jogo | Depois de "Criar jogo" o app voltava para Início em vez de abrir o Construir (o fechamento do formulário sobrescrevia o endereço) | bug | corrigido em `4daf7ca` |
| 15 | Construir | O primeiro pedido prometido ("já fica escrito no passo Construir") sumia: o cartão do agente apagava o pedido ao montar e era montado de novo enquanto a página carregava | bug | corrigido em `4daf7ca` (só apaga quando a execução começa) |
| 16 | Construir | Jogo recém-criado já mostrava "1 alterações não salvas": o app grava `pilotblox.json` (ideia de origem) depois do primeiro commit; o mesmo ao ligar os ids e no teto de anúncios. Plural errado e jargão | bug / atrito de UI | corrigido em `42a9c21` (commit só desse arquivo) e `9b7d4eb` (texto "Mudanças não salvas: N"; some do cartão da Início) |
| 17 | Construir > Roteiro | "A primeira versão escreve um feito para o seu jogo": frase quebrada | atrito de UI | corrigido em `9b7d4eb` |
| 18 | Construir | O pedido da primeira versão não levava a loja do conceito, que o primeiro build agora precisa posicionar no mapa | agente sem informação | corrigido em `8718167` |
| 19 | Construir | Primeira versão pelo Claude (Max): 41 passos, ~25 min. Mapa de peças (Praça, Torre 1 com elevador, deck), Seu Zé entrega a vara, céu com 5 tipos de objeto, lançar arrastando, faixa verde, moedas em `leaderstats`, 28 testes das regras. Oficina, Ferro-Velho e Observatório no mapa com "em breve". Roteiro atualizado (passo 1 marcado, "Oficina do Seu Zé" na primeira fase) e "o que o jogo tem hoje" com 3 itens que batem com o código. Resposta final em português simples e honesta (Studio fechado, só verificações automáticas) | conferido | — |
| 20 | Testar | Verificações: build, formatação, lint e 28 testes passaram | conferido | — |
| 21 | Testar > Jogar | Para jogar, o app pede antes criar a experiência e enviar uma versão privada: a experiência foi criada pelo script com cookie (`create-universe.ps1`, caso do usuário); para os usuários, o app manda fazer File › Publish to Roblox no Studio | conferido (caminho do cookie) | — |
| 22 | Testar | Depois de ligar a experiência no Testar, o Publicar ainda mostrava o guia e "Ligue o jogo ao Roblox" (a página do jogo não era avisada) | bug | corrigido em `87a1586` |
| 23 | Testar | O passo 3 "Enviar versão privada" nunca ficava marcado, mesmo depois do envio | bug | corrigido em `a07fdd8` |
| 24 | Testar | "Enviar versão privada" leva ao Publicar, onde o botão se chama "Publicar versão salva": dois nomes para a mesma coisa, ida e volta entre telas | atrito de UI | anotado |
| 25 | Testar > Jogar | Studio abriu com o jogo e o teste começou (o app abre o Studio com a experiência). No Studio: avatar na Praça, elevador sobe, Seu Zé entrega a vara, arrastar e soltar lança, erro mostra "Errou! Mire onde ele VAI estar". Não conferido: fisgar e a puxada (a mira com mouse é difícil de acertar pelo MCP) | conferido em parte | — |
| 26 | Testar > Ler erros | "Parar e ler erros" dizia "Nenhum erro" com sons quebrados no Output: o app parava antes de ler, e parar limpa o log; falhas de asset não contavam como problema | bug | corrigido em `02e08d0` (lê antes de parar, conta "failed to load"/"not approved", uma vez cada) e `2ec78b2` (plural) |
| 27 | Jogo | O agente usou ids de som inventados (`rbxassetid://911864050`, `rbxasset://sounds/swoosh.wav`, `203785492`): "not approved for the requester" | agente errou | regra nova em `0b66b43` (nunca chutar id; id 0 na configuração e lista para o criador) |
| 28 | Jogo | Texto do botão de lançar ("ARRASTE E SOLTE") ilegível sobre o laranja; a dica do topo não muda ao chegar no telhado; textos do jogo só em português (a base de jogos do Roblox é inglês, com traduções) | agente (qualidade) | vai para o pedido de correção |
| 29 | Construir | Clique em "Rodar o próximo passo" (logo acima da caixa) apagou o pedido de correção que eu tinha escrito na caixa | bug / atrito de UI | corrigido em `a5a3478` (a caixa só esvazia quando é ela que roda) |
| 30 | Construir | O cartão do agente oferecia "Rodar o próximo passo" para "Primeiro teste jogando", que só a pessoa faz | bug | corrigido em `49d9758` (vira "Jogar em Testar") |
| 31 | Testar | **O Studio rodava o código da última versão enviada, não o do computador**: o Jogar do criador e o `studio_play` do agente testavam código velho, e as execuções relatavam "sem erros" sobre ele. Nada sincronizava os scripts (pendência da F5.8) | bug grave | corrigido em `b942d5a`: antes de cada Play o app copia os scripts das pastas do `default.project.json` para o lugar aberto, pelo MCP do Studio (`execute_luau` no modelo de edição, regras de arquivo do Rojo; só scripts e pastas). Conferido: Oficina, Ferro-Velho, Álbum, Chefe e Sacola apareceram no Studio |
| 32 | Testar | Loja conferida no Studio: janela "Oficina do Seu Zé" clara, compra de linha 900→750 com "LINHA MELHOR!"; o Meteoro Chefe caiu com os vizinhos | conferido | — |
| 33 | Jogo | Árvores na frente das placas da Oficina e do Observatório; o caminhar automático não acha rota até o balcão; avisos grandes se sobrepõem à janela da loja | agente (qualidade) | anotado para polimento |
| 34 | Testar | O aviso `rbxassetid://203785492` vem do lugar-modelo do Roblox, não do jogo, mas o app oferece "Pedir ao agente para corrigir" | atrito de UI | anotado |
| 35 | Agente | "1 passos" no andamento (plural) | atrito de UI (leve) | anotado |
| 36 | Dev | O Studio aberto pelo app de desenvolvimento fecha quando o `cargo tauri dev` reinicia (processo filho); não acontece no app instalado | só desenvolvimento | — |
| 37 | Construir | "Salvar o progresso" pelo agente: DataStore `anzolorbital_player_v1` com tentativas, salva ao sair, a cada 2 min e ao fechar o servidor; dado que não carregou não sobrescreve; 82 testes. Não conferido ao vivo: o Studio bloqueia DataStore sem "Enable Studio Access to API Services" | conferido em código | — |
| 38 | Agente | O agente mandou ligar "Configurações do jogo > Segurança > Permitir acesso do Studio aos serviços de API": o Studio mostra esses nomes em inglês | agente errou (informação) | regra nova em `62e5b8d` (nomes de menu como na tela, em inglês, com tradução depois) |
| 39 | Testar | **Pedido do usuário**: o Studio reabre com "Auto Recovery File Found" quando foi fechado com mudanças (a cópia dos scripts conta como mudança) e nada carrega até alguém responder | bug | corrigido em `60647bf`: depois de abrir o lugar, e quando a consulta não acha o jogo, o app procura o aviso pela automação de interface do Windows e aperta Ignore. Não conferido ao vivo: no reinício seguinte o aviso não apareceu |
| 40 | Lançar | "Pedir ao agente" da parte 1 inicia a execução na hora e leva ao Construir (bom); o agente escreveu `page.json` honesto (nome, descrição, pt/es/zh, "nada é vendido por Robux") e não inventou produtos | conferido | — |
| 41 | Agente | Ids dos produtos voltam em `products.ids.json`, fora da árvore do jogo, e nada dizia ao agente como ligá-los ao código | informação faltando | regra nova em `e398a75` (id 0 na configuração até o arquivo existir; copiar quando existir; botão "em breve" com id 0) |
| 42 | Construir | Loja por Robux: o agente criou a aba "R$ Robux" com Carretel Turbo (25) e Vitrine Gigante (199, produto de compra única porque o app não cria passes), entrega única e salva antes de confirmar, `products.json`, página atualizada; 124 testes | conferido em código | — |
| 43 | Lançar | Ícone e miniatura pelo Codex (plano do ChatGPT): 1254² e 1536×1024, estilo Roblox, ~40 s cada; "Usar no jogo" e "Enviar ao Roblox" funcionaram | conferido | — |
| 44 | Lançar | O status "falta o ícone" não atualizava depois de salvar e enviar o ícone | bug | corrigido em `a67e135` |
| 45 | Lançar | "Criar 2 produtos": o Roblox respondeu 500 depois de criar os dois; nenhum `products.ids.json`, e a conferência seguinte só dizia "No Roblox", sem como gravar os números | bug | corrigido em `459f14f` (a conferência grava os números quando todos existem) |
| 46 | Construir | "liga eles na loja": o agente leu `products.ids.json` e pôs os números na configuração; botões "R$ 25"/"R$ 199" no lugar de "EM BREVE". No Studio os dois produtos aparecem à venda (preço mostrado 23 e 180 R$, provavelmente preço regional). Não conferido: a janela de compra do Roblox (não sai na captura) | conferido em parte | — |
| 47 | Testar | Erros conhecidos aparecem crus ("Studio access to APIs is not allowed", a linha do modelo vazio) | informação faltando | corrigido em `ac10d3d` (explicação em português para cada um) |
| 48 | Lançar (cookie) | `zh-cn` recusado pelo Roblox ("Invalid language code"); o certo é `zh-hans` | agente errou (instrução errada) | corrigido em `db11e41` (skill e avaliação) |
| 49 | Lançar (cookie) | Página enviada pelo script: nome, descrição, pt/es/zh-hans, ícone e miniatura. Classificação 13+ até responder o questionário | conferido | — |
| 50 | Lançar (cookie) | O questionário só listava a primeira pergunta: as seguintes vêm em `childSections` das opções | bug (script) | corrigido em `9db158a` e `4c7e533` (232 perguntas, cada uma uma vez, com as seguintes por opção) |
| 51 | Lançar (cookie) | Respostas a partir do que o jogo tem (sem violência, compras fixas, chat do Roblox): prévia Minimal (5+), sem país restrito; enviado | conferido | — |
| 52 | Publicar | "Publicar ao vivo" com confirmação; versão 3 ao vivo | conferido | — |
| 53 | Público | Experiência pública: https://www.roblox.com/games/126346772381705, "Anzol Orbital: Sky Fishing", na API pública de jogos | conferido | — |
| 54 | Jogo (usuário) | Preço em Robux escrito "R$ 25": jogador brasileiro lê como reais. Instrução nova: ícone do Robux (`utf8.char(0xE002)`), nunca "R$"; jogo corrigido e publicado (versão 4) | agente errou | corrigido |
| 55 | Jogo (usuário) | A loja só abria no balcão do mapa e fechava ao andar. O pedido era um botão de fácil acesso: as instruções agora pedem botão LOJA sempre na tela (balcão no mapa só como extra) e o passo do roteiro virou "Botão da loja"; jogo corrigido | informação faltando | corrigido |
| 56 | Jogo | O emoji 🪙 não aparece no Roblox (moedas mostravam só o número). Instrução nova sobre emoji antigos; jogo trocado para 💰 | agente errou | corrigido |

## Resultado

O jogo foi da ideia ao público pelo PilotBlox. Passos que um usuário sem cookie faz à mão, e onde o app explica: criar a experiência (Testar/Publicar: File › Publish to Roblox no Studio e colar o link), nome/descrição/traduções (Lançar › Colar no Creator Hub), questionário e tornar público (mesmo kit). Pendências em U27 do STATE.
