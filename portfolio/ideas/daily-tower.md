---
id: daily-tower
name: Daily Tower
status: rejected
slot: 02-daily-tower
genre: daily procedural obby
author: Claude
date: 2026-11-14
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
  icon: 1
  genre: 1
  action: 3
  emptyServer: 2
  comeBack: 2
  social: 3
  depthCost: 2
  spend: 2
  execution: 1
scoresV2:
  icon: 1
  shareable: 2
  market: 1
  firstMinutes: 2
  comeBack: 2
  friends: 2
  depth: 1
  repeatable: 2
  ceiling: 2
prediction:
  d1: 8-15%
  sessionMinutes: 5-8
  ccu14d: 5-30 com anúncio de teto baixo
---

# Daily Tower

Jogo já construído até o M3 (torre diária, corrida contra o relógio, ranking, moedas, loja, torre infinita). Plano em `games/02-daily-tower/PLAN.md`, escrito antes desta revisão.

## Gancho

Todo dia uma torre nova, igual no mundo inteiro, e o servidor inteiro sobe junto numa corrida com itens e armadilhas: você joga uma casca de banana no degrau do amigo, ele cai três andares e a torre inteira vê.

No ícone: dois personagens amarrados por uma corda, um pendurado no vazio e o outro segurando na beira da plataforma, com a torre colorida do dia ao fundo.

## Ciclo principal

1. O jogador entra e cai no saguão na base da torre do dia. Uma corrida do servidor começa a cada 4 minutos; quem chega no meio sobe livremente até a próxima largada. Dicas na tela durante a primeira subida, sem tutorial antes.
2. **Corrida do servidor:** até 12 jogadores largam juntos e sobem os mesmos 25 segmentos (saltos, plataformas móveis, peças que giram, que somem, esteiras, lasers), com checkpoint a cada 5.
3. **Itens:** caixas de item nos checkpoints dão um item sorteado, usado em quem está perto: casca de banana (escorrega), empurrão de vento, plataforma de gelo (some em 3 segundos), ímã (puxa para trás quem está na frente), escudo, mola. Cada checkpoint tem também uma **alavanca de armadilha** que quem chega primeiro pode puxar para ligar um obstáculo extra no trecho de baixo.
4. No topo, pódio com os três primeiros, o placar de derrubadas ("Ana derrubou Leo 4 vezes") e o replay da melhor derrubada da corrida. Moedas por posição e por trecho concluído.
5. Nova largada em seguida, no mesmo servidor, com as mesmas pessoas. A torre muda à meia-noite UTC.

Outros dois modos, no mesmo saguão:

- **Modo Corda:** duplas amarradas por uma corda sobem a torre do dia juntas. Se um cai, puxa o outro; se um segura na borda, salva os dois.
- **Contra o relógio:** subida sozinho, sem itens, que vale para o ranking mundial do dia. É o único modo com ranking, para o placar ser justo.

## Motivo para voltar

Torre nova todo dia, com tema visual próprio (cores, material, céu) e ranking que zera; sequência de dias com bônus crescente; a **Coroa do Dia** (ver "Monetização e exibição") disputada de novo a cada 24 horas; torre infinita para quem quer mais no mesmo dia.

## Jogar com amigos

O Modo Corda só existe em dupla: precisa de outra pessoa, e um botão no saguão convida um amigo para ser o par. Na corrida do servidor, os itens e as alavancas fazem os jogadores mexerem uns com os outros o tempo todo, e o placar de derrubadas mostra quem derrubou quem. Quem entra pelo perfil de um amigo cai na torre dele.

## Momentos compartilháveis

A queda provocada por outra pessoa: a banana no último degrau, o ímã que puxa o líder de volta, a dupla da corda em que um arrasta o outro para o vazio ou salva os dois pendurado na borda. Acontece várias vezes por corrida, sempre com gente olhando, e o replay da melhor derrubada passa no pódio para o servidor inteiro. Como a torre é a mesma no mundo todo naquele dia, os clipes de um dia mostram todos o mesmo cenário.

## Monetização e exibição

Compras repetíveis: pular um trecho (25 Robux; a corrida deixa de valer para o ranking), salvar a sequência de dias (49), pacotes de moedas (49, 149, 399), checkpoints em todos os andares por um dia (39), escolher o item da próxima caixa (15; os itens não vencem a corrida sozinhos e não valem no modo com ranking). Passes: VIP (249), Loja Completa (149), Kit da Torre Infinita (199). Nada aleatório é vendido.

Para exibir: 16 cosméticos (rastros, efeitos de pulo, cordas coloridas para o Modo Corda) comprados com moedas ou Robux. A **Coroa do Dia** não se compra: os 10 melhores tempos do mundo no Contra o relógio usam uma coroa dourada durante todo o dia seguinte, em qualquer servidor, e o vencedor de cada corrida do servidor usa uma coroa prateada até a próxima largada.

## Mercado

Obby de torre é um dos gêneros mais antigos e cheios do Roblox (Tower of Hell e muitos parecidos): subir sozinho contra o relógio numa torre aleatória. Obbies para duas pessoas presas por uma corda ou corrente tiveram grande público recente na plataforma. O espaço aqui: a torre como corrida de festa, com itens e armadilhas entre os jogadores, mais o Modo Corda, numa torre que é a mesma no mundo inteiro e muda todo dia.

## Arte e custo

A torre é gerada por código a partir de 30 tipos de segmento já construídos e testados; o tema do dia sai da mesma semente. Itens, armadilhas e corda são peças simples, partículas e uma restrição de corda do motor de física. Já existe: torre diária, checkpoints, cronômetro e ranking, moedas, sequência, loja, produtos, torre infinita. Falta construir: largada conjunta a cada 4 minutos, os 6 itens e as alavancas, o Modo Corda, o pódio com placar de derrubadas e replay, e as coroas.

## Notas

### Critérios v3 (2026-11-19)

Nota 48,8 na régua v3 (era 56,7 na v2, que saiu de uso). Portões passam. Faixa: revisar. 3 avaliadores às cegas, mediana por critério. Justificativas, as duas frases obrigatórias e as suposições de cada avaliador: `portfolio/scores/2026-11-19/` (`daily-tower.1.md`, `daily-tower.2.md`, `daily-tower.3.md`).

| Critério | Nota | Notas dos avaliadores |
|---|---|---|
| Ícone e título | 1 | 1 / 1 / 1 |
| Gênero e momento (portão ≥ 1) | 1 | 1 / 1 / 1 |
| Ação central (portão ≥ 2) | 3 | 3 / 3 / 3 |
| Servidor vazio (portão ≥ 2) | 2 | 2 / 2 / 2 |
| Motivo para voltar | 2 | 2 / 1 / 2 |
| Social | 3 | 3 / 3 / 3 |
| Profundidade por custo | 2 | 2 / 2 / 2 |
| Desejo de gasto | 2 | 2 / 2 / 2 |
| Risco de execução (portão ≥ 1) | 1 | 1 / 1 / 1 |

As notas da régua v2 seguem abaixo como histórico; não valem mais para decidir.

Critérios v2, primeira nota às cegas, de 2026-11-17, depois da revisão (agente novo, só com o conceito e as âncoras). Nota 56,7: aquisição 13,3 de 30 (passa o portão de 12 por pouco), retenção 26,7 de 45, receita 16,7 de 25. Faixa de revisar.

A coluna "Proponente" é a nota que o Claude deu ao conceito antigo (torre diária contra o relógio), sem avaliação às cegas; não é uma comparação limpa, porque mudaram o conceito e o avaliador ao mesmo tempo.

| Critério | Proponente (conceito antigo) | Às cegas (conceito novo) | Justificativa do avaliador |
|---|---|---|---|
| Promessa no ícone | 2 | 1 | Dupla amarrada sobre o vazio já é a imagem padrão dos obbies de corda, e o ícone promete o modo secundário, não a corrida com itens |
| Momentos compartilháveis | 1 | 2 | Quedas provocadas por banana, ímã e corda rendem clipe, mas queda em obby é clipe comum; sem jogo que prove o nível 3 |
| Momento do mercado | 1 | 1 | Obby de torre saturado e obby de corda com muitos clones; itens entre jogadores são diferencial real, mas incremental. Avaliação de memória |
| Primeiros 3 minutos | 3 | 2 | Sobe na hora, mas a parte em grupo depende da próxima largada (até 4 min) e de 4 ou mais pessoas no servidor |
| Motivo para voltar | 2 | 2 | Torre, ranking, sequência e coroa giram no mesmo relógio de meia-noite: um gancho diário reforçado |
| Jogar com amigos | 1 | 2 | O Modo Corda exige dupla, mas é modo lateral; no ciclo principal a interação é com estranhos |
| Profundidade | 1 | 1 | 30 segmentos recombinados e 16 cosméticos: sem progressão de semanas |
| Compras repetíveis | 2 | 2 | Consumíveis ligados ao ciclo; pular trecho numa corrida de festa tira o sentido da corrida |
| Teto de gasto | 1 | 2 | Cosméticos visíveis, mas só 16 e sem raridade; as coroas não se compram |

Nenhum critério difere em 2 pontos ou mais.

Erro meu nesta revisão, apontado pelo avaliador: o ícone mostra o Modo Corda, que é o modo secundário e uma imagem já batida, em vez da corrida com itens, que é o diferencial. E os focos pedidos renderam pouco: momentos compartilháveis subiu de 1 para 2, momento do mercado ficou em 1.

Ressalva do avaliador: tudo o que diferencia o conceito (largada conjunta, itens, alavancas, corda, replay, coroas) ainda não existe e depende de servidores com 4 ou mais pessoas, o que um jogo novo com pouco público não garante.

## Riscos

- Itens e armadilhas podem frustrar quem só quer subir; por isso o Contra o relógio fica sem eles.
- A corda com plataformas móveis e peças que giram pode gerar física estranha; precisa de teste no Roblox.
- Com menos de 4 pessoas no servidor a corrida perde a graça.
- A largada conjunta, os itens, a corda, o replay e as coroas ainda não existem no código.

## Resultado

## Decisão

2026-11-14: escolhida pelo usuário entre as três primeiras propostas.

2026-11-17: pelos critérios v2, nota 54,0 dada pelo proponente (sem avaliação às cegas), um ponto abaixo da faixa de revisar. Decisão do usuário na época: lançar como está, como teste barato, sem investir no M4.

2026-11-17, primeira revisão (`/idea-review`, foco em momentos compartilháveis e momento do mercado): a torre vira corrida do servidor com largada a cada 4 minutos, 6 itens e alavancas de armadilha, Modo Corda em dupla, pódio com placar de derrubadas e replay, Coroa do Dia; o Contra o relógio fica como único modo com ranking. Viabilidade de A para B. Primeira nota às cegas: 56,7, faixa de revisar (o proponente tinha dado 54,0 ao conceito antigo).

Próximo passo: faltam 13,3 pontos para 70, e os pontos fracos são estruturais do gênero (mercado 1, profundidade 1, ícone 1). Recomendação do Claude: não investir em mais revisões nem em construir estes sistemas agora. Manter a decisão anterior, de lançar o jogo como já está construído para colher dados baratos, e gastar o esforço de conceito em ideias novas (`/idea-new`). A revisão fica registrada caso os dados do lançamento mostrem que vale insistir. Descartar ou seguir é decisão do usuário.

2026-11-17: descartada pelo usuário na plataforma. Motivo: há ideias melhores p continuar

2026-11-19: critérios v3 (auditoria da v2 em `portfolio/audits/2026-11-19-scoring-audit.md`). Nova nota às cegas: 48,8, faixa: revisar. A nota agora escolhe quem ganha teste de brinquedo, não protótipo.
