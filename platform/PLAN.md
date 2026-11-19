# Plataforma de gestão do portfólio

Interface web para gerenciar a fábrica de protótipos: ler os dados de cada jogo, decidir qual continua e qual é encerrado, sugerir os próximos temas e gerar os prompts que o usuário cola no Claude Code (VSCode) para executar o trabalho. Pedido do usuário em 2026-11-16. Estratégia e regras de decisão em `portfolio/PLAN.md`.

## Papel no sistema

O trabalho continua sendo feito pelo Claude Code neste repositório (skill `/cycle`). A plataforma não programa jogos: ela **enxerga** e **recomenda**. A única coisa que ela grava é o status de uma ideia (descartar ou reativar), na ficha da própria ideia.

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
