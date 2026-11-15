# Rocket Yard

Tycoon de programa espacial: o jogador monta um foguete, lança, e a altitude alcançada vira dinheiro para peças melhores e para uma fábrica que rende sozinha. Regras comuns de monetização, métricas e base de código estão em `portfolio/PLAN.md`.

## Conceito

Tycoons costumam ser passivos: comprar, esperar, comprar. Aqui o dinheiro principal vem de uma ação com resultado variável e visível para todos, o lançamento. Cada lançamento é uma tentativa curta de bater o próprio recorde, com um momento de habilidade no meio, e o servidor inteiro vê o foguete subir.

Sessão-alvo: 15 a 25 minutos. É o jogo de maior escopo do portfólio e o último a ser construído.

## Ciclo principal

1. Montar o foguete no terreno próprio, escolhendo peças em quatro encaixes.
2. Lançar. O voo dura de 20 a 60 segundos.
3. Durante o voo, acertar o momento de separar os estágios para ganhar bônus de altitude.
4. Receber dinheiro e pontos de ciência conforme a altitude.
5. Comprar peças melhores e máquinas para a fábrica.
6. Passar por marcos de altitude que liberam novos níveis de peças.

O primeiro lançamento deve acontecer em menos de 45 segundos de jogo, com um foguete inicial já montado.

## Sistemas

### Terrenos

De seis a oito terrenos por servidor, um por jogador, dispostos em círculo ao redor de uma praça com o placar de recordes. Cada terreno tem plataforma de lançamento, oficina e fábrica.

### Foguete

| Encaixe | Atributo principal |
|---|---|
| Motor | Empuxo |
| Tanque | Combustível |
| Ponta | Arrasto |
| Propulsores laterais | Empuxo inicial e número de estágios |

Dez níveis por encaixe no lançamento. A aparência do foguete muda a cada peça, feita de formas simples, para o progresso ser visível aos outros jogadores.

### Voo

- A altitude é calculada no servidor por uma fórmula sobre os atributos do foguete, sem depender do motor de física. Resultado previsível, barato e impossível de falsificar pelo cliente.
- Momento de habilidade: uma barra de tempo em cada separação de estágio. Acerto perfeito soma até 30% de altitude. O servidor valida o instante do toque.
- A câmera acompanha o foguete; o cenário muda por camada (céu, estratosfera, espaço, Lua).
- Os outros jogadores veem a subida e recebem aviso quando alguém bate o recorde do servidor.

### Marcos de altitude

Sequência de metas (10 km, 50 km, 100 km, órbita, Lua, Marte e além). Cada marco libera um nível de peças, um enfeite para o terreno e um título. Dá objetivo claro em todo momento do jogo.

### Fábrica

Máquinas que rendem dinheiro por segundo, compradas com dinheiro e melhoradas com pontos de ciência. Serve de renda de base entre lançamentos e de renda fora do jogo, limitada a quatro horas de ausência.

### Novo programa (renascimento)

Ao atingir o último marco disponível, o jogador pode recomeçar com um multiplicador permanente de dinheiro e uma linha nova de peças.

### Balanceamento

Tudo o que é número fica em tabelas de configuração. Antes de implementar, um script simula um jogador do início ao último marco para conferir o tempo entre marcos. Meta: primeiros três marcos em 10 minutos, primeiro renascimento entre 2 e 3 horas de jogo acumulado.

## Monetização

| Produto | Tipo | Preço (Robux) | Observação |
|---|---|---|---|
| Dinheiro em dobro | Game pass | 299 | |
| Lançamento automático | Game pass | 249 | Relança sozinho com acerto médio na separação |
| Renda ausente de 12 horas | Game pass | 149 | Padrão é de 4 horas |
| Fábrica ampliada | Game pass | 199 | Dois espaços extras para máquinas |
| Plataforma VIP | Game pass | 399 | Plataforma dourada, etiqueta, rastro exclusivo |
| Combustível premium | Produto | 39 | Próximos cinco lançamentos com 50% a mais de altitude |
| Pacote de dinheiro | Produto | 49 / 149 / 399 | 30 minutos, 2 horas e 8 horas da renda atual |
| Impulso do servidor | Produto | 129 | Dinheiro em dobro para todos por 15 minutos, com anúncio do comprador |
| Coletar renda ausente em dobro | Produto | 29 | Oferecido na tela de retorno |
| Servidor privado | Assinatura | 100 por mês | |

Momentos de oferta: lançamento que fica a menos de 10% de um marco (combustível premium); tela de retorno com renda acumulada (coletar em dobro, renda de 12 horas); quinto lançamento manual seguido (lançamento automático).

O recorde de altitude do servidor separa lançamentos com e sem combustível premium, para a compra não decidir o placar.

## Telemetria

- **Funil**: entrou, primeiro lançamento, primeira peça comprada, primeira máquina, marco 1, marco 3, primeiro renascimento.
- **Ritmo**: tempo entre marcos, comparado com a simulação.
- **Voo**: taxa de acerto na separação de estágios, lançamentos por sessão, abandono durante o voo.
- **Economia**: dinheiro por fonte (lançamento, fábrica, ausência), ofertas exibidas e compras por momento de oferta.

## Dados salvos

Perfil: dinheiro, pontos de ciência, peças possuídas e equipadas, máquinas da fábrica, maior altitude, marcos atingidos, número de renascimentos, hora da última saída, compras registradas. DataStore prefixado `rocketyard_v1`.

## Estrutura de código

- `src/shared/Config/`: tabelas de peças, máquinas e marcos.
- `src/shared/FlightModel.luau`: fórmula de altitude, usada pelo servidor e pela simulação.
- `src/server/PlotService`: atribuição e montagem dos terrenos.
- `src/server/LaunchService`: voo, validação da separação, recompensa.
- `src/server/FactoryService`, `MilestoneService`, `PrestigeService`, `ShopService`.
- `src/client/`: oficina, HUD de voo com a barra de separação, câmera, efeitos, loja.
- `tools/economy-sim`: simulação de progressão fora do Roblox.

## Marcos

- **M1**: um terreno, foguete inicial, lançamento com fórmula de altitude, recompensa, três níveis de motor. Critério: lançar, comprar, lançar mais alto.
- **M2**: quatro encaixes com dez níveis, separação de estágios, fábrica, marcos de altitude, salvamento, simulação validada.
- **M3**: vários terrenos por servidor, placar, renda ausente, renascimento, todos os produtos e passes, telemetria completa.
- **M4**: interface para celular, efeitos de lançamento e sons, camadas de cenário, tutorial, ícone e miniaturas. Lançamento.
- **Depois**: destinos novos, missões diárias, lançamentos cooperativos entre jogadores.

## Riscos

- **Escopo grande.** Mitigação: construído por último, reaproveitando a base e as lições dos outros dois.
- **Economia difícil de equilibrar.** Mitigação: simulação antes do código e valores em tabelas ajustáveis.
- **Voo repetitivo depois de muitos lançamentos.** Mitigação: separação de estágios como elemento de habilidade, mudança de cenário por marco e lançamento automático para quem prefere gerenciar.
- **Espetáculo depende de efeitos visuais.** Mitigação: partículas, luz e câmera, que não exigem modelos feitos à mão.
