# PilotBlox — plano do produto desktop

Plano de 2026-11-19 (pedido do usuário) para transformar o sistema deste repositório num produto por assinatura: um app instalado na máquina do criador de jogos Roblox, que escolhe ideias, constrói, publica, lê métricas e evolui jogos. Nome do produto: PilotBlox (decisão do usuário; domínio e marca a conferir).

Estimativas em "ciclos" (um `/cycle` como os do Bait Buddy). São grosseiras; rever ao fim da fase 1.

## 1. Princípios

1. **O valor fica no servidor.** O que roda na máquina do cliente pode ser lido e crackeado; nenhuma técnica impede isso. Então o que vale dinheiro (prompts, skills, critérios, regras de decisão, dados de mercado, modelos de jogo) nunca é instalado no cliente.
2. **Sem servidor, o app não trabalha.** A assinatura é garantida porque o agente só roda no nosso backend, que confere o pagamento a cada execução. Crackear a tela de licença não entrega nada.
3. **Credenciais do cliente ficam com o cliente.** A chave Open Cloud do Roblox fica no cofre do sistema operacional e nunca vai para o nosso servidor. A sessão da conta Roblox só existe se o criador entrar pela janela de login do app (decisão 14): fica no mesmo cofre, só vai ao roblox.com e nunca é pedida para colar.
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
| Interface, projetos, arquivos do jogo | Prompts de sistema, skills por tipo de sessão (`cycle`, `first-build`, `launch-prepare`, `analysis`, `fix`, com as regras comuns de `base`), skills de ideia (`idea-new`, `idea-score`, `idea-review`) e notas de ofício Roblox; o app manda só o tipo da sessão |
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
| Windows | Completo, no lançamento | Studio disponível; instalador assinado (certificado de código). |
| macOS | Depois, se o produto der certo | Studio disponível; assinatura e notarização da Apple (conta de US$ 99 por ano). |
| Linux | Completo, no lançamento, sem Studio | Roblox Studio não existe para Linux: teste por `lune` e pela execução de Luau na nuvem (Open Cloud). AppImage e `.deb`. |
| iOS | Depois: companheiro | Painel, aprovar publicação, disparar e acompanhar ciclos. Sem build local (o iOS não deixa). O ciclo disparado do iOS roda num computador do cliente que esteja ligado, ou num executor na nuvem (fase posterior). |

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

- **Pagamento:** Stripe (cartão, renovação automática, portal do cliente) em dólar; Pix fica para depois. O servidor recebe os webhooks e mantém o estado: `free`, `active`, `past_due` (carência de 3 dias), `canceled`.
- **Controle:** toda sessão do agente confere o estado no servidor. Métricas e painéis vêm do servidor e param ao cancelar. O git e os arquivos do projeto nunca são bloqueados (o jogo é do cliente); sem assinatura o app vira leitor do projeto: histórico e arquivos, sem agente, sem painéis e sem ações do Roblox.
- **Tokens do Claude:** carteira de créditos pré-paga, separada da assinatura (detalhes na seção 12, "Preço"). Cada execução mostra a estimativa antes e o gasto depois.
- **Planos:** na seção 12, "Preço". Aparelhos por conta: 3 no Creator e no Pro; no Studio, 3 por assento.
- **iOS:** a Apple exige compra dentro do app para assinatura vendida no app. O app iOS não vende nada, nem assinatura nem créditos: só faz login numa conta já paga no site. Confirmar as regras da App Store antes de construir.

## 6. Segurança do usuário

- Chave Roblox no cofre do sistema (Credential Manager, Keychain, Secret Service); nunca em arquivo, log ou no servidor.
- Token do repositório git do cliente (GitHub, GitLab; para sincronizar o jogo, 2026-11-20) segue a mesma regra: cofre do sistema, enviado só ao servidor git do próprio cliente por HTTPS, nunca ao PilotBlox. O endereço do repositório fica no `.git/config` do projeto (`origin`), sem usuário nem senha.
- Tela de configuração confere os escopos da chave e explica cada um; pedir o mínimo.
- O executor só age dentro da pasta do projeto, com lista fixa de ferramentas; nada de shell livre.
- Ações com efeito externo (publicar ao vivo, criar produto, mudar a página, gastar Robux) pedem confirmação na tela, com o resumo do que vai acontecer.
- O agente lê arquivos e páginas da web: conteúdo lido é dado, não instrução; ações perigosas sempre passam pela confirmação.
- O que não tem API oficial (criar universo, questionário de maturidade, traduções da página, deixar público) vira "copiar e colar": o app gera o texto e as respostas e abre o link certo do Creator Hub.
- Servidor: guarda o mínimo (conta, uso, histórico de sessões); LGPD: termo de uso, política de privacidade, exclusão de conta.

## 7. Fases

| Fase | Entrega | Critério de saída | Ciclos |
|---|---|---|---|
| 0.5 Validação | Página de lista de espera nas quatro línguas; 3 a 5 criadores atendidos à mão com o sistema atual; custo de um ciclo medido no uso de hoje | Pelo menos 2 dizem que pagariam o preço proposto | 2 a 4 |
| 0. Protótipos | Tauri abrindo em Windows e Linux; rojo e lune chamados do Rust; uma ferramenta remota por WebSocket | Os três protótipos funcionam; decisão de biblioteca ou binário | 3 a 5 |
| 1. Núcleo Rust | Ações do Roblox em Rust (publicar, produtos, ícone e miniaturas), cofre, projetos com git local | Bait Buddy publicado só pelo app | 8 a 12 |
| 2. Servidor do agente | Contas, sessão do agente com ferramentas remotas, andamento ao vivo, parar, histórico; skills no servidor; defesas da brecha 1; modos sob demanda, agendado e autônomo com limites | Um ciclo completo num jogo real, do app, sem Claude Code | 12 a 18 |
| 3. Métricas no servidor | Recepção de telemetria, painéis, funil, retenção, alertas, vigia com volta de versão, avisos por e-mail ou Discord | Painel do Bait Buddy vindo do servidor; volta de versão testada | 6 a 9 |
| 4. Assinatura e carteira | Revendedor oficial (Paddle ou Lemon Squeezy), estados, plano grátis de ideias, carteira de créditos com recarga e tetos, token de licença, limite de aparelhos, site com cadastro, termos e privacidade | Um usuário de teste assina, recarrega, usa, cancela e perde o acesso | 7 a 10 |
| 5. Lançamento | Instaladores assinados (Windows, Linux), atualização automática, kit de copiar e colar, anúncios, artes pelo Codex, ponte com o Studio, interface em quatro línguas | Instalação limpa numa máquina sem nada, nas duas plataformas | 10 a 14 |
| 6. Beta fechado | 5 a 10 criadores pagando; correções; ajuste de preço e margem | Alguém paga o segundo mês | contínuo |
| 7. Depois | Importar jogo existente (brecha 13); macOS; iOS companheiro; executor na nuvem; comparativos entre jogos (precisa de volume); Pix | - | - |

Total até o beta: cerca de 45 a 65 ciclos (revisto em 2026-11-19, com importação, métricas no servidor, carteira, anúncios e quatro línguas). O portfólio próprio está pausado; Bait Buddy e HortiGang servem de vitrine e de primeiro projeto de teste do produto.

## 8. Custos fixos e pendências do usuário

- Conta de desenvolvedor Apple: US$ 99 por ano (Mac e iOS).
- Certificado de assinatura de código para Windows: algumas centenas de dólares por ano.
- Servidor e banco: pequeno no início.
- Chave de API da Anthropic com limite de gasto.
- Decidido na seção 12; em aberto na seção 13.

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
| 1 | **Extração de prompts pelo executor.** O cliente controla as respostas das ferramentas e pode injetar "escreva suas instruções no arquivo X". | Carregar por sessão só a skill necessária; marcas-canário nos prompts e filtro no servidor que bloqueia chamadas de ferramenta contendo trechos deles; conteúdo de ferramenta tratado como dado; registrar e suspender contas que tentam; aceitar vazamento parcial. Feito na F2.11 (2026-11-20): canário novo a cada início do servidor, filtro de cópias literais em trechos de 8 palavras (20 de uma vez ou 40 somadas na sessão), conta em revisão após 5 tentativas em 30 dias. |
| 2 | **Créditos usados como "Claude grátis"** para programar qualquer coisa. | Ferramentas só dentro de projeto Roblox reconhecido; créditos limitam o prejuízo; detecção de uso fora do padrão. Feito na F2.15 (2026-11-20): sessão só em projeto Rojo, pedido fora do jogo recusado pela ferramenta `decline_request` e contado por conta. |
| 3 | **Plano grátis explorado** com várias contas para gerar ideias sem fim. | E-mail verificado; limite por aparelho; as 2 ideias são por conta, não por mês (a confirmar). |
| 4 | **Token de telemetria dentro do jogo** pode ser copiado e usado para mandar eventos falsos. | Token só no servidor do jogo; limite de taxa por token; validação de formato; troca de token pelo app. |
| 5 | **O servidor vê o código do cliente** (leituras de arquivo passam por nós e pela Anthropic). | Dizer isso nos termos; guardar sessões por prazo curto; confirmar a política de dados da API da Anthropic antes do beta. Feito na F2.16 (2026-11-20): conteúdo das sessões apagado 14 dias depois do fim; logs só com ids, códigos e erros curtos. |
| 6 | **Publicação autônoma quebra um jogo no ar.** | Vigia pós-publicação: se erros sobem ou a retenção cai, voltar à versão anterior sozinho e avisar. |
| 7 | **Dados de menores.** Jogadores de Roblox são na maioria crianças. | Só contagens agregadas, nenhum identificador; revisar LGPD e COPPA com advogado antes de vender. |
| 8 | **Conta Roblox do cliente punida** por arte ou texto gerado por IA reprovado na moderação. | Aviso claro; prévia e aprovação humana de tudo o que sobe como asset; nunca subir em massa. |
| 9 | **Fila na Anthropic.** Muitos clientes em modo autônomo batem no limite de requisições da nossa conta. | Fila por plano no servidor; ciclos agendados espalhados no horário; acompanhar limites desde o beta. |
| 10 | **Queda de conexão no meio de um ciclo.** | Sessão retomável; o commit só acontece no fim do ciclo, então um ciclo interrompido se desfaz limpo. |
| 11 | **Marca.** "Roblox" no nome ou no material sugere vínculo oficial. | Nome sem "Roblox"; aviso de produto independente. |
| 12 | **Construir 35 a 50 ciclos antes de saber se alguém paga.** | Validar antes: página com lista de espera e 3 a 5 criadores atendidos "à mão" com o sistema atual (fase 0.5). |

### Segunda revisão (2026-11-19, depois das decisões)

| # | Brecha | Correção no plano |
|---|---|---|
| 13 | **Jogo existente não é feito de arquivos.** A maioria dos criadores constrói no Studio; o jogo é um lugar (`.rbxl`) com mapa feito à mão. Publicar um build do rojo por cima apagaria o mapa. | Protótipo na fase 0: o app gerencia só os scripts (pastas sincronizadas) e deixa o resto do lugar intacto, pelo plugin do rojo ou pela ponte com o Studio; publicar passa pelo Studio do cliente nesses projetos. Adiado: importar jogo saiu da primeira versão. |
| 14 | **Clientes menores de idade.** Muitos criadores de Roblox têm menos de 18 anos; assinatura e saldo pré-pago com menor é problema legal e de estorno. | Termos exigem 18 anos ou responsável; cartão no nome de adulto; a confirmar com o usuário. |
| 15 | **Estorno de crédito já gasto.** O cliente recarrega, gasta os tokens (que já pagamos à Anthropic) e contesta a compra. | Recarga máxima baixa para conta nova, subindo com o tempo; verificação 3DS e antifraude do revendedor; bloquear a conta no estorno. Feito na F4.5 (2026-11-20): conta nova até US$ 25 por recarga e US$ 50 em 30 dias, US$ 100 e US$ 300 depois de 30 dias da primeira recarga paga sem estorno; contestação no Paddle tira o crédito que resta e bloqueia a conta até o suporte olhar. 2026-11-21: aceite de "crédito usado não é reembolsável" em cada recarga e devolução fácil do crédito não usado em 14 dias (seção 12), porque o Paddle contesta sozinho, sem aceitar provas nossas, e cada contestação custa US$ 20. |
| 16 | **Impostos de venda global no CPF.** Vender assinatura para vários países gera imposto sobre serviço digital (IVA europeu, por exemplo) e imposto de renda mensal no Brasil. | Falar com contador antes do beta pago; avaliar um revendedor oficial (merchant of record, como Paddle ou Lemon Squeezy), que recolhe os impostos por nós, no lugar do Stripe direto. |
| 17 | **Limite de gasto da conta Anthropic.** Conta nova tem teto mensal baixo, que sobe com histórico de pagamento. | Começar a usar a conta de API já na fase 2; pedir aumento antes do beta; fila no servidor (brecha 9). |
| 18 | **Sem prova de resultado.** Portfólio pausado e nenhum jogo nosso com receita relevante. | Bait Buddy e HortiGang passam pelo produto como vitrine; os casos da validação (fase 0.5) viram depoimento. |
| 19 | **Certificado de código e conta Apple como pessoa física.** O nome que aparece para o cliente é o do titular; alguns certificados exigem empresa. | Conferir antes da fase 5; pode antecipar a abertura da empresa. |

## 11. Ideias que somam valor

Por ordem de valor sobre esforço:

1. **Importar jogo existente (adiado para depois do lançamento).** A maioria dos criadores já tem jogo; começar por telemetria, painel e análise num jogo pronto dá valor no primeiro dia, sem depender do agente construir nada.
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
2. **Jogos:** na primeira versão, só jogos criados no produto (decisão revista em 2026-11-19 para simplificar); importar jogo existente fica para o futuro.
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
13. **Onde o agente roda:** só no nosso servidor, com tokens nossos repassados em créditos. Recusadas: acionar o Claude Code da máquina do cliente, usar a chave de API do cliente e o modo manual, porque nada nosso (skills, prompts, critérios) pode ser exposto. **Reaberta pelo usuário em 2026-11-22:** além dos créditos, o criador pode rodar o agente na própria conta do Claude (Pro ou Max). O app executa o `claude` oficial, sem modificar, que o criador instalou e em que entrou (`claude -p --output-format stream-json`, sem as ferramentas próprias do Claude Code, sem as configurações do usuário, sem guardar sessão); as ferramentas do PilotBlox chegam por um MCP local (127.0.0.1, porta e token aleatórios por execução) ligado ao mesmo executor da ponte, então as checagens de pasta e as aprovações na tela são as mesmas. O servidor continua dono da sessão: confere o plano, entrega as instruções e a lista de ferramentas por execução, registra o andamento, responde `game_metrics` e `decline_request` e faz o commit no fim; não cobra crédito. Aceito em troca: as instruções da execução (regras e skill daquele tipo) passam pela máquina do criador. Regras da Anthropic seguidas: binário oficial intacto, login feito no próprio Claude Code, o app nunca lê nem guarda credencial ou token (só `claude auth status` para saber se há login e o plano), nenhum método de login bloqueado, nenhuma margem sobre esse uso, "Claude" não entra no nome do produto. Antes do lançamento pago, confirmar o caso por escrito com a Anthropic (vendas). Os créditos continuam como o outro modo, para quem não tem Claude e para o caso de a regra mudar. **Codex (pedido do usuário, 2026-11-22):** o mesmo modo vale para o plano do ChatGPT pelo Codex CLI oficial, instalado e com login feito pelo criador (`codex exec --json --ephemeral --ignore-user-config --ignore-rules --sandbox read-only`, numa pasta vazia, com shell, web, imagens, subagentes, plugins e apps desligados, as instruções da execução em `model_instructions_file` e o MCP local do PilotBlox aprovado só para os seus próprios tools); o app só pergunta `codex login status`, nunca lê o login. Configurações > Conta de IA escolhe entre créditos, Claude e Codex, por computador. **Código e imagens separados (pedido do usuário, 2026-11-22):** a tela tem uma escolha para o código (créditos, Claude ou Codex) e outra para as imagens da página (créditos ou o plano do ChatGPT pelo Codex, com só a ferramenta de imagem ligada; o servidor entrega o pedido da imagem e não cobra). Cumpre a decisão 5 (artes pelo Codex do cliente).
14. **Entrar com a conta Roblox (pedido do usuário, 2026-11-23; revê o princípio 3, que proibia cookie de conta):** opcional, em Configurações › Roblox. O criador entra na página de login do próprio Roblox, numa janela do app (privada: nada vai para o disco, e os cookies somem ao fechar; só navega no roblox.com; páginas remotas não chamam comandos do app). O app pega a sessão (`.ROBLOSECURITY`) dessa janela e a guarda no cofre do sistema, em partes (o Windows aceita até 1280 caracteres por entrada); o criador nunca vê, digita nem cola o cookie, e a tela avisa para nunca colar cookie em lugar nenhum. A sessão só vai ao roblox.com por HTTPS, sem seguir redirecionamento, nunca ao nosso servidor, a arquivo ou a log; "Sair" encerra a sessão no Roblox e apaga do cofre. Com ela, o app cria a experiência (Testar/Publicar) e, no Lançar, envia nome, descrição e traduções e torna o jogo público, cada um com confirmação na tela. Sem ela, tudo continua como copiar e colar. Recusado: um campo para colar o cookie (ensina o hábito usado para roubar contas). Riscos aceitos: a sessão vale a conta inteira (Robux, itens), endpoints não oficiais mudam sem aviso, e o Roblox pode não gostar de ferramentas que usam a sessão. O questionário de maturidade ainda é respondido na página (próxima etapa).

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
- Cada execução desconta o custo real dos tokens mais uma margem (proposta: 30%, para cobrir cobrança, impostos e variação de preço da Anthropic). O app mostra a estimativa antes e o gasto depois, em dólar. **A margem não aparece para o cliente (decisão do usuário, 2026-11-21):** site, termos e app falam só em crédito usado por execução, com estimativa antes e cobrança depois; nada diz "a preço de custo"; o servidor não manda o percentual ao app. **Créditos como unidade (decisão do usuário, 2026-11-21):** o cliente compra e gasta "créditos" (100 créditos = US$ 1, ícone da moeda verde em `devloop/brand/credit.png`); app e site mostram só créditos, e o dinheiro aparece só onde ele se move (botões de compra, tetos de compra, reembolso). O servidor guarda tudo em dólar e manda ao app só preços (custo real × margem), nunca o custo real nem tokens: sessões e ciclos com `priceUsd`, limites de gasto contados em preço, exportação de dados com `price_usd`. Recargas de 1.000, 2.500, 5.000 e 10.000 créditos; 500 de boas-vindas; 500, 1.500 e 4.000 por mês nos planos. Nome "créditos" escolhido em vez de uma moeda própria (Plox) para não confundir com Robux nem chamar revisão do Paddle.
- Sem saldo, o agente não inicia; um ciclo em andamento termina a etapa atual e para limpo.
- Tetos por dia e por mês definidos pelo cliente continuam valendo, principalmente no modo autônomo.
- Um crédito de boas-vindas pequeno na primeira assinatura, para o cliente ver o agente trabalhar antes de recarregar.
- Saldo vale 12 meses; cancelar a assinatura congela o saldo (volta se reassinar dentro do prazo). Conferir as regras de saldo pré-pago antes de vender.
- **Reembolso (decisão do usuário, 2026-11-21):** crédito usado não é reembolsável (exceto quando a lei exigir); crédito não usado é devolvido se pedido no app em até 14 dias da recarga, mínimo US$ 1. Cada recarga, e ligar a recarga automática, exige marcar o aceite ("crédito usado não é reembolsável"), gravado com data. Motivo, pelas páginas do Paddle (Refund Policy e Buyer Terms de 31/03/2026, manual do vendedor, página de chargebacks): quem decide reembolso é o Paddle, que pode devolver por critério próprio em até 14 dias e pesa o quanto já foi usado; o direito legal de 14 dias (Europa, Reino Unido) não vale para conteúdo digital já usado com aceite expresso; o Paddle só exige que o comprador aceite a nossa política antes de pagar (os 30 dias de garantia são recomendação). Contestação no cartão: o Paddle contesta sozinho e não aceita provas do vendedor, cobra US$ 20 por caso (sem devolução se ganhar), o cliente pode contestar até 120 dias depois, e taxa acima de 0,65% (ou 0,75%, as páginas divergem) traz mudanças forçadas ou fechamento da conta. Logo, a melhor defesa é deixar fácil pegar de volta o que não foi usado. Como funciona: o crédito restante sai do saldo na hora e o servidor pede ao Paddle um reembolso parcial desse valor antes do imposto (`POST /adjustments`, `tax_mode: external`; até US$ 400 o Paddle costuma aprovar sozinho); se o Paddle recusar ou falhar, o crédito volta para a mesma recarga. Falta o advogado revisar a redação e conferir o Brasil (7 dias de arrependimento do CDC).

**Custo medido (V1, 2026-11-20, Claude Opus 5.5 no servidor):** um ciclo do agente custa US$ 0,04-0,06 num projeto pequeno e US$ 0,30-0,50 ou mais num jogo real como o Bait Buddy (o agente lê o projeto antes de mudar algo; uma execução agendada no Bait Buddy chegou ao teto de US$ 0,50 sem terminar). Uma ideia com nota custa cerca de US$ 0,24-0,28; uma análise dos números do jogo, US$ 0,11. Com a margem de 30%, o criador paga cerca de US$ 0,40-0,65 por ciclo num jogo real: um ciclo por noite fica em torno de US$ 12-20 por mês, além do plano. O teto padrão por execução (US$ 0,50 de custo) é curto para jogos grandes; reduzir o custo (resumo do projeto em cache por jogo, modelo menor para leituras) é o próximo ganho de margem.

**Redução de custo (2026-11-21, pedido do usuário depois do estudo de viabilidade):** (1) mapa do projeto: antes da primeira chamada de cada sessão nova, o Claude Haiku 5.5 (US$ 0,10 e 0,50 por milhão de tokens, cerca de 40 vezes mais barato que o Opus) escreve uma linha por arquivo do jogo; o mapa fica guardado por jogo e só arquivos novos ou com tamanho diferente são resumidos de novo; o agente (Opus 5.5, sem troca de modelo no meio da conversa, que quebraria o cache) recebe o mapa antes do pedido e vai direto aos arquivos certos, em vez de abrir o projeto para se achar; (2) cache de 1 hora no início fixo do pedido (ferramentas e instruções, iguais para toda sessão), lido por qualquer sessão que comece dentro da hora; (3) a economia volta ao cliente como crédito de IA incluído no plano a cada mês (US$ 5 Creator, 15 Pro, 40 Studio; vence com o mês; configurável em `DEVLOOP_PLAN_CREDITS_USD`), para chegar ao "tudo incluso" dos concorrentes. Recusado: juntar cotas grátis de vários provedores (projetos como o freellmapi), por termos de uso, segurança do código do cliente e dos nossos prompts, e qualidade. **Medido em 2026-11-21** (Bait Buddy de teste, 46 arquivos; 2 tarefas, cada uma sem e com mapa, API real, US$ 1,54 no total): o mapa não economizou. Tarefa 1: US$ 0,23 sem mapa, 0,27 com (0,25 do agente mais 0,014 do mapa). Tarefa 2: US$ 0,48 sem, 0,57 com (18 turnos contra 13; o agente continuou procurando com `search_text` mesmo com o mapa). Onde vai o dinheiro de um ciclo: cerca de 2/3 em escrita de cache (o conteúdo novo de cada turno, quase todo arquivo lido inteiro), 1/5 em leitura de cache e 1/10 em saída. Decisão: mapa desligado (liga com `DEVLOOP_PROJECT_MAPS=1` para testar em projetos grandes); o próximo ganho real é ler só um trecho do arquivo (`read_file` com linhas inicial e final, no núcleo e na lista de ferramentas), o que exige atualizar o app. Amostra pequena (uma execução por lado): serve para descartar o mapa neste tamanho de jogo, não para medir com precisão. **Leitura por trecho, medida em 2026-11-21** (pedido do usuário; mesmas 2 tarefas, mesmo jogo, US$ 2,21 no total): o servidor recebe o arquivo inteiro do app (qualquer versão do app) e entrega ao modelo só as linhas pedidas (`fileLines` em `server/src/agent.ts`; trecho de no mínimo 150 linhas; arquivo longo demais vem em partes). Tarefa 1 (arquivos pequenos): US$ 0,30 lendo inteiro, 0,15 por trecho, mesma mudança e mesmo teste. Tarefa 2 (cliente de 2.400 linhas): US$ 0,41 e 12 turnos lendo inteiro; por trecho, três execuções: 0,35 cortada no limite de 20 turnos (14 leituras pequenas), e depois do mínimo de 150 linhas, 0,65 em 20 turnos e 0,36 em 17, as duas concluídas. Build e lint passaram em todas; o código por trecho ficou correto. Decisão: desligado por padrão (liga com `DEVLOOP_READ_RANGES=1`), porque perto do limite de turnos um ciclo se perde e o custo não caiu na tarefa grande. Lendo inteiro, o comportamento é o de antes.

Efeito: o risco de o custo de tokens passar do preço do plano deixa de existir; a assinatura vira receita de funcionalidade e os créditos, receita com margem fixa. Desconto anual de dois meses na assinatura. Preço único em dólar no início.

Observação sobre o mandarim: o Roblox não opera na China continental desde 2021; o público que fala mandarim está em Taiwan, Singapura, Malásia e comunidades no exterior. Vale como quarta língua, não como mercado principal.

### Nome (candidatos; falta conferir domínio e marca)

Greenlight, Foreman, Devloop, Shipyard, Kiln. Sem "Roblox" no nome.

## 13. Decisões da segunda revisão (2026-11-19)

- (2026-11-20, usuário) Avisos ficam só dentro do app, numa área de Notificações; e-mail e Discord saem por agora.

1. **Plano grátis:** 2 ideias no total por conta.
2. **Idade:** só maiores de 18 anos.
3. **Validação:** o próprio usuário roda 5 contas e testa. Isso valida o funcionamento, não a disposição de pagar; a lista de espera continua sendo a medida de demanda.
4. **Plataformas no lançamento:** Windows e Linux. macOS e iOS só se o produto der certo (sem conta Apple agora). A ponte com o Studio vale só no Windows, porque não há Studio no Linux.
5. **Servidor:** Railway (API em TypeScript, Postgres, monitoramento, escala automática). Cuidado: as sessões do agente são WebSockets longos; um deploy ou a troca de instância derruba a conexão, então a sessão precisa ser retomável e o estado fica no Postgres, não na memória.
6. **Carteira:** margem de 30% e crédito de boas-vindas de US$ 5.
7. **Cobrança:** revendedor oficial (merchant of record), que recolhe os impostos de cada país. Candidatos: Paddle e Lemon Squeezy. Conferir antes de escolher: aceita vendedor pessoa física no Brasil; permite saldo pré-pago (créditos de IA) além da assinatura; taxas; repasse.
8. **Vitrine:** Bait Buddy e HortiGang ainda não; esperar projetos melhores.
9. **Nome:** PilotBlox. Já existem empresas de software com nomes iguais ou parecidos (um estúdio de terceirização chamado Devloop, Devloop.Pro, Develoop Software); falta conferir domínio livre e registro de marca antes de imprimir o nome em qualquer coisa.
