# Rocket Yard ("One Rocket")

Jogo de festa cooperativo em rodadas: o servidor inteiro monta UM foguete com peças que cada jogador traz, todo mundo embarca nele e o voo vai até onde o trabalho em conjunto levar. Regras comuns de monetização, métricas e base de código estão em `portfolio/PLAN.md`. Conceito, nota e ressalvas do avaliador em `portfolio/ideas/rocket-yard.md` (nota às cegas 75,3 em 2026-11-17).

Nome de loja: **One Rocket**. "Rocket Yard" continua como nome interno, da pasta e do `gameKey` (`rocketyard`).

Este plano substitui o de 2026-11-14, que descrevia um tycoon com foguete individual, fábrica e bases por jogador. Nada daquele plano foi construído.

## Conceito

Nos jogos de construir veículo do Roblox, cada jogador constrói o seu. Aqui existe um foguete por servidor. O que o jogador leva para casa não é o veículo, são as peças: ele melhora a própria coleção para trazer coisa melhor para o foguete de todos.

- Público: 16+ primeiro (regra Kids e Select), liberado para todas as idades. Celular primeiro. Texto em inglês, com português e espanhol antes do lançamento.
- Servidor: até 10 jogadores.
- Sessão-alvo: 10 a 15 minutos (3 a 5 rodadas), com retorno pelas expedições e pela janela de lançamento.

## Ciclo principal: a rodada

Uma rodada dura cerca de 3 minutos e meio, e a seguinte começa logo depois, no mesmo servidor.

| Fase | Duração | O que acontece |
|---|---|---|
| Montagem | 60 s | Cada jogador pega uma peça da sua coleção na própria bancada e encaixa num dos 12 encaixes do foguete de todos. Um painel grande mostra empuxo, peso, combustível e equilíbrio mudando a cada peça |
| Embarque | 10 s | Quem trouxe peça ganha um assento nela; os outros se agarram do lado de fora |
| Voo | 45 a 75 s | O foguete sobe; a altitude é calculada no servidor. Em cada separação de estágio, quem tem assento acerta uma barra de tempo |
| Resultado | 20 s | Placar: altitude do servidor, recorde do dia, quanto cada peça e cada acerto contribuíram, ciência ganha por jogador |

Metas de tempo: primeira ação do jogador novo (encaixar uma peça ou embarcar) em menos de 20 segundos; primeiro voo completo em menos de 2 minutos.

### Entrar no meio da rodada

O avaliador apontou este ponto como o mais fraco do conceito (primeiros 3 minutos com nota 1). A regra: ninguém espera parado.

- **Chegou na montagem:** recebe as três peças iniciais e encaixa uma, com a dica "leve uma peça ao foguete".
- **Chegou no embarque ou no voo:** nasce de **carona**, já agarrado do lado de fora do foguete em voo, e ganha metade da ciência daquele voo. A dica na tela diz que na próxima rodada ele traz uma peça.
- **Chegou no resultado:** vê o placar e a montagem começa em até 20 segundos.

Não há tutorial separado: são três dicas contextuais na primeira rodada.

### Foguete sempre voa

O foguete tem um kit básico embutido (um motor, um tanque e uma ponta de nível 0), então até um jogador sozinho tem um voo. Com menos de 3 jogadores, **tripulantes robôs** ocupam assentos e encaixam peças básicas, para a montagem nunca parecer vazia.

## Sistemas

### Peças

Cinco tipos, 10 níveis cada. O visual muda a cada nível (tamanho, cor, detalhes), feito de formas simples.

| Tipo | Atributo | Encaixes no foguete |
|---|---|---|
| Motor | empuxo | 3 |
| Tanque | combustível (tempo de queima) | 3 |
| Propulsor lateral | empuxo inicial e um estágio a mais | 4 (2 de cada lado) |
| Asa | estabilidade (reduz a perda por desequilíbrio) | 1 |
| Ponta | arrasto | 1 |

- Cada jogador encaixa **uma peça por rodada** (duas com o produto "segunda peça"). A peça volta para a coleção dele no fim da rodada: nada é consumido.
- Peça nova e nível novo custam ciência. O jogador começa com um motor, um tanque e um propulsor de nível 1.
- Peças de planta rara (das expedições) têm atributo um pouco melhor e visual próprio.

### Modelo de voo

Função pura em `src/shared/FlightModel.luau`, usada pelo servidor, pelo painel da montagem e pela simulação. Sem física do motor: resultado previsível, barato e impossível de falsificar pelo cliente.

- Entrada: as peças encaixadas (tipo, nível, lado) e os acertos de separação.
- Saída: altitude final, duração do voo, momentos de cada separação, e se e quando o foguete quebra.
- **Equilíbrio:** propulsores de um lado só reduzem a altitude em até 30% e entortam o foguete visualmente; a asa reduz essa perda. Abaixo de um empuxo mínimo por peso, o foguete sobe pouco e cai.
- **Separações de estágio:** uma por grupo de propulsores, mais uma do tanque principal (de 1 a 3 por voo). Cada jogador com assento tem uma barra de tempo; o bônus de altitude é proporcional à fração que acertou junto, até +30% por separação.
- **Quebra:** quando o equilíbrio é muito ruim ou todas as separações falham, o foguete perde peças e explode no ar. É um efeito visual decidido pelo servidor a partir do modelo; os jogadores são lançados e descem de paraquedas. Ninguém perde peça.

### Sabotagem

Encaixar tudo de um lado só pode ser engraçado uma vez e irritante depois. Regras:

- O painel mostra quem encaixou cada peça e quanto ela ajuda ou atrapalha.
- **Voto para tirar:** durante a montagem, qualquer jogador pode pedir para remover uma peça; se a maioria dos presentes concordar, ela volta para o dono e o encaixe fica livre. Um pedido por jogador por rodada.
- A perda por desequilíbrio tem teto (30%) e o kit básico garante o voo, então um jogador sozinho não zera a rodada dos outros.

### Marcos de altitude

10 km, 100 km, órbita, Lua, Marte. O marco é do voo: todos a bordo quando ele é batido ganham o marco no perfil, que libera níveis de peça na loja e destinos de expedição. O cenário muda por camada (céu, estratosfera, espaço, Lua).

### Motivo para voltar

- **Expedições de sonda:** quem tem o marco de um destino manda sondas para lá (30 min, 2 h, 8 h), que correm com o jogador fora do jogo. Voltam com ciência e, com chance mostrada antes de partir, plantas de peças raras. Começa com 1 espaço de sonda.
- **Janela de lançamento:** a cada 2 horas, na hora cheia, 15 minutos em que a ciência de um destino vale o dobro, igual em todos os servidores (calculada pelo relógio, como o estoque do Star Garden).
- **Contrato do dia:** um desafio diário para o servidor ("cheguem a 80 km com só dois motores"), igual no mundo inteiro, com sequência de dias por jogador.
- **Recorde do dia:** a maior altitude de cada servidor entra num placar mundial que zera à meia-noite UTC.

### Jogar com amigos

O grupo é o ciclo: a altitude depende das peças de todos e de quantos acertam a separação juntos. Botão "Call crew" no painel da montagem abre o convite do Roblox; quem entra pelo perfil de um amigo cai no foguete dele (ver "Entrar no meio da rodada").

## Monetização

Entra no M3, depois de os dados do M2 mostrarem que o ciclo segura. Nada aleatório é vendido por Robux. O placar mundial separa voos com combustível premium.

| Produto | Tipo | Preço (Robux) | Quando aparece |
|---|---|---|---|
| Combustível premium | Produto | 39 | Na montagem: +50% de altitude para o foguete de todos neste voo, com anúncio de quem pagou |
| Consertar em voo | Produto | 15 | Quando o foguete começa a quebrar: segura por mais um estágio, para todos |
| Segunda peça | Produto | 19 | Na montagem: encaixar duas peças nesta rodada |
| Terminar expedição agora | Produto | 19 a 49 | A cada expedição, escalado ao tempo restante |
| Prolongar a janela | Produto | 49 | Mais 10 minutos de janela para o servidor inteiro |
| Pacote de ciência | Produto | 49 / 149 / 399 | Escalado ao nível das peças do jogador |
| Espaço extra de sonda | Game pass | 199 | Duas sondas ao mesmo tempo |
| Assento VIP | Game pass | 249 | Efeito próprio no lançamento e etiqueta |
| Acabamentos da Galeria | Produto | 25 a 299 | Pinturas, chamas e rastros de preço fixo |

Para exibir: acabamentos de peça em cinco raridades, vindos das expedições; a peça aparece no foguete de todos com o nome do dono.

## Telemetria

- **Funil de onboarding:** entrou, primeira ação (encaixou peça ou embarcou de carona), primeiro voo completo, segunda rodada, primeira peça melhorada, primeira expedição enviada.
- **Rodada:** jogadores por rodada, peças encaixadas, altitude, taxa de acerto nas separações, voos que quebraram, votos de remoção.
- **Entrada:** fase em que cada jogador entrou e tempo até a primeira ação (mede o ponto fraco apontado pelo avaliador).
- **Economia:** ciência ganha e gasta por fonte; depois, ofertas exibidas e compras por momento.
- Tudo pelo `Telemetry` e `Metrics` da base compartilhada, em `rocketyard_metrics_v1`.

## Dados salvos

Perfil: ciência, peças (tipo, nível, acabamento), marcos, sondas em expedição (destino, hora de partida, duração), sequência do contrato diário, maior altitude a bordo, etapa de onboarding, compras registradas. DataStore `rocketyard_v1`.

## Estrutura de código

- `src/shared/Config.luau`: peças, custos, encaixes, tempos da rodada, marcos, expedições. Todo balanceamento em dados.
- `src/shared/FlightModel.luau`: modelo de voo, puro, testado em Lune.
- `src/shared/RoundRules.luau`: fases da rodada pelo relógio do servidor, regra de entrada no meio, voto de remoção. Puro.
- `src/shared/PartsRules.luau`: custo e atributo por nível, compra e melhoria. Puro.
- `src/server/`: `RoundService` (fases, encaixes, assentos, voo, recompensa), `PadBuilder` (plataforma, bancadas, foguete montado a partir dos encaixes), `PartsService` (coleção e loja), `ExpeditionService`, `ContractService`, `Products`.
- `src/client/`: HUD da rodada (fase, tempo, painel do foguete), escolha e encaixe de peça por toque, barra de separação, câmera do voo, efeitos.
- `tools/economy-sim/rocketyard`: rodadas simuladas até cada marco.
- Reaproveita `PlayerData`, `Net`, `Telemetry`, `Metrics`, `DailyReward`, `Leaderboard`, `Monetization`, `UIKit` e `Rng` da base; do Star Garden, a lógica de tempo real e a janela global.

## Marcos

- **M1 (a rodada):** plataforma com o foguete de 12 encaixes, laço completo de montagem, embarque, voo e resultado; 3 tipos de peça (motor, tanque, propulsor) com 3 níveis, sem loja; `FlightModel` com equilíbrio, testado; assentos e câmera do voo; entrada no meio com carona; kit básico e robôs; HUD e as três dicas. Sem salvamento e sem separação de estágio. Critério: jogando com outras pessoas, dá vontade de ficar para a próxima rodada.
- **M2 (progressão e retorno):** salvamento; os 5 tipos com 10 níveis e loja por ciência; separações de estágio com acerto em grupo; quebra e explosão; voto de remoção; marcos de altitude e cenário por camada; expedições de sonda; contrato do dia; telemetria e métricas; simulação de economia; tradução para português e espanhol. No fim do M2, lançar para o público 16+ com anúncio de teto baixo (com aprovação do usuário) e medir.
- **M3 (receita e exibição):** produtos e passes, janela de lançamento, acabamentos e Galeria, recorde mundial do dia, replay do melhor momento do voo.
- **M4 (polimento):** efeitos e sons, ícone e miniaturas, ajustes pelos dados. Abrir para o público mais novo se a retenção justificar a taxa.

## Riscos

- **Servidor vazio.** Um jogo novo começa com pouca gente, e o foguete de todos vira um foguete de robôs. Mitigação: kit básico e robôs no M1; medir a retenção por tamanho de servidor desde o primeiro dia.
- **Voo repetitivo.** O voo é uma fórmula mais uma barra de tempo. Mitigação: separações em grupo e quebras no M2, marcos que mudam o cenário, contratos que mudam o objetivo; medir rodadas por sessão.
- **Sabotagem.** Mitigação: voto de remoção, teto de perda, painel mostrando quem encaixou o quê.
- **Clipes menos engraçados que o prometido,** porque a quebra é efeito e não física. Mitigação: caprichar no efeito de quebra no M2 e testar com jogadores antes de investir no replay.
- **Nada foi testado.** O M1 precisa de teste humano no Studio com mais de uma pessoa (ou com robôs) antes do M2.
