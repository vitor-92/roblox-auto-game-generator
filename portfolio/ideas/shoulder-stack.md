---
id: shoulder-stack
name: Shoulder Stack
status: candidate
genre: co-op physics, players stand on each other's shoulders to reach things
author: Claude
date: 2026-11-18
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
  genre: 1
  action: 2
  emptyServer: 2
  comeBack: 2
  social: 3
  depthCost: 2
  spend: 2
  execution: 0
scoresV2:
  icon: 2
  shareable: 2
  market: 2
  firstMinutes: 2
  comeBack: 2
  friends: 3
  depth: 1
  repeatable: 3
  ceiling: 2
prediction:
  d1: 15-24%
  sessionMinutes: 12-20
  ccu14d: 15-120 com anúncio de teto baixo
---

# Shoulder Stack

Os jogadores sobem nos ombros uns dos outros e formam uma torre humana que anda, balança e desaba. Quanto mais gente na torre, mais alto ela alcança, e tudo o que vale a pena no mapa está alto demais para um jogador só.

## Gancho

Oito avatares do Roblox empilhados nos ombros uns dos outros, a torre toda inclinada para um lado, o de cima esticando a mão para uma estrela dourada em cima de um prédio, e o de baixo com as pernas tremendo. A promessa: quantos amigos você empilha antes de cair?

## Ciclo principal

Uma tentativa dura de 30 s a 3 minutos:

1. Encostar em outro jogador e tocar em "subir" coloca o avatar nos ombros dele. Qualquer um pode subir em qualquer torre; torres de até 10.
2. **Papéis:** o de baixo anda (devagar, mais devagar quanto maior a torre). Os do meio equilibram: cada um tem dois botões, inclinar para a esquerda ou para a direita, para manter a torre reta. O de cima agarra.
3. A torre tem física de verdade: balança com o passo, com o vento, com escadas e rampas. Se inclina demais, desaba, e todos caem em boneco de pano.
4. O mapa (uma cidade pequena) está cheio de **estrelas** e objetos em alturas marcadas: fruta na árvore (2 pessoas), placa da loja (3), varal entre prédios (5), relógio da torre (8), dirigível que passa (10). Pegar uma estrela dá moedas a todos na torre, mais quanto mais alta.
5. **Empilháveis:** com moedas, o jogador contrata bonecos ajudantes (o padeiro, o robô, a girafa de pelúcia) que sobem na torre dele quando falta gente. Cada um tem altura e equilíbrio próprios. Eles valem menos que um jogador de verdade: não se equilibram sozinhos.

Sozinho, o jogador começa com um ajudante e pega as estrelas de 2. Há mais de 40 ajudantes e 6 bairros com alturas crescentes; cada bairro abre com um número de estrelas.

Primeiro minuto: o jogador nasce ao lado de uma torre de 3 que está passando, com o botão "subir" piscando, ou com o ajudante inicial embaixo de uma macieira.

## Motivo para voltar

- **Estrela do dia:** uma estrela gigante por dia num lugar novo, que pede torre de 6 ou mais; ranking das torres que a pegaram mais rápido.
- **Dirigível da hora:** de hora em hora passa um dirigível baixo por 5 minutos, com estrelas que só torres de 10 alcançam.
- Estrelas de cada bairro renascem a cada 30 minutos em posições diferentes.
- Álbum de ajudantes e de bairros, e recorde pessoal de altura.
- Sem cronômetro offline.

## Jogar com amigos

- O ciclo inteiro é o convite: cada amigo que entra é um andar a mais na torre, e os andares de cima são os que pagam.
- Em chamada, equilibrar vira gritaria de "esquerda! não, a minha esquerda!".
- Torre só de amigos ganha um multiplicador por pessoa e entra no ranking de torres do dia com o nome do grupo.
- O botão "chamar amigo" aparece toda vez que a torre fica um andar abaixo do que a estrela pede: "falta 1 pessoa para o relógio".

## Momentos compartilháveis

- A torre de dez desabando em câmera lenta sobre a praça.
- O de cima agarrando a estrela no instante em que a torre cai.
- Duas torres se cruzando numa rua estreita e uma derrubando a outra.
- Uma torre de dez estranhos que deu certo.

## Monetização

Nada aleatório é vendido: ajudantes são comprados diretamente, com altura e equilíbrio à vista.

| Produto | Tipo | Preço (Robux) | Quando aparece |
|---|---|---|---|
| Levantar a torre | Produto | 15, depois 30 e 60 | Quando a torre desaba: ela se remonta no mesmo lugar, para todos |
| Dobrar as moedas da estrela | Produto | 15 | Ao pegar uma estrela, para a torre inteira |
| Ajudante específico | Produto | 49 a 249 | Na loja, ajudantes cosméticos de temporada (não mais altos que os de moedas) |
| Chamar o dirigível | Produto | 149 | Traz o dirigível para o servidor por 5 min, com anúncio de quem comprou |
| Passe de temporada premium | Produto, a cada 4 semanas | 349 | Ajudantes, poses de equilíbrio e efeitos de queda da temporada |

Para exibir: ajudantes raros e de temporada, que aparecem na torre para todos; pose de quem está no topo; efeito de queda; placa com o recorde de altura do grupo.

## Mercado

Jogos de física cooperativa em que os jogadores dependem do corpo uns dos outros tiveram ondas recentes (os de jogadores acorrentados em 2024, os de escalada em grupo e de carregar objetos juntos em 2025), e cooperativos melhores com amigos estão entre os maiores do Roblox (99 Nights in the Forest). Não conhecemos um jogo grande de torre humana na plataforma. O espaço: a cooperação reduzida a uma imagem só, a torre, que cresce com cada convite. Julgamento de memória, sem dados atuais.

## Arte e custo

Os avatares dos jogadores são os personagens; ajudantes são bonecos de formas simples; a cidade é pequena e em peças básicas. Reaproveita `PlayerData`, `Monetization`, `Leaderboard`, `Telemetry` e o evento com hora marcada do Star Garden. Sistema novo, e é o jogo todo: a torre como uma cadeia de corpos com equilíbrio somado no servidor, queda em boneco de pano, agarrar no topo. 6 bairros, 20 ajudantes no lançamento.

Servidor manda: a torre é simulada no servidor (soma das inclinações), que decide queda e estrelas.

## Notas

### Critérios v3 (2026-11-19)

Nota 44,5 na régua v3 (era 71,7 na v2, que saiu de uso). Portão falhando: Risco de execução. Faixa: revisar. 1 avaliador às cegas. Justificativas, as duas frases obrigatórias e as suposições de cada avaliador: `portfolio/scores/2026-11-19/` (`shoulder-stack.1.md`).

| Critério | Nota | Notas dos avaliadores |
|---|---|---|
| Ícone e título | 2 | 2 |
| Gênero e momento (portão ≥ 1) | 1 | 1 |
| Ação central (portão ≥ 2) | 2 | 2 |
| Servidor vazio (portão ≥ 2) | 2 | 2 |
| Motivo para voltar | 2 | 2 |
| Social | 3 | 3 |
| Profundidade por custo | 2 | 2 |
| Desejo de gasto | 2 | 2 |
| Risco de execução (portão ≥ 1) | 0 | 0 |

As notas da régua v2 seguem abaixo como histórico; não valem mais para decidir.

Critérios v2, primeira nota às cegas, de 2026-11-18 (agente novo, só com o conceito e as âncoras). Nota 71,7: aquisição 20,0 de 30, retenção 30,0 de 45, receita 21,7 de 25. Os três portões passam. Faixa de protótipo, 1,7 acima do corte. O proponente não deu nota.

| Critério | Nota às cegas | Justificativa do avaliador |
|---|---|---|
| Promessa no ícone | 2 | Torre de avatares esticando a mão para uma estrela: clara e um pouco diferente; sem jogo de torre humana que prove o clique |
| Momentos compartilháveis | 2 | O desabamento em boneco de pano é engraçado, mas os clipes bons pedem torres de 6 a 10; sozinho quase não há clipe |
| Momento do mercado | 2 | Demanda viva por física cooperativa e diferencial claro (a torre); as ondas de acorrentados e de escalada já passaram. Julgamento de memória |
| Primeiros 3 minutos | 2 | Diversão em menos de 1 minuto sozinho (ajudante embaixo da macieira); o "junto" depende de uma torre passando no spawn |
| Motivo para voltar | 2 | Estrela do dia, dirigível da hora e renascimento a cada 30 min, mas os dois principais exigem torre de 6 e de 10 |
| Jogar com amigos | 3 | Cada amigo é um andar; botão "falta 1 pessoa". Prova citada: 99 Nights in the Forest |
| Profundidade | 1 | 6 bairros e 20 ajudantes no lançamento, sem troca nem metajogo; o próprio conceito admite que o truque pode cansar em dias |
| Compras repetíveis | 3 | Levantar a torre a cada queda, dobrar moedas a cada estrela. Prova citada: reviver pago no 99 Nights in the Forest e "pular fase" nos obbies. Ressalva: um paga e todos se beneficiam |
| Teto de gasto | 2 | Ajudantes de temporada, pose do topo, efeito de queda; sem raridade disputada nem troca |

Ressalvas do avaliador:

- Depende de servidores cheios e de uma física de cadeia de 10 avatares estável no celular; sem isso sobra a versão solo, que é fraca.
- Profundidade é o ponto mais baixo: a novidade pode cansar em dias.
- Risco de sabotagem (um derruba todos) e de o papel de baixo ser chato, o que corrói o critério mais forte.

99 Nights in the Forest e as ondas de jogos de acorrentados e de escalada foram citados de memória; não conferidos em fonte por nós.

## Riscos

- Física de uma cadeia de 10 avatares com latência no celular: se tremer ou desabar sem culpa de ninguém, o jogo não existe. Primeiro protótipo é só a torre.
- Jogadores de baixo podem achar o papel chato, e um só pode derrubar todos de propósito.
- Avatares em cima uns dos outros precisam de poses neutras para não dar margem a mau uso.
- Profundidade depende de bairros e ajudantes; o truque pode cansar em dias.

## Resultado

## Decisão

2026-11-18: proposta pelo `/idea-new` (tema livre, com o ícone como ponto de partida). Primeira nota às cegas: 71,7, faixa de protótipo.

2026-11-19: critérios v3 (auditoria da v2 em `portfolio/audits/2026-11-19-scoring-audit.md`). Nova nota às cegas: 44,5, faixa: revisar; portão: Risco de execução. A nota agora escolhe quem ganha teste de brinquedo, não protótipo.
