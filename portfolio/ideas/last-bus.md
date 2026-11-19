---
id: last-bus
name: Last Bus
status: candidate
genre: co-op survival in rounds, light horror
author: Claude (/idea-new)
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
  action: 2
  emptyServer: 1
  comeBack: 2
  social: 2
  depthCost: 2
  spend: 2
  execution: 1
scoresV2:
  icon: 2
  shareable: 2
  market: 1
  firstMinutes: 2
  comeBack: 2
  friends: 3
  depth: 1
  repeatable: 2
  ceiling: 2
prediction:
  d1: 15-22%
  sessionMinutes: 12-18
  ccu14d: 20-80 com anúncio de teto baixo
---

# Last Bus

## Gancho

O último ônibus da noite para em lugares abandonados e não espera ninguém: você tem 75 segundos para descer, pegar combustível no escuro e voltar antes de as portas fecharem. Quem fica para trás vê o ônibus ir embora.

No ícone: as portas do ônibus fechando, um jogador correndo atrás com a mão esticada e dois olhos brilhando na neblina atrás dele.

## Ciclo principal

Servidor de até 8 jogadores, todos no mesmo ônibus. Uma viagem tem 8 paradas e dura cerca de 20 minutos; cada parada é uma rodada de 2 minutos e meio:

1. **No ônibus (30 s):** o painel mostra o combustível e a próxima parada. Quem entra no jogo nasce sentado no ônibus, com os outros, e a primeira parada chega em até 30 segundos. As dicas aparecem na tela durante a primeira parada; não há tutorial antes.
2. **Parada (75 s):** as portas abrem num lugar gerado pela rota do dia (posto, mercado, túnel, ferro-velho), com neblina. Os jogadores se espalham para pegar galões de combustível, peças e lembranças. Galões e peças grandes precisam de duas pessoas para carregar.
3. **O Passageiro:** uma sombra de olhos brilhantes ronda a parada. Ela vai atrás de quem está sozinho e recua de grupos. Quem é alcançado fica caído e precisa que outro jogador o levante.
4. **Buzina (15 s finais):** o ônibus buzina, o motor liga, as portas fecham no zero. Quem não entrou fica para trás e vira **carona**: assiste ao ônibus pelas câmeras e volta a bordo na parada seguinte.
5. **Estrada:** o combustível coletado decide se o ônibus chega à próxima parada. Sem combustível, a viagem acaba ali. No fim da parada, placar: quem trouxe o quê, quem levantou quem, quem ficou para trás.

No fim da viagem, todos ganham bilhetes pela distância. Bilhetes compram melhorias pessoais permanentes: lanterna melhor, fôlego, mochila para um item a mais.

## Motivo para voltar

- **Rota do dia:** as 8 paradas mudam toda meia-noite, iguais no mundo inteiro, com um placar diário de distância.
- **Corrida da Meia-Noite:** a cada 2 horas, na hora cheia, uma viagem especial com bilhetes em dobro e uma parada que só existe nela.
- **Cartão de passageiro:** carimbo diário em sequência de 7 dias.
- **Parada final da semana:** a última parada da rota de domingo é única e dá um adesivo de ônibus que só existe naquela semana.

## Jogar com amigos

O jogo empurra para o grupo em três pontos: a sombra persegue quem está sozinho, os itens grandes pedem duas pessoas e só outro jogador levanta quem caiu. O botão "guardar lugar" no painel do ônibus convida um amigo, e quem entra pelo perfil de um amigo nasce no ônibus dele.

## Momentos compartilháveis

O amigo que chega um segundo atrasado e bate na porta fechada. O grupo que decide voltar para levantar alguém com a buzina tocando. A sombra aparecendo atrás de quem ficou sozinho no mercado. Acontecem em toda parada, com o ônibus inteiro olhando pela janela.

## Monetização

Nada aleatório é vendido. O placar diário separa viagens com combustível comprado.

| Produto | Preço (Robux) | Quando aparece |
|---|---|---|
| Segurar as portas | 15 | Nos 15 segundos finais: mais 10 segundos para todos, com anúncio de quem pagou |
| Voltar agora | 19 | Ao ficar para trás: volta ao ônibus sem esperar a próxima parada |
| Galão de reserva | 29 | Quando o combustível não dá para a próxima parada: salva a viagem de todos |
| Pacote de bilhetes | 49 / 149 / 399 | Loja |

Passes: mochila grande (199), lugar na janela com efeito próprio (149).

Para exibir: pinturas, buzinas e adesivos de ônibus. O ônibus usa a pintura de quem mais contribuiu na última parada, com o nome dele na lateral. Adesivos semanais não voltam. Título por parada mais distante alcançada.

## Mercado

Sobrevivência cooperativa com susto leve foi a categoria que mais cresceu no Roblox em 2025 (99 Nights in the Forest, Dead Rails). O Dead Rails tem estrutura parecida: um trem que anda e para para saquear. As diferenças aqui: não há combate, as paradas são curtas e cronometradas, e a tensão vem de o veículo ir embora sem você. Não conheço um jogo grande com essa regra do abandono; a onda da categoria é de 2025, então o momento pode ter passado.

## Arte e custo

Ônibus de caixas e janelas; paradas montadas por código a partir de módulos simples (prateleiras, bombas, carros), com a neblina e a escuridão escondendo a falta de detalhe; a sombra é uma silhueta escura com dois pontos de luz. Reaproveita da base: perfis, recompensa diária, placares, monetização, interface; do Daily Tower, a geração por semente do dia; do Rocket Yard, as fases de rodada pelo relógio. A construir: gerador de paradas, a sombra, carregar em dupla, o ônibus e suas câmeras.

## Notas

### Critérios v3 (2026-11-19)

Nota 45,0 na régua v3 (era 63,3 na v2, que saiu de uso). Portão falhando: Servidor vazio. Faixa: revisar. 1 avaliador às cegas. Justificativas, as duas frases obrigatórias e as suposições de cada avaliador: `portfolio/scores/2026-11-19/` (`last-bus.1.md`).

| Critério | Nota | Notas dos avaliadores |
|---|---|---|
| Ícone e título | 2 | 2 |
| Gênero e momento (portão ≥ 1) | 2 | 2 |
| Ação central (portão ≥ 2) | 2 | 2 |
| Servidor vazio (portão ≥ 2) | 1 | 1 |
| Motivo para voltar | 2 | 2 |
| Social | 2 | 2 |
| Profundidade por custo | 2 | 2 |
| Desejo de gasto | 2 | 2 |
| Risco de execução (portão ≥ 1) | 1 | 1 |

As notas da régua v2 seguem abaixo como histórico; não valem mais para decidir.

Critérios v2, primeira nota às cegas, de 2026-11-17 (agente novo, só com o conceito e as âncoras). Nota 63,3: aquisição 16,7 de 30, retenção 30,0 de 45, receita 16,7 de 25. Os três portões passam. Faixa: revisar.

| Critério | Nota às cegas | Justificativa do avaliador |
|---|---|---|
| Promessa no ícone | 2 | Promessa clara e um pouco diferente; "olhos na neblina" é comum em terror cooperativo e não há prova de curiosidade imediata |
| Momentos compartilháveis | 2 | Porta fechada na cara e resgate com a buzina são frequentes, mas a sombra só derruba e ficar para trás custa pouco, então o clipe pesa menos |
| Momento do mercado | 1 | Gênero cheio com diferencial pequeno a médio: a onda é de 2025 e a estrutura é a do Dead Rails com cronômetro. Incerteza declarada |
| Primeiros 3 minutos | 2 | Diversão em menos de 1 minuto; espera de até 30 s sentado, e o "junto com outros" depende de servidor cheio |
| Motivo para voltar | 2 | Vários ganchos com hora marcada, mas todos são rotação ou bônus; nada do jogador cresce enquanto ele está fora |
| Jogar com amigos | 3 | A sombra persegue quem está só, carga em dupla, só outro jogador levanta, convite no painel. Prova citada: 99 Nights in the Forest |
| Profundidade | 1 | De 1 a 3 horas: três melhorias permanentes, cosméticos e um título |
| Compras repetíveis | 2 | Consumíveis ligados ao ciclo em quase toda parada; "voltar agora" vale pouco com espera de 1 minuto, e o Dead Rails falha no portão de receita na calibração |
| Teto de gasto | 2 | Pintura e nome no ônibus, adesivos semanais que não voltam; sem troca nem raridade disputada |

Ressalvas do avaliador:

- A aquisição é o ponto mais frágil: o conceito chega mais de um ano depois da onda de sobrevivência cooperativa e lembra muito o Dead Rails; o veículo que vai embora pode não bastar para ganhar o clique.
- Profundidade rasa: três melhorias e cosméticos não sustentam semanas, e os ganchos de retorno são todos rotação de conteúdo.
- Depende de servidor cheio, e a ficha não resolve o caso de 1 ou 2 jogadores.
- A penalidade leve de ficar para trás enfraquece ao mesmo tempo a tensão, os clipes e a venda de "voltar agora".

A prova citada (99 Nights in the Forest) e a comparação com o Dead Rails não foram confirmadas em fonte por nós.

## Riscos

- Com 1 ou 2 jogadores no servidor, perde a graça do grupo; precisa de robôs passageiros ou de viagens solo mais curtas.
- A sombra precisa assustar sem violência, para a classificação continuar leve.
- 20 minutos por viagem é longo para o celular; quem sai no meio não pode estragar a viagem dos outros.

## Resultado

## Decisão

2026-11-17: proposta pelo Claude via `/idea-new`.

2026-11-17: primeira nota às cegas, 63,3, faixa de revisar. Decisão sobre a ideia é do usuário.

2026-11-19: critérios v3 (auditoria da v2 em `portfolio/audits/2026-11-19-scoring-audit.md`). Nova nota às cegas: 45,0, faixa: revisar; portão: Servidor vazio. A nota agora escolhe quem ganha teste de brinquedo, não protótipo.
