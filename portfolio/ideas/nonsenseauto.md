---
id: nonsenseauto
name: Nonsenseauto
status: prototype
slot: 04-nonsenseauto
genre: idle collection with absurd original characters
author: usuário (repositório próprio, trazido em 2026-11-17)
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
  genre: 1
  action: 1
  emptyServer: 2
  comeBack: 2
  social: 3
  depthCost: 3
  spend: 2
  execution: 2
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
  d1: sem previsão
  sessionMinutes: sem previsão
  ccu14d: sem previsão
---

# Nonsenseauto

Jogo já construído, trazido do repositório `nonsenseauto`. Plano completo em `games/04-nonsenseauto/docs/PLANO.md`. Nome provisório.

## Gancho

Jogue duas criaturas absurdas na Máquina de Fusão e veja nascer um híbrido que ninguém desenhou: Pombo Contador com Sofá Mafioso vira o "Pombofá Mafioso", com a cabeça de um, o corpo do outro e o nome misturado. São 40 criaturas e 1.560 híbridos possíveis; quem cria um híbrido pela primeira vez no jogo inteiro fica com o nome gravado nele.

No ícone: duas criaturas sendo esmagadas uma contra a outra e um híbrido ridículo saindo, com "???" em cima. Nome de loja em inglês: "Nonsense Fusion".

## Ciclo principal

1. O jogador começa com duas criaturas e a seta do tutorial aponta para a Máquina de Fusão na própria base. Em menos de 30 segundos ele faz o primeiro híbrido: as duas entram, a máquina treme, e sai uma criatura nova, com partes das duas e o nome misturado, que vai para um pedestal e começa a render dinheiro.
2. Criaturas novas vêm da Esteira do Caos, no meio do mapa: a cada 4 a 8 segundos surge uma, sorteada por raridade (o sorteio é grátis), e anda por cerca de 20 segundos. O jogador paga com moeda do jogo a que estiver vendo; quem comprar primeiro leva.
3. Fundir é a decisão do jogo: duas criaturas diferentes viram um híbrido (renda das duas somada, mais 50%, e a raridade da mais rara); duas iguais viram um Gigante (renda x3). Cada combinação dá sempre o mesmo híbrido, então dá para descobrir, anotar e ensinar receitas. Depois de cada fusão, a máquina leva 5 minutos para esfriar.
4. **Show de Aberrações:** a cada 5 minutos, o palco no centro do mapa anuncia um tema ("o mais assustador", "o mais inútil", "o que você não levaria para casa"). Cada jogador manda um híbrido seu para o palco; eles desfilam um por um, com o nome na tela, e todos votam de 1 a 5 estrelas (ninguém vota no próprio). O pódio paga moedas e Fichas de Show, e o vencedor ganha uma faixa de campeão para aquele híbrido.
5. Híbrido novo entra no Livro de Fusões. Se ninguém no jogo inteiro tinha feito aquela combinação, o servidor recebe o anúncio "PRIMEIRA FUSÃO DO MUNDO" e o nome do jogador fica gravado na placa daquele híbrido para todos, para sempre.
6. O dinheiro sobe na base; pisar no cofre coleta tudo. Ao juntar o bastante, rebirth: zera dinheiro e criaturas, mantém o Livro de Fusões e as faixas, dá +50% de renda permanente e raridades melhores na esteira.

Os híbridos são montados em código a partir das receitas das 40 criaturas (cabeça, corpo, membros, cores), e o nome junta pedaços dos dois nomes, em português, inglês e espanhol. Com menos de 3 jogadores no servidor, o show vira uma exibição sem votos, com prêmio fixo.

## Motivo para voltar

- **Receitas do Dia:** toda meia-noite o jogo publica três pistas ("algo com penas e algo que você senta"). Quem descobre o híbrido de cada pista ganha um prêmio grande; as pistas são as mesmas no mundo inteiro e mudam no dia seguinte.
- **Grande Show:** a cada 2 horas, na hora cheia, o show vale em dobro e tem um tema especial, igual em todos os servidores.
- Ganho offline de até 8 horas a 50% da renda; login diário em sequência de 7 dias (o dia 7 dá um Épico); 3 missões diárias; presentes por tempo jogado.
- Livro de Fusões com 1.560 híbridos para descobrir, mais as 40 criaturas e as 4 mutações, que não reseta no rebirth.

## Jogar com amigos

Servidor de 8 jogadores, uma base por jogador em volta da esteira; todos disputam a mesma criatura na esteira.

**Fusão em dupla:** no centro do mapa há uma Máquina de Fusão para duas pessoas. Cada jogador coloca uma criatura e os dois recebem o híbrido. Híbridos de dupla têm uma variante própria (aura dupla, renda +25%) que não existe na fusão sozinho. A máquina de dupla não precisa esfriar, então fundir com outra pessoa é o jeito de fundir sem esperar. Um botão ao lado da máquina central chama um amigo para o servidor.

Bônus de +10% de renda por amigo no mesmo servidor, até +50%. Placares globais na praça. Visitar a base dos outros mostra os híbridos e quem os descobriu. Sem roubo e sem troca.

## Momentos compartilháveis

Cada fusão é uma revelação: a máquina treme, a tela escurece e aparece uma criatura que o jogador nunca viu, com um nome ridículo. No Show de Aberrações, o servidor inteiro vê os híbridos de todos desfilando e vota: a criatura absurda que ganha (ou a que leva uma estrela de todo mundo) é o clipe. A "primeira fusão do mundo", com anúncio no servidor e o nome gravado, é o momento de print. Completam: Lendário aparecendo na esteira com o servidor inteiro correndo, e o rebirth em que a base explode e é reconstruída.

## Monetização

Nada aleatório é vendido por Robux, e nada comprado mexe nos votos do show.

Compras repetíveis, ligadas ao ciclo:

| Produto | Preço (Robux) | Quando aparece |
|---|---|---|
| Esfriar a máquina agora | 9 | Depois de cada fusão, no lugar dos 5 minutos de espera |
| Comprar na hora a criatura da esteira | 15 a 99, pela raridade | Sempre que passa uma criatura que o jogador quer e não alcança |
| Pista extra da Receita do Dia | 19 | Uma pista a mais, mais direta, para uma das três receitas do dia |
| Boost de renda x2 por 15 minutos | 29 | Loja e tela de retorno |
| Dobrar o ganho offline | 19 | Tela de retorno |
| Pacotes de dinheiro | 15 / 59 / 199 | Proporcionais à renda atual do jogador |
| Pacote inicial | 49 | Uma vez: dinheiro, boost e um Raro específico, mostrado antes |

Passes: VIP (renda x2, offline de 12 h), Auto-Coletar, +5 Pedestais, Esteira Rápida.

Para exibir: os híbridos na base, visíveis para o servidor e para quem visita; as faixas de campeão do show; o nome gravado nos híbridos que o jogador descobriu primeiro no mundo; mutações (Dourado, Diamante, Arco-íris, Cósmico) e Gigantes. As Fichas de Show, que só se ganham no pódio, compram molduras de palco, efeitos de entrada e poses para o desfile.

## Mercado

O gênero de coleção idle com criaturas absurdas é o dos maiores sucessos de 2025 (Steal a Brainrot) e está cheio de clones, quase todos iguais: comprar a criatura pronta, deixar render, roubar a do vizinho. Este jogo usa a esteira e a renda só como motor de fundo. O que o jogador faz de diferente é criar e apresentar: a criatura pronta é ingrediente, o híbrido é obra dele, e a cada 5 minutos essa obra sobe num palco para o servidor votar.

Criar algo e ser votado pelo servidor é o laço do Dress to Impress, um dos maiores jogos da plataforma, hoje aplicado a roupas. Jogos de fundir no Roblox fundem dois iguais num maior; gerar um híbrido novo, com visual e nome, a partir de dois diferentes e colocá-lo em votação não é o padrão de nenhum dos dois gêneros. Os personagens são originais, sem memes conhecidos, o que aqui pesa menos: a graça vem da mistura.

## Arte e custo

40 personagens montados em código (modelos procedurais), com animação idle por código. Ícones de passes e miniaturas já feitos. Jogo construído; falta música, questionário de maturidade e publicar.

## Notas

### Critérios v3 (2026-11-19)

Nota 48,3 na régua v3 (era 72,7 na v2, que saiu de uso). Portão falhando: Ação central. Faixa: revisar. 3 avaliadores às cegas, mediana por critério. Justificativas, as duas frases obrigatórias e as suposições de cada avaliador: `portfolio/scores/2026-11-19/` (`nonsenseauto.1.md`, `nonsenseauto.2.md`, `nonsenseauto.3.md`).

| Critério | Nota | Notas dos avaliadores |
|---|---|---|
| Ícone e título | 2 | 2 / 2 / 2 |
| Gênero e momento (portão ≥ 1) | 1 | 1 / 1 / 1 |
| Ação central (portão ≥ 2) | 1 | 1 / 1 / 1 |
| Servidor vazio (portão ≥ 2) | 2 | 2 / 2 / 2 |
| Motivo para voltar | 2 | 2 / 2 / 2 |
| Social | 3 | 3 / 3 / 3 |
| Profundidade por custo | 3 | 3 / 3 / 3 |
| Desejo de gasto | 2 | 2 / 2 / 2 |
| Risco de execução (portão ≥ 1) | 2 | 2 / 2 / 2 |

As notas da régua v2 seguem abaixo como histórico; não valem mais para decidir.

Critérios v2, terceira nota às cegas, de 2026-11-17, depois da segunda revisão (agente novo, só com o conceito e as âncoras). Nota 72,7: aquisição 16,7 de 30, retenção 34,3 de 45, receita 21,7 de 25. Os três portões passam. Faixa de protótipo, 2,7 acima do corte.

| Critério | 1ª nota | 2ª nota | Agora | Justificativa do avaliador |
|---|---|---|---|---|
| Promessa no ícone | 1 | 2 | 2 | Promessa clara e um pouco diferente; "fundir dois em um" já é conhecida de jogos de merge, e a curiosidade depende de arte procedural |
| Momentos compartilháveis | 2 | 2 | 2 | Revelação do híbrido, desfile e primeira fusão do mundo; a fusão trava 5 min e o show é a cada 5 min, então o ciclo não gera clipe sozinho |
| Momento do mercado | 0 | 1 | 1 | A base (esteira, pedestal, renda, rebirth) é a dos clones e a onda é de 2025; híbrido mais votação é diferencial real. Ficou entre 1 e 2 e escolheu o menor; incerteza declarada |
| Primeiros 3 minutos | 2 | 2 | 2 | Primeiro híbrido em menos de 30 s, sozinho; depois a máquina esfria por 5 min |
| Motivo para voltar | 2 | 2 | 3 | Receitas do Dia à meia-noite, Grande Show a cada 2 h, offline, sequência e missões. Prova citada: Grow a Garden |
| Jogar com amigos | 2 | 2 | 2 | A dupla funciona com qualquer estranho; o show melhora com servidor cheio, não com amigos |
| Profundidade | 2 | 2 | 2 | Semanas; a coleção vira lista de marcar depois que as receitas circulam |
| Compras repetíveis | 3 | 2 | 3 | Esfriar a máquina a cada fusão e comprar na hora a criatura da esteira. Prova citada: Grow a Garden e Steal a Brainrot. Ressalva: a máquina de dupla sem espera compete com essa compra |
| Teto de gasto | 2 | 2 | 2 | Status visível, mas não disputado sem troca; os itens de maior status não se compram |

Dos dois focos pedidos, compras repetíveis voltou a 3; momento do mercado não saiu de 1. O que levou a nota para a faixa de protótipo foi o motivo para voltar (2 para 3), efeito das Receitas do Dia e do Grande Show.

Ressalvas do avaliador:

- A nota vale para o conceito, não para o que está pronto: tudo o que diferencia o jogo ainda não existe, e hoje ele só funde cópias iguais.
- O ícone e os clipes dependem de os híbridos gerados por código saírem engraçados e legíveis, o que não está provado.
- A espera de 5 minutos logo depois da primeira fusão abre um buraco na primeira sessão.
- A máquina de dupla sem espera canibaliza a principal compra repetível.

As provas citadas (Grow a Garden, Steal a Brainrot) não foram confirmadas em fonte por nós. A margem acima do corte (2,7) é menor que um ponto de julgamento num critério.

## Riscos

- Os híbridos, a Máquina de Fusão (da base e a de dupla), o Livro de Fusões, o registro mundial da primeira fusão, o Show de Aberrações com votação e as Receitas do Dia ainda precisam ser construídos; hoje o jogo só funde duas cópias iguais.
- Votação entre jogadores pode virar troca de favores ou voto baixo de propósito; precisa de regras (não votar no próprio, descartar o maior e o menor voto).
- Híbrido montado por código pode sair feio ou ilegível em parte das 1.560 combinações; precisa de regras de montagem e de uma revisão por amostragem.
- Nomes misturados automaticamente podem formar palavras impróprias; precisam passar pelo filtro de texto do Roblox ou por uma lista de bloqueio.
- O registro da primeira fusão do mundo usa um DataStore global com escrita disputada.

## Resultado

## Decisão

2026-11-17: trazido para o portfólio como jogo já construído. Primeira nota às cegas: 61,7, faixa de revisar, com o pilar de aquisição abaixo do portão.

2026-11-17, primeira revisão (pedido do usuário, foco em aquisição): o gancho passa a ser a Máquina de Fusão, que mistura duas criaturas diferentes num híbrido com visual e nome próprios (1.560 combinações), com registro da primeira fusão do mundo e fusão em dupla; o nível Colossal saiu; nome de loja "Nonsense Fusion". Viabilidade de A para B. Nota de 61,7 para 63,3: aquisição passou o portão (ícone 1 para 2, mercado 0 para 1), compras repetíveis caiu de 3 para 2.

2026-11-17, segunda revisão (pedido do usuário, foco em momento do mercado e compras repetíveis): Show de Aberrações a cada 5 minutos, com tema e voto do servidor; produto "esfriar a máquina agora" a cada fusão, no lugar do passe "Fusão Sem Espera"; Receitas do Dia com pistas; Grande Show a cada 2 horas; Fichas de Show para cosméticos de palco. Nota de 63,3 para 72,7, faixa de protótipo: compras repetíveis de 2 para 3 e motivo para voltar de 2 para 3; momento do mercado ficou em 1.

Próximo passo: a ideia está pronta para o usuário decidir. Dois ajustes baratos apontados pelo avaliador, a tratar no plano do jogo se ele seguir: a primeira fusão do jogador não deve esfriar a máquina (ou esfriar por 1 minuto nas três primeiras), e a máquina de dupla precisa de um limite para não substituir a compra de esfriar. O maior risco é de construção, não de conceito: provar cedo que os híbridos por código saem legíveis e engraçados, com um protótipo só da montagem, antes do resto.

2026-11-19: critérios v3 (auditoria da v2 em `portfolio/audits/2026-11-19-scoring-audit.md`). Nova nota às cegas: 48,3, faixa: revisar; portão: Ação central. A nota agora escolhe quem ganha teste de brinquedo, não protótipo.
