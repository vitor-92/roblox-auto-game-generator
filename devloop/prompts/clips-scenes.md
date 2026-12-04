# Missão: clipes por cenas dirigidas no PilotBlox

Você vai entregar, de ponta a ponta e sem me consultar, a próxima versão da geração automática de clipes para TikTok do PilotBlox. Decida tudo sozinho. Quando houver escolha, fique com a que dá clipes melhores para o criador final, com menos configuração. Registre cada decisão no doc de decisões (ver "Entregáveis"). Só pare antes do fim se algo da seção "Pare e pergunte" acontecer.

## O problema

Hoje o PilotBlox joga sozinho no Roblox Studio e grava, mas o bot não sabe jogar. O roteiro genérico anda até ProximityPrompts e pula; mesmo o roteiro próprio do Bait Buddy só joga o que aparecer. O resultado é gameplay sem graça, câmera parada e momentos bons raros. Um clipe que viraliza mostra o momento mais desejado do jogo, de perto, nos 2 primeiros segundos.

## O que construir

### 1. Roteiro por cenas (contrato v2)

Troque o roteiro "joga e torce" por uma lista de **cenas dirigidas**. Cada cena é um momento que o público quer ver, montado de propósito, e tem:

- **Preparação no servidor.** Código Luau que roda no DataModel do servidor do teste e monta a situação usando o próprio código do jogo (nascer o peixe gigante perto da isca, chamar o tubarão, dar o item raro, encher o lugar de NPCs, mudar a hora do dia).
- **Ação no cliente.** Os passos que o avatar faz. Teclas reais vêm pelo retorno de `step()` (`key:E`, `hold:Space:350`), como hoje.
- **Câmera.** Câmera do cliente com `CameraType = Scriptable` e tweens: close no momento-chave, acompanhar, giro lento, revelar o resultado. Durante a ação a câmera nunca fica parada nem longe.
- **Momento.** O marcador `AUTOGAMING_CLIP <ms> <rótulo> | <gancho em português>` no instante do clímax. É ele que o corte usa.
- **Metadados.** id, título, gancho, peso (quantas vezes vale gravar), duração alvo (10 a 20 s), e se precisa de um 2º jogador.

O contrato v1 (`step()`/`start()`/`stop()` num chunk de cliente) continua funcionando, para não quebrar roteiros antigos. Desenhe o formato v2 (arquivos em `<projeto>/pilotblox/`, por exemplo um de cliente e um de servidor, ou um só com as duas partes). Documente o formato num comentário no topo do roteiro genérico e no texto da tarefa do agente.

**Regra de honestidade (obrigatória):** só cenas que existem no jogo de verdade. Pode forçar o raro a acontecer agora e pode posicionar as coisas, mas não pode mostrar item, efeito, mapa ou mecânica que o jogo não tem. Escreva essa regra no roteiro do agente e confira em cada cena que você criar.

### 2. Gravação por cena

Em `devloop/app/src-tauri/src/showcase.rs`, grave cena por cena, e não mais trechos de 26 s às cegas:

1. preparar no servidor;
2. posicionar a câmera;
3. iniciar `video_capture`;
4. rodar a ação até o marcador ou até o tempo limite;
5. parar a captura.

Uma cena pode ser gravada de novo se o marcador não disparar. O número de clipes pedido vira a escolha de quais cenas gravar e quantas tomadas de cada, usando os pesos e sem repetir a mesma cena quando houver outras. Entre cenas, resete o que a cena mudou.

### 3. Estudo do jogo pelo agente (automático)

Quando o criador clica em Gerar e o jogo não tem roteiro v2, ou o código do jogo mudou desde o roteiro (guarde um hash dos arquivos de `src/` usados), o PilotBlox primeiro roda uma sessão do agente "Estudar o jogo para clipes". Use a mesma infraestrutura de sessões do app, com `core.startSession` e o tipo de sessão adequado. Escreva uma skill nova do servidor, `devloop/server/skills/showcase-study.md`, no estilo das outras skills da pasta, que guia o agente a:

1. Ler o código: controles, loop principal, o que é raro, impressionante, engraçado ou tenso, os remotes e módulos que montam cada situação.
2. Escolher de 4 a 8 cenas pelo que um jogador de 9 a 16 anos compartilharia.
3. Escrever o roteiro v2.
4. Rodar cada cena no Studio pelo MCP, ver se o marcador disparou e olhar quadros da gravação.
5. Corrigir e repetir até cada cena passar na barra de qualidade.

A tela mostra "Estudando o jogo…" com progresso, e a geração continua sozinha quando o estudo termina. O botão manual "Pedir roteiro de vitrine ao agente" passa a usar a mesma skill. Atualize `tiktok.showcaseTask` em `devloop/app/src/i18n.ts` nas quatro línguas.

### 4. Crítica antes do clipe

Depois de gravar cada tomada, dê uma nota a partir de quadros amostrados. Use o Codex quando existir (como `selectClips` já faz) e uma heurística de quadros quando não existir. A nota pergunta:

- A ação aparece?
- O assunto está grande na tela?
- A interface cobre o centro?
- Há tela de carregamento ou menu?

Tomada fraca é regravada, no máximo 2 vezes por cena. Só tomadas aprovadas chegam a `selectClips`. A nota fica no clipe para o criador ver.

### 5. Edição

Com a câmera dirigida, o recorte com zoom deixa de ser sempre necessário. Escolha o enquadramento por tomada: zoom quando o assunto ficar pequeno no 9:16, tela cheia quando a câmera já enquadrou. O gancho continua no topo nos primeiros segundos.

### 6. Prova em dois jogos

- **Bait Buddy (`games/06-bait-buddy`).** Reescreva `pilotblox/showcase.luau` à mão no formato v2, com pelo menos 5 cenas. Exemplos: peixe gigante fisgado, isca engolida, tubarão quase pega, recorde do servidor, peixe escapando no último segundo. Use só o que o código do jogo realmente tem.
- **Um segundo jogo diferente**, escolhido por você entre `games/01-star-garden`, `03-rocket-yard`, `04-nonsenseauto` e `05-hortigang`. Gere o roteiro **pelo fluxo de estudo automático**, sem escrever nada à mão. É a prova de que serve para qualquer jogo.

## Barra de qualidade (você só termina quando todas passam)

Para cada um dos dois jogos, rode uma geração completa de 5 clipes pelo mesmo caminho que o app usa. Use a emulação em Node que chama `StudioMCP.exe` como o Rust chama, se o app não puder rodar; o caminho Rust também precisa de teste. Depois confira:

- [ ] Cada cena dispara o marcador em pelo menos 4 de 5 tentativas.
- [ ] Em cada clipe, o momento principal acontece nos 3 primeiros segundos ou é anunciado pelo gancho nesse tempo.
- [ ] Em pelo menos 90% dos quadros amostrados (1 por segundo), o assunto da cena ocupa uma parte clara da tela, sem interface cobrindo o centro.
- [ ] Nenhum clipe tem tela de carregamento, menu, tutorial cobrindo a ação, nem avatar parado mais de 2 s.
- [ ] Os 5 clipes são de cenas diferentes, ou de tomadas visivelmente diferentes quando há menos cenas.
- [ ] Você olhou os quadros de cada clipe (extraia com ffmpeg e abra as imagens) e deu nota de 1 a 5 em gancho, clareza da ação, câmera e vontade de jogar. A média de cada jogo é pelo menos 4, e nenhum clipe fica abaixo de 3. Seja um crítico duro: na dúvida, a nota é menor. Se não passar, melhore e grave de novo.
- [ ] Todas as cenas passam na regra de honestidade.

## Verificação técnica (tudo verde no fim)

- `cargo clippy -p pilotblox-app --all-targets` sem avisos e `cargo test -p pilotblox-app` passando, em `devloop/`. Testes novos para o parser do contrato v2, a escolha de cenas e tomadas, e a regravação.
- `npm test` e `npx tsc --noEmit` em `platform/`, com testes novos para a crítica e o enquadramento por tomada.
- `npx tsc --noEmit` em `devloop/app` e os testes do servidor em `devloop/server` (`npm test`).
- `selene` e `stylua --check` nos `.luau` novos, rodados da raiz do repositório (a config do selene está lá).
- Um instalador local gerado com `./tools/release.ps1 -NoBump -NoPublish` em `devloop/`, depois de subir a versão com `node tools/version.mjs bump patch`, para eu instalar e testar.

## Fatos já descobertos (não perca tempo redescobrindo)

- **Studio MCP:** `StudioMCP.exe` em `%LOCALAPPDATA%\Roblox\Versions\<versão>\`, JSON-RPC por stdio, um processo por chamada. Ferramentas: `execute_luau` (com `datamodel_type`: Edit, Server ou Client durante o Play), `user_keyboard_input`, `video_capture` (Client, MP4 só do viewport, com som, para por volta de 30 s; o `manifest.json` tem `creation_timestamp_ms`), `start_stop_play`, `get_console_output`, `get_studio_state`. Threads criadas por `execute_luau` durante o Play continuam vivas.
- **Teclas e prompts:**
  - `VirtualInputManager` é bloqueado ("lacking capability RobloxScript").
  - `ProximityPrompt:InputHoldBegin` chamado por `execute_luau` não chega ao servidor.
  - Teclas reais só pelo `user_keyboard_input` do MCP.
  - No servidor, `fireproximityprompt` não existe; para montar uma situação, chame os módulos do jogo direto pelo DataModel do servidor.
- **Bait Buddy:**
  - Remotes em `ReplicatedStorage.FishRemotes`:
    - `Snapshot`: buffer, decodificado com `Net.decode(packet, Fishing.SIZES)`;
    - `Event`: "lobby" dá o papel;
    - `Input` e `Ping`.
  - Módulos em `ReplicatedStorage.Shared`: `Fishing`, `Net`, `Bots`.
  - Pontos de pesca: prompts em `workspace.Lobby.SpotN`, tecla E.
  - Controles: Espaço/E é a ação; WASD move a isca.
  - O roteiro v1 atual já pesca: 3 peixes em 78 s.
- **Corte, edição e importação:**
  - O worker de clipes roda em `platform/server/desktop-clips.ts` (porta 4311, header `X-PilotBlox-Clips`).
  - Importação do Studio: `POST /api/clips/studio` (`readStudioImport` e `placeMarkers` em `clip-routes.ts`).
  - Seleção: `selectClips` e `heuristicClips` em `clip-media.ts`; prompt automático: `autoClipPrompt` em `platform/shared/clips.ts`.
  - O Codex às vezes devolve zero clipes se não for mandado devolver N.
- **Emulação:** `devloop/tools/showcase-session.mjs` emula a sessão Rust no formato v1 (`node tools/showcase-session.mjs <roteiro> <trechos> <chave do worker> [clipes]`); adapte para o v2. Para subir um worker de teste, use outra porta ou pare o do app instalado. Ao terminar, **mate o processo `node` filho**: o `npx tsx` deixa um órfão segurando a porta 4311, o que já quebrou a tela do app uma vez.
- **FFmpeg e instalador:**
  - O FFmpeg LGPL vai em `resources/clips-runtime/ffmpeg/` (`tools/prepare-clips.ps1`).
  - O codificador é escolhido testando na máquina: libx264, depois h264_mf, depois libopenh264.
  - O instalador ficou com 82,9 MB e o servidor de produção recusa acima de 80 MiB (`MAX_INSTALLER` em `devloop/server/src/http.ts`). Não mude isso em produção; ver "Limites".
- **Disco:** o C: costuma ficar cheio com builds Rust. Confira o espaço antes de builds grandes e apague as gravações temporárias de teste.

## Limites

- Não faça commit, push, deploy do servidor, publicação no feed de atualização, nem nada que gaste Robux ou publique jogo. Deixe tudo no working tree. Eu reviso e decido.
- Não poste no TikTok. Publicar continua sendo o último clique do criador.
- Não altere o código dos jogos para facilitar a gravação. O roteiro vive em `pilotblox/`, que o Rojo não mapeia e nunca vai para o jogo publicado. Se o jogo realmente não expuser como montar uma cena, a cena fica de fora; anote no doc.
- Teste num Studio que já esteja aberto, sem abrir outro a cada teste. Pare o Play ao terminar.
- Nunca use o cookie do Roblox nem a `ROBLOX_API_KEY`. Nada disso é preciso aqui.

## Pare e pergunte só se

- precisar de credencial, pagamento ou permissão que não está no repositório;
- o Studio MCP não responder depois de reabrir o Studio uma vez;
- uma cena só for possível mostrando algo que o jogo não tem.

Em qualquer outro caso, decida e siga.

## Entregáveis

1. Código funcionando e verificado, como descrito acima.
2. Roteiro v2 do Bait Buddy e roteiro do segundo jogo gerado pelo estudo automático.
3. Os clipes finais dos dois jogos numa pasta que eu possa abrir, com uma tabela das notas que você deu a cada um.
4. Atualizações nos docs existentes:
   - "PilotBlox: clipes automáticos" (https://claude.ai/artifact/Xp6PZcGpUEzE3LUKrnfTEy): como funciona agora, com o diagrama refeito;
   - "PilotBlox: decisões dos clipes automáticos" (https://claude.ai/artifact/GikUgcuuKgnGjfSo7tekQn): uma linha por decisão nova, com motivo e o que ficou de fora.
5. `devloop/STATE.md` atualizado: tarefas novas marcadas e o que ficou pendente. O texto de clipes em `platform/PLAN.md` também.
6. Uma resposta final curta comigo:
   - o que mudou;
   - onde estão os clipes e as notas;
   - o caminho do instalador;
   - o que você não conseguiu conferir.

## Como trabalhar

- Comece lendo o estado atual: `showcase.rs`, `showcase_generic.luau`, `games/06-bait-buddy/pilotblox/showcase.luau`, `clip-media.ts`, `clip-routes.ts`, `platform/web/src/pages/Clips.tsx`, `devloop/app/src/pages/TikTok.tsx` e as seções C1 a C6 de `devloop/STATE.md`.
- Faça a prova de qualidade cedo. Primeiro o Bait Buddy v2 com câmera e uma cena gravada de ponta a ponta. Olhe o resultado antes de construir o resto em cima.
- Itere pela qualidade dos clipes, não pela quantidade de código. Se uma etapa não melhora o clipe que o criador vê, simplifique.
