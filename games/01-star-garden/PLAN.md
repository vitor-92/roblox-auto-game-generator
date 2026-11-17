# Star Garden

Jogo de horta e construção num terreno próprio. O jogador planta sementes estelares, elas crescem em tempo real (também com ele fora do jogo), e chuvas de meteoros mutam as plantas atingidas, multiplicando o valor. Com o que colhe e com os fragmentos de meteoro, ele constrói e decora a própria casa com blocos, móveis feitos por receitas e itens exclusivos da loja. Regras comuns de monetização, métricas e base de código estão em `portfolio/PLAN.md`.

Substitui o Meteor Rush no 01-star-garden (decisão do usuário em 2026-11-16: mineração era gênero saturado, sem motivo para voltar e sem interação social). O código de queda de meteoros, marcador de pouso, saves, telemetria e HUD é reaproveitado.

## Conceito

Três motores, cada um cobrindo uma fraqueza do anterior:

1. **Horta (gancho e retorno).** Plantas crescem com o relógio real, inclusive offline. A loja de sementes renova a cada 5 minutos com estoque raro e passageiro. O jogador sempre tem um motivo para voltar daqui a pouco.
2. **Chuva de meteoros (emoção e conversa).** Evento do servidor em horário visível. Meteoro que cai numa planta dá mutação (dourada, congelada, vazio...) que multiplica o valor. É o momento de torcida, print e vídeo. Só muta quem está online, então o evento segura o jogador.
3. **Casa (expressão e consumo de moedas).** Construir com blocos e decorar não tem teto. É onde as moedas e os materiais são gastos sem inflacionar a economia, e o que os outros jogadores visitam e curtem.

Público: 9 a 15 anos, celular primeiro. Regras entendidas em 10 segundos: planta, espera, colhe, vende, constrói.

Sessão-alvo: 12 a 20 minutos, com 3 a 6 retornos por dia.

## Mapa

- Servidor com até 10 jogadores (decisão do usuário em 2026-11-16; o valor fica no `Config` para testar 8 contra 12 por retenção e tempo de sessão). Cada um recebe um terreno ao entrar (10 terrenos ao redor de uma praça central). O terreno carrega o save do dono: horta e casa aparecem como ele deixou. O máximo de jogadores do servidor também precisa ser ajustado nas configurações do jogo no Creator Hub.
- **Praça central**: Loja de Sementes, Mercado (vende colheita), Loja de Construção (blocos básicos e ferramentas), Loja de Decoração (rotativa), relógio da próxima chuva. As lojas também abrem por botões no HUD de qualquer lugar, sem mover o personagem (decisão do usuário em 2026-11-16); a praça é ponto de encontro, não obrigação.
- **Terreno**: área de horta (começa com 12 canteiros, expansível até 60) e área de construção (lote de 64 × 64 studs, altura máxima de 48 studs), mais uma bancada de receitas.

## Ciclo principal

1. Comprar uma semente na Loja de Sementes (a primeira é grátis).
2. Plantar num canteiro do terreno.
3. Esperar crescer (a primeira planta leva 30 segundos) e colher.
4. Vender no Mercado ou guardar como material.
5. Na chuva de meteoros, ficar perto da horta: plantas atingidas ganham mutação; fragmentos de meteoro caem no terreno para coletar.
6. Gastar moedas em sementes melhores, mais canteiros, blocos e decoração; fazer móveis na bancada.

Primeira colheita em menos de 60 segundos; primeira chuva de meteoros nos primeiros 5 minutos de cada jogador (a primeira chuva do servidor começa 3 minutos depois de ele abrir).

## Sistemas

### Plantas

- 20 plantas no lançamento em seis raridades: Comum, Incomum, Rara, Épica, Lendária, Mítica. Exemplos: Cenoura Lunar, Pimenta Cometa, Algodão da Lua, Cogumelo Brilhante, Árvore Casca-Estelar, Melão Nebulosa, Lótus do Vazio, Abóbora Galáctica.
- Tempo de crescimento de 30 s (comum) a 8 h (mítica). Algumas plantas dão colheitas repetidas (árvores e arbustos rebrotam sozinhos).
- Crescimento calculado pelo relógio do servidor: `pronta em = plantada em + tempo de crescimento`. Offline conta.
- Cada colheita pode vir em tamanho maior (peso aleatório dentro de uma faixa), que aumenta o valor um pouco e alimenta o "maior abóbora do servidor".

### Mutações (chuva de meteoros)

- Chuva a cada 12 minutos, por 90 segundos, com contagem regressiva sempre visível.
- Cada terreno com dono online recebe o mesmo número de impactos. Planta atingida ganha uma mutação sorteada por peso; canteiros vizinhos têm chance menor.
- Mutações: Estelar ×2, Congelada ×3, Derretida ×4, Dourada ×6, Vazio ×12, Nebulosa ×30. Uma planta junta até 3 mutações diferentes; o multiplicador é a soma (somar em vez de multiplicar segura a inflação).
- A mutação passa para a colheita. Fruta mutada vale mais no Mercado e é ingrediente de receitas especiais.
- Planta madura atingida na chuva continua no pé até ser colhida, com efeito visual da mutação, para ser exibida a quem visitar.

### Loja de Sementes

- Estoque renova a cada 5 minutos. O sorteio usa a janela de tempo como semente, então todos os servidores mostram o mesmo estoque ao mesmo tempo (os jogadores comparam e comentam).
- Cada semente tem chance de aparecer e quantidade por jogador. Comuns quase sempre; míticas raramente. Quando uma semente rara aparece, aviso no chat do servidor.
- Os preços crescem com a raridade. As míticas devem custar algumas horas de jogo.

### Materiais

- **Da horta**: Árvore Casca-Estelar dá madeira estelar, Algodão da Lua dá fibra, Cogumelo Brilhante dá esporo luminoso, entre outros.
- **Da chuva**: fragmentos de meteoro caem no terreno e na praça (rocha espacial, ferro, cristal estelar, estilhaço do vazio). Coleta ao encostar.
- **Da Loja de Construção**: madeira, pedra e vidro comuns por moedas, para ninguém ficar travado.

### Construção

- Modo construção só no próprio terreno. Grade de 4 studs para blocos e de 1 stud para decoração, rotação de 90°, remover devolve o item.
- Formas de bloco: cubo, meio bloco, rampa, canto, placa fina. Cada forma existe em cada material desbloqueado (madeira, tábua estelar, pedra, tijolo lunar, vidro, cristal, metal, vazio...). Material define cor e textura; alguns aceitam tinta de uma paleta limitada.
- Limite inicial de 400 blocos, ampliável com moedas até 1.500. O passe "Construtor" soma mais 1.500.
- O servidor valida tudo: dentro do lote, célula livre, item no inventário, limite.
- Celular é prioridade: botões grandes para colocar, girar e remover, prévia translúcida na posição de toque, câmera orbital no modo construção.

### Receitas (bancada)

- Livro de receitas com silhuetas: uma receita aparece completa depois que o jogador possuiu todos os ingredientes ao menos uma vez. A coleção de receitas é o motor de longo prazo.
- Três tipos:
  - **Blocos**: material bruto vira blocos (2 madeira estelar → 8 tábuas estelares). Instantâneo.
  - **Móveis**: cadeira, mesa, cama, estante, luminária, vaso, cerca, janela, porta... Levam de 30 s a 30 min na bancada, com fila de 2 espaços (ampliável).
  - **Especiais**: pedem fruta mutada ou fragmento raro (Fonte Dourada pede uma fruta Dourada; Luminária Nebulosa pede um estilhaço do vazio e um esporo luminoso). Só existem por receita.
- 60 receitas no lançamento.

### Itens exclusivos da loja

- **Loja de Decoração (moedas)**: renova a cada hora com 6 itens de oferta limitada. Alguns só aparecem lá.
- **Galeria Exclusiva (Robux)**: itens que só existem por compra direta, com preço fixo e visível. Nada sorteado.
- **Temporada**: itens vendidos só durante uma semana temática; depois não voltam (ou voltam raramente). Dão valor de exibição.

### Pets interestelares

Ideia do usuário (2026-11-16). Seres de outros planetas que seguem o jogador, ajudam na horta e moram na casa.

- **Como se consegue**:
  - Ovos de meteoro, que às vezes caem no terreno durante a chuva.
  - Ovos comprados com moedas na praça.
  - Os ovos chocam com o tempo (de 5 min a 4 h, pela raridade), mais um motivo para voltar.
- **Raridades** iguais às das plantas. São 24 pets no lançamento, com variantes mutadas: um ovo atingido na chuva pode nascer Dourado, Vazio etc.
- **Bônus pequenos e por tipo**:
  - crescimento mais rápido num raio do terreno;
  - colheita automática de canteiros maduros;
  - mais impactos de meteoro na chuva;
  - preço melhor no Mercado.

  Até 3 pets equipados (5 com passe). Os bônus são somados e têm teto, para não quebrar a economia.
- **Casa**: pets não equipados ficam passeando dentro da casa. Caminha, comedouro e casinha são decoração e receitas.
- **Exibição**: o pet segue o jogador com nome e raridade; visitantes veem os pets da casa.
- **Robux**: não se vende ovo, porque seria item aleatório. Só se vendem pets específicos com preço e nome visíveis, chocar agora (escalado ao tempo restante) e o passe "Sorte de ovo" (mais chance de ovo raro na chuva).

### Social

- Visitar terrenos (andar até eles ou pelo menu), curtir a casa (uma curtida por visitante por dia), ver a maior colheita de cada um.
- Placar semanal de casas mais curtidas e da maior colheita. Itens pagos não somam pontos por si: o placar conta curtidas de outros jogadores.
- Presentear sementes e itens para amigos no servidor.
- Trocas ficam para depois do lançamento, com proteção contra golpes.

## Monetização

| Produto | Tipo | Preço (Robux) | Observação |
|---|---|---|---|
| Crescimento 2x | Game pass | 299 | Todas as plantas crescem no dobro da velocidade |
| Canteiros extras | Game pass | 199 | +20 canteiros |
| Construtor | Game pass | 249 | +1.500 blocos e 2 espaços extras na bancada |
| Sorte de mutação | Game pass | 349 | Mais impactos de meteoro no seu terreno durante a chuva |
| VIP | Game pass | 299 | +10% no Mercado, etiqueta, item de decoração exclusivo (vender de qualquer lugar já é de graça para todos desde 2026-11-16) |
| Renovar loja agora | Produto | 29 | Renova o estoque de sementes só para o comprador |
| Semente garantida | Produto | 49 a 199 | Uma semente rara específica, com nome e preço visíveis |
| Chamar chuva de meteoros | Produto | 99 | Chuva extra para o servidor inteiro, com anúncio do comprador |
| Terminar receita agora | Produto | 19 a 49 | Escalado ao tempo restante |
| Pacote de moedas | Produto | 49 / 149 / 399 | Escalado à renda atual |
| Itens da Galeria Exclusiva | Produto | 25 a 199 | Decoração que só existe na loja |
| Sorte de ovo | Game pass | 299 | Mais chance de ovo raro na chuva |
| Mais pets equipados | Game pass | 199 | De 3 para 5 |
| Pet específico | Produto | 99 a 399 | Pet com nome e raridade visíveis; nunca ovo sorteado |
| Chocar agora | Produto | 19 a 49 | Escalado ao tempo restante |
| Servidor privado | Assinatura | 100 por mês | |

Momentos de oferta: semente rara no estoque e moedas insuficientes (semente garantida, pacote de moedas); fim da chuva com mutação boa no vizinho (sorte de mutação, chamar chuva); bancada cheia (Construtor, terminar agora); limite de blocos atingido (Construtor).

Nenhum item vendido por Robux é sorteado. A sorte paga só aumenta a chance de eventos que acontecem jogando.

## Telemetria

- **Funil**: entrou, primeira semente plantada, primeira colheita, primeira venda, viu a primeira chuva, primeira mutação, primeiro bloco colocado, primeira receita feita, primeiro item de decoração colocado.
- **Retorno**: tempo entre sessões, quantos voltam dentro de 15 minutos (sinal de que renovação de loja e crescimento funcionam).
- **Eventos**: presença na chuva, saídas logo depois dela.
- **Economia**: moedas ganhas e gastas por fonte; estoque visto e comprado por raridade; blocos e itens colocados.
- **Social**: visitas, curtidas, presentes.

## Dados salvos

Perfil: moedas, canteiros (semente, hora de plantio, mutações, tamanho), inventário (sementes, frutas com mutação, materiais, blocos, móveis, decoração), construção (lista compacta de peças: id, posição na grade, rotação, cor), receitas conhecidas, fila da bancada, pets (tipo, mutação, equipado) e ovos chocando, limites comprados, curtidas, compras registradas, sequência diária. DataStore prefixado `stargarden_v1` (o universo ainda guarda dados de `meteorrush_v1`, que ficam ignorados).

A construção é serializada em texto compacto (uma peça em cerca de 12 bytes). 3.000 peças cabem com folga no limite de 4 MB por chave.

## Estrutura de código

- `src/shared/Config/`: plantas, mutações, loja, materiais, formas de bloco, receitas, itens de decoração. Todo o balanceamento fica em dados.
- `src/shared/` regras puras testadas em Lune: crescimento, mutação, sorteio do estoque por janela de tempo, receitas, validação de construção na grade, serialização da casa.
- `src/server/`: `PlotService` (terrenos e dono), `GardenService` (plantar, crescer, colher), `ShowerService` (chuva e mutações, reaproveita a queda do Meteor Rush), `ShopService`, `MarketService`, `CraftService`, `BuildService`, `PetService`, `SocialService`, `Products`.
- `src/client/`: HUD, lojas, modo construção, livro de receitas, efeitos de mutação.
- `tools/economy-sim`: simulação de renda por hora e tempo até cada raridade de semente.

## Marcos

- **M1 (horta e chuva)**: terrenos, plantar, crescer, colher, vender, Loja de Sementes com renovação, chuva de meteoros com mutações. Sem casa ainda. Critério: dá vontade de ficar até a próxima chuva e de voltar quando a loja renovar.
- **M2 (salvar e construir)**: salvamento com crescimento offline, modo construção com blocos e materiais básicos, materiais da horta e da chuva, bancada com as primeiras 20 receitas, expansão de canteiros, simulação de economia.
- **M3 (loja, pets e social)**: pets interestelares (ovos de meteoro e de moedas, chocar, seguir, bônus, morar na casa), Loja de Decoração rotativa, Galeria Exclusiva, todos os passes e produtos, visitas e curtidas, placares, recompensa diária, 60 receitas, telemetria completa.
- **M4 (polimento)**: construção no celular afinada, efeitos e sons, tutorial guiado, ícone e miniaturas. Lançamento.
- **Depois**: plantas novas a cada duas semanas, temporadas de decoração, concursos de casa, trocas.
- **Backlog de ideias** (propostas em 2026-11-16, sem decisão do usuário; avaliar com dados): clima extra (aurora acelera crescimento, eclipse só brota mítica), pedidos de vizinhos alienígenas, maior colheita exposta num pedestal na praça, concurso semanal de casa com tema, permissão para amigo construir no terreno, expedições de pets.

## Riscos

- **Construção no celular é difícil de fazer bem.** Mitigação: M1 valida o gancho sem casa; construção entra no M2 com grade grossa e poucos botões, testada no celular antes do M3.
- **Escopo grande.** Mitigação: cada marco é jogável sozinho e pode ser lançado; se o M1 não segurar jogadores, o conceito é revisto antes de investir na casa.
- **Gênero de horta está em alta e cheio de cópias.** Mitigação: diferencial visível no ícone e no primeiro minuto (meteoro caindo na horta e mudando a planta) e a casa como camada que os concorrentes de horta não têm.
- **Inflação de moedas** com plantas offline. Mitigação: simulação antes de implementar, multiplicadores de mutação somados, decoração e blocos como consumo sem teto.
- **Desempenho**: 10 casas grandes no mesmo servidor (até cerca de 30 mil peças). Mitigação: limite de peças, casas de quem está longe com menos detalhe.
