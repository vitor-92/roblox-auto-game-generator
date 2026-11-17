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
  languages: yes
  mobileFirst: yes
  noPaidRandom: yes
  serverAuthority: yes
  artFeasible: yes
scores:
  icon: 2
  shareable: 2
  market: 1
  firstMinutes: 2
  comeBack: 2
  friends: 2
  depth: 2
  repeatable: 2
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
3. Fundir é a decisão do jogo: duas criaturas diferentes viram um híbrido (renda das duas somada, mais 50%, e a raridade da mais rara); duas iguais viram um Gigante (renda x3). Cada combinação dá sempre o mesmo híbrido, então dá para descobrir, anotar e ensinar receitas.
4. Híbrido novo entra no Livro de Fusões do jogador. Se ninguém no jogo inteiro tinha feito aquela combinação, o servidor recebe o anúncio "PRIMEIRA FUSÃO DO MUNDO" e o nome do jogador fica gravado na placa daquele híbrido para todos, para sempre.
5. O dinheiro sobe na base; pisar no cofre coleta tudo. Ao juntar o bastante, rebirth: zera dinheiro e criaturas, mantém o Livro de Fusões, dá +50% de renda permanente e raridades melhores na esteira.

Os híbridos são montados em código a partir das receitas das 40 criaturas (cabeça, corpo, membros, cores), e o nome junta pedaços dos dois nomes, em português, inglês e espanhol.

## Motivo para voltar

Ganho offline de até 8 horas a 50% da renda; login diário em sequência de 7 dias (o dia 7 dá um Épico); 3 missões diárias; presentes por tempo jogado aos 5, 10, 20, 30, 45 e 60 minutos; eventos de servidor a cada 15 minutos (Chuva Dourada, Hora do Caos, Apagão, Tempestade Cósmica); Livro de Fusões com 1.560 híbridos para descobrir, mais as 40 criaturas e as 4 mutações, que não reseta no rebirth.

## Jogar com amigos

Servidor de 8 jogadores, uma base por jogador em volta da esteira; todos disputam a mesma criatura na esteira.

**Fusão em dupla:** no centro do mapa há uma Máquina de Fusão para duas pessoas. Cada jogador coloca uma criatura e os dois recebem o híbrido. Híbridos de dupla têm uma variante própria (aura dupla, renda +25%) que não existe na fusão sozinho, e cada jogador só pode fazer três fusões sozinho por hora antes de a máquina da base precisar "esfriar"; a de dupla não esfria. Um botão ao lado da máquina central chama um amigo para o servidor.

Bônus de +10% de renda por amigo no mesmo servidor, até +50%. Placares globais na praça. Visitar a base dos outros mostra os híbridos e quem os descobriu. Sem roubo e sem troca.

## Momentos compartilháveis

Cada fusão é uma revelação: a máquina treme, a tela escurece e aparece uma criatura que o jogador nunca viu, com um nome ridículo. Como as combinações são muitas, os jogadores mostram uns aos outros o que fizeram ("olha o que saiu de Capivara com Geladeira"). A "primeira fusão do mundo", com anúncio no servidor e o nome gravado, é o momento de print. Completam: Lendário aparecendo na esteira com o servidor inteiro correndo, e o rebirth em que a base explode e é reconstruída.

## Monetização

Passes: VIP (renda x2, offline de 12 h), Auto-Coletar, +5 Pedestais, Esteira Rápida, Fusão Sem Espera (a máquina da base não esfria). Produtos repetíveis: pacotes de dinheiro proporcionais à renda atual, boost x2 por 15 minutos, dobrar o ganho offline, comprar na hora o personagem que está passando na esteira, pacote inicial com um Raro específico. Nada aleatório por Robux. Para exibir: os híbridos na base, visíveis para o servidor e para quem visita; o nome do jogador gravado nos híbridos que ele descobriu primeiro no mundo; mutações (Dourado, Diamante, Arco-íris, Cósmico) e Gigantes.

## Mercado

O gênero de coleção idle com criaturas absurdas é o dos maiores sucessos de 2025 (Steal a Brainrot) e está cheio de clones, quase todos iguais: comprar a criatura pronta, deixar render, roubar a do vizinho. Este jogo não disputa nesse terreno: a criatura pronta é só ingrediente, e o que o jogador coleciona e exibe é o que ele mesmo fez na máquina. Jogos de fundir existem no Roblox, mas fundem dois iguais num maior; gerar um híbrido novo, com visual e nome, a partir de dois diferentes não é o padrão do gênero. Os personagens são originais, sem memes conhecidos, o que aqui pesa menos: a graça vem da mistura.

## Arte e custo

40 personagens montados em código (modelos procedurais), com animação idle por código. Ícones de passes e miniaturas já feitos. Jogo construído; falta música, questionário de maturidade e publicar.

## Notas

Critérios v2, segunda nota às cegas, de 2026-11-17, depois da revisão de aquisição (agente novo, só com o conceito e as âncoras). Nota 63,3: aquisição 16,7 de 30 (agora passa o portão), retenção 30 de 45, receita 16,7 de 25. Faixa de revisar.

| Critério | Antes | Agora | Justificativa do avaliador |
|---|---|---|---|
| Promessa no ícone | 1 | 2 | Duas criaturas esmagadas e um híbrido com "???" comunicam a fusão numa imagem; sem artista e sem meme reconhecível, não chega a 3 |
| Momentos compartilháveis | 2 | 2 | A revelação do híbrido e a primeira fusão do mundo rendem print; sem roubo, troca ou tensão em grupo o ciclo não gera clipe sozinho |
| Momento do mercado | 0 | 1 | O híbrido é um diferencial real, mas esteira, base, renda e rebirth são iguais aos clones. Incerteza declarada sobre a demanda atual |
| Primeiros 3 minutos | 2 | 2 | Primeiro híbrido em menos de 30 s, sozinho |
| Motivo para voltar | 2 | 2 | Offline, login diário e missões são ganchos genéricos; nada com hora marcada |
| Jogar com amigos | 2 | 2 | A fusão em dupla aponta para 3, mas funciona com qualquer estranho e o empurrão vem de um resfriamento artificial |
| Profundidade | 2 | 2 | 1.560 híbridos sustentam semanas; a descoberta é de coleção, não de estratégia |
| Compras repetíveis | 3 | 2 | A espera central do ciclo (resfriamento da fusão) é vendida como passe único; não há ponto de compra a cada fusão |
| Teto de gasto | 2 | 2 | Híbridos e nome gravado são visíveis; sem roubo nem troca a raridade não é disputada |

A revisão consertou o que pretendia: aquisição saiu de 10 para 16,7 e passou o portão. Mas custou um ponto em compras repetíveis: ao trocar o passe "Fusão Instantânea" por "Fusão Sem Espera", a espera da fusão virou compra única. No saldo, a nota subiu só 1,6.

Ressalva do avaliador: o diferencial inteiro (híbridos, as duas máquinas, Livro de Fusões, registro mundial) ainda não existe; hoje o jogo só funde cópias iguais. E o apelo depende de 1.560 híbridos montados por código saírem legíveis e engraçados.

## Riscos

- Os híbridos, a Máquina de Fusão (da base e a de dupla), o Livro de Fusões e o registro mundial da primeira fusão ainda precisam ser construídos; hoje o jogo só funde duas cópias iguais.
- Híbrido montado por código pode sair feio ou ilegível em parte das 1.560 combinações; precisa de regras de montagem e de uma revisão por amostragem.
- Nomes misturados automaticamente podem formar palavras impróprias; precisam passar pelo filtro de texto do Roblox ou por uma lista de bloqueio.
- O registro da primeira fusão do mundo usa um DataStore global com escrita disputada.

## Resultado

## Decisão

2026-11-17: trazido para o portfólio como jogo já construído. Primeira nota às cegas: 61,7, faixa de revisar, com o pilar de aquisição abaixo do portão.

2026-11-17, primeira revisão (pedido do usuário, foco em aquisição): o gancho passa a ser a Máquina de Fusão, que mistura duas criaturas diferentes num híbrido com visual e nome próprios (1.560 combinações), com registro da primeira fusão do mundo e fusão em dupla; o nível Colossal saiu; nome de loja "Nonsense Fusion". Viabilidade de A para B. Nota de 61,7 para 63,3: aquisição passou o portão (ícone 1 para 2, mercado 0 para 1), compras repetíveis caiu de 3 para 2.

Falta para chegar a 70, segundo o avaliador: (1) um ponto de compra a cada fusão (por exemplo, acelerar o resfriamento como produto repetível, no lugar do passe); (2) um gancho com hora marcada (por exemplo, a fusão do dia, uma combinação com bônus que muda toda meia-noite); (3) tornar a fusão em dupla parte do ciclo, não uma alternativa ao resfriamento. Uma segunda rodada de revisão é escolha do usuário (`/idea-review nonsenseauto compras repetíveis e motivo para voltar`).
