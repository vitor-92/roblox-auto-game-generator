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

