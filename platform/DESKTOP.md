# Produto desktop — plano

Plano de 2026-11-19 (pedido do usuário) para transformar o sistema deste repositório num produto por assinatura: um app instalado na máquina do criador de jogos Roblox, que escolhe ideias, constrói, publica, lê métricas e evolui jogos. Nome do produto: a definir.

Estimativas em "ciclos" (um `/cycle` como os do Bait Buddy). São grosseiras; rever ao fim da fase 1.

## 1. Princípios

1. **O valor fica no servidor.** O que roda na máquina do cliente pode ser lido e crackeado; nenhuma técnica impede isso. Então o que vale dinheiro (prompts, skills, critérios, regras de decisão, dados de mercado, modelos de jogo) nunca é instalado no cliente.
2. **Sem servidor, o app não trabalha.** A assinatura é garantida porque o agente só roda no nosso backend, que confere o pagamento a cada execução. Crackear a tela de licença não entrega nada.
3. **Credenciais do cliente ficam com o cliente.** A chave Open Cloud do Roblox fica no cofre do sistema operacional e nunca vai para o nosso servidor. Nada de cookie de conta em produto para terceiros.
4. **O jogo é do cliente.** Código, projeto e universo ficam na máquina e na conta dele; cancelar a assinatura tira o agente, não o jogo.
5. **O criador decide.** Publicar ao vivo, gastar Robux e deixar público sempre pedem confirmação na tela.

## 2. Arquitetura

```
App (Tauri 2)                               Servidor (nosso)
┌──────────────────────────────┐           ┌──────────────────────────────┐
│ Interface React              │  HTTPS /  │ Contas, assinatura, licenças │
│ Núcleo Rust                  │◄─────────►│ Agente (Claude API)          │
│  - executor de ferramentas   │ WebSocket │  - prompts, skills, regras   │
│  - Roblox Open Cloud         │           │  - critérios e mercado       │
│  - rojo/lune/selene/stylua   │           │ Créditos e medição de uso    │
│  - cofre de credenciais      │           │ Modelos de jogo (entregues   │
│  - ponte com o Studio (MCP)  │           │  por tarefa, não em pacote)  │
└──────────────────────────────┘           └──────────────────────────────┘
```

**Como um ciclo roda:** o app abre uma sessão no servidor; o servidor roda o loop do Claude com ferramentas "remotas" (ler arquivo, editar arquivo, rodar build, rodar testes, publicar); cada chamada de ferramenta vai pelo WebSocket, o núcleo Rust executa na pasta do projeto e devolve o resultado. O cliente vê o andamento e o código gerado (que é dele), mas nunca os prompts.

| Fica no app | Fica no servidor |
|---|---|
| Interface, projetos, arquivos do jogo | Prompts de sistema, skills (`cycle`, `idea-new`, `idea-review`) |
| Chave Roblox (cofre do SO) | Critérios (`CRITERIA.md`), calibração, avaliação às cegas |
| Execução de build, lint, teste, publicação | Dados de mercado (`MARKET.md`) e regras de decisão (`rules.json`) |
| Envio de telemetria do jogo para o servidor | Métricas, painéis e análise (param ao cancelar) |
| Campanhas de anúncio (Open Cloud, com a chave do cliente) | Chave Anthropic, medição de tokens, créditos |
| Token de licença (assinado, curta validade) | Contas, cobrança, limite de máquinas |

**Stack:**
- App: Tauri 2; núcleo em Rust; interface React (reaproveita `platform/web`). Se o visual não convencer no protótipo, avaliar Dioxus ou Slint.
- Servidor: TypeScript (a Anthropic tem SDK oficial em TypeScript e não em Rust; reaproveita `platform/server`), Postgres, WebSocket. Modelo padrão `claude-opus-5-5`; modelos mais baratos para tarefas simples, medido antes de adotar.
- Git local (pedido do usuário, 2026-11-19): cada projeto de jogo é um repositório git na máquina do cliente, gerenciado pelo app (biblioteca `git2`/`gix` no núcleo Rust, sem exigir git instalado). Cada ciclo do agente vira um commit com a descrição do que mudou; a tela mostra histórico, diferenças por ciclo e "desfazer este ciclo" (reverter). Remoto opcional: o cliente conecta o próprio GitHub ou GitLab para backup; nada vai para o nosso servidor.
- Ferramentas Roblox: rojo, lune, selene e stylua são Rust; tentar embutir como bibliotecas, senão distribuir os binários junto (licença MPL permite, com os avisos).

### Modos de operação (pedido do usuário, 2026-11-19)

O cliente escolhe o modo por jogo e pode trocar a qualquer momento:

| Modo | Como funciona | Quem gasta tokens |
|---|---|---|
| Sob demanda | O cliente vê a próxima tarefa sugerida (ou escreve um pedido) e clica em rodar; o agente do servidor executa e ele acompanha ao vivo. | Carteira de créditos |
| Agendado | O cliente monta a agenda (por exemplo, um ciclo por noite, análise de dados toda segunda); o agente roda sozinho nesses horários e para nos pontos que pedem aprovação. | Carteira de créditos |
| Autônomo | O agente escolhe e roda os ciclos em sequência (corrigir, medir, evoluir), dentro dos limites que o cliente definiu. | Carteira de créditos |

Limites do modo autônomo e do agendado, definidos pelo cliente e conferidos pelo servidor: teto de créditos por dia e por mês; publicar ao vivo sozinho ou só versão salva; teto de gasto em anúncios (padrão zero); número máximo de ciclos seguidos sem um humano olhar; parar se build, testes ou métricas piorarem. Tudo o que foi feito sozinho aparece num resumo diário, com "desfazer" por ciclo (git). Padrão de fábrica: nada que gaste dinheiro ou vá ao vivo sem aprovação.

Onde roda: agendado e autônomo precisam de um executor ligado. No início é o app aberto (ou em segundo plano, na bandeja) num computador do cliente; a agenda fica no servidor, que chama o app na hora. Um executor na nuvem, para rodar com o computador desligado, é fase posterior.

Não existe modo manual nem prompt entregue ao cliente (decisão do usuário, 2026-11-19): todo trabalho de IA é feito pelo agente do servidor, e o cliente só vê a descrição curta da tarefa, o andamento e o resultado.

### Anúncios (pedido do usuário, 2026-11-19)

A Ads Manager API do Roblox está na Open Cloud em teste (`apis.roblox.com/ads-management/v1`, escopos `ad.campaign:read`, `ad.campaign:write`, `ad.billing:read`). Pelo app: listar jogos anunciáveis, criar campanha (v1 só objetivo de visitas), subir criativos pela Assets API, pausar, mudar orçamento e ver se está veiculando. Fora da API hoje: adicionar cartão ou créditos (fica no painel do Roblox, copiar e colar) e relatórios de desempenho (prometidos na Analytics API; até lá, medir o efeito pela nossa telemetria: visitas e retenção por dia de campanha). Criar ou aumentar campanha gasta dinheiro: sempre com confirmação e teto definido pelo cliente.

### Métricas pelo backend (pedido do usuário, 2026-11-19)

Para a assinatura valer também nos dados, as métricas não são lidas direto do Roblox pelo app. O módulo `Telemetry` do jogo envia eventos agregados por `HttpService` para o nosso servidor, com um token do projeto; painéis, funil, retenção, alertas e a análise do agente saem do servidor. Cancelou: o painel e a análise param, e os dados ficam guardados por 90 dias para quem voltar (com exportação a pedido, LGPD). O que o cliente nunca perde: o jogo, o código e a análise nativa do Creator Hub, que é do Roblox. Cuidados: só dados agregados, sem identificador de jogador; lotes para respeitar o limite do `HttpService`; o jogo continua funcionando se o nosso servidor cair (envio com descarte, nunca bloqueia). O token do projeto é revogado ao cancelar, para o servidor parar de aceitar eventos.

## 3. Plataformas

| Plataforma | Papel | Observações |
|---|---|---|
| Windows | Completo | Studio disponível; instalador assinado (certificado de código). |
| macOS | Completo | Studio disponível; assinatura e notarização da Apple. |
| Linux | Completo, sem Studio | Roblox Studio não existe para Linux: teste por `lune` e pela execução de Luau na nuvem (Open Cloud). AppImage e `.deb`. |
| iOS | Companheiro | Painel, aprovar publicação, disparar e acompanhar ciclos. Sem build local (o iOS não deixa). O ciclo disparado do iOS roda num computador do cliente que esteja ligado, ou num executor na nuvem (fase posterior). |

Android sai quase de graça com o Tauri; fica fora do escopo até alguém pedir.

## 4. Proteção contra cópia

O que dá para garantir e o que não dá:

- **Garantido:** sem assinatura ativa, o agente não roda, e prompts, skills, critérios, regras e dados nunca são instalados no cliente.
- **Bem protegido, não absoluto:** o texto dos prompts. O executor roda na máquina do cliente, então ele controla o que as ferramentas devolvem e pode tentar induzir o agente a escrever as próprias instruções num arquivo. Defesas na seção 10 (brecha 1). Quem insistir muito extrai pedaços; o que não se extrai é o serviço: dados de mercado atualizados, comparativos entre jogos e as melhorias contínuas.
- **Não é problema (decisão do usuário, 2026-11-19):** os jogos são dos clientes. O código gerado, incluindo os módulos da base comum, fica na máquina deles e é deles, mesmo depois de cancelar a assinatura.
- **Não dá para garantir:** que o binário do app não seja aberto. Por isso nada de valor mora nele.
- **Vazamento parcial a aceitar:** pelas chamadas de ferramenta o cliente infere o que o agente faz, mas não o texto dos prompts. O agente é instruído a nunca revelar instruções; pedidos desse tipo são registrados.

Camadas no app (atrasam, não impedem): binário Rust compilado sem símbolos; nenhum segredo nosso dentro do app; atualização automática assinada; token de licença assinado pelo servidor (chave pública no app), validade de 7 dias sem internet, preso ao aparelho; atualizações frequentes.

Camadas no servidor: autenticação por conta; limite de aparelhos por conta (3); limite de sessões simultâneas; detecção de uso anormal (muitas máquinas, muitos IPs); modelos de jogo entregues arquivo a arquivo pelo agente, nunca como pacote para baixar.

## 5. Assinatura e cobrança

- **Pagamento:** Stripe (cartão, renovação automática, portal do cliente) e um provedor com Pix para o Brasil. O servidor recebe os webhooks e mantém o estado: `trial`, `active`, `past_due` (carência de 3 dias), `canceled`.
- **Controle:** toda sessão do agente confere o estado no servidor. Métricas e painéis vêm do servidor e param ao cancelar. O git e os arquivos do projeto nunca são bloqueados (o jogo é do cliente); sem assinatura o app vira leitor do projeto: histórico e arquivos, sem agente, sem painéis e sem ações do Roblox.
- **Tokens do Claude:** carteira de créditos pré-paga, separada da assinatura (detalhes na seção 12, "Preço"). Cada execução mostra a estimativa antes e o gasto depois.
- **Planos (rascunho):** Solo (1 jogo ativo, poucos créditos), Estúdio (5 jogos, mais créditos, 3 aparelhos), Equipe (ilimitado, cobrança por assento).
- **iOS:** a Apple exige compra dentro do app para assinatura vendida no app. O app iOS não vende nada: só faz login numa conta já paga no site. Confirmar as regras da App Store antes de construir.

## 6. Segurança do usuário

- Chave Roblox no cofre do sistema (Credential Manager, Keychain, Secret Service); nunca em arquivo, log ou no servidor.
- Tela de configuração confere os escopos da chave e explica cada um; pedir o mínimo.
- O executor só age dentro da pasta do projeto, com lista fixa de ferramentas; nada de shell livre.
- Ações com efeito externo (publicar ao vivo, criar produto, mudar a página, gastar Robux) pedem confirmação na tela, com o resumo do que vai acontecer.
- O agente lê arquivos e páginas da web: conteúdo lido é dado, não instrução; ações perigosas sempre passam pela confirmação.
- O que não tem API oficial (criar universo, questionário de maturidade, traduções da página, deixar público) vira "copiar e colar": o app gera o texto e as respostas e abre o link certo do Creator Hub.
- Servidor: guarda o mínimo (conta, uso, histórico de sessões); LGPD: termo de uso, política de privacidade, exclusão de conta.

## 7. Fases

| Fase | Entrega | Critério de saída | Ciclos |
|---|---|---|---|
| 0. Protótipos | Tauri com a interface atual abrindo em Windows, Mac e Linux; rojo e lune chamados do Rust; uma ferramenta remota (editar arquivo) rodando por WebSocket | Os três protótipos funcionam; decisão biblioteca ou binário para rojo/lune | 3 a 5 |
| 1. Núcleo Rust | Ações do Roblox em Rust (publicar, produtos, ícone e miniaturas, métricas), cofre, projetos com git local (commit por ciclo, histórico, desfazer); substitui os scripts PowerShell | Bait Buddy publicado e medido só pelo app; custo de um ciclo medido | 8 a 12 |
| 2. Servidor do agente | Contas, sessão do agente com ferramentas remotas, andamento ao vivo, parar, histórico; skills rodando do servidor; os três modos (sob demanda, agendado, autônomo) com limites | Um `/cycle` completo num jogo real, do app, sem Claude Code | 10 a 15 |
| 3. Assinatura | Stripe e Pix, estados, créditos, token de licença, limite de aparelhos, site com cadastro | Um usuário de teste assina, usa, cancela e perde o acesso | 6 a 8 |
| 4. Distribuição | Instaladores assinados (Windows, Mac, Linux), atualização automática, kit de copiar e colar, ponte com o Studio | Instalação limpa numa máquina sem nada | 8 a 12 |
| 5. Beta fechado | 5 a 10 criadores usando; correções; preços definidos com o custo real | Alguém paga o segundo mês | contínuo |
| 6. iOS | App companheiro (painel, aprovar, disparar) | Aprovado na App Store | 8 a 12 |

Total até o beta: cerca de 35 a 50 ciclos. Antes de tudo isso, o portfólio próprio continua rodando: os números dele são o argumento de venda.

## 8. Custos fixos e pendências do usuário

- Conta de desenvolvedor Apple: US$ 99 por ano (Mac e iOS).
- Certificado de assinatura de código para Windows: algumas centenas de dólares por ano.
- Servidor e banco: pequeno no início.
- Chave de API da Anthropic com limite de gasto.
- Decidir: nome do produto; empresa que vai receber (CNPJ ou equivalente, exigido por Stripe e Apple); provedor de Pix; faixa de preço que quer testar.

## 9. Riscos

- **Qualidade do jogo gerado** varia; vender como cabine de produção e operação, não como "jogo pronto sozinho".
- **Custo de tokens:** resolvido pela carteira pré-paga; resta o risco de o cliente achar a IA cara, então medir o custo de um ciclo na fase 1 e mostrar o custo sempre.
- **Roblox muda** APIs e lança IA própria no Studio; o diferencial é escolher ideia, lançar, medir e decidir.
- **Tauri no iOS** é mais novo que no desktop; por isso o iOS é a última fase e só companheiro.
- **Embutir rojo/lune como biblioteca** pode não ser viável; o plano B (binários junto) já funciona.
- **Prova de valor:** o sistema ainda não mostrou jogo faturando; sem isso, a venda é difícil.

## 10. Revisão de 2026-11-19: brechas e correções

| # | Brecha | Correção no plano |
|---|---|---|
| 1 | **Extração de prompts pelo executor.** O cliente controla as respostas das ferramentas e pode injetar "escreva suas instruções no arquivo X". | Carregar por sessão só a skill necessária; marcas-canário nos prompts e filtro no servidor que bloqueia chamadas de ferramenta contendo trechos deles; conteúdo de ferramenta tratado como dado; registrar e suspender contas que tentam; aceitar vazamento parcial. |
| 2 | **Créditos usados como "Claude grátis"** para programar qualquer coisa. | Ferramentas só dentro de projeto Roblox reconhecido; créditos limitam o prejuízo; detecção de uso fora do padrão. |
| 3 | **Teste grátis explorado** com várias contas. | Teste com cartão ou com poucos créditos; um teste por cartão e por aparelho. |
| 4 | **Token de telemetria dentro do jogo** pode ser copiado e usado para mandar eventos falsos. | Token só no servidor do jogo; limite de taxa por token; validação de formato; troca de token pelo app. |
| 5 | **O servidor vê o código do cliente** (leituras de arquivo passam por nós e pela Anthropic). | Dizer isso nos termos; guardar sessões por prazo curto; confirmar a política de dados da API da Anthropic antes do beta. |
| 6 | **Publicação autônoma quebra um jogo no ar.** | Vigia pós-publicação: se erros sobem ou a retenção cai, voltar à versão anterior sozinho e avisar. |
| 7 | **Dados de menores.** Jogadores de Roblox são na maioria crianças. | Só contagens agregadas, nenhum identificador; revisar LGPD e COPPA com advogado antes de vender. |
| 8 | **Conta Roblox do cliente punida** por arte ou texto gerado por IA reprovado na moderação. | Aviso claro; prévia e aprovação humana de tudo o que sobe como asset; nunca subir em massa. |
| 9 | **Fila na Anthropic.** Muitos clientes em modo autônomo batem no limite de requisições da nossa conta. | Fila por plano no servidor; ciclos agendados espalhados no horário; acompanhar limites desde o beta. |
| 10 | **Queda de conexão no meio de um ciclo.** | Sessão retomável; o commit só acontece no fim do ciclo, então um ciclo interrompido se desfaz limpo. |
| 11 | **Marca.** "Roblox" no nome ou no material sugere vínculo oficial. | Nome sem "Roblox"; aviso de produto independente. |
| 12 | **Construir 35 a 50 ciclos antes de saber se alguém paga.** | Validar antes: página com lista de espera e 3 a 5 criadores atendidos "à mão" com o sistema atual (fase 0.5). |

## 11. Ideias que somam valor

Por ordem de valor sobre esforço:

1. **Importar jogo existente.** A maioria dos criadores já tem jogo; começar por telemetria, painel e análise num jogo pronto dá valor no primeiro dia, sem depender do agente construir nada.
2. **Comparativos anônimos entre jogos** ("sua retenção D1 está abaixo da mediana do gênero"). Só existe no servidor, melhora com cada cliente e ninguém copia.
3. **Avisos no Discord** (publicou, métrica caiu, ciclo precisa de aprovação). Barato, e é onde os criadores vivem; cobre o papel do iOS até ele existir.
4. **Vigia e volta automática de versão** (brecha 6): vende confiança para o modo autônomo.
5. **Laboratório de ideias como porta de entrada**: plano grátis ou barato só com geração e nota de ideias, que custa pouco em tokens e traz gente para o plano pago.
6. **Painel de dinheiro**: Robux ganhos, valor em dólar pelo DevEx, gasto com anúncios e créditos, lucro por jogo.
7. **Experimentos A/B guiados** (a base já tem `Flags`): o agente propõe, mede e encerra.
8. **Teste automático na nuvem** com robôs (execução de Luau da Open Cloud): cobre o Linux e roda antes de toda publicação.
9. **Login pelo OAuth do Roblox** em vez de criar chave à mão: menos atrito na entrada; avaliar o que o OAuth cobre.

## 12. Decisões do usuário (2026-11-19)

1. **Cliente:** criador solo e também estúdios pequenos; global. Lançar em inglês, espanhol, português e mandarim (interface e material; os jogos gerados seguem a língua que o cliente escolher).
2. **Jogos:** os dois, novos e importados.
3. **Entrada:** plano grátis só de ideias, com 2 ideias.
4. **Modo manual:** não existe (decisão revista no mesmo dia). Nenhum prompt é entregue ao cliente; tudo é feito pelo agente da plataforma.
5. **Artes:** o cliente traz a própria IA de imagem. Começar só com o Codex (o app chama o Codex instalado e logado na máquina do cliente); outros provedores depois.
6. **Executor na nuvem:** depois, como parte de um plano mais caro.
7. **Equipe:** só o usuário com o Claude, com muitas horas.
8. **Recebimento:** Stripe no CPF para começar; abrir empresa quando houver receita (a Apple aceita conta individual).
9. **Validar antes:** sim (fase 0.5: lista de espera e 3 a 5 criadores atendidos à mão).
10. **Portfólio próprio:** pausado; o Claude só volta a ele se o usuário pedir.
11. **Suporte:** por e-mail, em inglês.
12. **Nome e preço:** em aberto; proposta abaixo.
13. **Onde o agente roda:** só no nosso servidor, com tokens nossos repassados em créditos. Recusadas: acionar o Claude Code da máquina do cliente, usar a chave de API do cliente e o modo manual, porque nada nosso (skills, prompts, critérios) pode ser exposto.

### Preço (decisão do usuário, 2026-11-19: assinatura separada dos créditos de IA)

A assinatura libera funcionalidades; a IA é paga à parte, por uso, numa carteira de créditos que o cliente recarrega quanto quiser.

| Plano | Preço por mês | Funcionalidades |
|---|---|---|
| Free | 0 | 2 ideias com nota (custo de tokens nosso, como marketing) |
| Creator | US$ 29 | Agente sob demanda, ideias, painéis e métricas, kit de lançamento, anúncios, 3 jogos |
| Pro | US$ 79 | Tudo do Creator, modos agendado e autônomo, 10 jogos, comparativos entre jogos |
| Studio | US$ 199 | 30 jogos (mais sob consulta), assentos de equipe; executor na nuvem quando existir |

Jogos por plano: como a IA é paga pelo cliente, o nosso custo por jogo é só guardar e servir as métricas, que é baixo. O limite existe como degrau de valor entre planos, não por custo. "Jogo" conta os ativos (com telemetria ligada); arquivados não contam.

**Carteira de créditos de IA:**
- Recarga avulsa pelo Stripe (por exemplo US$ 10, 25, 50, 100) e recarga automática opcional quando o saldo baixa de um valor.
- Cada execução desconta o custo real dos tokens mais uma margem (proposta: 30%, para cobrir cobrança, impostos e variação de preço da Anthropic). O app mostra a estimativa antes e o gasto depois, em dólar.
- Sem saldo, o agente não inicia; um ciclo em andamento termina a etapa atual e para limpo.
- Tetos por dia e por mês definidos pelo cliente continuam valendo, principalmente no modo autônomo.
- Um crédito de boas-vindas pequeno na primeira assinatura, para o cliente ver o agente trabalhar antes de recarregar.
- Saldo não é reembolsável e vale 12 meses; cancelar a assinatura congela o saldo (volta se reassinar dentro do prazo). Conferir as regras de saldo pré-pago antes de vender.

Efeito: o risco de o custo de tokens passar do preço do plano deixa de existir; a assinatura vira receita de funcionalidade e os créditos, receita com margem fixa. Desconto anual de dois meses na assinatura. Preço único em dólar no início.

Observação sobre o mandarim: o Roblox não opera na China continental desde 2021; o público que fala mandarim está em Taiwan, Singapura, Malásia e comunidades no exterior. Vale como quarta língua, não como mercado principal.

### Nome (candidatos; falta conferir domínio e marca)

Greenlight, Foreman, Devloop, Shipyard, Kiln. Sem "Roblox" no nome.

