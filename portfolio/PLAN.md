# Plano do portfólio

Três jogos originais, um por slot. Este arquivo cobre o que é comum aos três: como geram renda, a base de código compartilhada, as métricas e a ordem de execução. O plano de cada jogo está em `games/<slot>/PLAN.md`.

| Slot | Jogo | Gênero | Papel no portfólio |
|---|---|---|---|
| slot-01 | Star Garden | Horta, construção e coleção | Maior potencial de receita e retorno diário |
| slot-02 | Daily Tower | Obby procedural diário | Menor escopo; prova o ciclo completo |
| slot-03 | Rocket Yard | Tycoon com lançamentos | Maior profundidade de progressão |

## Como os jogos geram renda

Renda = jogadores ativos × taxa de pagantes × gasto médio. Os três fatores são tratados no plano; nenhum jogo ganha dinheiro só por ter loja.

Fontes de receita, em ordem de importância:

1. **Produtos de desenvolvedor** (compra repetível): aceleradores temporários, pacotes de moeda, conveniências. É onde está a maior parte da receita de jogos de progressão, porque o mesmo jogador compra várias vezes.
2. **Game passes** (compra única): multiplicadores permanentes e automação. Convertem bem no início da vida do jogador.
3. **Pagamentos por engajamento Premium**: o Roblox paga pelo tempo que assinantes Premium passam no jogo. Não exige loja; cresce com tempo de sessão.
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

Ciclo de evolução por jogo: ler métricas, achar o maior gargalo do funil, formular uma hipótese, implementar atrás de `Flags`, medir, manter ou reverter. Jogo que ficar abaixo do mínimo depois de três rodadas de ajuste perde o slot para um conceito novo.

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

1. **Base compartilhada**: `PlayerData`, `Monetization`, `Net`, `Flags`, `UIKit`.
2. **Daily Tower** até o marco M3 (jogável, salvando, com loja), publicado em teste privado.
3. **Star Garden** até M3 (substituiu o Meteor Rush em 2026-11-16).
4. **Rocket Yard** até M3.
5. Lançamento público um por vez, começando pelo que estiver mais sólido, e início do ciclo de evolução.

Cada jogo segue os mesmos marcos: M1 ciclo principal jogável, M2 progressão e salvamento, M3 monetização e telemetria completas, M4 polimento e lançamento.
