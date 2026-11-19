# Plano do portfólio

Jogos originais, um por universo (cinco hoje, até dez). Cada jogo vive em `games/<nn-nome>/`. Este arquivo cobre o que é comum a todos: objetivo e estratégia, como geram renda, a base de código compartilhada, as métricas, as regras de decisão e a ordem de execução. O plano de cada jogo está em `games/<slot>/PLAN.md`.

| Slot | Jogo | Gênero | Papel no portfólio |
|---|---|---|---|
| 01-star-garden | Star Garden | Horta, construção e coleção | Maior potencial de receita e retorno diário |
| 02-daily-tower | Daily Tower | Obby procedural diário | Menor escopo; prova o ciclo completo |
| 03-rocket-yard | Rocket Yard ("One Rocket") | Festa cooperativa em rodadas: um foguete por servidor | Protótipo iniciado em 2026-11-17; maior nota de ideia do portfólio (75,3) |
| 04-nonsenseauto | Nonsenseauto | Coleção idle com personagens absurdos | Trazido pronto em 2026-11-17; mais perto do lançamento |
| 05-hortigang | HortiGang | Brawler 3v3 | Trazido pronto em 2026-11-17; port de jogo próprio, nunca rodou no Roblox |
| 06-bait-buddy | Bait Buddy | Pescaria em dupla (vara e isca) | Primeiro jogo escolhido pela régua v3 e por teste de brinquedo (2026-11-19); maior nota v3 (65,8) |

## Objetivo e estratégia

Objetivo: **US$ 3.000 por mês** de renda via DevEx. Este repositório é uma fábrica de protótipos operada por IA: gera jogos rápido, mede, mata o que não retém e concentra o esforço no que retém. A plataforma web (`platform/PLAN.md`) é o painel de decisão dessa fábrica.

### A conta

- O DevEx paga 0,0038 dólar por Robux ganho (taxa oficial desde 5/9/2025). US$ 3.000 por mês são cerca de 790 mil Robux ganhos, uns 26 mil por dia.
- O criador fica com 70% de cada venda, então os jogadores precisam gastar cerca de 1,13 milhão de Robux por mês.
- Ordem de grandeza (relatos de devs e sites de análise, não dados do Roblox): um jogo com 500 a 1.000 jogadores simultâneos (CCU) médios e loja bem feita chega lá. Alternativa: dois jogos com 300 a 500 CCU cada.
- A receita no Roblox é muito concentrada. Dez jogos pequenos não somam a meta; quase sempre um jogo paga a conta e os outros rendem trocados. Por isso o objetivo dos protótipos é **achar um vencedor**, não somar pequenos.

### Fases

**Fase 1: achar o jogo (meses 1 a 3)**

- Um protótipo novo a cada 2 ou 3 semanas, em gêneros que retêm e monetizam: simulador de coleção, tycoon, horta ou criação com tempo real, incremental com troca entre jogadores.
- Tendência (por exemplo, brainrot) é embalagem para o clique; quem segura o jogador é o ciclo do jogo.
- Cada protótipo recebe um pouco de anúncio patrocinado para gerar dados (verba com teto e aprovação do usuário).
- Critério para seguir: sessão média acima de 10 a 15 minutos e uma parte visível dos jogadores voltando no dia seguinte (tabela de critérios abaixo). O que não retém é encerrado sem dó, e o slot recebe o próximo conceito.

**Fase 2: escalar o vencedor (meses 3 a 6)**

- Atualização semanal: o algoritmo premia jogo vivo e o jogador volta por novidade.
- Loja montada em compras pequenas e repetíveis (aceleradores, sorte, espaços, pular espera), que costumam render mais que game pass único.
- Eventos de fim de semana, códigos de recompensa e um Discord para a comunidade.
- Ícone e miniaturas testados várias vezes.

**Fase 3: estabilizar (mês 6 em diante)**

- Renda estável vem de calendário fixo de conteúdo, não de um pico.
- Com o primeiro rendendo, lançar um segundo no mesmo molde, reaproveitando código.

### Obstáculos

- **Público infantil travado no começo.** Desde o lançamento do Roblox Kids e Select, jogo novo para menores de 16 aparece primeiro só para jogadores de 16+ verificados e amigos de confiança. Para abrir ao público mais novo, o jogo precisa de 250 jogadas únicas de jogadores altamente engajados com idade checada em 60 dias (eram 500 até 19/8/2026; documentação lida em 2026-11-19) e de uma taxa de publicação de 1.000 Robux, reembolsável, ou dois meses seguidos de Plus/Premium. Existe revisão expressa por 50.000 Robux, também reembolsável sob condições. Consequência: **os protótipos são validados com o público 16+**, e a taxa só é paga nos que mostrarem retenção. Ver https://create.roblox.com/docs/production/publishing/kids-and-select.
- **Arte.** Simuladores vivem de visual chamativo. Precisa de assets prontos, IA ou parceiro. A IA deste repositório faz código e formas simples; arte de qualidade é pendência humana.
- **Probabilidade.** A maioria dos devs não chega a esse valor. O plano aumenta as chances, mas é uma sequência de apostas; 6 a 12 meses é um prazo honesto.
- **Slots.** Três universos não sustentam um protótipo a cada 2 ou 3 semanas por muito tempo. Criar mais universos (até 10) conforme a fila de protótipos crescer: o Claude pode criar pelo Studio quando uma ideia escolhida precisa de slot e nenhum está livre (regra no `CLAUDE.md`); a chave de API já tem as permissões (usuário, 2026-11-18); um slot de jogo encerrado é reciclado com um conceito novo e DataStore com prefixo novo.

## Como os jogos geram renda

Renda = jogadores ativos × taxa de pagantes × gasto médio. Os três fatores são tratados no plano; nenhum jogo ganha dinheiro só por ter loja.

Fontes de receita, em ordem de importância:

1. **Produtos de desenvolvedor** (compra repetível): aceleradores temporários, pacotes de moeda, conveniências. É onde está a maior parte da receita de jogos de progressão, porque o mesmo jogador compra várias vezes.
2. **Game passes** (compra única): multiplicadores permanentes e automação. Convertem bem no início da vida do jogador.
3. **Creator Rewards**: os pagamentos por engajamento Premium foram encerrados em 24/7/2025. No lugar, o Roblox paga 5 Robux por pagante ativo por dia e 35% dos primeiros US$ 100 gastos por usuário novo ou que voltou trazido pelo jogo (documentação lida em 2026-11-19). Não exige loja.
4. **Servidores privados** pagos: receita pequena, custo de implementação quase nulo.
5. **Anúncios imersivos e vídeo com recompensa**: avaliar depois do lançamento. Têm requisitos de elegibilidade da conta e do jogo que precisam ser conferidos antes de planejar em cima.

Números a ter em mente:

- O criador recebe 70% do valor de cada venda dentro do jogo.
- Para converter Robux em dinheiro (DevEx) é preciso acumular um mínimo de 30.000 Robux ganhos e ter conta verificada. A taxa fica na faixa de US$ 0,0035 a 0,0038 por Robux; conferir o valor atual antes de fazer projeções.
- A taxa de pagantes típica é de poucos por cento dos jogadores. Sem tráfego, a loja não importa.

Regras de monetização para os três jogos:

- **Sem caixas aleatórias pagas.** Itens aleatórios comprados com Robux exigem divulgação de probabilidades e são bloqueados em alguns países. Sorte é vendida como multiplicador sobre recompensas ganhas jogando.
- **Nada pago decide ranking competitivo.** Vantagem paga vale para progressão individual, nunca para placar.
- **Primeira oferta só depois do primeiro momento de diversão.** Loja visível desde o início, mas nenhum pop-up antes de o jogador completar o primeiro ciclo.
- **Compras que beneficiam o servidor inteiro** (ex.: evento global por 15 minutos) com anúncio no chat de quem comprou. Geram prova social e novas compras.
- **Preço escalado à progressão** em pacotes de moeda (ex.: "30 minutos da sua renda atual"), para o produto continuar relevante no fim do jogo.
- Toda compra passa por um único `ProcessReceipt` idempotente e é registrada na telemetria.

## Base compartilhada (`shared/src`)

Construída uma vez, antes do primeiro jogo, e reutilizada pelos três.

| Módulo | Função |
|---|---|
| `Telemetry` | Já existe. Eventos, funis e economia para o painel de analytics. |
| `PlayerData` | Carregar e salvar perfil com trava de sessão, salvamento periódico e ao sair. Chaves prefixadas por jogo e versão. |
| `Monetization` | `ProcessReceipt` único, cache de game passes, concessão idempotente, registro de receita. |
| `Net` | Criação de remotes, validação de argumentos e limite de taxa. Servidor sempre com autoridade. |
| `Flags` | Testes A/B: grupo definido por hash do `UserId`, valores por jogo em tabela de configuração. |
| `Metrics` | Agrega por dia, em DataStore, sessões, funil, compras e erros. Lido de fora pelo Open Cloud com `scripts/metrics.ps1`; é como o orquestrador enxerga os dados. |
| `DailyReward` | Sequência de dias e recompensa de retorno. |
| `Leaderboard` | Placar global sobre `OrderedDataStore` com cache. |
| `UIKit` | Botões, janelas, loja e notificações padronizados, feitos para toque. |

## Métricas e critérios de decisão

Metas iniciais, a calibrar com dados reais:

| Métrica | Mínimo para manter | Meta |
|---|---|---|
| Retenção no dia seguinte (D1) | 15% | 30% |
| Retenção em 7 dias (D7) | 3% | 8% |
| Tempo médio de sessão | 6 min | 12 min |
| Taxa de pagantes | 0,5% | 2% |
| Conclusão do primeiro ciclo (funil) | 60% | 80% |
| CCU médio (fase 2) | 100 | 500 a 1.000 |

Ciclo de evolução por jogo: ler métricas, achar o maior gargalo do funil, formular uma hipótese, implementar atrás de `Flags`, medir, manter ou reverter. Jogo que ficar abaixo do mínimo depois de três rodadas de ajuste perde o slot para um conceito novo.

Decisão por jogo, a cada leitura de dados (a plataforma aplica as mesmas regras):

| Situação | Decisão |
|---|---|
| Menos de ~200 sessões no período | **Coletar dados**: mais anúncio patrocinado ou esperar; não decidir no escuro |
| D1 e sessão acima da meta | **Escalar**: vira foco, atualização semanal, loja completa, taxa do público mais novo |
| Entre mínimo e meta | **Iterar**: atacar o maior gargalo do funil, até três rodadas |
| Abaixo do mínimo após três rodadas | **Encerrar**: status `dead`, slot recebe o próximo conceito da fila |

## Aquisição de jogadores

Sem tráfego inicial não há dado para evoluir nem receita.

- Ícone e miniaturas são o maior fator de clique. Produzir duas ou três variações por jogo e comparar.
- Título e descrição com as palavras que o público busca no gênero.
- O sistema de recomendação do Roblox favorece jogos com boa retenção e tempo de sessão; por isso essas métricas vêm antes de qualquer gasto.
- Anúncios patrocinados: verba pequena e com teto, só depois de D1 acima do mínimo. Todo gasto de Robux exige aprovação do dono do projeto.

## Portões manuais

- Trocar nome, ícone, miniaturas e descrição da experiência.
- Responder ao questionário de maturidade e tornar a experiência pública.
- Aprovar publicação ao vivo e qualquer gasto de Robux.
- Criar os game passes e produtos no Creator Hub, se a criação por API não estiver disponível; os IDs ficam em `src/shared/Config.luau` de cada jogo.

## Ordem de execução

1. **Base compartilhada**: `PlayerData`, `Monetization`, `Net`, `Flags`, `UIKit`. Feito.
2. **Daily Tower** até o marco M3. Código feito; falta teste no Studio.
3. **Star Garden** até o M1 jogável e testado, depois M2 (substituiu o Meteor Rush em 2026-11-16).
4. **Plataforma web** (`platform/PLAN.md`), marcos P1 e P2: painel do portfólio e motor de decisão com sugestão de prompts. Pedido do usuário em 2026-11-16: começa depois da parte atual do Star Garden.
5. Lançamento dos protótipos para o público 16+, com anúncio patrocinado de teto baixo, e início do ciclo de decisão (coletar, iterar, escalar, encerrar).
6. Fila de protótipos: um conceito novo a cada 2 ou 3 semanas nos slots livres ou reciclados. Rocket Yard é reavaliado com o mesmo critério (gancho, retorno, social) antes de entrar na fila.

Marcos de cada jogo: M1 ciclo principal jogável, M2 progressão e salvamento, M3 monetização e telemetria completas, M4 polimento e lançamento. Um protótipo da fase 1 pode ir ao ar no fim do M2 se o ciclo já segurar o jogador: o dado vale mais que o polimento.
