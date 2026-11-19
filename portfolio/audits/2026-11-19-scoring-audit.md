# Auditoria do sistema de notas de ideias (v2) e do que dá certo no Roblox

Data da consulta: 2026-11-19. Marcação dos fatos: **[V]** verificado em fonte lida nesta sessão, **[R]** relatado por uma fonte secundária, **[M]** de memória, sem confirmação. Nenhum arquivo do repositório foi editado; só foram regravadas cinco cópias em `build/blind/`.

Limites desta auditoria, antes de tudo:

- **Tabela de gêneros incompleta.** O agente de pesquisa de gêneros caiu por limite de uso. Refiz a parte central com o relatório mensal da Bloxodes de outubro de 2026 (ranks 1 a 99, média mensal de CCU). Não consegui: contagem por gênero no top 500, CCU de um jogo de rank 200 a 500, nem público por gênero (idade, aparelho, região). RoMonitor e Rolimon's não foram consultados diretamente.
- **Leitura das fichas.** Li por inteiro o conceito das dez ideias de maior nota. Das outras 18 li gancho, gênero, notas, contagem de frases repetidas e o resumo em `STATE.md`. As notas v3 dessas 18 têm confiança menor.
- **Notas v3 e recalibração são minhas**, de um avaliador só, não cego e com conhecimento do resultado. Servem para mostrar o efeito da proposta, não para decidir.
- **Item 11 feito completo:** 5 ideias × 3 agentes novos = 15 notas às cegas.

---

## 1. Veredito

A nota atual não serve para ordenar ideias: 26 das 28 ficam entre 56,7 e 79,3, cinco dos nove critérios quase nunca variam, e a faixa de protótipo é decidida, na prática, por dois critérios que sobem com texto copiado de ficha em ficha (estoque que renova e compra a cada ciclo). Também não serve para decidir o que construir: pontuada com rigor na data de lançamento, ela dá 76,0 a um clone de horta que desabou em duas semanas e 60,0 ao Grow a Garden, e o protótipo escolhido hoje (Rocket Yard, 75,3) cai para 19º na minha releitura de designer. Vale manter o processo (nota às cegas, previsão registrada, viabilidade, ciclo de aprendizado) e trocar o papel da nota: ela escolhe quais ideias ganham um teste de brinquedo de 2 a 3 dias, e quem decide o protótipo é esse teste.

---

## 2. Gêneros no Roblox hoje

Fonte dos CCU: Bloxodes, relatório de outubro de 2026, médias mensais, lido em 2026-11-19 [V]. Picos históricos: Wikipedia, Roblox newsroom e RoWatcher [V/R conforme indicado]. O corte do top 100 está em cerca de 11,7 mil de CCU médio (rank 98) [V]. Cerca de 1.370 experiências tinham 1.000 ou mais de CCU e 112 tinham 10.000 ou mais (RoWatcher, junho de 2026) [V]. A meta do portfólio (500 a 1.000 de CCU) fica, portanto, abaixo do rank 1.400; não achei tracker que mostre essa faixa.

Participação por gênero no top 100 (rótulos da Bloxodes) [V]: Simulation 37,1% dos jogadores (-3,8 pontos no mês), 25 jogos; Survival 15,1% (+2,6), 15 jogos; Roleplay 10,8%, 12 jogos; Action 7,3%, 10; Obby 4,1%, 3; Shooter 4,0%, 6; RPG 3,8%, 4; Sports 2,7% (+0,6), 5; Adventure 2,7%, 4; Party & Casual 2,6%, 3; Strategy 1,8%, 4.

| Gênero | Líder e médios (CCU médio, out/2026) | Duração | O que vende | Saturação e entrantes tardios | Custo para solo sem artista | Veredito |
|---|---|---|---|---|---|---|
| Roubar e defender | Steal an Egg 1,28 mi (pico 14,3 mi em 19/9/2026); Steal a Brainrot 159 mil (pico 25,4 mi em out/2025); Break and Steal an Egg 99 mil, lançado em set/2026 [V] | Pico e queda: Steal a Brainrot perdeu mais de 99% do pico [V] | x2 dinheiro (399 Robux), pular timer, itens exclusivos em evento; Steal an Egg tem 109 produtos [V] | Muitos clones; entrantes novos ainda entram no top 20, quase sempre da DoBig [V] | Médio: base, esteira, roubo; conteúdo por tabela | **Possível com reviravolta**, janela curta |
| Incremental "+1" e "correr, pegar, voltar" | +1 Speed Keyboard Escape 114 mil (pico 3,29 mi, -43% no mês); +1 Stone Skipping 26 mil e +1 Loot To Forge 26 mil, novos; Climb For Animals Eggs 30 mil, novo [V]. Escape Tsunami: pico "perto de 5 mi" em jan/2026, fora do top 40 em outubro [V/R] | Semanas a poucos meses | Multiplicadores, pular espera | Todo mês há entrantes novos no top 100 [V]; rotatividade alta | Baixo | **Boa aposta pelo custo**, vida curta (ver divergência abaixo) |
| Festa e rodadas | Ball VS Ball 30 mil (+84%); Squid Game X 15,7 mil; Timebomb Duels 12 mil [V]. DONT SPLASH: 97 mil em 2/11, lançado em 16/10 (gênero não conferido) [V]. Caso solo: Spinner Dye, média de ~1.500 CCU [V, transcrição] | Curta a média | Produtos de rodada, cosméticos | Poucos no top 100 (3); espaço para pequenos | Baixo; precisa de bots ou de funcionar com 1 a 2 jogadores | **Boa aposta**, receita fraca |
| Sobrevivência cooperativa | 99 Nights 194 mil (pico 14,2 mi em 2025); Dead Rails 17,7 mil (pico 1 mi em mar/2025); 7 Days Cat-Sitting 18 mil e Survive a Million Monkeys 13 mil, novos; 100 Days At Sea 15 mil [V] | 99 Nights é o estouro de 2025 que melhor segurou; Dead Rails caiu ~98% [V] | Reviver, classes; Dead Rails rendeu pouco para o público que teve [M, tabela do repositório] | Único gênero com participação subindo e entrantes novos [V] | Médio a alto: IA de inimigo, mapa, equilíbrio | **Possível com reviravolta** e escopo pequeno |
| Terror assimétrico e dedução | Murder Mystery 2 423 mil (+84%, Halloween); Dandy's World 111 mil; DOORS 51 mil; Forsaken 49 mil; Evade 48 mil; Flee the Facility 22 mil; Piggy 17 mil [V] | Anos | Skins, personagens; facas com troca no MM2 [M] | Gênero estável, cheio de veteranos | Médio; depende de servidor cheio | **Possível com reviravolta**, só com bots |
| Pescaria | Fisch 78 mil (pico acima de 500 mil); Fish It 73 mil, entrante tardio que deu certo [V] | Meses a anos | Varas, sorte, passes | Um entrante tardio no top 15 [V] | Médio: muitos peixes, mas modelos simples | **Possível com reviravolta** |
| Coleção, pets e troca | Adopt Me 228 mil; Pet Simulator 99 52 mil (mais de 400 mil no lançamento [R]); Bee Swarm 29 mil [V] | Anos para os veteranos | Ovos, sorte, passes | Cheio | Alto: volume de conteúdo e arte | **Evitar** como coleção pura |
| Horta e fazenda | Grow a Garden 20 mil, rank 49 (pico de 21,6 mi em jun/2025) [V]; Garden Horizons: mais de 1 mi no lançamento em fev/2026, ~23 mil duas semanas depois [V] | Pico e queda | Pular tempo, ovos | Onda encerrada; clone grande fracassou | Baixo | **Evitar** |
| Tycoon | Build An Ant Empire 13,7 mil; Paint to Get Rich 16 mil, novo [V] | Curta | Multiplicadores | Sem dado suficiente | Baixo a médio | Possível com reviravolta; pouca evidência |
| Roleplay e vida | Brookhaven 362 mil; Berry Avenue 37 mil; LifeTogether 30 mil; Bloxburg 18,6 mil [V] | Anos | Passes de casa e carro; gasto por usuário baixo no Brookhaven (analista estima Adopt Me em ~5x) [R] | Veteranos dominam | Alto: mapa, casas, veículos, arte | **Evitar** |
| Concurso criativo com voto | Dress to Impress 69 mil (média acima de 250 mil em set/2024); Avatar Runway 12,7 mil; My Movie, rank 99 [V] | DTI caiu ~70% em dois anos | VIP e itens | Poucos seguidores no top 100 | Alto em arte; depende de servidor cheio | **Evitar** sem artista |
| Luta e RPG de anime | Blox Fruits 174 mil; Jujutsu Shenanigans 131 mil; Slayers 2 48 mil (237 mil em set/2026, -45% em 8 dias) [V] | Anos para os líderes | Frutas, passes | Cheio | Alto; vive de IP alheia, contra a regra de originalidade | **Evitar** |
| Esportes | Volleyball Legends 48 mil; Illegal Soccer 44 mil; Turbo Soccer 13,6 mil, novo; Blue Lock Rivals 15 mil (pico acima de 1 mi) [V] | Média | Estilos, giros | Participação subindo (+0,6) | Médio a alto: rede e animação | Possível com reviravolta |
| Obby e torre | Tower of Hell 28 mil; TROLL Hug Tower 13,5 mil; Barry's Prison Run 13 mil [V] | Anos | Pular fase; receita baixa [M] | Só 3 no top 100 | Baixo | Possível, receita fraca |
| Tower defense | Anime Vanguards 31 mil; Tower Defense Simulator 16 mil; Cameraman TD 15,7 mil, novo [V] | Média | Unidades, giros | Cheio | Alto: unidades e equilíbrio | **Evitar** |
| Veículos e física | Fling Things and People 31 mil; Driving Empire 24 mil; Build A Boat 13,4 mil [V] | Anos | Passes, peças | Estável | Médio; física com vários jogadores é o risco | Possível com reviravolta |
| Tiro | RIVALS 162 mil; Hypershot 24 mil; One Tap 17,7 mil [V] | Anos para o líder | Skins em caixas (249 Robux), passe [V] | Cheio | Alto: sensação de tiro, rede, mouse | **Evitar** |

Público por gênero: não encontrei dado público por idade, aparelho ou região. O que existe é o dado da plataforma (seção 4, problema 7).

**Melhores gêneros para as restrições deste portfólio**, em ordem:

1. Festa em rodadas curtas com ação de física, que funcione com 1 ou 2 jogadores (bots).
2. "Correr, pegar e voltar" e incrementais com uma ação de habilidade no centro.
3. Roubar e defender com conteúdo feito pelos jogadores, enquanto a onda dura.
4. Captura com habilidade no molde de pescaria.
5. Sobrevivência cooperativa de escopo pequeno.

**Divergência entre as lentes.** O analista aponta que simuladores têm 37% dos jogadores do top 100 e produzem entrantes novos todo mês, então são a maior porta. O designer responde que esses entrantes vêm de redes de estúdios (DoBig, Splitting Point) que compram, escalam e atualizam toda semana, e que um solo com IA perde essa corrida. Não dá para resolver sem dado: nenhuma fonte separa entrantes solo de entrantes de rede.

### Jogos pequenos (a classe de referência)

| Jogo | Equipe e tempo | Primeiros jogadores | Resultado declarado | Durou? |
|---|---|---|---|---|
| Spinner Dye | Solo, 3 a 4 dias, último de pé em rodadas | Orgânico; ele supõe TikTok | Pico ~2.100, média de 30 dias ~1.500; 1,39 mi de Robux em 56 dias (~US$ 3.800 por mês), quase tudo em produtos [V] | "Morrendo aos poucos" |
| Jogo de "hacker" (Tizzy) | Equipe pequena contratada | Teste de miniaturas, depois algoritmo | De 2,5 mil para 4,5 mil de CCU ao baixar o abandono de 21% para 15%; US$ 28.910 por mês [V] | Não se sabe |
| Incremental Piece | Solo, feito com IA (Claude), abril de 2026 | Não dito | Pico de 100 CCU, hoje ~1; 1,9 mi de Robux (~US$ 7 mil) em 6 meses [V] | Não |
| Grow a Garden (origem) | Adolescente solo, 3 dias | Orgânico até ~1.000 CCU | Vendeu participação com ~1.000 CCU; escalado por ~12 pessoas [V] | Só com a equipe |
| Blue Lock: Rivals | Solo de 19 anos, 3 meses, IP de anime | Não lido | Mais de 1 mi de CCU; equipe saiu, bugs sem correção, 15 mil hoje [V/R] | Não |

Taxas de base [V]: cerca de 8,5 milhões de experiências, ~19 mil com algum jogador, ~1.370 com 1.000 ou mais de CCU (cerca de 0,016% do total; 7% das que têm alguém). Mediana de quem saca no DevEx: ~US$ 1.500 por ano, 42 mil criadores (12 meses até junho de 2026). Não achei nenhum jogo solo feito com IA com 500 ou mais de CCU documentados.

Três lições dessa classe: escopo de dias, não de semanas; a receita por CCU varia mais de dez vezes conforme a loja (relato anônimo de jogo com 500 a 1.000 de CCU rendendo 1.000 a 1.250 Robux por dia só com passes [R], contra o Spinner Dye); e os casos têm vida curta sem equipe para atualizar.

### Anatomia de sucessos e quedas

Ciclos descritos por mim como designer; o que não tem marca de fonte é [M].

| Jogo | 30 segundos | 5 minutos | Sessão e retorno | Outros jogadores | Compras | Primeiro minuto | Resultado |
|---|---|---|---|---|---|---|---|
| Brookhaven (2020) | Andar, entrar em casa, pegar carro | Montar uma cena de faz de conta | Sem progressão; volta pelos amigos | São o conteúdo | Passes de casa e veículo | Nasce na cidade com gente | 362 mil, 6 anos [V] |
| Murder Mystery 2 | Fugir, deduzir ou atacar | Uma rodada inteira | Rodadas; coleção de facas | Rodada não existe sem eles | Facas, caixas | Cai numa rodada | 423 mil [V] |
| Adopt Me | Cuidar do pet | Tarefas, chocar ovo | Envelhecer pets; troca | Troca é o centro | Ovos, poções | Ganha um pet | 228 mil [V] |
| RIVALS (2024) | Um duelo de tiro | Partida 1v1 a 5v5 | Rank, contratos | Adversário e time | Só cosmético: caixas, passe [V] | Fila e duelo | 162 mil; atualização a cada ~5 semanas [V] |
| 99 Nights (2025) | Catar, bater, acender | Uma noite | Dias sobrevividos; classes | Melhor em grupo | Reviver, classes | Entra no acampamento | 194 mil, melhor retenção de 2025 [V] |
| Fisch (2024) | Lançar e ganhar a barra | Vender, comprar vara | Bestiário, clima, eventos | Visíveis, troca | Varas, sorte | Pesca em segundos | 78 mil; pico acima de 500 mil [V] |
| Dress to Impress (2023) | Vestir sob o relógio | Rodada de 6 min, desfile, voto [V] | 14 ranks | Votam em você | VIP, itens | Entra na rodada | 69 mil, -70% [V] |
| Steal a Brainrot (2025) | Comprar da esteira, correr para roubar | Defender a base, renascer | Renda offline, escudo com tempo | Roubam de você | Sorte, itens, exclusivos de evento [V] | Base e esteira à frente | 25,4 mi para 159 mil [V] |
| Steal an Egg (2026) | Roubar ovo, chocar | Subir velocidade | Evento de sábado, biomas semanais [V] | Roubo em servidor de 7 | x2 (399 e 467), pular timer [V] | Ovo à vista | 14,3 mi para 829 mil em dois meses [V] |
| Grow a Garden (2025) | Plantar, esperar, colher | Vender, comprar semente rara | Cresce offline; estoque; evento de sábado [V] | Hortas vizinhas, presente, roubo pago | Pular tempo, ovos | Planta sem tutorial | 21,6 mi para 20 mil [V] |
| Dead Rails (2025) | Atirar, catar combustível | Trecho de trem | Corrida finita | Cooperativo | Poucas | Fila e trem | 1 mi para 17,7 mil; causa não documentada [V] |
| Garden Horizons (2026) | Igual ao Grow a Garden | Igual | Igual | Igual | Passes postos depois | Igual | Mais de 1 mi para ~23 mil em 2 semanas: equipe saiu, exploit de duplicação, lag [V] |
| Escape Tsunami (2025-26) | Correr, pegar, voltar antes da onda | Melhorar velocidade | Curta | Corrida lado a lado | Multiplicadores | Corre na hora | ~5 mi para fora do top 40 [V] |
| Walmart Land | Passear | Minijogos de marca | Nada | Nada | Nada | Passeio | Centenas de CCU; fechado [R] |

O que os que duram têm e os que caem não têm:

- **A ação central é o jogo.** Duelo, rodada de dedução, noite de sobrevivência, faz de conta. Nos que caem, a ação é esperar ou repetir um clique, e o que segura é o evento da semana.
- **Outro jogador muda o meu resultado dentro do ciclo**, sem exigir amigo combinado.
- **Dependem menos do calendário.** Grow a Garden, Steal a Brainrot e Steal an Egg vivem de pico de evento de sábado, e cada queda é maior que a anterior [V, RoWatcher].
- **Operação estável.** Blue Lock Rivals e Garden Horizons caíram por equipe, bug e exploit, não por conceito [V/R]. Nenhuma nota de conceito enxerga isso.

Aviso sobre a palavra "fracasso": todos os fracassos documentados são jogos que ficaram enormes e depois caíram. Para um portfólio que quer 500 a 1.000 de CCU, o rabo de qualquer um deles seria vitória. O fracasso que importa aqui (nunca passar de 50 de CCU) é o destino de mais de 99,9% das experiências e não tem postmortem público.

---

## 3. Padrões de design

**Funcionam para retenção e gasto**

| Padrão | Jogos que mostram |
|---|---|
| Ação de 30 segundos com habilidade, variação e consequência visível | RIVALS, Fisch, Murder Mystery 2, 99 Nights |
| Primeiro minuto sem tutorial, já fazendo a ação | Grow a Garden (o criador diz que jogador "não tem tempo para tutorial") [V], Brookhaven |
| Outro jogador altera meu resultado (roubo, voto, duelo, troca) | Steal a Brainrot, Dress to Impress, RIVALS, Adopt Me |
| Coisa rara exibida e disputada | Adopt Me, Murder Mystery 2, RIVALS |
| Compra presa a um desejo que o jogo já criou | Pular timer em Steal an Egg; skin em RIVALS |
| Atualização em dia fixo com evento ao vivo | Grow a Garden, Steal an Egg [V] |
| Escopo mínimo publicado cedo e iterado | Grow a Garden (3 dias), Spinner Dye (3 a 4 dias) [V] |
| Baixar o abandono inicial e testar miniatura | Jogo do Tizzy: abandono de 21% para 15%, CCU de 2,5 mil para 4,5 mil [V] |

**Parecem bons no papel e falham**

| Padrão | Jogos que mostram |
|---|---|
| Copiar a lista de ganchos do líder (offline, estoque, evento) num clone tardio | Garden Horizons |
| Retenção só por evento com hora marcada | Grow a Garden e Steal a Brainrot: picos que desabam em uma hora (16 mi para 7,6 mi) [V] |
| Cooperativo de corrida finita sem meta entre sessões | Dead Rails |
| Jogo que só existe com servidor cheio, lançado sem público | Sem caso documentado; os que deram certo (Dress to Impress) chegaram com TikTok e streamers [V] |
| Vantagem paga que quebra a promessa do jogo | Fisch sob a DoBig [R]; queixas no Dress to Impress [V] |
| Muito conteúdo feito à mão sem equipe | Simuladores esgotam o ciclo em 5 a 10 horas [R, sem fonte primária] |
| Tema de onda sem ciclo próprio | Onda brainrot; Escape Tsunami |
| Experiência de marca sem jogo | Walmart Land |

---

## 4. Problemas do sistema de notas, por impacto na decisão

### 1. A nota não discrimina (certeza alta)

- 16 totais distintos em 28 ideias; seis ideias empatadas em 72,7.
- Parcela de nota 2 por critério: momentos compartilháveis 96%, ícone 93%, teto de gasto 89%, primeiros 3 minutos 86%, profundidade 64%.
- Nenhuma ideia tem 3 em ícone, compartilhável ou mercado. A regra "3 exige prova" torna o 3 inalcançável justamente onde a ideia é nova. O pilar de aquisição vale, na prática, 16,7 ou 20 pontos: a única variação é mercado 1 ou 2.
- 15 das 28 (54%) estão na faixa de protótipo. Um filtro que aprova metade não seleciona, numa plataforma em que 0,016% chegam a 1.000 de CCU.

Afeta todas as faixas.

### 2. Dois critérios decidem a faixa, e sobem com texto pronto (certeza alta)

"Motivo para voltar" e "compras repetíveis" somam 9,3 pontos quando sobem de 2 para 3. As dez ideias com 3 nos dois estão todas na faixa de protótipo; das doze em "revisar", nenhuma tem os dois.

As âncoras do nível 3 são receitas: "crescimento offline, estoque que renova e eventos" e "pular espera, renovar estoque". As fichas de 18/11 repetem o mesmo bloco, com os mesmos preços: "estoque que renova a cada 5 minutos, com preço à vista", evento "de hora em hora, por 10 minutos", "Renovar: 19 Robux", "Chamar o evento: 149 Robux", "15, depois 30", renda offline "até 8 horas".

- Seis ideias de 18/11 têm o bloco completo (Big Buddy, Claw Crew, Downhill Crew, Laser Vault, Sling Raiders, Spook Sweepers): as seis têm 3 nos dois critérios e estão na faixa de protótipo.
- Das outras treze de 18/11, quatro estão na faixa.
- As três de 17/11 sem o bloco (Last Bus, Storm Crew, Trust Fall) têm média 2,3 e 2,0 nesses critérios.
- As revisões fazem o mesmo: HortiGang foi de 50,0 a 71,7 e Rocket Yard de 59 a 75,3 sem uma linha de código.

Afeta: Big Buddy, Laser Vault, Sling Raiders, Nonsenseauto, Stampede Valley (72,7), Claw Crew, Downhill Crew, Spook Sweepers, Rocket Yard.

### 3. As âncoras premiam o molde que o mercado já descartou (certeza alta)

O nível 3 de retorno é o desenho do Grow a Garden, hoje com 20 mil de CCU (0,1% do pico), e do clone que desabou em duas semanas. Os jogos que duram (Brookhaven, Murder Mystery 2, RIVALS, 99 Nights) não têm estoque que renova. A "prova" aceita pelos avaliadores é por analogia entre gêneros: citam Grow a Garden para validar loja rotativa num jogo de descer ladeira. Um dos três avaliadores do Downhill Crew recusou essa analogia; os outros aceitaram.

### 4. Faltam critérios que a Parte 1 mostra serem decisivos (certeza média a alta)

- **Diversão da ação central.** Ausente (ver problema 5).
- **Dependência de servidor cheio.** A âncora de "jogar com amigos" premia com 3 o jogo que precisa de grupo. Doze ideias têm 3 ali; várias não funcionam com um jogador. Jogo novo nasce com servidor vazio.
- **Risco técnico.** Quase todo o topo depende de física com vários jogadores no servidor e no celular (carrinho com 4, torres de blocos, montes de pelúcia, corpo gigante andando). Os avaliadores apontam isso como a maior fraqueza e a nota não muda.
- **Custo de conteúdo por semana.** 100 fantasmas, 120 pelúcias, 70 formas, 5 colossos feitos à mão.
- **Taxa de base do gênero.** "Momento do mercado" é dado "de memória" em 19 das 28 fichas.
- **Viabilidade.** Está fora da nota porque "custo não prevê sucesso". Na classe de referência prevê: os casos solo foram feitos em dias. Cinco das quinze aprovadas são viabilidade C (mais de 4 semanas), fora do orçamento de 2 a 4 semanas.
- **Expressão de avatar.** Catalog Avatar Creator (60 mil) e My Avatar (17 mil) estão no top 100 [V]; nenhum critério capta isso.

**Contagem dupla:** estoque que renova pontua em retorno e em compras; coleção com troca pontua em profundidade, teto e retorno; multijogador pontua em amigos, compartilhável e no 3 de primeiros minutos. Um simulador de coleção com troca leva crédito em quatro critérios (48 pontos de peso) por uma só decisão de desenho.

### 5. Sem critério de diversão (lacuna séria; certeza alta de que existe, média sobre como medir)

A nota mede andaimes (ganchos, compras, convites) e não o que o jogador faz. O Meteor Rush foi encerrado porque o usuário achou o ciclo raso em teste, o que nenhuma âncora mede. No papel dá para avaliar três propriedades, não a sensação:

- a ação exige habilidade ou escolha?
- o resultado varia de uma tentativa para outra?
- o erro tem consequência visível, de preferência engraçada?

Isso separa "arremessar-se de estilingue" de "levar uma peça até um encaixe". O que substitui o papel é o **teste de brinquedo**: 2 a 3 dias, formas cinzas, só a ação de 30 segundos, sem loja nem progressão, jogado pelo usuário por 20 minutos no celular. Passa se ele quiser repetir sem recompensa e se a ação responder bem ao toque.

### 6. A calibração publicada é circular (certeza alta)

Um avaliador só, sabendo o resultado, com 3 dados em retrospecto (a âncora de mercado 3 é o próprio "Grow a Garden em março de 2025"), e quatro fracassos que são arquétipos. Refeita na data de lançamento, com a regra da prova aplicada a sério, a separação some (tabela na seção 6).

### 7. Público: o requisito de 16+ é fraco para a regra real (certeza alta nos fatos)

Fatos [V], da documentação e do DevForum:

- Jogo novo aparece primeiro só para usuários de 16+ com idade checada. Para chegar aos menores precisa de **250 jogadas únicas de jogadores "altamente engajados" com idade checada em 60 dias** (era 500 até 19/8/2026), verificação de identidade, 2FA e 1.000 Robux reembolsáveis ou 2 meses de Plus/Premium. Revisão expressa: 50.000 Robux (não 100.000).
- "Altamente engajado" exige tempo de conta, tempo de jogo no jogo e **compra na plataforma nos últimos 60 dias**.
- Idade entre os checados: 34% menores de 13, 37% de 13 a 17, 29% maiores de 18 (37% nos EUA). Adultos nos EUA gastam 50% ou mais que menores.
- Receita por região no 3º trimestre: EUA e Canadá 57% com ~17% dos usuários; "resto do mundo" (onde está a América Latina) 10% com ~29% dos usuários. Brasil é o segundo mercado em usuários [R, Bloomberg Línea].
- DevEx paga 0,0054 por Robux (42% a mais) no gasto elegível de adultos checados dos EUA.
- Usuários vindos de anúncio, busca, amigos ou redes **não contam** na etapa de ranking do "Recomendados"; só aceleram a consideração.
- O algoritmo passou a pesar dados por faixa de idade (carta do 3º trimestre).
- Criação livre de conteúdo por usuário e "hangouts" sociais são só para 16+. Chat é limitado a faixas de idade próximas e vem desligado nas contas Kids [V/R].
- Aparelho: o Roblox não publica. Cerca de 44% da receita passa pelas lojas da Apple e do Google.

Consequências:

- "Não afasta 16+" como sim ou não é pouco. O jogo precisa **reter adolescentes mais velhos e adultos pagantes** para sair do período de teste. Stampede Valley (tom infantil, registrado como risco na própria ficha) passa no requisito.
- A estratégia de anúncio de teto baixo gera dados nossos, mas não melhora o ranking orgânico. Não sei se jogadas vindas de anúncio contam para as 250; a página oficial ou um teste resolve.
- Português e espanhol custam pouco e fazem sentido para volume. A receita vem dos EUA; a tese de receita não deve se apoiar no Brasil.
- Paperclip to Palace (negociação) e qualquer jogo que dependa de conversa sofrem com a restrição de chat. Poster Stars e Laser Vault precisam confirmar que editor com peças prontas não é "criação livre".

Correções para `MARKET.md` e `PLAN.md`: limiar de 250 (500 está vencido); revisão expressa de 50.000; pagamentos por engajamento Premium foram encerrados em 24/7/2025 e trocados pelo Creator Rewards (5 Robux por pagante ativo por dia; 35% dos primeiros US$ 100 de usuário novo ou que voltou); Escape Tsunami aparece com pico de ~87 mil no `MARKET.md` e "perto de 5 milhões" no artigo do RoWatcher lido hoje, a conferir.

### 8. Pesos, portões e corte (certeza média)

- **Pesos 30/45/25.** A prioridade à retenção bate com a documentação: abandono, dias de jogo e tempo de jogo estão entre os quatro sinais "mais importantes". Gasto está na segunda lista. **Divergência:** o analista quer manter receita alta, porque a meta é renda e a loja muda a receita por CCU em mais de dez vezes. O designer quer reduzir, porque monetização no papel é o que mais se infla e menos prevê. Proponho reduzir o peso e mudar a pergunta.
- **Portões de 40%.** Nunca atuam: só o Meteor Rush falha um. Com quase tudo em 2, nenhum pilar fica abaixo de 40%.
- **Corte de 70.** Fica no meio do aglomerado. Mover um critério em um ponto muda a faixa de **19 das 28 ideias**: 12 das 15 aprovadas caem para "revisar" com qualquer -1 (em 11 delas, em qualquer um dos nove critérios) e 7 das 12 em "revisar" sobem com um +1. Só Downhill Crew, Spook Sweepers, Claw Crew e Rocket Yard resistem a um ponto.

### 9. Confiabilidade: alta concordância, que não prova validade (certeza alta no número)

Quinze notas às cegas, três por ideia, com o prompt de `BLIND_SCORING.md`:

| Ideia | Nota na ficha | Três notas novas | Critérios com divergência | Faixa mudou? |
|---|---|---|---|---|
| Downhill Crew | 79,3 | 75,0 / 75,0 / 79,3 | Motivo para voltar: 2, 2, 3 | Não |
| Laser Vault | 72,7 | 72,7 / 72,7 / 76,0 | Teto de gasto: 2, 2, 3 | Não |
| Colossus Climb | 70,0 | 75,0 / 74,3 / 74,3 | Motivo para voltar: 2, 3, 3; compras: 3, 2, 2 | Não |
| Poster Stars | 66,7 | 66,7 / 66,7 / 66,7 | Nenhum | Não |
| Trust Fall | 60,0 | 60,0 / 60,0 / 60,0 | Nenhum | Não |

- 41 das 45 células (ideia × critério) foram unânimes; toda divergência foi de 1 ponto; o total variou de 0 a 5 pontos; nenhuma mudança de faixa em 15.
- Ícone, compartilhável e primeiros minutos: 2 em todas as 15. A concordância vem de o critério não variar.
- As divergências caem em motivo para voltar e compras, onde o avaliador decide se o texto pronto "prova" o nível 3. Um avaliador escreveu: "o texto descreve o nível 3, mas falta a prova".
- Limites: mesmo modelo e mesmo prompt (erros correlacionados); cinco ideias; nenhuma a menos de dois pontos do corte por baixo.

### 10. Avaliador sem dados (certeza alta)

O avaliador é proibido de ler qualquer coisa além da ficha e do `CRITERIA.md`, e não recebe `MARKET.md`. O resultado é mercado igual a 1 em 19 das 28, por cautela, com a nota "de memória". Dois exemplos do que o dado mudaria: Poster Stars foi julgada sem saber que há um "My Movie" no rank 99; pescaria foi julgada sem saber que o Fish It, entrante tardio, tem 73 mil.

---

## 5. Proposta de versão 3

**Manter:** requisitos eliminatórios, nota às cegas por agente novo, previsão na ficha, selo de viabilidade como informação, ciclo de aprendizado, regra de recalibrar a cada mudança.

**Mudar o papel da nota.** Ela ordena candidatas ao teste de brinquedo. Sequência: nota v3, depois teste de brinquedo (2 a 3 dias), depois protótipo (2 a 4 semanas), depois dados.

**Escala de 0 a 4.** No papel o máximo é 3. O 4 só existe com evidência: teste nosso, ou jogo comparável nomeado **com dado da tabela de gêneros**. Isso abre o meio da escala e tira a "prova" do caminho do 3. Motivo: hoje o 3 é inalcançável em três critérios e quase tudo vira 2.

**Critérios e pesos** (nota = soma de peso × nota ÷ 4):

| # | Critério | Peso | 0 | 1 | 2 | 3 (máximo no papel) |
|---|---|---|---|---|---|---|
| 1 | Ícone e título | 8 | Não cabe numa imagem | Promessa do gênero | Promessa clara e diferente | Promessa em até 6 palavras, com verbo e um objeto inesperado, legível em miniatura |
| 2 | Gênero e momento (pela tabela, nunca de memória) | 12 | Líder caiu mais de 80% e clones recentes fracassaram | Cheio; entrantes só de rede de estúdios | Estável, com entrante novo no top 100 nos últimos 3 meses | Participação subindo e entrante novo de equipe pequena |
| 3 | Ação central | 15 | Clicar e esperar | Andar até algo e coletar | Habilidade ou escolha, com resultado previsível | Habilidade, variação e consequência visível a cada tentativa |
| 4 | Servidor vazio (mínimo de pessoas para o ciclo funcionar) | 10 | 4 ou mais | 3 | 2, ou 1 com bots descritos | 1, com ciclo completo em menos de 60 segundos |
| 5 | Motivo para voltar | 10 | Nada | Progresso salvo, ou relógios e diários presos a moeda que só compra cosmético | Uma meta que o próprio jogador escolheu e que pede outra sessão | Meta, mais algo que muda por ação de outros jogadores ou por rodízio que nos custe menos de 1 dia por semana |
| 6 | Social | 10 | Solo | Outros visíveis | Outros mudam meu resultado, sem exigir amigo | Melhor com amigos e funciona com estranhos e sozinho |
| 7 | Profundidade por custo | 10 | Fases feitas à mão, consumidas uma vez | Cada item pede um modelo novo | Conteúdo por tabela, com variações | Conteúdo vem dos jogadores, de combinação ou de habilidade |
| 8 | Desejo de gasto | 15 | Nada desejado | Lista de produtos sobre moeda que só compra cosmético | Um desejo real com compra repetível, **ou** status visível | Os dois, sem a compra pular a habilidade que é o jogo |
| 9 | Risco de execução | 10 | Sistema em que o Roblox é ruim **e** mais de 4 semanas | Um dos dois | Sistemas conhecidos, 2 a 4 semanas | Até 2 semanas reaproveitando a base (4: já construído) |

Motivo de cada mudança:

- **Saem "momentos compartilháveis" (96% de nota 2) e "teto de gasto".** O primeiro entra na "consequência visível" da ação; o segundo funde com compras em "desejo de gasto", para acabar com a contagem dupla.
- **Entram ação central, servidor vazio, profundidade por custo e risco de execução**, os quatro buracos do problema 4.
- **Pilares:** aquisição 20, jogo e retenção 55, receita 15, execução 10.
- **Regra contra texto pronto, na âncora e no prompt:** gancho com hora marcada, estoque que renova, renda offline e botão de convite não pontuam sozinhos. O avaliador escreve, em uma frase, o que o jogador quer amanhã e por quê. Sem essa frase, motivo para voltar vale no máximo 1. Produto listado sem um desejo que o ciclo crie vale no máximo 1 em desejo de gasto.

**Portões por critério, no lugar dos 40% por pilar:** gênero ≥ 1, ação ≥ 2, servidor vazio ≥ 2, execução ≥ 1. Esses atuam: barram 14 das 28 hoje. **Divergência registrada:** o portão de ação barra jogos idle, e o Grow a Garden não passaria. O analista aceitaria exceção para idle; o designer não, porque um solo não sustenta a operação de eventos que segura um idle.

**Corte:** 50 ou mais com os portões leva ao teste de brinquedo; 40 a 49,9, ou portão falhando, revisar o ponto indicado; abaixo de 40, descartar. O corte importa menos que antes porque o passo seguinte custa 3 dias. Regra prática: no máximo três testes de brinquedo por rodada, as três maiores notas.

**Teste de brinquedo (novo passo 4,5 do processo).** Só a ação de 30 segundos, formas cinzas, celular, com latência real de um servidor publicado como versão salva. Passa se: (a) o usuário joga 20 minutos e pede mais; (b) a ação funciona sozinho ou com bots; (c) nenhum travamento de física com o número planejado de jogadores. Quem passa recebe 4 em ação central.

**Nota às cegas, mudanças:**

1. O avaliador recebe um **pacote de dados**: tabela de gêneros com data, top 100 atual com CCU, três a cinco títulos reais do gênero para comparar o ícone, e as regras de público (16+ primeiro, limites de chat).
2. Sem dado para o gênero: nota 1 e a marca "sem dado", que obriga pesquisa antes de qualquer decisão. Proibido "de memória".
3. **Três avaliadores** por ideia, mediana por critério; divergência de 2 pontos reabre a ficha. Motivo: o custo é baixo e hoje as divergências caem nos critérios que decidem a faixa.
4. **Um avaliador adversário** recebe a ficha sem as seções de motivo para voltar e de monetização e pontua só ação, servidor vazio e execução. Se a ideia desaba sem esses dois blocos, ela era os blocos.
5. A cópia às cegas também remove tabelas de preço: produto entra como frase, sem valores, para não parecer plano pronto.
6. O avaliador lista afirmações de fato para conferência e separa "li no pacote" de "suponho".
7. Recalibrar sempre com as fichas reais já pontuadas, não só com os jogos famosos.

**Requisitos:** trocar "Não afasta 16+" por "O primeiro minuto e o tema seguram um jogador de 16 a 25 anos que já gasta na plataforma?". Acrescentar "Funciona sem chat livre?".

---

## 6. Calibração refeita

Notas na data de lançamento, só com o que era conhecível, com a regra da prova aplicada. "v2 publicada" é a tabela do `CRITERIA.md`. Tudo julgamento meu. Spinner Dye tem confiança baixa: só conheço o que o desenvolvedor contou.

| Jogo | Resultado real | v2 publicada | v2 na data de lançamento | v3 proposta |
|---|---|---|---|---|
| Steal a Brainrot | Pico de 25,4 mi; 159 mil hoje | 89,0 | 73,3 | 65,0 |
| RIVALS | 162 mil, estável | 89,0 | 77,3 | 63,8 |
| Escape Tsunami For Brainrots | ~5 mi; fora do top 40 em 10 meses | (não havia) | 75,0 | 61,5 |
| Fisch | 78 mil, dois anos | 77,7 | 66,7 | 59,3 |
| 99 Nights in the Forest | 194 mil | 77,3 | 69,0 | 59,3 |
| Dress to Impress | 69 mil; caiu 70% | 84,0 | 60,7 | 50,0 (portão: servidor vazio) |
| Grow a Garden | 21,6 mi; 20 mil hoje | 90,0 | 60,0 | 49,3 (portão: ação) |
| Spinner Dye (solo) | ~1.500 de média | (não havia) | 59,7 | 48,8 (portão: servidor vazio) |
| Dead Rails | 1 mi; 17,7 mil; pouca receita | 71,3 | 59,0 | 45,0 |
| Brookhaven | 362 mil, seis anos | 69,0 | 54,7 | 42,5 |
| Incremental Piece (solo com IA) | Pico de 100 CCU; ~US$ 7 mil em 6 meses | (não havia) | 50,0 (portão) | 41,3 (portão: ação) |
| Garden Horizons (clone de horta) | Mais de 1 mi; ~23 mil em 2 semanas | "clone tardio" 66,7 | **76,0** | 39,5 (portões: gênero e ação) |
| Meteor Rush (nosso) | Encerrado em teste | 42,3 | 42,3 | 32,0 |
| Walmart Land (marca) | Centenas de CCU | "marca" 14,0 | 32,3 | 15,8 |

Leitura:

- **A v2 não separa.** Na data de lançamento, o clone que desabou (76,0) e o pico passageiro (75,0) ficam acima de todos os sucessos, menos o RIVALS. Só RIVALS e Steal a Brainrot passariam de 70 entre os oito sucessos da tabela original. A separação publicada vinha dos 3 dados em retrospecto.
- **A v3 conserta o clone e o caso sem ação**, e mantém no topo os cinco que tinham ação forte. Ela **erra Grow a Garden, Brookhaven e Dress to Impress**: idle, faz de conta sem meta e jogo que precisa de servidor cheio. Os três deram certo com algo que papel não vê: momento, TikTok, equipe que comprou e escalou.
- Nenhuma nota de conceito vai prever sucesso no Roblox. A v3 é ajustada às restrições do portfólio: elimina clone, jogo inconstruível e jogo que não roda vazio, e ordena o resto para um teste barato.

---

## 7. Ideias reordenadas

Ordem dos números da v3: ícone, gênero, ação, servidor vazio, voltar, social, profundidade por custo, gasto, execução.

| # | Ideia | v3 | v2 | Portão que falha |
|---|---|---|---|---|
| 1 | HortiGang (Hot Potato Brawl) | 61,3 | 71,7 | |
| 2 | Spook Sweepers | 55,0 | 79,3 | (alerta de originalidade pendente) |
| 2 | Laser Vault | 55,0 | 72,7 | |
| 4 | Sky Haul | 53,8 | 68,3 | |
| 4 | Sling Raiders | 53,8 | 72,7 | execução |
| 6 | Splat Course | 52,0 | 64,0 | |
| 6 | Bait Buddy | 52,0 | 71,0 | |
| 8 | Big Baby, Tiny Toys | 51,3 | 66,7 | servidor vazio |
| 9 | Stampede Valley | 50,8 | 72,7 | (risco de público 16+) |
| 10 | Downhill Crew | 50,0 | 79,3 | |
| 11 | Last Bus | 49,3 | 63,3 | servidor vazio |
| 12 | Claw Crew | 48,8 | 76,0 | execução |
| 13 | Paperclip to Palace | 48,3 | 67,7 | (depende de chat) |
| 14 | Big Buddy | 46,5 | 72,7 | |
| 15 | Daily Tower | 46,3 | 56,7 | |
| 16 | Nonsenseauto | 45,8 | 72,7 | ação |
| 17 | Last Jet Flying | 45,0 | 60,0 | servidor vazio |
| 18 | Fling Fort | 44,5 | 66,0 | servidor vazio |
| 19 | Rocket Yard (One Rocket) | 43,8 | 75,3 | ação |
| 20 | Rope Rockets | 43,3 | 68,3 | |
| 21 | Shoulder Stack | 42,0 | 71,7 | servidor vazio |
| 22 | Star Garden | 40,3 | 72,7 | gênero e ação |
| 23 | Storm Crew | 39,5 | 71,0 | servidor vazio e execução |
| 23 | Colossus Climb | 39,5 | 70,0 | execução |
| 23 | Poster Stars | 39,5 | 66,7 | servidor vazio |
| 26 | Heavy Lift Co. | 38,8 | 66,7 | |
| 27 | Meteor Rush | 32,0 | 42,3 | gênero e ação |
| 28 | Trust Fall | 29,5 | 60,0 | ação e servidor vazio |

23 totais distintos em 28 (eram 16); faixa de 29,5 a 61,3.

### Leitura de designer das dez de maior nota atual

- **Downhill Crew (79,3).** Inclinar para dois lados é divertido em quatro, gritando; sozinho, com boneco de lastro, é só dirigir um carrinho. Quebra primeiro: física de veículo com quatro passageiros no servidor, com atraso no celular. Gênero: veículos e física, possível com reviravolta. Construiria só depois de um teste de brinquedo do carrinho com 2 jogadores e latência real. Superestimada.
- **Spook Sweepers (79,3).** O cabo de guerra contra o fantasma é a melhor ação do lote, no molde de pescaria que ainda aceita entrante. Quebra primeiro: 100 fantasmas, IA de fuga e troca segura, tudo de uma vez (viabilidade C), mais o alerta de semelhança com Luigi's Mansion. Construiria uma versão de 15 fantasmas, sem troca. Superestimada no total, certa em ter boa ação.
- **Claw Crew (76,0).** A garra tem apelo imediato, mas 20 minutos de tentativas de 1 minuto cansam sem variação. Quebra primeiro: montes de pelúcia com física em 6 máquinas, e a aparência de jogo de azar perto de público infantil. Gênero: coleção, evitar. Não construiria agora. Superestimada.
- **Rocket Yard, "One Rocket" (75,3).** A ação do jogador é carregar uma peça até um encaixe e acertar uma barra; o espetáculo é assistido, e a altitude sai de fórmula. Quebra primeiro: rodada de 4 minutos com espera para quem entra, e servidor com poucos jogadores vira foguete de robôs. Gênero: festa em rodadas, bom, mas este desenho não tem a ação. **É o protótipo em construção e eu pararia antes do M1** para testar em 2 dias se montar e lançar com bots diverte. A mais superestimada.
- **Big Buddy (72,7).** Mirar a catapulta na boca do monstro é bom; plantar e esperar não é. A evolução a cada 20 minutos é um gancho de curiosidade real. Quebra primeiro: 70 formas, e o esqueleto de horta num gênero em queda. Construiria só como "catapulta e monstro", sem canteiro. Superestimada.
- **Laser Vault (72,7).** Atravessar lasers é obby, ação provada, e o corredor montado pelo dono dá conteúdo sem custo nosso. Quebra primeiro: corredores injustos e a regra não escrita do que o dono faz durante a invasão; "continuar do último módulo" pago destrói a promessa de habilidade. Gênero: roubar e defender, possível com reviravolta. Construiria, sem a compra de continuar. Bem avaliada, pelos motivos errados.
- **Nonsenseauto (72,7).** Comprar da esteira e fundir é clicar e esperar; a graça é ver o híbrido, e dura enquanto houver híbrido novo. Quebra primeiro: híbridos montados por código saindo feios, e esteira de criaturas absurdas é o molde brainrot em queda. Já está no ar: medir antes de investir na fusão. Superestimada.
- **Sling Raiders (72,7).** Estilingue contra torre de blocos é ação provada fora do Roblox e ser derrubado dá motivo real para voltar. Quebra primeiro: oito torres com física no servidor e no celular (viabilidade C). Construiria só se um teste de uma torre com limite de blocos rodar liso. A nota atual está certa no ciclo e ignora o risco.
- **Stampede Valley (72,7).** Corrida com torre bamba e a decisão de guardar ou arriscar a cada 40 segundos é um bom ciclo. Quebra primeiro: precisão do deslize com latência, e o tom infantil diante do público 16+ que decide a saída do teste. Não há corredor infinito no top 100, o que pode ser espaço ou falta de demanda. Construiria o brinquedo da corrida, sem a fazenda.
- **Star Garden (72,7).** Plantar, esperar e colher num gênero cujo líder perdeu 99,9% do pico e cujo maior clone desabou. O ciclo foi confirmado no Studio, mas o gênero não. Não investiria mais: lançaria como está para colher dados, sem M3. Superestimada.

**Superestimadas pela nota atual:** Rocket Yard, Claw Crew, Star Garden, Nonsenseauto, Big Buddy, Colossus Climb, Storm Crew, Shoulder Stack, Downhill Crew.

**Subestimadas:** Splat Course (64,0; ação boa sozinho, viabilidade A), Sky Haul (68,3; ciclo solo de arriscar e voltar, do tipo que ainda coloca entrantes no top 100), Big Baby (66,7; gênero mais estável da tabela, mas só com bots), Last Bus (63,3), HortiGang (o único com ação pronta e no ar).

Das que entram no meu top dez e não estavam acima, li menos (ver limites): HortiGang, Sky Haul, Splat Course, Bait Buddy e Big Baby.

### As três que eu construiria primeiro

1. **Splat Course**, como teste de brinquedo e depois protótipo. É a mais barata, a ação funciona com um jogador, e festa em rodadas é onde um solo já chegou a 1.500 de CCU. Fraqueza assumida: retorno e gasto baixos; precisa de uma meta entre sessões antes do M2.
2. **Sky Haul.** Ciclo solo de subir, pegar e voltar antes de o combustível acabar: tensão e escolha a cada tentativa, sem depender de servidor cheio nem de física com vários jogadores.
3. **Laser Vault**, sem compra que pule o corredor. Conteúdo feito pelos jogadores, motivo de retorno real (fui roubado), gênero ainda vivo. Fazer primeiro só o editor de corredor e a travessia.

Em paralelo, sem construir nada: **medir o HortiGang e o Nonsenseauto**, que já estão no ar. São o dado real mais barato do portfólio.

---

## 8. O que só dado real responde, e o teste mais barato

| Pergunta | Teste mais barato |
|---|---|
| A ação central diverte? | Teste de brinquedo de 2 a 3 dias, 20 minutos do usuário no celular |
| A física com vários jogadores aguenta no celular? | O mesmo brinquedo publicado como versão salva, 2 a 4 aparelhos |
| A nota (v2 ou v3) prevê alguma coisa? | Registrar as duas em toda ideia e comparar com D1, sessão e abandono dos jogos lançados. Com HortiGang e Nonsenseauto já dá o primeiro ponto; com 5 jogos, uma correlação de postos |
| O ícone ganha clique? | Duas ou três miniaturas no mesmo jogo e comparar a taxa de quem joga depois de ver, no painel do Creator Hub |
| Jogadas vindas de anúncio contam para as 250 de "altamente engajados"? | Ler a página de Kids e Select e perguntar no DevForum; ou rodar um anúncio pequeno e ver o contador de elegibilidade |
| Quanto rende um jogo de 500 a 1.000 de CCU com a nossa loja? | Só lançando. Referências: ~US$ 3.800 por mês com ~1.500 de CCU (Spinner Dye) e 1.000 a 1.250 Robux por dia só com passes |
| O estoque que renova segura jogador fora de horta? | Flag A/B no primeiro jogo com loja: com e sem estoque rotativo, comparar dias de jogo |
| O tom infantil perde o público 16+ do período de teste? | Abandono em 60 e 180 segundos por faixa de idade no painel, com 200 sessões |
| Quantos jogos do nosso tipo chegam a 500 de CCU? | Contagem manual num tracker (RoMonitor ou Rolimon's) dos lançados nos últimos 90 dias por gênero. É também o que faltou na tabela de gêneros |
| Bots seguram o primeiro minuto de jogo de rodada? | HortiGang já tem bots: comparar abandono em sessões com e sem humanos |

---

## Fontes

Consultadas diretamente por mim ou pelos agentes de pesquisa em 2026-11-19. "Trecho" indica que só o resumo de busca foi lido.

- https://bloxodes.com/stats/reports/roblox-october-2026
- https://create.roblox.com/docs/discovery
- https://www.roblox.com/charts/top-trending
- https://create.roblox.com/docs/production/publishing/kids-and-select
- https://create.roblox.com/docs/production/promotion/content-maturity
- https://create.roblox.com/docs/creator-rewards
- https://create.roblox.com/docs/production/monetization/developer-exchange
- https://create.roblox.com/docs/production/monetization/roblox-plus
- https://create.roblox.com/docs/production/monetization/engagement-based-payouts
- https://create.roblox.com/docs/production/monetization/regional-pricing
- https://create.roblox.com/docs/production/monetization/paid-random-items
- https://create.roblox.com/docs/production/monetization/immersive-ads
- https://create.roblox.com/docs/production/promotion/rewarded-video-ads
- https://create.roblox.com/docs/production/analytics/analytics-dashboard
- https://create.roblox.com/docs/production/analytics/retention
- https://create.roblox.com/docs/production/analytics/engagement
- https://create.roblox.com/docs/production/analytics/monetization
- https://create.roblox.com/docs/production/analytics/get-started
- https://create.roblox.com/docs/production/earn-on-roblox
- https://create.roblox.com/docs/monetize
- https://devforum.roblox.com/t/new-publishing-requirements-evaluation-process-for-games/4573166
- https://devforum.roblox.com/t/alternate-publishing-requirements-for-roblox-kids-and-select/4630944
- https://devforum.roblox.com/t/roblox-kids-and-select-global-launch-upcoming-updates-to-eligibility-ads-manager-and-expedited-review/4685717
- https://devforum.roblox.com/t/highly-engaged-player-threshold-drops-to-250/4820164
- https://devforum.roblox.com/t/age-check-requirement-to-chat-now-live-globally/4226101 (trecho)
- https://devforum.roblox.com/t/from-0-to-2000-players-in-4-weeks-fantasy-forest-launch-post-mortem/2044257 (trecho)
- https://s27.q4cdn.com/984876518/files/content_files/Q3-2026-Earnings-Shareholder-Letter.pdf
- https://www.sec.gov/Archives/edgar/data/1315098/000162828026068253/rblx-20260930.htm
- https://www.sec.gov/Archives/edgar/data/1315098/000162828026051059/ex991-robloxq22026earnin.htm
- https://www.sec.gov/Archives/edgar/data/1315098/000131509826000024/rblx-20251231.htm
- https://about.roblox.com/newsroom/2026/04/roblox-fuels-high-fidelity-games-over-18-players-increases-qualifying-devex-rate-42
- https://about.roblox.com/newsroom/2026/04/introducing-roblox-kids-and-select-accounts (citada, não lida)
- https://about.roblox.com/newsroom/2025/06/roblox-infrastructure-supporting-record-breaking-games
- https://about.roblox.com/newsroom/2025/09/roblox-annual-economic-impact-report
- https://www.businesswire.com/news/home/20260616748440/en/ (trecho)
- https://www.nasdaq.com/press-release/roblox-requires-users-worldwide-age-check-access-chat-2026-01-07 (trecho)
- https://www.gamingamigos.com/post/roblox-q3-2026
- https://www.bloomberglinea.com.br/tech/por-que-o-brasil-se-tornou-a-prioridade-global-da-roblox-depois-dos-estados-unidos/
- https://gamedevreports.substack.com/p/newzoo-top-roblox-games-in-2025 (trecho)
- https://rowatcher.com/news/how-many-games-are-on-roblox-in-2026
- https://rowatcher.com/news/half-of-all-roblox-players-are-in-just-100-games
- https://rowatcher.com/news/one-year-on-the-charts-what-really-happens-after-a-roblox-game-goes-viral
- https://rowatcher.com/news/is-the-brainrot-trend-dying-what-ccu-data-from-three-top-games-reveals
- https://rowatcher.com/news/the-brainrot-invasion-how-absurd-meme-games-conquered-roblox-s-charts
- https://rowatcher.com/news/dress-to-impress-how-a-teen-developer-s-fashion-game-hit-9-7-billion-visits
- https://rowatcher.com/news/rivals-how-roblox-s-top-shooter-built-a-nearly-million-player-empire
- https://rowatcher.com/news/from-bedroom-to-billions-how-solo-developers-built-roblox-empires
- https://rowatcher.com/news/the-roblox-income-ladder-what-developers-really-earn
- https://rowatcher.com/games/7018190066/dead-rails/dying
- https://rowatcher.com/games/7436755782/grow-a-garden
- https://www.rotrends.com/game/10563114921/Steal-An-Egg
- https://studiokrew.com/blog/top-roblox-games-september-2026/
- https://www.ggrecon.com/articles/fastest-growing-new-roblox-games-november-2026/
- https://www.ggrecon.com/articles/roblox-daily-players-fall-q3-2026/
- https://en.wikipedia.org/wiki/Grow_a_Garden
- https://en.wikipedia.org/wiki/Steal_a_Brainrot
- https://en.wikipedia.org/wiki/List_of_Roblox_games
- https://www.dexerto.com/roblox/robloxs-top-creators-average-65-7-million-a-year-but-most-make-far-less-3408675/
- https://newsletter.gamediscover.co/p/what-grow-a-gardens-89-million-ccu
- https://naavik.co/digest/predicting-the-next-big-hits-on-roblox/
- https://freesystems.substack.com/p/the-algorithm-behind-steal-a-brainrot
- https://gameanalytics.com/blog/dead-rails-and-the-hit-makers-formula
- https://www.tubefilter.com/2025/07/14/indie-game-creators-are-making-millions-selling-their-roblox-worlds/
- https://allthings.how/garden-horizons-player-count-drop-what-happened-and-is-the-game-dead/
- https://rolearn.dev/guidance/scaling-1k-to-100k/
- https://sozai.app/transcript/2k-ccu-roblox-game-earnings/index.md
- https://sozai.app/transcript/roblox-game-earnings-lessons/
- https://sozai.app/transcript/ai-roblox-game-earned-2000000-robux/
- https://www.pocketgamer.biz/more-than-80-of-robloxs-top-games-now-use-ai-while-playgama-tracks-the-tools-developers-prefer/
- https://www.pcgamer.com/games/survival-crafting/with-a-peak-player-count-of-14-2-million-99-nights-in-the-forest-has-an-audience-other-multiplayer-games-would-kill-for-to-find-these-behemoth-playerbases-you-need-to-be-on-a-platform-like-roblox/ (trecho)
- https://pulse2.com/voldex-buying-popular-roblox-game-brookhaven/ (trecho)
- https://roonby.com/2026/02/13/is-do-big-still-developing-fisch-here-are-the-facts-so-far/ (trecho)
- https://gamedaily.biz/?p=9466 (trecho)
- https://mattqdev.github.io/blog/how-i-got-3m-visits (trecho)
- https://progameguides.com/roblox/is-blue-lock-rivals-dying-rise-of-soccer-zero-what-it-means-for-fans/ (trecho)

Arquivos do repositório lidos: `portfolio/CRITERIA.md`, `portfolio/criteria.json`, `portfolio/BLIND_SCORING.md`, `portfolio/MARKET.md`, `portfolio/PLAN.md`, `portfolio/STATE.md` (seção "Decisões"), `platform/rules.json`, `platform/server/ideas.ts`, `platform/server/blind.ts`, as 28 fichas em `portfolio/ideas/` (cabeçalhos de todas; conceito completo de dez) e as cópias em `build/blind/`.