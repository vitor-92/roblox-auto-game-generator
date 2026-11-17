# Estado do portfólio

## Foco atual

Star Garden (01-star-garden): plano fechado pelo usuário em 2026-11-16; M1 (horta e chuva) com código completo, aguardando teste no Studio. Próximo: M2 (salvar e construir). Daily Tower (02-daily-tower) tem M1 a M3 em código e espera o teste no Studio para fechar M1 e seguir ao M4. Rocket Yard (03-rocket-yard) será reavaliado com o mesmo critério do Star Garden (gancho, retorno, social) antes de começar.

Plataforma web de gestão (`platform/PLAN.md`): P1 (painel) e P2 (decisão e prompts) em código desde 2026-11-17; rodar com `npm run dev` em `platform/`. Próximo: P3 (ideias e finanças) quando houver jogos no ar. Estratégia de negócio (meta de US$ 3.000/mês, fases, regras de decisão) em `portfolio/PLAN.md`, aprovada pelo usuário em 2026-11-16.

Jogos trazidos em 2026-11-17: Nonsenseauto (04) e HortiGang (05) já estão construídos; o que fazer com cada um (lançar como está, revisar o conceito ou parar) é decisão do usuário, ver as fichas em `portfolio/ideas/`.

## Base compartilhada

- [x] `Telemetry`
- [x] `Net`: remotes com validação de argumentos e limite de taxa (não exercitado no Studio; primeiro uso real será no Daily Tower)
- [x] `PlayerData`: perfil com trava de sessão, salvamento periódico e ao sair. Lógica pura (`PlayerData/Core`) testada em Lune; carregamento, trava e salvamento reais não exercitados no Studio
- [x] `PlayerData`: recibos de compra no perfil (`hasReceipt`, `addReceipt`, limite de 200) e `isPersistent`
- [x] `Monetization`: `ProcessReceipt` único e idempotente, cache de game passes, ofertas com contexto na telemetria. Produtos e passes com `id = 0` ficam como "não criados" até o humano criar no Creator Hub. Compras reais e de teste não exercitadas no Studio
- [x] `Flags`: grupos A/B por hash FNV-1a do `UserId`, pesos, `winner` e `active`, evento de exposição na telemetria, atributo `Flag_<nome>` para o cliente
- [x] `Metrics`: agregados diários em `<game>_metrics_v1`, chave `<dia>/<shard>` (8 shards): sessões, minutos, DAU, novos, retorno D1/D7, pico de jogadores, Robux, contagem de cada evento de `Telemetry`, erros de script. Nada gravado a partir do Studio
- [x] `scripts/metrics.ps1 <slot> [-Days N]`: lê e soma os shards, calcula sessão média, D1, D7, Robux por jogador. Testado só com store vazio; leitura de dados reais ainda não exercitada
- [x] `UIKit` (em `shared/client`, `ReplicatedStorage.CommonClient`): tela com escala pelo tamanho do viewport, botão com alvo de toque mínimo, janela, card de loja, notificação e remote `Notify`. Aparência e toque não verificados no Studio nem em celular
- [x] `DailyReward`: recompensa automática ao carregar o perfil, sequência de dias, recorde, sequência perdida restaurável só no dia do retorno (produto "salvar sequência"), aviso pelo remote `Notify`
- [x] `Leaderboard`: OrderedDataStore por período (dia, semana com início na segunda UTC, sempre), só o melhor por jogador, top replicado ao cliente pelo remote `Board_<nome>`. Leitura e escrita reais não exercitadas
- [x] Testes em Lune: `lune run tests/run` (novos specs entram na lista de `tests/run.luau`)
- [ ] `Text` (em `shared/client`): textos do jogo por chave em inglês, português e espanhol, com variáveis ("+{n} ore"), escolhidos pelo idioma do jogador (`LocaleId`) e caindo para inglês. Necessário porque a LocalizationTable automática só traduz texto fixo e quase todo texto nosso tem números no meio. Pré-requisito do lançamento de qualquer jogo
- [ ] `Metrics`/`Telemetry`: contar jogadores por língua (`LocaleId`) e por país, e mostrar na plataforma, para decidir as próximas traduções com dados (`portfolio/MARKET.md`)
- [ ] `scripts/smoke.ps1 <slot>`: roda via Open Cloud Luau Execution um script que espera o servidor do jogo subir e checa instâncias, remotes e erros; entra na validação do ciclo. Bloqueado pela permissão acima

## Aguardando humano

- Criar no Creator Hub do Daily Tower (02-daily-tower), em Monetização, e me passar os ids (sem pressa: só necessário antes do lançamento):
  - Produtos de desenvolvedor: Skip Stage (25 R$), Save Streak (49), 300 Coins (49), 1000 Coins (149), 3000 Coins (399), Checkpoints Everywhere 1 day (39)
  - Game passes: VIP (249), Full Shop (149), Endless Tower Kit (199)
  - Servidores privados: ativar a 50 R$/mês
- Adicionar à chave de API (create.roblox.com/dashboard/credentials, chave `autogaming`) o sistema **luau-execution-sessions** nos 3 universes, com leitura e escrita. Permite smoke test automático: rodar o servidor do jogo na nuvem a cada ciclo e checar se tudo carrega sem erro. Testado em 2026-11-15: `rbxcloud luau execute` respondeu `http 403: permission denied`.
- Star Garden (01-star-garden), validar salvamento: no Studio, File > Experience Settings (ou Game Settings) > Security > ligar "Enable Studio Access to API Services", com o place publicado do 01-star-garden associado (ou testar num servidor real). Sem isso o Studio usa perfil descartável e nada salva. Testar: plantar, sair, voltar depois do tempo de crescimento (deve estar pronto), casa construída reaparece.
- Teste no Studio do Star Garden (01-star-garden): `rojo serve games/01-star-garden`, Play. Ver se nasce no próprio terreno, se planta (escolher semente na barra, tocar no canteiro), se cresce e colhe, se a Loja de Sementes e o Mercado abrem, e a chuva aos 3 min. Mandar o Output.
- Teste no Studio do Daily Tower (02-daily-tower): rodar `rojo serve games/02-daily-tower`, conectar o plugin Rojo num place vazio, dar Play e subir a torre. Relatar: a torre aparece? saltos parecem justos? plataforma móvel carrega o personagem? esteira empurra? plataforma que some funciona? erros no Output? M1 completo em código: deve dar para largar, ver o cronômetro no topo, passar os 4 checkpoints, voltar ao checkpoint ao cair e ver o tempo final. Esse teste fecha o M1.


- Nonsenseauto (04): dizer se o jogo já está público e se os passes e produtos já foram criados; decidir entre lançar como está ou revisar o gancho antes.
- HortiGang (05): decidir o destino (nota 50,0); se seguir, a chave de API da raiz precisa de acesso ao universo 10776791858, e o `.env` do repositório antigo não foi copiado.
- Aprovar o servidor MCP do Studio (`.mcp.json` na raiz, trazido do nonsenseauto) quando o Claude Code perguntar; ele permite testar no Studio sem copiar o Output à mão.
- Depois de conferir que está tudo aqui, apagar ou arquivar os repositórios antigos `hortigang` e `nonsenseauto` (não foram alterados).

## Bugs

Nenhum aberto.

## Decisões

- 2026-11-14: três slots, orquestração pelo Claude Code no VSCode, sem backend externo. Métricas próprias agregadas em DataStore e lidas pelo Open Cloud.
- 2026-11-15: `publish.ps1` tenta de novo em erros temporários (`409 Server is busy`, `429`, `5xx`) com esperas de 15, 45 e 90 s. O caminho de nova tentativa não foi exercitado de verdade; só o de sucesso.
- 2026-11-15: sem execução no Roblox, cada ciclo de revisão procura erros de runtime à mão. Primeiro achado: `Metrics.dayKey` usava `os.date("!%Y-%m-%d")`, formato que a documentação do Roblox não garante (diz que o parâmetro deve ser `"*t"` ou `"!*t"`); trocado por `os.date("!*t")`. Revisão independente concluída: nada impede o servidor de subir; 8 bugs de comportamento, 6 corrigidos no mesmo dia (respawn sobrescrito pelo spawn, perigos que não detectavam jogador parado, funil de corrida registrado como onboarding, moedas do último segmento, ranking na virada do dia, remote de ranking sem ouvinte), 2 registrados no estado do Daily Tower.
- 2026-11-16: segunda revisão independente (animação no cliente, loja, produtos, pulos, ofertas): 7 problemas, todos corrigidos. O grave: um exploit de teleporte permitia farmar moedas sem limite repetindo a torre. Agora corrida suspeita não paga, existe tempo mínimo de corrida calculado pela rota, e chegadas pagas têm teto diário (10). Também: `PlayerData.save` só confirma gravação real (antes, com o perfil travado em outro servidor, uma compra podia ser confirmada sem salvar), concessão de pulo não pode conceder duas vezes, laço de quedas protegido contra erro de um jogador, botões do `UIKit` com largura proporcional não crescem mais, painel de moedas abaixo da barra do Roblox, pisar no pad de largada não conta desistência.
- 2026-11-16: 01-star-garden troca Meteor Rush por Star Garden (horta estelar, chuva de meteoros que muta plantas, casa com blocos, receitas, decoração exclusiva, pets interestelares). Motivo: mineração é gênero saturado, sem motivo de retorno nem interação social; os dois testes no Studio do usuário confirmaram que o ciclo era raso. Código de queda de meteoros, saves, telemetria e HUD reaproveitado; DataStore novo `stargarden_v1`.
- 2026-11-16: primeiro bug da base compartilhada achado em teste real: `PlayerData.onLoaded` usava `BindableEvent`, que copia tabelas; ouvintes (`DailyReward`, sementes iniciais do Star Garden) alteravam uma cópia. Regra: nunca passar tabela mutável por `BindableEvent`; usar chamadas diretas.
- 2026-11-17: base de conhecimento para projetos novos (pedido do usuário): `portfolio/MARKET.md` com dados do 3º trimestre de 2026 (138 mi de usuários diários, -9% no ano; pagantes -16%; 18+ em alta e gastando mais; EUA e Canadá concentram gasto), `portfolio/CRITERIA.md` com requisitos eliminatórios e nota ponderada, fichas em `portfolio/ideas/`. Calibração: Star Garden 80,7 (protótipo), Daily Tower 60 e Rocket Yard 59 (revisar), Meteor Rush 47,3 (descartado). Rocket Yard não começa antes de revisar o conceito.
- 2026-11-17: Rocket Yard revisado (`portfolio/ideas/rocket-yard.md`): expedições de sonda com tempo real, janelas de lançamento globais a cada 2 h e contratos diários; produtos "terminar expedição agora", espaço extra de sonda, prolongar janela, pular contrato. Nota de 59 para 71,3 (faixa de protótipo). Aguarda escolha do usuário; se aprovado, atualizar `games/03-rocket-yard/PLAN.md` antes do M1.
- 2026-11-17: critérios de ideias v2 (aprovados pelo usuário): a v1 aprovava um clone tardio de horta (80) e reprovava o Brookhaven (52,7) numa calibração com 14 jogos. Agora 9 critérios em 3 pilares (aquisição 30, retenção 45, receita 25) ligados aos sinais oficiais de descoberta do Roblox, portão de 40% por pilar, viabilidade fora da nota, cortes 70 e 55, nota às cegas por agente novo e previsão registrada na ficha. Notas novas: Star Garden 72,7 (protótipo; ponto fraco: jogar com amigos), Rocket Yard 65,0 (revisar; não construir sem mecânica de grupo), Daily Tower 54,0 (lançar como está, teste barato, sem M4), Meteor Rush 42,3.
- 2026-11-17: Rocket Yard, segunda revisão (lançamento em tripulação, megafoguete do servidor, acabamentos com raridade, hangar, Galeria Exclusiva) e primeira nota às cegas por agente novo: 69,3, faixa de revisar. Amigos e teto de gasto subiram de 1 para 2, mas o avaliador baixou ícone e mercado para 1: o ponto fraco real é aquisição. Não construir ainda.
- 2026-11-17: repositório centralizado (pedido do usuário). Pastas de jogo passam a `games/<nn-nome>` (`01-star-garden`, `02-daily-tower`, `03-rocket-yard`), e esse nome é o id em `slots.json`, scripts e plataforma. Trazidos `04-nonsenseauto` (coleção idle; quase no lançamento) e `05-hortigang` (brawler 3v3; fase de polimento, nunca rodou no Roblox), copiados sem `.env`, `node_modules` e builds; os repositórios originais ficaram intactos. Os dois são autocontidos (não usam `shared/`). Notas às cegas: Nonsenseauto 61,7 (revisar; aquisição abaixo do portão), HortiGang 50,0 (descartar; receita abaixo do portão).
- 2026-11-17: HortiGang, revisão de receita a pedido do usuário (`/idea-review`): Passe da Horta de 4 semanas com missões, assinatura Clube da Horta, compras a cada partida, cosméticos de temporada, numerados e de rank, bônus de passe em grupo. Buff pago só acelera Sementes e passe; nada pago dá poder em combate. Nota às cegas de 50,0 para 67,7 (revisar); os três portões passam. Sobra a aquisição (ícone e mercado em 1). Os sistemas novos ainda não existem no código.
- 2026-11-17: HortiGang, revisão de aquisição (`/idea-review hortigang aquisição`): Batata Quente com 8 jogadores vira a porta de entrada, entrada direta na arena, cabeça do avatar no herói, replay da explosão, nome de loja "Hot Potato Brawl". Nota às cegas de 67,7 para 71,7, faixa de protótipo por 1,7; mercado continua em 1. Nada das duas revisões existe no código, e o jogo nunca rodou no Roblox. Decisão de seguir é do usuário.
- 2026-11-17: Nonsenseauto ligado às métricas do portfólio (`nonsenseauto_metrics_v1`, mesmo formato; `gameKey` definido). Leitura validada pelo Open Cloud; grava quando o código for publicado. Os passes e produtos do jogo já têm ids no código.
- 2026-11-17: Nonsenseauto, revisão de aquisição (`/idea-review`): gancho novo é a Máquina de Fusão, que mistura duas criaturas diferentes num híbrido com visual e nome próprios (1.560 combinações), com registro da primeira fusão do mundo e fusão em dupla. Nota às cegas de 61,7 para 63,3 (revisar): aquisição passou o portão, mas compras repetíveis caiu de 3 para 2. Nada disso existe no código; hoje o jogo só funde cópias iguais.
- 2026-11-17: Daily Tower, revisão de conceito (`/idea-review`): corrida do servidor com itens e armadilhas, Modo Corda em dupla, pódio com replay, Coroa do Dia. Primeira nota às cegas: 56,7 (revisar; o proponente tinha dado 54,0 ao conceito antigo). Mercado e profundidade ficaram em 1 e o ícone caiu para 1. Recomendação: não construir a revisão agora; lançar o jogo como está para colher dados e investir em ideias novas.
- 2026-11-17: idioma dos jogos (decisão do usuário): inglês como base, com traduções para português e espanhol antes do lançamento.
- Regra adotada: nada que o cliente controla (velocidade, posição) basta para pagar moedas; pagamentos sempre têm teto ou dependem de checagem no servidor.
