---
id: hortigang
name: HortiGang
status: prototype
slot: 05-hortigang
genre: 3v3 arena brawler
author: usuário (port do jogo próprio de web e Android, trazido em 2026-11-17)
date: 2026-11-17
viability: B
requirements:
  original: yes
  allAges: yes
  audience16: yes
  noFreeChat: yes
  languages: yes
  mobileFirst: yes
  noPaidRandom: yes
  serverAuthority: yes
  artFeasible: yes
scores:
  icon: 2
  genre: 2
  action: 3
  emptyServer: 2
  comeBack: 2
  social: 3
  depthCost: 2
  spend: 2
  execution: 1
scoresV2:
  icon: 2
  shareable: 2
  market: 1
  firstMinutes: 3
  comeBack: 3
  friends: 2
  depth: 2
  repeatable: 2
  ceiling: 2
prediction:
  d1: sem previsão
  sessionMinutes: sem previsão
  ccu14d: sem previsão
---

# HortiGang

Jogo já construído, port para o Roblox de um brawler próprio de web e Android. Plano em `games/05-hortigang/docs/PLANO.md`.

## Gancho

Uma batata-bomba com o pavio aceso passa de jogador em jogador numa arena: acerte alguém para passar a batata, porque quem estiver com ela quando o pavio acabar explode. No ícone: um vegetal de olhos arregalados segurando a batata acesa, com os outros fugindo.

Nome de loja em inglês: "Hot Potato Brawl" (HortiGang continua como nome do universo e da turma de personagens).

## Ciclo principal

A porta de entrada do jogo é a **Batata Quente**, todos contra todos com 8 jogadores, em rodadas de 90 segundos:

1. Ao entrar, o jogador cai direto numa arena com os outros jogadores do servidor, já com um personagem inicial. Não há menu nem tutorial antes: três dicas aparecem na tela durante a primeira rodada (mover, atirar, "acerte alguém para passar a batata"). Quem chega no meio de uma rodada assiste por no máximo 20 segundos e entra na seguinte.
2. Uma batata-bomba aparece com um jogador sorteado, com o pavio visível para todos. Quem está com a batata fica mais rápido e precisa acertar um tiro em alguém para passá-la.
3. Quando o pavio acaba, a batata explode: quem estava com ela vira purê e sai da rodada. Outra batata aparece, com pavio mais curto. O último de pé vence.
4. No fim da rodada, todos veem o **replay em câmera lenta** da última explosão, o destaque da rodada e a recompensa: tokens do personagem, Sementes Mágicas e pontos do Passe da Horta, com a oferta de dobrar.
5. A rodada seguinte começa em 15 segundos, no mesmo servidor, com as mesmas pessoas.

O herói usa a **cabeça e os acessórios do avatar do Roblox** do jogador em cima do corpo do personagem (a cabeça do avatar num corpo de brócolis), então cada um se reconhece e reconhece os amigos na arena.

O resto do jogo fica a um botão de distância e abre depois da terceira rodada: 13 personagens (cenoura atiradora, brócolis tanque, alho curandeiro, cebola ninja, ETs, robôs), cada um com um ataque e um super; mais 6 modos em 3 contra 3 com mapa próprio (entre eles Colheita, um MOBA curto de 5 minutos); ranqueada; treino contra bots. Câmera de cima, inclinada; dois botões (ataque e super); no celular, joystick e mira automática. Bots só completam a arena quando há menos de 4 pessoas no servidor.

## Motivo para voltar

- **Passe da Horta:** temporada de 4 semanas com 40 níveis. Cada nível dá um prêmio fixo e visível (Sementes, emotes, rastros, efeitos de nocaute, skins da temporada). Trilha grátis e trilha premium.
- **Missões do passe:** 3 missões diárias e 3 semanais ("vença 2 partidas de Batata Quente", "cure 5.000 de vida") que dão pontos de passe.
- **Loja diária:** a skin do dia com desconto e uma vitrine de 4 itens que muda toda meia-noite.
- **Ranqueada com temporadas** e ranking geral; no fim da temporada, cada faixa de rank ganha uma skin que só existe ali.
- Progressão por personagem (13 personagens, níveis 1 a 30, só jogando).

## Jogar com amigos

A Batata Quente junta até 8 pessoas do mesmo servidor, rodada após rodada, e quem entra pelo perfil de um amigo cai na arena dele. Os outros modos são em time, 3 contra 3, com salas privadas por código e convite de amigos do Roblox; emotes na partida.

Jogar em grupo com um amigo dá +25% de pontos de passe para os dois, e +50% com o grupo de três completo. O botão de convidar fica na tela de fim de partida, ao lado de "jogar de novo". Dá para presentear um amigo com uma skin ou com o passe premium.

## Momentos compartilháveis

A explosão da batata acontece várias vezes por rodada, sempre com todos olhando: a fuga desesperada nos últimos segundos do pavio, o passe no último instante e o amigo virando purê. O replay em câmera lenta no fim de cada rodada entrega o clipe pronto, com o nome e a cabeça do avatar de quem explodiu. Supers exagerados, eventos de caos e o visual "meio quebrado de propósito" (personagens tortos, física mole) completam.

## Monetização

Regra fixa: nada comprado dá poder em combate. Nível, vida e dano só vêm de jogar; tokens de nível nunca são vendidos nem acelerados por compra. Nada aleatório é vendido: toda compra mostra antes o que entrega.

Compras repetíveis, ligadas ao ciclo da partida:

| Produto | Tipo | Preço (Robux) | Quando aparece |
|---|---|---|---|
| Dobrar a recompensa da partida | Produto | 15 | No fim de cada partida: dobra as Sementes e os pontos de passe daquela partida, com os valores na tela |
| Adubo de Recompensa (30 min) | Produto | 49 | Dobra Sementes e pontos de passe de todas as partidas por 30 minutos |
| Festa da Colheita | Produto | 99 | Pontos de passe em dobro para o servidor inteiro por 15 minutos, com anúncio de quem comprou |
| Nível do passe | Produto | 25 por nível | Pula um nível do passe; o prêmio do nível está visível |
| Pacotes de Sementes Mágicas | Produto | 80 / 400 / 800 / 1600 | Loja; as Sementes compram skins, emotes, rastros e efeitos específicos |
| Presentear skin ou passe | Produto | preço do item | Na loja e no perfil do amigo |

Compras de temporada e assinatura:

| Produto | Tipo | Preço | O que dá |
|---|---|---|---|
| Passe da Horta premium | Produto, a cada temporada de 4 semanas | 399 Robux | Trilha premium de 40 níveis: 6 skins da temporada, emotes, rastros, efeitos de nocaute e 300 Sementes de volta |
| Clube da Horta | Assinatura mensal do Roblox | equivalente a 499 Robux por mês | Passe premium de toda temporada, 20 Sementes por dia de login, uma skin exclusiva por mês e etiqueta no nome |

Catálogo de cosméticos: 39 skins (3 por personagem, em três raridades, por 100, 150 e 200 Sementes), mais emotes animados, rastros, efeitos de nocaute e poses de vitória.

O que há para exibir e disputar:

- **Skins de temporada** saem da loja quando a temporada acaba e não voltam.
- **Edições numeradas:** a cada temporada, uma skin lendária com estoque limitado (5.000 unidades no jogo inteiro), com o número da cópia ("#0412 de 5.000") mostrado na partida e no perfil. Quando acaba, acabou.
- **Skins de rank:** só para quem terminou a temporada naquela faixa da ranqueada.
- Tudo aparece para os outros na partida, no destaque do fim e no perfil.

## Mercado

Jogos de rodada curta em que um objeto mortal passa entre os jogadores já tiveram público enorme no Roblox: o Blade Ball, em que uma bola persegue os jogadores e precisa ser rebatida, foi um dos maiores sucessos da plataforma. Jogos de "batata quente" pura existem, mas são simples (passar encostando), sem personagens com habilidades nem progressão. O espaço: batata quente com tiro, supers e personagens, num servidor de 8 pessoas.

Os outros modos (brawler 3 contra 3 de câmera de cima) seguem o molde de brawlers de celular conhecidos, formato que não tem público grande demonstrado no Roblox; por isso deixaram de ser a porta de entrada.

## Arte e custo

13 personagens, unidades, criaturas, 39 skins e os 7 cenários montados em código a partir de formas simples. Sons renderizados do jogo original, ainda não enviados. Jogo construído e testado fora do Roblox (271 testes da simulação, servidor e cliente headless); nunca foi visto rodando no Roblox. Falta: sons, produtos, ícone, conferir visual e desempenho.

## Notas

### Critérios v3 (2026-11-19)

Nota 53,8 na régua v3 (era 71,7 na v2, que saiu de uso). Portões passam. Faixa: teste de brinquedo. 3 avaliadores às cegas, mediana por critério. Justificativas, as duas frases obrigatórias e as suposições de cada avaliador: `portfolio/scores/2026-11-19/` (`hortigang.1.md`, `hortigang.2.md`, `hortigang.3.md`).

| Critério | Nota | Notas dos avaliadores |
|---|---|---|
| Ícone e título | 2 | 2 / 2 / 2 |
| Gênero e momento (portão ≥ 1) | 2 | 2 / 2 / 2 |
| Ação central (portão ≥ 2) | 3 | 3 / 3 / 3 |
| Servidor vazio (portão ≥ 2) | 2 | 2 / 2 / 2 |
| Motivo para voltar | 2 | 2 / 2 / 2 |
| Social | 3 | 3 / 3 / 3 |
| Profundidade por custo | 2 | 2 / 2 / 3 |
| Desejo de gasto | 2 | 2 / 2 / 2 |
| Risco de execução (portão ≥ 1) | 1 | 1 / 2 / 1 |

As notas da régua v2 seguem abaixo como histórico; não valem mais para decidir.

Critérios v2, terceira nota às cegas, de 2026-11-17, depois da revisão de aquisição (agente novo, só com o conceito e as âncoras). Nota 71,7: aquisição 16,7 de 30, retenção 38,3 de 45, receita 16,7 de 25. Os três portões passam. Faixa de protótipo, 1,7 acima do corte.

| Critério | 1ª nota | 2ª nota | Agora | Justificativa do avaliador |
|---|---|---|---|---|
| Promessa no ícone | 1 | 1 | 2 | Vegetal com a batata-bomba acesa e os outros fugindo: promessa clara e um pouco diferente; "batata quente" é ideia conhecida, não chega a 3 |
| Momentos compartilháveis | 2 | 2 | 2 | A explosão se repete e o replay ajuda, mas é sempre o mesmo momento, de cima e com arte simples; sem prova de que vira clipe |
| Momento do mercado | 1 | 1 | 1 | A onda do Blade Ball é de 2023 e deixou clones; o diferencial (tiro, supers, personagens de câmera de cima) não tem público demonstrado. Julgamento de memória |
| Primeiros 3 minutos | 2 | 2 | 3 | Cai direto na arena com até 8 pessoas, sem menu nem tutorial. Prova citada: Blade Ball e RIVALS. Ressalva: quem explode cedo fica assistindo |
| Motivo para voltar | 2 | 3 | 3 | Missões, loja diária, passe de 4 semanas e temporadas. Prova citada: RIVALS e Blade Ball |
| Jogar com amigos | 2 | 3 | 2 | O modo de entrada é todos contra todos e funciona igual com estranhos; o convite é incentivo, não parte do ciclo |
| Profundidade | 2 | 2 | 2 | Semanas; sem troca |
| Compras repetíveis | 0 | 2 | 2 | Consumíveis ligados ao ciclo, mas só dobram moeda cosmética e passe |
| Teto de gasto | 2 | 2 | 2 | Status visível; sem troca não há disputa, e skins de formas simples vistas de cima não têm desejo comprovado |

Ressalvas do avaliador:

- Quase tudo o que sustenta as notas altas ainda não existe: Batata Quente de 8 jogadores, entrada direta, cabeça do avatar, replay, passe, missões, loja diária e edições numeradas. O jogo nunca rodou no Roblox.
- A receita depende de cosméticos feitos sem artista e de dobrar uma moeda que só compra esses cosméticos; se as skins não forem desejadas, compras repetíveis e teto de gasto caem juntos.
- Aquisição continua o pilar mais fraco: o conceito chega anos depois da onda do Blade Ball.

As provas citadas (Blade Ball e RIVALS com entrada direta, passe, tarefas diárias e loja rotativa) não foram confirmadas em fonte por nós. A margem acima do corte (1,7) é menor que um ponto de julgamento num critério; "momento do mercado" precisa ser refeito perto do lançamento.

## Riscos

- Precisa de gente online para a partida ser boa; com pouco público, o jogador joga contra bots.
- Passe, missões, loja diária e edições numeradas são sistemas novos a construir (o jogo original só vendia skins).
- A Batata Quente com 8 jogadores em todos contra todos, a entrada direta na arena, a cabeça do avatar no herói e o replay da explosão ainda precisam ser construídos (hoje a Batata Quente é 3 contra 3 e o jogo abre num menu).
- Nunca rodou no Roblox: desempenho no celular é desconhecido.

## Resultado

## Decisão

2026-11-17: trazido para o portfólio como jogo já construído. Primeira nota às cegas: 50,0, faixa de descartar, com o pilar de receita abaixo do portão (só skins de compra única).

2026-11-17, primeira revisão (pedido do usuário, foco em receita): Passe da Horta com missões, assinatura Clube da Horta, compras a cada partida (dobrar recompensa, adubo, festa do servidor, nível do passe), mais tipos de cosmético, skins de temporada, numeradas e de rank, bônus de passe em grupo e presentes. Nada comprado dá poder em combate: buff pago só acelera Sementes e passe, nunca tokens de nível. Nota de 50,0 para 67,7; receita de 6,7 para 16,7 e os três portões passam. Faixa de revisar, a 2,3 do corte.

2026-11-17, segunda revisão (pedido do usuário, foco em aquisição): a Batata Quente vira a porta de entrada, com 8 jogadores em todos contra todos e rodadas de 90 segundos; entrada direta na arena, sem menu nem tutorial antes; cabeça do avatar do Roblox no herói; replay em câmera lenta da última explosão; nome de loja "Hot Potato Brawl". Os modos 3 contra 3 abrem depois da terceira rodada. Viabilidade de A para B. Nota de 67,7 para 71,7: ícone de 1 para 2 e primeiros 3 minutos de 2 para 3; jogar com amigos caiu de 3 para 2, porque a entrada em todos contra todos funciona igual com estranhos. Faixa de protótipo, por 1,7.

Próximo passo: a ideia está pronta para o usuário decidir. O risco maior não está no conceito: o jogo nunca rodou no Roblox e os sistemas das duas revisões não existem no código. Ordem sugerida, se o usuário seguir: (1) rodar o jogo atual no Studio e no celular; (2) construir a Batata Quente de 8 jogadores com entrada direta, a cabeça do avatar e o replay; (3) lançar para o público 16+ e medir; (4) só então o passe e as compras.

2026-11-19: critérios v3 (auditoria da v2 em `portfolio/audits/2026-11-19-scoring-audit.md`). Nova nota às cegas: 53,8, faixa: teste de brinquedo. A nota agora escolhe quem ganha teste de brinquedo, não protótipo.
