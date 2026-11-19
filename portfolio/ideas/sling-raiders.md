---
id: sling-raiders
name: Sling Raiders
status: candidate
genre: slingshot raid on other players' towers, steal and defend
author: Claude, a pedido do usuário (gênero de estilingue com física)
date: 2026-11-18
viability: C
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
  action: 3
  emptyServer: 2
  comeBack: 1
  social: 2
  depthCost: 3
  spend: 2
  execution: 0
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
  ccu14d: 20-120 com anúncio de teto baixo
---

# Sling Raiders

Gênero de estilingue com física, em servidor de base contra base: cada jogador tem uma torre com um baú de moedas no topo, e todo mundo pode derrubar o baú dos outros com um estilingue.

## Gancho

Um baú dourado transbordando moedas despencando do topo de uma torre de blocos, atingido por uma bolota de gelatina lançada de um estilingue, enquanto o dono corre lá embaixo para pegar as moedas antes do outro jogador. A promessa: derrube o tesouro dos outros e corra para pegar.

## Ciclo principal

Servidor de 8 jogadores; cada um tem uma ilha com uma torre de blocos e um baú no topo, em volta de uma praça central:

1. **O baú enche:** o baú do jogador acumula moedas por minuto, mais rápido quanto mais alta e mais cheia de andares for a torre.
2. **Atacar:** da praça, o jogador sobe num estilingue, escolhe a torre de outro jogador e lança **Bolotas**, criaturas redondas originais que ele coleciona: Pedrinha (pesada), Gelatina (quica), Ervilha (se divide em três), Ventania (empurra tudo para um lado), Âncora (cai reto). Cada tiro gasta uma bolota.
3. **Derrubar e pegar:** quando o baú cai da torre, as moedas se espalham pela ilha. O atacante tem 20 s para correr até lá e pegar o que conseguir; o dono, se estiver perto, pega de volta. O que ninguém pega volta ao baú.
4. **Defender e reconstruir:** com as moedas, o jogador compra blocos (madeira, pedra, aço, rede, mola) e reconstrói a torre, com encaixe em grade. Blocos melhores aguentam mais tiros; redes seguram o baú.
5. **Loja de Bolotas:** as bolotas são compradas com moedas numa loja com estoque fixo que renova a cada 5 minutos; as raras aparecem menos no estoque, mas o preço está sempre na tela.

Primeiro minuto: o jogador nasce na praça com 5 bolotas e uma seta para a torre mais rica do servidor; o primeiro baú derrubado vem no primeiro tiro bem feito.

## Motivo para voltar

- O baú acumula moedas enquanto o jogador está fora (até um teto de 8 horas), num cofre protegido que ninguém derruba.
- Estoque da Loja de Bolotas renova a cada 5 minutos.
- **Chuva de Bolotas** de hora em hora: bolotas douradas caem na praça para quem estiver lá.
- Coleção de 25 bolotas com variações de cor achadas em eventos.

## Jogar com amigos

- Amigos no mesmo servidor podem formar uma **aliança**: as torres ficam ligadas por ponte, um não ataca o outro, e a aliança divide o que pegar de um baú derrubado em conjunto.
- Ataque combinado: um derruba as paredes com Pedrinha, o outro mira o baú com Âncora.
- Defesa: o amigo vigia a sua torre e pega as moedas de volta quando alguém a derruba.
- O convite para entrar na aliança aparece quando alguém derruba o seu baú ("chame um amigo para defender").

## Momentos compartilháveis

- O baú caindo da torre e a corrida entre atacante e dono pelas moedas.
- A vingança: derrubar a torre de quem acabou de roubar você.
- Uma torre gigante desabando inteira com um tiro de Ventania.
- Achar uma bolota rara na chuva de hora em hora.

## Monetização

Nada aleatório é vendido: toda bolota e todo bloco têm preço e efeito na tela antes da compra.

| Produto | Tipo | Preço (Robux) | Quando aparece |
|---|---|---|---|
| Renovar estoque da Loja de Bolotas | Produto | 19 | Ao lado do relógio do estoque |
| Bolota específica | Produto | 29 a 199 | Na loja, comprar direto uma bolota que não está no estoque |
| Escudo de 10 minutos | Produto | 25 | Protege a torre de ataques por 10 min; não pode ser recomprado seguido (espera de 30 min) |
| Reconstrução instantânea | Produto | 15 | Depois de um ataque, refaz a torre como estava |
| Chuva particular | Produto | 99 | Chama uma Chuva de Bolotas para o servidor, com anúncio de quem comprou |

Para exibir: aparência da torre e do baú (castelo, foguete, árvore gigante), bolotas raras com variação de cor, ranking das torres mais ricas do servidor.

## Mercado

O ciclo de pegar o que é dos outros e defender o próprio é um dos maiores do Roblox recente (Steal a Brainrot), com muitas cópias que trocam só o tema. O estilingue com física e torres de blocos é conhecido de celular, mas não aparece unido ao ciclo de roubar e defender nos jogos grandes do Roblox. O espaço: o mesmo roubar e defender, com o ataque feito por física, à distância, e a torre que desaba visível no ícone. Não temos dados atuais de quantos jogos de roubo ainda crescem; julgamento de memória.

## Arte e custo

Bolotas são esferas com olhos e cor (formas simples); torres em blocos básicos; ilhas e praça simples. Reaproveita da base `PlayerData`, `Monetization`, `Leaderboard`, `Telemetry` e, do Star Garden, a loja com estoque que renova e o crescimento enquanto o jogador está fora.

Servidor manda: tiros validados e física da torre no servidor; moedas no chão são do servidor, e a coleta é conferida por distância. Sistema novo e caro: física de 8 torres no mesmo servidor, construção em grade, corrida pelas moedas, aliança. Viabilidade C.

## Notas

### Critérios v3 (2026-11-19)

Nota 45,8 na régua v3 (era 72,7 na v2, que saiu de uso). Portão falhando: Risco de execução. Faixa: revisar. 1 avaliador às cegas. Justificativas, as duas frases obrigatórias e as suposições de cada avaliador: `portfolio/scores/2026-11-19/` (`sling-raiders.1.md`).

| Critério | Nota | Notas dos avaliadores |
|---|---|---|
| Ícone e título | 2 | 2 |
| Gênero e momento (portão ≥ 1) | 1 | 1 |
| Ação central (portão ≥ 2) | 3 | 3 |
| Servidor vazio (portão ≥ 2) | 2 | 2 |
| Motivo para voltar | 1 | 1 |
| Social | 2 | 2 |
| Profundidade por custo | 3 | 3 |
| Desejo de gasto | 2 | 2 |
| Risco de execução (portão ≥ 1) | 0 | 0 |

As notas da régua v2 seguem abaixo como histórico; não valem mais para decidir.

Critérios v2, primeira nota às cegas, de 2026-11-18 (agente novo, só com o conceito e as âncoras). Nota 72,7: aquisição 16,7 de 30, retenção 34,3 de 45, receita 21,7 de 25. Os três portões passam. Faixa de protótipo, 2,7 acima do corte. O proponente não deu nota.

| Critério | Nota às cegas | Justificativa do avaliador |
|---|---|---|
| Promessa no ícone | 2 | Estilingue, torre de blocos e baú caindo: promessa clara e um pouco diferente; lembra o estilingue de física de celular, sem a curiosidade de Steal a Brainrot |
| Momentos compartilháveis | 2 | Corrida pelas moedas, vingança e desabamento rendem clipes ocasionais; rouba-se moeda genérica, não item raro, então o roubo pesa menos |
| Momento do mercado | 1 | Roubar e defender é gênero cheio de clones e a onda talvez já tenha passado; ataque por física é diferencial não provado. Julgamento de memória |
| Primeiros 3 minutos | 2 | Diversão em menos de 1 minuto (5 bolotas, seta para o alvo), sozinho; primeiro baú depende de tiro bem feito com física no toque |
| Motivo para voltar | 3 | Cofre offline de 8 h, estoque que renova a cada 5 min e chuva de hora em hora. Prova citada: Grow a Garden |
| Jogar com amigos | 2 | Aliança, ataque combinado e defesa são opcionais; funciona igual contra estranhos; aliança num servidor de 8 reduz alvos |
| Profundidade | 2 | Semanas: 25 bolotas, blocos, torre, variações de cor; sem troca nem metajogo |
| Compras repetíveis | 3 | Renovar estoque, reconstrução após cada ataque, escudo e bolota específica. Prova citada: renovação de estoque do Grow a Garden e consumíveis de defesa do Steal a Brainrot |
| Teto de gasto | 2 | Torre, baú, bolotas raras e ranking visíveis; bolotas raras não são roubadas nem trocadas e ainda são gastas ao atirar |

Ressalvas do avaliador:

- Roubo pouco diferenciado: gênero cheio de clones e o que se rouba são moedas genéricas, sem o objeto raro e cobiçado que vira clipe e vingança.
- Bolotas são ao mesmo tempo munição gasta e coleção de raridade, o que enfraquece o teto; escudo e bolota específica pagos ficam perto de vantagem paga.
- Mira com física no toque e 8 torres com física no mesmo servidor ameaçam os primeiros minutos; viabilidade C para uma aposta sem prova.

As provas citadas (Grow a Garden e Steal a Brainrot vendendo renovação de estoque e consumíveis de defesa) são padrões conhecidos, não conferidos em fonte por nós.

## Riscos

- Física de 8 torres de blocos ao mesmo tempo pode pesar no servidor e no celular; limite de blocos por torre é obrigatório.
- Ser roubado pode afastar crianças mais novas; o cofre protegido e o escudo amenizam.
- Venda de escudo e de bolota específica fica perto de vantagem paga; precisa de limites claros.
- Ciclo de roubo tem muitas cópias; se a onda passar, o diferencial fica só na física.

## Resultado

## Decisão

2026-11-18: proposta pelo `/idea-new` a pedido do usuário (gênero de estilingue com física, no estilo de Angry Birds sem copiar nome, personagens, arte nem fases). Primeira nota às cegas: 72,7, faixa de protótipo.

2026-11-19: critérios v3 (auditoria da v2 em `portfolio/audits/2026-11-19-scoring-audit.md`). Nova nota às cegas: 45,8, faixa: revisar; portão: Risco de execução. A nota agora escolhe quem ganha teste de brinquedo, não protótipo.
