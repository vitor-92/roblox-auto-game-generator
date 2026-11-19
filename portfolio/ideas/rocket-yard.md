---
id: rocket-yard
name: Rocket Yard
status: prototype
slot: 03-rocket-yard
genre: space program tycoon
author: Claude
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
  market: 2
  firstMinutes: 1
  comeBack: 3
  friends: 3
  depth: 2
  repeatable: 3
  ceiling: 2
prediction:
  d1: sem previsão
  sessionMinutes: sem previsão
  ccu14d: sem previsão
---

# Rocket Yard

Protótipo em `games/03-rocket-yard/`; plano em `games/03-rocket-yard/PLAN.md`. Nada construído ainda.

## Gancho

O servidor inteiro constrói UM foguete e todo mundo embarca nele: 10 jogadores agarrados num foguete torto, feito de peças que cada um trouxe, subindo até explodir ou chegar à Lua.

No ícone: um foguete absurdo, remendado com peças que não combinam, coberto de avatares agarrados do lado de fora, com um pedaço já pegando fogo e a Lua ao fundo. Nome de loja em inglês: "One Rocket".

## Ciclo principal

Rodadas de cerca de 4 minutos, uma atrás da outra, no mesmo servidor de até 10 jogadores:

1. **Montagem (75 segundos).** Há uma plataforma no centro com um foguete vazio de 12 encaixes. Cada jogador corre até a própria bancada, pega uma peça da sua coleção (motor, tanque, propulsor lateral, asa, ponta) e encaixa onde quiser no foguete de todos. Um painel mostra o empuxo, o peso e o equilíbrio do foguete mudando a cada peça. Quem entra no meio de uma rodada pega a montagem seguinte; o tutorial são três dicas na tela durante a primeira montagem.
2. **Embarque (15 segundos).** Todos sobem no foguete: quem trouxe peça tem um assento nela; os outros se agarram do lado de fora.
3. **Voo (60 a 90 segundos).** A altitude é calculada no servidor a partir das peças. Nas separações de estágio, cada jogador com assento tem uma barra de tempo para acertar; quanto mais gente acerta junto, mais o foguete sobe. Foguete desequilibrado entorta, perde peças e pode explodir no ar, com os jogadores voando para todo lado.
4. **Resultado.** O placar mostra a altitude do servidor, o recorde do dia e quanto cada peça contribuiu. Todos ganham ciência e moedas pela altitude; quem acertou as separações e quem trouxe as melhores peças ganha mais.
5. Com a ciência, cada jogador compra e melhora as próprias peças (10 níveis por tipo) para trazer coisa melhor na próxima rodada.

Marcos de altitude do servidor (10 km, 100 km, órbita, Lua, Marte) liberam peças novas na loja de todos que estavam a bordo.

## Motivo para voltar

- **Expedições de sonda:** quem já chegou a um destino a bordo pode mandar sondas para lá (30 min, 2 h, 8 h), que correm com o jogador fora do jogo e voltam com ciência e, com chance mostrada antes de partir, plantas de peças raras que não existem na loja.
- **Janela de lançamento:** a cada 2 horas, na hora cheia, uma janela de 15 minutos para um destino, igual em todos os servidores, em que a ciência vale o dobro.
- **Contrato do dia:** um desafio diário para o servidor inteiro ("cheguem a 80 km com só dois motores"), com sequência de dias.
- **Recorde do dia:** a maior altitude de cada servidor entra num placar mundial que zera à meia-noite.

## Jogar com amigos

O jogo não existe sozinho: o foguete é de todos e a altitude depende de quantos acertam a separação juntos. Um grupo de amigos que combina as peças (um traz os motores, outro os tanques) sobe mais que estranhos que encaixam qualquer coisa. O botão "chamar tripulação" fica no painel da plataforma durante a montagem, e quem entra pelo perfil de um amigo cai no foguete dele. Com menos de 3 jogadores, tripulantes robôs preenchem os encaixes vazios com peças básicas.

## Momentos compartilháveis

Toda rodada termina num lançamento que todos assistem de dentro: o foguete que entorta e explode a 200 metros, o estranho que encaixou três asas do mesmo lado, a separação perfeita de dez pessoas que leva o servidor à Lua pela primeira vez. No fim, um replay de 8 segundos do melhor momento do voo passa para todos.

## Monetização

Nada aleatório é vendido por Robux. O placar mundial separa voos com combustível premium.

Compras repetíveis, ligadas à rodada:

| Produto | Preço (Robux) | Quando aparece |
|---|---|---|
| Combustível premium | 39 | Na montagem: +50% de altitude para o foguete de todos neste voo, com anúncio de quem pagou |
| Consertar em voo | 15 | Quando o foguete começa a quebrar: segura a peça por mais um estágio, para todos |
| Segunda peça | 19 | Na montagem: o jogador encaixa duas peças nesta rodada em vez de uma |
| Terminar expedição agora | 19 a 49 | A cada expedição, escalado ao tempo restante |
| Prolongar a janela | 49 | Mais 10 minutos de janela para o servidor inteiro |
| Pacote de ciência | 49 / 149 / 399 | Escalado ao nível das peças do jogador |

Passes: espaço extra de sonda (199), assento VIP com efeito no lançamento (249).

Para exibir: acabamentos de peça em cinco raridades (pinturas, chamas coloridas, rastros), vindos das expedições; a peça com acabamento raro aparece no foguete de todos, com o nome do dono. Galeria Exclusiva com acabamentos de preço fixo (25 a 299 Robux) e itens de temporada. Placa no hangar de cada jogador com os destinos alcançados.

## Mercado

Jogos de construir um veículo e ver até onde ele vai são um gênero grande e antigo no Roblox (construir barco, avião, foguete), e em todos cada jogador constrói o seu, sozinho ou com um amigo. Este jogo tira a construção individual: há um foguete por servidor, montado por todos em 75 segundos e pilotado por todos, em rodadas curtas de festa. O que se leva para casa não é o veículo, são as peças.

## Arte e custo

Peças de formas simples (cilindros, cones, asas), partículas de fogo e fumaça, cenário por camadas de céu. A altitude sai de uma fórmula no servidor, sem depender da física do motor; a quebra do foguete é um efeito visual decidido pelo servidor. Saem do conceito anterior a fábrica, o foguete individual e as bases por jogador. Reaproveita da base: perfis, recompensa diária, placares, monetização, interface; do Star Garden, a lógica de tempo real (expedições), a janela global e os terrenos em volta de uma praça.

## Notas

### Critérios v3 (2026-11-19)

Nota 45,0 na régua v3 (era 75,3 na v2, que saiu de uso). Portão falhando: Servidor vazio. Faixa: revisar. 1 avaliador às cegas. Justificativas, as duas frases obrigatórias e as suposições de cada avaliador: `portfolio/scores/2026-11-19/` (`rocket-yard.1.md`).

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

Critérios v2, segunda nota às cegas, de 2026-11-17, depois da terceira revisão (agente novo, só com o conceito e as âncoras). Nota 75,3: aquisição 20 de 30, retenção 33,7 de 45, receita 21,7 de 25. Os três portões passam. Faixa de protótipo, 5,3 acima do corte.

| Critério | 1ª nota às cegas | Agora | Justificativa do avaliador |
|---|---|---|---|
| Promessa no ícone | 1 | 2 | Foguete remendado, coberto de avatares e pegando fogo se distingue dos ícones de "construa seu foguete"; "um foguete por servidor" não se lê numa imagem, então não é 3 |
| Momentos compartilháveis | 2 | 2 | Lançamento em grupo a cada 4 min, mas a quebra é efeito decidido por fórmula, não caos físico; sem prova de que gera clipes sozinho |
| Momento do mercado | 1 | 2 | Gênero de construir veículo é grande e cheio; trocar a construção individual por um foguete coletivo em rodadas é diferença estrutural. Incerteza declarada |
| Primeiros 3 minutos | 2 | 1 | Quem entra no meio da rodada espera até cerca de 2,5 min parado; o primeiro lançamento próprio só vem depois da montagem e do embarque |
| Motivo para voltar | 3 | 3 | Sondas offline, janela a cada 2 h, contrato diário e placar que zera. Prova citada: Grow a Garden |
| Jogar com amigos | 2 | 3 | O foguete é de todos, a altitude depende de acertos simultâneos e o convite fica na montagem. Prova citada: 99 Nights in the Forest |
| Profundidade | 2 | 2 | Semanas; a habilidade por rodada é rasa (uma peça e uma barra de tempo) |
| Compras repetíveis | 3 | 3 | Combustível e segunda peça na montagem, conserto em voo, terminar expedição. Prova citada: Grow a Garden |
| Teto de gasto | 2 | 2 | Acabamentos raros visíveis no foguete de todos; sem disputa pela raridade |

Os dois focos pedidos subiram: promessa no ícone e momento do mercado, de 1 para 2. Jogar com amigos também subiu, de 2 para 3. Em troca, primeiros 3 minutos caiu de 2 para 1: o formato de rodadas deixa parado quem entra no meio de uma.

Ressalvas do avaliador:

- A primeira sessão é o ponto mais fraco, justamente no segundo critério de maior peso.
- O conceito depende de servidor cheio; com pouca gente vira um foguete de robôs, e um jogo novo começa assim.
- A sabotagem de peças não tem solução definida.
- O voo é uma fórmula mais uma barra de tempo: pode cansar rápido e render clipes menos engraçados do que o texto promete.

As provas citadas não foram confirmadas em fonte por nós.

## Riscos

- Com poucos jogadores no servidor, o foguete de todos vira um foguete de robôs; o jogo depende de servidor cheio.
- Um jogador pode sabotar de propósito (encaixar tudo do mesmo lado). Pode ser engraçado ou irritante; precisa de voto para remover peça ou de limite por jogador.
- Rodada após rodada do mesmo voo pode cansar; os marcos, os contratos e as peças novas precisam variar o voo.
- Nada foi construído nem testado.

## Resultado

## Decisão

2026-11-17: segunda revisão do conceito (jogar com amigos e teto de gasto) e primeira nota às cegas: 69,3, faixa de revisar. Não construir ainda. Próximo passo, se o usuário quiser insistir na ideia: refazer o gancho para a aquisição (ícone e primeiro minuto em torno da tripulação ou do megafoguete) e pedir nova nota às cegas. Se aprovado um dia, atualizar `games/03-rocket-yard/PLAN.md` antes do M1.

2026-11-17, terceira revisão (pedido do usuário, foco em promessa no ícone e momento do mercado): o centro do jogo muda de um tycoon com foguete individual para um foguete por servidor, montado e pilotado por todos em rodadas de 4 minutos ("One Rocket"); saem a fábrica, o foguete individual e as bases por jogador; ficam expedições, janela, contrato (agora do servidor) e acabamentos. Viabilidade de C para B. Nota de 69,3 para 75,3, faixa de protótipo; primeiros 3 minutos caiu para 1.

Próximo passo: a ideia está pronta para o usuário decidir. Se seguir, o plano do jogo precisa resolver a entrada no meio da rodada antes de tudo (por exemplo, quem chega embarca do lado de fora do voo em curso, ou faz um lançamento de treino sozinho enquanto espera), definir a regra contra sabotagem e reescrever o `games/03-rocket-yard/PLAN.md`, que ainda descreve o tycoon antigo.

2026-11-17: escolhida pelo usuário para protótipo no 03-rocket-yard. `PLAN.md` reescrito para este conceito, com a regra de entrada no meio da rodada (carona no voo em curso) e a regra contra sabotagem (voto de remoção, teto de perda de 30%, kit básico). M1: a rodada; M2: progressão, retorno e lançamento para 16+.

2026-11-19: critérios v3 (auditoria da v2 em `portfolio/audits/2026-11-19-scoring-audit.md`). Nova nota às cegas: 45,0, faixa: revisar; portão: Servidor vazio. A nota agora escolhe quem ganha teste de brinquedo, não protótipo.
