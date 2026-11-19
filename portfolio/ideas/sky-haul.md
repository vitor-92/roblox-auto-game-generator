---
id: sky-haul
name: Sky Haul
status: candidate
genre: vertical jetpack push-your-luck, loot collection and base display
author: Claude, a pedido do usuário (gênero de jetpack de um botão)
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
  genre: 2
  action: 2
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
  firstMinutes: 2
  comeBack: 2
  friends: 2
  depth: 2
  repeatable: 3
  ceiling: 2
prediction:
  d1: 18-26%
  sessionMinutes: 14-22
  ccu14d: 15-80 com anúncio de teto baixo
---

# Sky Haul

Jetpack de um botão para cima: quanto mais alto, mais raro o tesouro que flutua no céu, mas o combustível acaba, e quem não volta à plataforma a tempo cai e perde o que carrega.

## Gancho

Um avatar de jetpack lá no alto, acima das nuvens, agarrado a uma bola de tesouro brilhando, com o medidor de combustível piscando vermelho e a base minúscula lá embaixo. A promessa: suba até onde tiver coragem e volte antes de o combustível acabar.

## Ciclo principal

Uma subida dura de 1 a 3 minutos:

1. O jogador sai da sua plataforma de base, numa ilha flutuante compartilhada com 8 jogadores. Segurar a tela sobe; inclinar o celular ou o joystick move para os lados.
2. No céu flutuam **Relíquias**: objetos originais e esquisitos (bule voador, cubo de nuvem, peixe-balão de vidro, mini-sol). Camadas mais altas têm relíquias mais raras; cada camada tem um nome e uma cor (Nuvens, Tempestade, Aurora, Órbita).
3. O combustível cai com o tempo. Obstáculos: raios na Tempestade, ventos que empurram, gaivotas mecânicas que roubam uma relíquia se encostarem.
4. Voltar à plataforma guarda tudo. Se o combustível acaba, o jogador cai de paraquedas, mas solta as relíquias, que caem pelo céu, e qualquer um pode pegá-las.
5. Relíquias guardadas vão para a vitrine da base, à vista de todos, e rendem moedas por minuto. Moedas compram tanques maiores, motores mais rápidos e ímãs, que deixam subir mais alto.

Primeiro minuto: nasce com combustível para chegar às Nuvens e volta com 3 relíquias comuns.

## Motivo para voltar

- A vitrine rende moedas enquanto o jogador está fora (até 8 horas).
- **Céu da hora:** a cada hora, uma camada recebe relíquias de evento (meteoro de chocolate, aurora dupla) por 10 minutos.
- Coleção de 60 relíquias, com variações (dourada, de cristal, arco-íris) que só aparecem acima de certa altura.
- Upgrades da mochila abrem camadas novas aos poucos.

## Jogar com amigos

- **Cabo de reboque:** dois amigos podem se prender por um cabo; somam o combustível e sobem mais alto juntos, e o que um pega conta para os dois. Sozinho, a camada Órbita fica fora de alcance nas primeiras semanas.
- Relíquias que caem de quem ficou sem combustível podem ser pegas no ar por outro jogador; amigos devolvem automaticamente.
- Visitar a vitrine de um amigo e curtir; quadro das vitrines mais curtidas na ilha.

## Momentos compartilháveis

- Chegar no alto com uma relíquia arco-íris e o combustível acabando, voltando no limite.
- Perder tudo a 2 metros da plataforma e ver outro jogador pegar a relíquia no ar.
- Dois amigos no cabo, um puxando o outro para fora de um raio.

## Monetização

Nada aleatório é vendido: relíquias nunca são vendidas, e toda compra mostra o que entrega.

| Produto | Tipo | Preço (Robux) | Quando aparece |
|---|---|---|---|
| Tanque reserva | Produto | 15 | Quando o combustível acaba no alto: mais 10 s de voo para voltar |
| Paraquedas de carga | Produto | 25 | Ao cair: segura as relíquias na queda |
| Motor turbo (30 min) | Produto | 39 | Sobe mais rápido por 30 min |
| Coleta instantânea | Produto | 19 | Pega na hora as moedas da vitrine |
| Céu da hora agora | Produto | 99 | Chama um evento para o servidor inteiro, com anúncio de quem comprou |

Para exibir: vitrine com relíquias raras (as variações arco-íris e de cristal são raras de achar), jetpacks cosméticos e a altura máxima no placar da ilha.

## Mercado

O ciclo de ir longe, pegar e voltar antes de perder tem demanda viva no Roblox (Escape Tsunami For Brainrots chegou a cerca de 87 mil jogadores simultâneos no início de 2026, segundo o RoWatcher, não confirmado em fonte primária). Jogos de subir e de "+1 de altura por segundo" também têm público. O espaço: o mesmo arriscar e voltar, para cima, com jetpack de um botão, sem tema brainrot. Julgamento de memória sobre o estado atual desses jogos.

## Arte e custo

Céu em camadas de cor, nuvens e relíquias de formas simples ou geradas por IA (são objetos isolados, fáceis de gerar). Reaproveita da base `PlayerData`, `Monetization`, `Telemetry`, `Leaderboard` e, do Star Garden, a renda enquanto o jogador está fora e a casa para exibir (aqui, a vitrine). Viabilidade B.

Servidor manda: relíquias geradas e entregues pelo servidor; combustível e altura conferidos lá.

## Notas

### Critérios v3 (2026-11-19)

Nota 50,0 na régua v3 (era 68,3 na v2, que saiu de uso). Portões passam. Faixa: teste de brinquedo. 3 avaliadores às cegas, mediana por critério, mais o avaliador adversário (vale a menor em ação, servidor vazio e execução). Justificativas, as duas frases obrigatórias e as suposições de cada avaliador: `portfolio/scores/2026-11-19/` (`sky-haul.1.md`, `sky-haul.2.md`, `sky-haul.3.md`, `sky-haul.adv.md`).

| Critério | Nota | Notas dos avaliadores |
|---|---|---|
| Ícone e título | 2 | 2 / 2 / 2 |
| Gênero e momento (portão ≥ 1) | 2 | 2 / 2 / 2 |
| Ação central (portão ≥ 2) | 2 | 2 / 2 / 2 (adversário: 2) |
| Servidor vazio (portão ≥ 2) | 2 | 3 / 3 / 2 (adversário: 2) |
| Motivo para voltar | 2 | 2 / 2 / 2 |
| Social | 3 | 3 / 3 / 3 |
| Profundidade por custo | 2 | 2 / 2 / 2 |
| Desejo de gasto | 2 | 2 / 2 / 2 |
| Risco de execução (portão ≥ 1) | 1 | 1 / 1 / 1 (adversário: 1) |

As notas da régua v2 seguem abaixo como histórico; não valem mais para decidir.

Critérios v2, primeira nota às cegas, de 2026-11-18 (agente novo, só com o conceito e as âncoras). Nota 68,3: aquisição 16,7 de 30, retenção 30,0 de 45, receita 21,7 de 25. Os três portões passam. Faixa de revisar, 1,7 abaixo do corte. O proponente não deu nota.

| Critério | Nota às cegas | Justificativa do avaliador |
|---|---|---|
| Promessa no ícone | 2 | Jetpack acima das nuvens com tesouro, combustível piscando e base minúscula: clara e um pouco diferente; lembra simuladores de altura |
| Momentos compartilháveis | 2 | Voltar no limite e perder tudo perto da plataforma rendem clipes; pegar relíquia de outro no ar será raro com 8 espalhados na vertical |
| Momento do mercado | 1 | O ciclo de ir longe e voltar teve onda no início de 2026 e deve estar cheio de cópias; virar para cima com jetpack é diferencial pequeno; jogos de "+1 de altura" ocupam o clique. Julgamento de memória |
| Primeiros 3 minutos | 2 | Sobe às Nuvens e volta com 3 relíquias no primeiro minuto, sozinho; o cabo de reboque exige amigo |
| Motivo para voltar | 2 | Vitrine que rende offline, Céu da hora e coleção: perto de 3, mas sem estoque que renova nem diário, e o evento de toda hora não marca horário |
| Jogar com amigos | 2 | Cabo de reboque, relíquias no ar, visita à vitrine; sem jogo comparável que prove o cabo; travar a Órbita pune quem joga só |
| Profundidade | 2 | Semanas: 60 relíquias com variações e upgrades por camada; sem troca nem metajogo |
| Compras repetíveis | 3 | Tanque reserva e paraquedas na hora da falha, coleta instantânea a cada volta. Prova citada: revives do DOORS e pular fase do Tower of Hell |
| Teto de gasto | 2 | Vitrine com variações raras, placar de altura e jetpacks; sem troca nem roubo, raridade não disputada |

Ressalvas do avaliador:

- Aquisição: variação vertical de um ciclo (ir longe, pegar e voltar) que já deve estar saturado; ícone pode parecer mais um simulador de altura.
- Rivalidade rasa: sem roubo nem troca, e pegar relíquia de quem caiu depende de encontros raros.
- Travar a camada mais alta atrás do cabo pune quem joga sozinho, a maioria dos novatos.

As provas citadas (revives pagos no DOORS, pular fase no Tower of Hell) são padrões conhecidos, não conferidos em fonte por nós.

## Riscos

- Relíquias raras sem troca podem não sustentar desejo.
- Upgrades de mochila comprados com moedas dão vantagem de progresso; precisam de ritmo para não virar "mais um simulador".
- Voo vertical com 8 jogadores e eventos pode ficar confuso na tela do celular.

## Resultado

## Decisão

2026-11-18: proposta pelo `/idea-new` a pedido do usuário (gênero de jetpack de um botão, no estilo de Jetpack Joyride sem copiar nome, personagem, arte nem fases). Primeira nota às cegas: 68,3, faixa de revisar.

2026-11-19: critérios v3 (auditoria da v2 em `portfolio/audits/2026-11-19-scoring-audit.md`). Nova nota às cegas: 50,0, faixa: teste de brinquedo. A nota agora escolhe quem ganha teste de brinquedo, não protótipo.
