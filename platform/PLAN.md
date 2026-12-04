# Plataforma de gestão do portfólio

Interface web para gerenciar a fábrica de protótipos: ler os dados de cada jogo, decidir qual continua e qual é encerrado, sugerir os próximos temas e gerar os prompts que o usuário cola no Claude Code (VSCode) para executar o trabalho. Pedido do usuário em 2026-11-16. Estratégia e regras de decisão em `portfolio/PLAN.md`.

## Papel no sistema

O trabalho continua sendo feito pelo Claude Code neste repositório (skill `/cycle`). A plataforma não programa jogos: ela **enxerga** e **recomenda**. O painel grava o status de uma ideia na ficha da própria ideia e guarda o fluxo de clipes localmente.

```
Roblox (jogos no ar)
   │  métricas em DataStore, dados públicos dos jogos
   ▼
Plataforma (painel + motor de decisão)
   │  recomendação + prompt pronto
   ▼
Usuário cola o prompt no Claude Code
   │  código, publish saved, STATE.md
   ▼
Repositório (slots.json, PLAN.md, STATE.md)  ──► lido de volta pela plataforma
```

Quem decide é o usuário: a plataforma sugere encerrar, escalar ou trocar o foco, mas nada muda sem ele aceitar. Publicar ao vivo e gastar Robux continuam exigindo confirmação.

## Funcionalidades

### 1. Visão do portfólio

Uma linha por slot: jogo, status (`planned`, `building`, `private-test`, `live`, `dead`), fase (achar, escalar, estabilizar), dias no ar, e os indicadores principais com tendência de 7 dias:

- CCU médio e pico, visitas, favoritos;
- D1, D7, tempo médio de sessão;
- taxa de pagantes, Robux por dia, Robux por jogador;
- erros de script por sessão.

Cores pela tabela de critérios do `portfolio/PLAN.md` (abaixo do mínimo, entre mínimo e meta, acima da meta).

### 2. Página do jogo

- Funil de onboarding (etapas do plano do jogo), com a maior perda destacada.
- Eventos, economia (moedas ganhas e gastas por fonte), produtos mais e menos vendidos.
- Experimentos em andamento e resultado dos encerrados (de `STATE.md`).
- Tarefas, bugs e pendências humanas do jogo (de `STATE.md`).
- Histórico de decisões.

### 3. Motor de decisão

Aplica as regras do `portfolio/PLAN.md` a cada jogo e mostra uma recomendação com o motivo em uma frase:

- **Coletar dados** (amostra pequena): sugere anúncio patrocinado com teto ou esperar.
- **Iterar**: aponta o maior gargalo do funil e propõe uma hipótese.
- **Escalar**: jogo vira foco; sugere atualização semanal, loja completa e a taxa do público mais novo.
- **Encerrar**: abaixo do mínimo após três rodadas; sugere reciclar o slot.
- **Foco do portfólio**: qual jogo merece o próximo ciclo de trabalho, pelo potencial (CCU, tendência, receita) e pelo custo do próximo passo.

As regras ficam em um arquivo de configuração versionado, para ajustar limites sem mexer em código.

### 4. Gerador de prompts

Para cada recomendação, um prompt pronto para copiar e colar no Claude Code, por exemplo:

- `/cycle 01-star-garden data` (leitura de métricas e hipótese);
- "No Star Garden, o funil perde 45% entre plantar e colher. Implemente atrás de Flags uma dica guiada até a primeira colheita e registre o experimento com D1 como métrica-alvo";
- "Encerre o 03-rocket-yard: marque como dead no slots.json, registre a decisão e prepare o slot para o conceito X";
- "Comece o protótipo X no 04-novo-jogo seguindo o plano de uma página".

Os prompts usam os nomes reais de arquivos, métricas e skills do repositório. Cada ideia e cada jogo trazem uma sequência de passos (ideia: teste de brinquedo, resultado do teste, protótipo; jogo: um `/cycle` por tarefa aberta do STATE.md). O painel mostra o primeiro passo não marcado; "Marcar feito" mostra o seguinte na hora e "Voltar" desfaz. Quando o Claude termina, a ficha ou o STATE.md mudam e a sequência recomeça do estado novo.

### 5. Funil de ideias (próximos protótipos)

- Fila de conceitos com plano de uma página: gancho, ciclo, motivo de voltar, social, monetização.
- Pontuação de cada conceito: gênero que retém e monetiza, tendência atual como embalagem, reaproveitamento de código, custo de arte, risco.
- A plataforma sugere temas a partir do que funcionou no portfólio (gêneros e mecânicas com melhor D1) e de tendências registradas pelo usuário.
- Escolher um conceito gera o prompt para escrever o `PLAN.md` dele num slot livre, reciclado ou criado (regra de universos novos no `CLAUDE.md`).

### 6. Pendências humanas e finanças

- Lista do que só o usuário pode fazer (de `portfolio/STATE.md`, "Aguardando humano"), com prioridade.
- Robux ganhos, progresso até o mínimo do DevEx (30.000) e até a meta de US$ 3.000 por mês, verba de anúncio gasta e retorno por jogo.

## Fontes de dados

| Fonte | Como | O que traz |
|---|---|---|
| Repositório | leitura de arquivos | slots, planos, estado, decisões, experimentos |
| Métricas próprias | Open Cloud DataStore (`<gameKey>_metrics_v1`, mesmo formato do `scripts/metrics.ps1`) | sessões, funil, eventos, Robux, erros, retenção |
| Dados públicos dos jogos | APIs públicas do Roblox por universe id | CCU atual, visitas, favoritos, avaliações |
| Histórico | snapshots diários salvos em `portfolio/metrics/<slot>/<data>.json` | tendências sem depender do período de retenção do Roblox |
| Entrada manual | formulário na plataforma | anúncio gasto, tendências observadas, notas de teste |

Conferir antes de construir: quais APIs públicas de jogos estão estáveis e se o Open Cloud já expõe dados do Creator Analytics; o plano não depende delas, porque as métricas próprias cobrem o essencial.

## Arquitetura

- **Local primeiro**: roda na máquina do usuário (`npm run dev`, abre no navegador), sem servidor na nuvem e sem custo. Combina com a regra atual do projeto de não ter backend externo.
- **Frontend**: React com Vite e TypeScript, gráficos com uma biblioteca leve.
- **Servidor local** (Node, no mesmo projeto): lê o repositório, chama o Open Cloud com a chave do `.env` (a chave nunca chega ao navegador), grava os snapshots e expõe uma API local para o frontend.
- **Motor de decisão**: regras determinísticas em TypeScript, testadas. Sem LLM no começo: a inteligência de execução continua no Claude Code, e a plataforma entrega o prompt. Uma camada com a API do Claude para sugerir temas e hipóteses pode entrar depois, se o usuário quiser.
- **Código** em `platform/` neste repositório, para ler os arquivos do portfólio direto e versionar junto.
- **Depois, se fizer sentido**: hospedar para acessar do celular, com autenticação.

## Estado

- 2026-11-17: P1 e P2 em código. `npm run dev` em `platform/` abre o painel em http://127.0.0.1:5310. Testado: API lê repositório e Open Cloud (store vazio do Daily Tower), 10 testes de unidade (leitura de STATE.md, métricas, regras de decisão), build de produção. Não testado com dados reais de jogadores (nenhum jogo no ar). Simplificações: rodadas de ajuste por jogo vêm do campo opcional `rounds` em `portfolio/slots.json`; prompts marcados como feitos ficam só no navegador.

- 2026-11-17: base de conhecimento para projetos novos: `portfolio/MARKET.md` (mercado), `portfolio/CRITERIA.md` + `criteria.json` (requisitos e nota ponderada), fichas em `portfolio/ideas/`. Plataforma ganhou as abas Ideias (ranking, nota, requisitos falhando, prompt do próximo passo, prompt para gerar ideias novas) e Critérios e mercado. Isso adianta a parte de ideias do P3; finanças completas continuam pendentes.

- 2026-11-17: critérios de ideias v2 na plataforma: nota por pilar com portão, selo de viabilidade e previsão nos cartões de ideia; pesos por pilar na aba de critérios.

- 2026-11-17: prompts de ideias chamam as skills `/idea-new` e `/idea-review <id> <foco>`; `npm run blind -- <id>` gera a cópia sem notas para o avaliador.

- 2026-11-17: botão "Descartar ideia" (com motivo obrigatório) e "Reativar" nos cartões de ideia. É a única escrita da plataforma: muda `status` no cabeçalho da ficha e acrescenta uma linha datada em "Decisão"; nada é commitado. Descartar a ficha não mexe no jogo nem no `slots.json`.

## Marcos

- **P1 — Painel**: visão do portfólio e página do jogo com dados do repositório e das métricas próprias; coletor de snapshots diários. Critério: o usuário vê o estado de todos os jogos sem abrir o VSCode.
- **P2 — Decisão e prompts**: motor de decisão com as regras do portfólio, recomendação por jogo, foco do portfólio, gerador de prompts com marcação de executado. Critério: a próxima ação de cada jogo sai da plataforma.
- **P3 — Ideias e finanças**: funil de conceitos com pontuação e geração de plano, dados públicos (CCU, visitas), finanças e verba de anúncio.
- **P4 — Automação**: snapshots agendados, alertas (queda de CCU, pico de erros, experimento vencido), opcionalmente camada com LLM e hospedagem.

## Riscos

- **Pouco dado no começo**: com jogos ainda sem público, o painel fica vazio. Mitigação: P1 já mostra estado e tarefas do repositório; métricas entram quando os jogos forem ao ar.
- **Regras rígidas demais**: decisões automáticas com amostra pequena erram. Mitigação: estado "coletar dados" explícito e decisão sempre confirmada pelo usuário.
- **Escopo**: a plataforma não pode atrasar a busca pelo jogo vencedor. Mitigação: P1 e P2 primeiro, enxutos; o resto só quando houver jogos com dados.

## Clipes para TikTok

1. Instale as dependências da plataforma com `npm ci`. Tenha `ffmpeg` com suporte a `drawtext` e `ffprobe` no PATH. Se necessário, configure `FFMPEG_BIN`, `FFPROBE_BIN` e `CLIP_FONT_FILE` no `.env` da raiz.
2. Na pasta `platform`, rode `npx codex login status`. Se necessário, rode `npx codex login`. A plataforma usa o Codex CLI instalado nas dependências opcionais. `CODEX_BIN` pode apontar para outro executável ou para o arquivo JavaScript de entrada do CLI.
3. Rode `npm run dev` e abra **Clipes para TikTok** em `http://127.0.0.1:5310/#/clips`. Importe uma gravação de playtest para colocá-la na fila automática. O FFmpeg amostra quadros e procura mudanças visuais. O Codex seleciona os melhores momentos e o FFmpeg renderiza os clipes verticais com o áudio do jogo e um efeito no momento escolhido. Também é possível reanalisar com marcações, escolher os tempos manualmente e baixar o MP4.
4. Em Bait Buddy, o cliente imprime `AUTOGAMING_CLIP <milissegundos Unix> catch` no Output do Roblox Studio. Copie essas linhas para o campo de marcações e informe quando a gravação começou. Também é possível informar os segundos diretamente, especialmente para clipes capturados fora do Studio.

Para o **Direct Post**, registre um app desktop com Login Kit, Content Posting API e permissão `video.publish` no TikTok for Developers. Cadastre a URL de retorno exata `http://127.0.0.1:4310/api/tiktok/callback`. Defina `TIKTOK_CLIENT_KEY` e `TIKTOK_CLIENT_SECRET` no `.env` da raiz, reinicie o servidor e clique em **Conectar TikTok**. A conta e as opções de visibilidade são exibidas na revisão. Confira a prévia, a legenda e autorize cada publicação.

A fila roda no servidor local e guarda os agendamentos em `platform/.clips/`. Mantenha o servidor aberto nos horários escolhidos. O limite local é de dois envios por conta e por dia no horário de São Paulo. Se o servidor voltar depois do dia agendado, o clipe volta para revisão. O TikTok exige auditoria para posts públicos via Direct Post e restringe ferramentas internas que servem só para contas da própria equipe. Para esse cenário, baixe o MP4 e use o agendador do TikTok Studio.

### Dentro do PilotBlox no Windows

Abra **TikTok** no menu lateral. A tela usa os nomes dos projetos do PilotBlox e também aceita o nome de outro jogo. O instalador leva o serviço de clipes, o runtime e um FFmpeg LGPL. Com o Codex CLI conectado à sua conta, ele escolhe os momentos; sem ele, uma regra própria escolhe.

Em **Gerar clipes automaticamente**, escolha o jogo, quantos clipes quer (1 a 12) e, se quiser, um prompt. Se o jogo ainda não tem roteiro de cenas, ou se o código em `src/` mudou desde o último estudo (`pilotblox/study.json` guarda o hash), o agente do PilotBlox estuda o jogo primeiro ("Estudando o jogo…"): lê o código, escolhe de 4 a 8 cenas que o jogo de verdade produz e escreve `pilotblox/showcase.luau` (o roteiro, versão 2) e `pilotblox/stage.server.luau` (o palco no servidor), provando cada cena com a ferramenta `showcase_take`. Depois o PilotBlox grava cena por cena num teste do Studio em tela vertical: o palco prepara o momento raro com as funções do próprio jogo, o roteiro joga e dirige a câmera e marca o clímax (`PilotBlox.mark`). Cada tomada recebe uma crítica (nota de 1 a 5 por quadros, e pelo Codex quando existe), que também confere se o que o gancho promete aparece na imagem e reescreve o gancho a partir do que viu. Só passa na barra a tomada com nota 4 ou mais, pelo menos 8 s, o momento principal depois de 2 s e 2 s de folga antes do fim, e o assunto na tela e no centro. A cena que falha é regravada (quando regravar adianta) e depois consertada pelo agente ("Consertar cena", até 2 rodadas por cena, só aquela cena, provada com `showcase_take` antes de salvar; se não passar, o roteiro volta como estava); a que ainda falha é trocada pela próxima melhor cena até completar os clipes pedidos. As cenas entram pela ordem do histórico em `pilotblox/scenes.json` (cada tomada com o hash da cena): uma cena só é aprovada depois de 3 tomadas do código atual com o marcador em 2, o assunto visível e centrado e uma nota 4; a reprovada fica fora do roteiro com o motivo. A tela mostra cada etapa (gravando 2 de 5, consertando, regravando) com o tempo estimado e, no fim, cada cena (aprovada, consertada ou falhou) com o motivo em uma frase. O worker corta um clipe por tomada em volta do clímax, em tela cheia vertical; o clipe só fica **Pronto para revisar** com tomada e edição 4 ou mais, senão fica "Abaixo da barra de qualidade" com o motivo e não pode ser postado. No cartão do clipe e na linha da cena que falhou há **Regravar cena** e **Consertar cena com IA** (com um campo para dizer o que quer); a regravação substitui o clipe só se ficar melhor. Cada clipe sai editado: abre num relance do clímax quando ele demora, gancho animado desde o primeiro quadro, câmera lenta, zoom e flash no impacto, texto do resultado, efeitos sonoros e barra de progresso (Remotion, em `clip-studio/`; o navegador que ele usa baixa no primeiro clipe). Uma revisão do vídeo final dá a "Nota da edição" no cartão e responde campos que a edição corrige sozinha, até 2 renders a mais (fica o melhor): texto sobre a ação ou sobre o texto do jogo muda de faixa, gancho ilegível ganha uma caixa escura, final longo é cortado, assunto pequeno ou desfecho confuso ganha zoom, gancho que promete o que não aparece é trocado. Durante a tomada o cliente guarda onde o assunto está na tela (5 vezes por segundo) e onde o jogo desenhou texto grande e botões; a edição dá zoom em volta do assunto e põe o texto na faixa (em cima ou embaixo) longe dos dois. O texto desenhado não leva emoji (a fonte não tem). Cada cena tem um plano (assunto, onde, preparo fora da câmera, ação, enquadramento): o roteiro usa `PilotBlox.focus` para a câmera seguir o assunto sem atravessar paredes e `PilotBlox.walkTo` para o avatar andar por pathfinding. Em cada tomada o PilotBlox mede se o assunto ficou na tela, perto do centro, e se o avatar ficou preso empurrando algo; com problema, a cena é refeita. Sem agente (sem conta ou plano), grava com o roteiro que o jogo tiver; um jogo sem cenas não é gravado (não há mais roteiro genérico). O botão **Estudar o jogo de novo** pede um novo estudo ao agente.

Gravar pelo OBS e importar um vídeo pronto continuam disponíveis em **Gravar pelo OBS ou importar um vídeo**.

Em **Gravar gameplay**, o PilotBlox controla a gravação da cena ativa do OBS Studio. Configure a cena do Roblox e seu áudio, ative o servidor WebSocket do OBS na porta 4455 e informe a senha na tela ou em `OBS_WEBSOCKET_PASSWORD` no `.env` local dos clipes. Use **Iniciar gravação no OBS** e depois **Parar e gerar clipes**. O original fica na pasta de gravações do OBS. Use sessões de até 2 GiB.

O prompt opcional de edição também funciona na importação e na reanálise. Ele orienta os cortes, o texto, o efeito sonoro e o formato final entre 9:16, 1:1 e 16:9. Com o campo vazio, o padrão é um short vertical de gameplay de Roblox. A gravação original segue as configurações da cena do OBS.

Para publicação direta, cadastre `http://127.0.0.1:4311/api/tiktok/callback` no Login Kit do app desktop no TikTok. Coloque `TIKTOK_CLIENT_KEY` e `TIKTOK_CLIENT_SECRET` no arquivo `.env` da pasta de clipes que a tela indica. Saia do PilotBlox pelo ícone da bandeja e abra novamente para aplicar a configuração. A fila continua enquanto o PilotBlox estiver aberto ou na bandeja.

[Orientações do TikTok para o Direct Post](https://developers.tiktok.com/docs/en/content-sharing-guidelines)
