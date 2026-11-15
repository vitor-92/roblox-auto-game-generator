# Meteor Rush

Simulator de coleta em mapa compartilhado: meteoros caem, jogadores correm para minerá-los, vendem o minério, melhoram o equipamento e completam uma coleção de relíquias. Regras comuns de monetização, métricas e base de código estão em `portfolio/PLAN.md`.

## Conceito

A diferença para outros simulators está no recurso que cai do céu em lugar imprevisível e é disputado ou dividido com o servidor inteiro. Isso gera movimento constante pelo mapa e eventos coletivos, em vez de cada jogador clicar sozinho no seu canto.

Sessão-alvo: 15 a 25 minutos. É o jogo do portfólio com maior potencial de receita, por ter progressão longa e muitos pontos naturais de compra.

## Ciclo principal

1. Um meteoro cai (rastro no céu, marcador na tela, impacto visível).
2. Correr até ele e minerar; segurar o toque repete o golpe.
3. Ao quebrar, todos os que contribuíram recebem minério e chance de relíquia.
4. Mochila cheia: voltar à base e vender.
5. Comprar picareta, mochila e botas melhores; liberar a próxima zona.
6. Ao atingir o teto, renascer com multiplicador permanente.

O primeiro meteoro quebrado e a primeira melhoria devem acontecer em menos de 60 segundos de jogo.

## Sistemas

### Meteoros

- Ritmo de queda proporcional ao número de jogadores, para nunca faltar nem sobrar.
- Tipos por zona: rocha, ferro, cristal, ouro, vazio. Cada um com vida, valor e tabela de relíquias próprios.
- Recompensa cooperativa: quem causou uma parcela mínima do dano recebe a recompensa inteira. Ninguém perde por chegar junto com outro jogador, o que evita frustração e incentiva andar em grupo.
- Meteoro some depois de um tempo se ninguém minerar.

### Zonas

Cinco zonas em anel a partir da base, cada uma exigindo um poder mínimo de picareta. Zonas mais distantes têm meteoros mais valiosos e mais resistentes. Terreno feito de peças e cores simples; a identidade visual vem dos meteoros, dos rastros e das crateras.

### Equipamento

| Item | Níveis | Efeito |
|---|---|---|
| Picareta | 15 | Dano por golpe |
| Mochila | 12 | Capacidade de minério |
| Botas | 8 | Velocidade de corrida |
| Radar | 5 | Avisa mais cedo onde o meteoro vai cair |

Custo de cada nível cresce cerca de 35% sobre o anterior. A curva será simulada em script antes da implementação, com meta de 45 a 60 minutos até o primeiro renascimento.

### Relíquias (coleção)

- 60 relíquias no lançamento, em cinco raridades, distribuídas pelas zonas.
- Não são vendidas: ficam no álbum. Cada relíquia nova dá um bônus permanente pequeno; completar um conjunto dá um bônus maior e um cosmético.
- Probabilidades visíveis no álbum.
- É o motor de retenção de longo prazo: sempre falta alguma.

### Eventos de servidor

- **Chuva de meteoros**: a cada 10 minutos, dois minutos com queda cinco vezes mais rápida.
- **Titã**: a cada 30 minutos, um meteoro gigante com barra de vida do servidor. Recompensa por contribuição e chance elevada de relíquia rara.
- Contagem regressiva sempre visível, para dar motivo de ficar mais alguns minutos.

### Renascimento

Zera moedas e equipamento em troca de Poeira Estelar, que multiplica todo o ganho de forma permanente e libera melhorias exclusivas (por exemplo, minerar dois meteoros ao mesmo tempo).

### Drone

Minera sozinho enquanto o jogador está fora, até oito horas, com rendimento proporcional ao equipamento. Coleta ao voltar. É o motivo para abrir o jogo no dia seguinte, somado à recompensa diária.

### Trocas

Fora do lançamento. Entram depois, se as métricas justificarem, com proteção contra golpes.

## Monetização

| Produto | Tipo | Preço (Robux) | Observação |
|---|---|---|---|
| Minério em dobro | Game pass | 299 | Maior conversão esperada |
| Sorte de relíquia | Game pass | 399 | Dobra a chance de relíquias raras |
| Mineração automática | Game pass | 199 | Vai sozinho ao meteoro mais próximo |
| Mochila dupla | Game pass | 199 | |
| Drone turbo | Game pass | 249 | Tempo fora de 8 para 24 horas, rendimento em dobro |
| VIP | Game pass | 349 | Venda a distância, etiqueta, picareta exclusiva |
| Poção de sorte (15 min) | Produto | 49 | |
| Poção de minério 2x (15 min) | Produto | 39 | |
| Chamar chuva de meteoros | Produto | 99 | Vale para o servidor inteiro, com anúncio do comprador |
| Coletar drone agora | Produto | 29 | |
| Pacote de moedas | Produto | 49 / 149 / 399 | Valor escalado à renda atual do jogador |
| Servidor privado | Assinatura | 100 por mês | |

Momentos de oferta: mochila cheia longe da base (mochila dupla, venda a distância); fim da chuva de meteoros (chamar outra); relíquia rara obtida por outro jogador anunciada no chat (sorte); retorno ao jogo com drone cheio (drone turbo).

Nenhuma relíquia é vendida diretamente nem em caixa aleatória. A sorte paga só multiplica o que o jogador ganha minerando.

## Telemetria

- **Funil**: entrou, primeiro golpe, primeiro meteoro quebrado, primeira venda, primeira melhoria, zona 2, primeiro renascimento.
- **Ritmo**: tempo até cada nível de equipamento e até cada zona. Mostra onde a curva trava.
- **Eventos**: participação na chuva e no Titã, e quantos saem logo depois de um evento.
- **Economia**: moedas ganhas e gastas por fonte, ofertas exibidas e compras, por momento de oferta.
- **Coleção**: relíquias por jogador ao longo do tempo.

## Dados salvos

Perfil: moedas, Poeira Estelar, níveis de equipamento, zonas liberadas, relíquias, número de renascimentos, estado do drone e hora da última saída, sequência diária, compras registradas. DataStore prefixado `meteorrush_v1`.

## Estrutura de código

- `src/shared/Config/`: tabelas de meteoros, equipamento, relíquias e zonas. Todo o balanceamento fica em dados, para ajustar sem mexer em lógica.
- `src/server/MeteorService`: queda, vida, dano, recompensa.
- `src/server/EventService`: chuva e Titã.
- `src/server/EconomyService`, `RelicService`, `RebirthService`, `DroneService`, `ShopService`.
- `src/client/`: HUD, marcadores de meteoro, álbum, loja, efeitos de impacto.
- `tools/economy-sim`: simulação da curva de progressão fora do Roblox.

## Marcos

- **M1**: uma zona, meteoros caindo, minerar, mochila, vender, três níveis de picareta. Critério: o ciclo se repete com diversão por 10 minutos.
- **M2**: cinco zonas, todo o equipamento, salvamento, relíquias e álbum, renascimento, simulação de economia validada.
- **M3**: eventos de servidor, drone, recompensa diária, todos os produtos e passes, telemetria completa.
- **M4**: interface para celular, efeitos e sons, tutorial guiado até a primeira melhoria, ícone e miniaturas. Lançamento.
- **Depois**: zonas novas a cada duas semanas, relíquias de temporada, trocas, placar de coleção.

## Riscos

- **Gênero saturado.** Mitigação: queda de meteoros e eventos coletivos como diferencial visível já no ícone e nos primeiros segundos.
- **Economia desbalanceada** (rápida demais ou parada). Mitigação: simulação antes de implementar e ajuste por telemetria de ritmo.
- **Servidor vazio deixa o jogo sem graça.** Mitigação: ritmo de queda ajustado ao número de jogadores e Titã com vida proporcional.
- **Conteúdo se esgota.** Mitigação: zonas e relíquias são tabelas de dados, baratas de ampliar.
