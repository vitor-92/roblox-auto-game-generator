---
id: laser-vault
name: Laser Vault
status: candidate
genre: steal and defend with player-built laser corridors, museum collection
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
  social: 2
  depthCost: 3
  spend: 2
  execution: 1
scoresV2:
  icon: 2
  shareable: 2
  market: 1
  firstMinutes: 2
  comeBack: 3
  friends: 2
  depth: 2
  repeatable: 3
  ceiling: 2
prediction:
  d1: 18-28%
  sessionMinutes: 15-25
  ccu14d: 20-150 com anúncio de teto baixo
---

# Laser Vault

Cada jogador tem um museu com relíquias raras e monta o corredor de lasers que as protege. Todos os outros podem tentar atravessar esse corredor para roubar uma relíquia; o dono só pode usar um corredor que ele mesmo conseguiu atravessar.

## Gancho

Um avatar do Roblox dobrado para trás, passando por baixo de uma teia de lasers vermelhos, com a mão a um palmo de uma relíquia dourada num pedestal, e o dono do museu correndo ao fundo. A promessa: o cofre dele foi ele que montou; você consegue passar?

## Ciclo principal

Uma invasão dura de 30 s a 2 minutos:

1. Servidor de 8 jogadores, cada um com um museu numa rua. O museu tem vitrines com as relíquias do jogador e, entre a porta e o cofre, um **corredor** de 3 a 8 módulos.
2. **Montar:** o dono monta o corredor numa grade com módulos de armadilha: lasers fixos, lasers que varrem, piso que some, esteira, portas com tempo, espelhos. Para ativar o corredor, ele precisa atravessá-lo uma vez (garante que é possível). O tempo dele vira o "tempo do dono".
3. **Invadir:** qualquer jogador entra no museu de outro e tenta atravessar. Controles de obby: andar, pular, abaixar. Encostar num laser devolve o invasor à porta. Quem chega ao cofre escolhe uma relíquia da vitrine e precisa sair pelo corredor de volta com ela nas mãos (não pode pular).
4. **Roubo:** a relíquia roubada vai para o museu do invasor por 10 minutos, numa vitrine marcada "roubada". Nesse tempo o dono pode invadir de volta e recuperá-la. Depois de 10 minutos, ela vira do invasor.
5. **Relíquias** vêm de três lugares: roubo, escavação (um minijogo curto na praça, que dá relíquias comuns e, raramente, uma boa) e a **loja de antiguidades**, com estoque que renova a cada 5 minutos. Relíquias no museu rendem ingressos (moeda) por minuto, mais quanto mais raras.

Mais de 90 relíquias originais em 6 raridades (máscara de jade, relógio que anda para trás, coroa de gelo). Ingressos compram módulos, vitrines e mais comprimento de corredor.

Primeiro minuto: o jogador nasce na frente de um museu de treino, com um corredor fácil e uma relíquia comum garantida no fim.

## Motivo para voltar

- O museu rende ingressos enquanto o jogador está fora (até 8 horas). Fora do servidor, o museu fica trancado: só se rouba de quem está online.
- **Loja de antiguidades** renova a cada 5 minutos, com a relíquia rara aparecendo pouco.
- **Exposição da hora:** de hora em hora, uma relíquia lendária aparece no museu central por 10 minutos, atrás de um corredor montado pelo jogo; o primeiro a atravessar leva.
- **Corredor da semana:** os corredores de jogadores mais invadidos e menos vencidos entram num ranking mundial.
- Álbum de relíquias por coleção, com prêmio ao completar.

## Jogar com amigos

- **Golpe em dupla:** módulos de porta dupla e de botão exigem dois invasores (um segura o botão, o outro passa); corredores com esses módulos guardam as melhores vitrines, e o roubo é dividido: a relíquia vai para um, o outro recebe o valor em ingressos.
- Amigos formam uma **quadrilha**: não se roubam e podem testar o corredor um do outro antes de ativar.
- Troca de relíquias, com confirmação dos dois lados.
- Quando alguém rouba o jogador, aparece "chamar amigo para recuperar" com os 10 minutos correndo.

## Momentos compartilháveis

- Encostar no último laser com a relíquia lendária na mão.
- O dono chegando no corredor enquanto o ladrão ainda está voltando.
- Corredores absurdos feitos por jogadores, e o vídeo de alguém vencendo o "impossível".
- A vingança: recuperar a relíquia com 5 segundos sobrando.

## Monetização

Nada aleatório é vendido: toda relíquia da loja tem preço e raridade à vista.

| Produto | Tipo | Preço (Robux) | Quando aparece |
|---|---|---|---|
| Continuar do último módulo | Produto | 15, depois 30 e 60 na mesma invasão | Ao encostar num laser, em vez de voltar à porta |
| Renovar a loja de antiguidades | Produto | 19 | Ao lado do relógio da loja |
| Trancar o museu por 10 minutos | Produto | 25 | A qualquer hora; espera de 30 min para usar de novo |
| Recuperar agora | Produto | 49 | Nos 10 minutos depois de um roubo: a relíquia volta sem invadir |
| Chamar a exposição | Produto | 149 | Abre a Exposição da hora para o servidor, com anúncio de quem comprou |

Para exibir e disputar: relíquias raras nas vitrines, que todos veem e podem tentar roubar; fachada e tema do museu; cor e forma dos lasers; placa de "corredor invicto" com o número de invasões que falharam.

## Mercado

O ciclo de roubar dos outros e defender o próprio é um dos maiores do Roblox recente (Steal a Brainrot), com muitas cópias que trocam só o tema, e obbies são um gênero perene da plataforma. O espaço: o roubo decidido por habilidade num obby montado pelo próprio dono, com item raro e disputado no fim, e o corredor de lasers no ícone. Não temos dados atuais de quantos jogos de roubo ainda crescem; julgamento de memória.

## Arte e custo

Relíquias são objetos isolados, fáceis de gerar por IA ou montar em formas simples; museus e módulos em peças básicas com neon. Reaproveita `PlayerData`, `Monetization`, `Leaderboard`, `Telemetry`; do Star Garden, renda offline, loja que renova e evento com hora marcada; do Daily Tower, o código de obby (checkpoints, perigos, validação contra teleporte e tempo mínimo de corrida). Sistema novo: editor de corredor em grade, validação pelo dono, posse temporária da relíquia, troca.

Servidor manda: toque em laser, posse, roubo e recuperação decididos no servidor; a travessia é validada com tempo mínimo por módulo, como no Daily Tower.

## Notas

### Critérios v3 (2026-11-19)

Nota 47,0 na régua v3 (era 72,7 na v2, que saiu de uso). Portões passam. Faixa: revisar. 3 avaliadores às cegas, mediana por critério, mais o avaliador adversário (vale a menor em ação, servidor vazio e execução). Justificativas, as duas frases obrigatórias e as suposições de cada avaliador: `portfolio/scores/2026-11-19/` (`laser-vault.1.md`, `laser-vault.2.md`, `laser-vault.3.md`, `laser-vault.adv.md`).

| Critério | Nota | Notas dos avaliadores |
|---|---|---|
| Ícone e título | 2 | 2 / 2 / 2 |
| Gênero e momento (portão ≥ 1) | 1 | 1 / 1 / 1 |
| Ação central (portão ≥ 2) | 2 | 3 / 3 / 3 (adversário: 2) |
| Servidor vazio (portão ≥ 2) | 2 | 2 / 2 / 2 (adversário: 2) |
| Motivo para voltar | 2 | 2 / 2 / 2 |
| Social | 2 | 2 / 2 / 2 |
| Profundidade por custo | 3 | 3 / 3 / 2 |
| Desejo de gasto | 2 | 2 / 2 / 2 |
| Risco de execução (portão ≥ 1) | 1 | 1 / 1 / 1 (adversário: 1) |

As notas da régua v2 seguem abaixo como histórico; não valem mais para decidir.

Critérios v2, primeira nota às cegas, de 2026-11-18 (agente novo, só com o conceito e as âncoras). Nota 72,7: aquisição 16,7 de 30, retenção 34,3 de 45, receita 21,7 de 25. Os três portões passam. Faixa de protótipo, 2,7 acima do corte. O proponente não deu nota.

| Critério | Nota às cegas | Justificativa do avaliador |
|---|---|---|
| Promessa no ícone | 2 | Avatar dobrado sob a teia de lasers, mão quase na relíquia: clara e um pouco diferente; "você consegue passar?" depende de texto |
| Momentos compartilháveis | 2 | Encostar no último laser, recuperar com 5 s: ocasionais; a ficha não diz o que o dono pode fazer ao flagrar o ladrão, então a perseguição não está garantida |
| Momento do mercado | 1 | Gênero de roubo lotado de cópias e a onda já passou do pico; obby montado pelo dono é diferencial real sem prova de demanda. Julgamento de memória |
| Primeiros 3 minutos | 2 | Museu de treino com corredor fácil e relíquia garantida: menos de 1 minuto, sozinho |
| Motivo para voltar | 3 | Renda offline de 8 h, loja a cada 5 min, exposição de hora em hora, ranking semanal. Prova citada: Grow a Garden |
| Jogar com amigos | 2 | Quadrilha, troca, golpe em dupla e chamar amigo são opcionais; o ciclo central é solo contra estranhos |
| Profundidade | 2 | Semanas: mais de 90 relíquias, álbum, módulos; sem variantes nem metajogo, e perder relíquias por roubo corrói a coleção |
| Compras repetíveis | 3 | Continuar do último módulo a cada laser tocado e renovar a loja. Prova citada: Grow a Garden e "pular fase" pago dos obbies |
| Teto de gasto | 2 | Vitrines e placa de corredor invicto; raridade exibida e disputada, mas o Robux só chega nela de forma indireta |

Ressalvas do avaliador:

- Aquisição: entra tarde num gênero de roubo saturado, com um diferencial sem prova de demanda.
- Obby no celular com toque e latência pode frustrar; corredores "possíveis só para o dono" são difíceis de limitar; falta definir o encontro entre dono e ladrão.
- "Trancar o museu" e "recuperar agora" são vantagem paga num jogo de perda; com 8 por servidor e roubo só de quem está online pode faltar alvo.

As provas citadas (Grow a Garden, "pular fase" em obbies) são padrões conhecidos, não conferidos em fonte por nós.

## Riscos

- Ser roubado pode afastar jogadores mais novos; trancar fora do servidor e os 10 minutos para recuperar amenizam.
- Corredores possíveis para o dono mas injustos para os outros (truques de câmera, latência): precisa de limites por módulo.
- Trancar o museu e "recuperar agora" pagos ficam perto de vantagem paga.
- Gênero de roubo tem muitas cópias; se a onda passar, sobra o obby montado por jogadores.

## Resultado

## Decisão

2026-11-18: proposta pelo `/idea-new` (tema livre). Primeira nota às cegas: 72,7, faixa de protótipo.

2026-11-19: critérios v3 (auditoria da v2 em `portfolio/audits/2026-11-19-scoring-audit.md`). Nova nota às cegas: 47,0, faixa: revisar. A nota agora escolhe quem ganha teste de brinquedo, não protótipo.
