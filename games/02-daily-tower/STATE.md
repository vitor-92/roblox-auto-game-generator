# Daily Tower — estado

Marco atual: M1, M2 e M3 com código completo, aguardando validação no Studio (critério do M1: subir a torre do começo ao fim). M4 depende do teste e de decisões humanas. Plano em `PLAN.md`.

## Tarefas

- [x] M1: `TowerGenerator` (semente do dia para lista de segmentos e tema). Catálogo em `SegmentCatalog` com 10 tipos e 6 temas; um ano de torres testado em Lune
- [x] M1: layouts puros dos 10 tipos de segmento (`SegmentLayouts`) com validação de alcance pela física padrão do personagem; 200 sementes por tipo e dificuldade testadas em Lune
- [x] M1: `SegmentBuilder` no servidor: layouts viram peças com tema; móvel e esteira por `AssemblyLinearVelocity`, plataforma que some ao toque, barra giratória e laser intermitente com tag `Hazard`, tudo num único Heartbeat
- [x] M1: `TowerService` monta lobby com spawn, plataforma de largada, os 25 segmentos em escada (+Z e +X alternados, sem sobreposição em 60 dias testados), checkpoints com tag `Checkpoint`, topo com tag `Finish`, iluminação do tema; reconstrói à meia-noite UTC. `Main` liga `PlayerData` e `Metrics`
- [x] M1: checkpoints e cronômetro no servidor (`RaceService` + regras puras em `RaceRules`): largada na plataforma, checkpoints em ordem, chegada, volta ao checkpoint ao cair no vazio ou tocar perigo, melhor tempo do dia no perfil, corrida suspeita (velocidade impossível) não grava recorde. Estado enviado ao cliente pelo remote `RaceState`
- [x] M1: HUD mínimo da corrida: cronômetro local sincronizado pelo horário do servidor, checkpoint atual, melhor tempo do dia, avisos do servidor
- [x] M2: moedas (regras puras em `Rewards`, valores em `Config.coins`): 2 por segmento, pago uma vez por dia para não dar para farmar reiniciando; 25 por chegada, +50 na primeira do dia; contador no HUD pelo remote `Coins`. Bônus de sequência já previsto na regra, ainda com sequência 0
- [x] M2: ranking diário de tempo (`RankService`, board `dailytower_time_v1`, zera 00:00 UTC), só corridas limpas, placa no lobby com top 10 e tempo até a próxima torre
- [x] M2: `bestTime` podado para os últimos 14 dias a cada recorde (`RaceRules.pruneDays`)
- [x] M2: sequência de dias com torre concluída (regras do `DailyReward.Core`, estado em `towerStreak`), bônus de moedas até o dia 7, aviso e sequência no HUD. Corrigido: corrida suspeita não grava `bestTime`, e a próxima corrida limpa recebia de novo o bônus de primeira chegada; agora quem marca o dia é a sequência
- [x] M2: 30 tipos de segmento (20 novos em 4 lotes, só com tipos de peça já existentes), todos validados em Lune por alcance e sobreposição
- [x] M3: telemetria por segmento (`seg_done_<tipo>`, `seg_fall_<tipo>`, `seg_quit_<tipo>` nas métricas diárias) e seção `segments` no `metrics.ps1` com taxa de queda e de desistência por tipo. Agregação do script testada só com dados vazios
- [x] M3: loja de cosméticos: 16 itens (8 rastros, 8 auras) em `Cosmetics`, rotação diária de 6 por semente com ao menos um de cada tipo (um ano testado em Lune), compra e equipar validados no servidor (`ShopService`), rastro e aura aplicados no personagem, janela da loja no cliente (`ShopClient`). Gancho `ShopService.canBuyAnything` para o passe "loja completa"
- [x] M3: produtos e passes em `Config` (ids 0 até o humano criar) ligados ao `Monetization` por `Products`: pacotes de moedas 300/1000/3000, salvar sequência (sem sequência para salvar: devolve 300 moedas), VIP (moedas em dobro e rastro VIP exclusivo), loja completa (compra qualquer item, menos exclusivos), kit da torre infinita (sem efeito até a torre infinita existir)
- [x] M3: pular estágio (crédito no perfil, gasto na hora se houver corrida; botão Skip no HUD gasta crédito ou oferece o produto) e checkpoint em todo segmento por 1 dia (volta ao último pouso alcançado). Corrida que usa qualquer um vira `assisted` e fica fora do ranking e do recorde (`RaceRules.isRankable`). Pulos contados por tipo de segmento (`seg_skip_<tipo>`)
- [x] M3: momentos de oferta (parâmetros em `Config.offers`): pular após 5 quedas no mesmo segmento (uma vez por segmento por corrida; quem já tem crédito recebe lembrete), salvar sequência ao voltar com sequência quebrada (uma vez por dia, 6 s após entrar), botão VIP no resultado com as moedas que teria ganho a mais. Salvar sequência agora funciona também antes da primeira chegada do dia (`Rewards.streakSave` "bridge")
- [x] M3: torre infinita (`EndlessService`): uma por servidor, semente aleatória, construída 6 segmentos acima do jogador mais alto (máximo 150), sobe para -Z/-X e nunca cruza a torre diária; entrada por pad no lobby; queda volta ao último pouso; 2 moedas por segmento novo com teto de 100 segmentos pagos por dia; recorde pessoal no perfil; passe do kit dá velocidade 20 só nela
- [ ] M4: interface revisada no celular, efeitos e sons, tutorial de 20 s, ícone e miniaturas (depende do teste no Studio e de arte/decisões humanas)

- [ ] Antes do lançamento: traduções para português e espanhol de todo texto do jogo, pelo módulo compartilhado de textos; inglês continua o idioma base (`portfolio/MARKET.md`)
- [ ] Decisão do usuário (2026-11-17): pelos critérios v2 a nota é 54,0, um ponto abaixo da faixa de revisar (`portfolio/ideas/daily-tower.md`). Como o jogo já está construído, lançar como está para o público 16+ como teste barato de dados, sem investir no M4. Precisa antes: teste no Studio e produtos criados no Creator Hub
- [ ] Conceito revisado em 2026-11-17 (`portfolio/ideas/daily-tower.md`), só no papel: corrida do servidor com itens e armadilhas, Modo Corda, pódio com replay, coroas. Nota às cegas 56,7 (revisar). Não construir sem decisão do usuário; a recomendação é lançar o jogo atual primeiro

## Experimentos

Nenhum.

## Métricas

Sem dados; jogo ainda não publicado ao vivo.

## Bugs

- Corrigido em 2026-11-16 (achado no teste do Star Garden): `PlayerData.onLoaded` entregava uma cópia do perfil (`BindableEvent` copia tabelas), então a recompensa diária do `DailyReward` era dada numa cópia e nunca salva, e o dia nunca ficava marcado como resgatado. Agora os ouvintes recebem a tabela real.
- Baixo: zerar `AssemblyLinearVelocity` no servidor ao teleportar não afeta o personagem, que é simulado no cliente; o jogador mantém a velocidade da queda. Aceitável por ora.

## Não verificado no Studio

- Alcance dos layouts é um modelo conservador (WalkSpeed 16, JumpHeight 7.2); falta confirmar no Studio que os saltos mais difíceis são justos.
- Spinner e lasers dependem de tempo, não cobertos pelo teste de alcance.
- Animação no cliente (`MotionClient`, desde 2026-11-15): plataformas móveis, elevadores e a parte visível das barras giratórias andam em cada cliente pelo relógio do servidor; o servidor gira só um hitbox invisível com tag `Hazard`. Falta confirmar que o personagem anda junto sem tremer e que o hitbox bate com o que se vê.
- `SegmentBuilder` nunca rodou: se o personagem acompanha plataforma móvel ancorada via `AssemblyLinearVelocity`, se a esteira empurra, se o toque na plataforma que some dispara.
- Elevador (`moving` vertical) depende de o personagem subir junto com plataforma ancorada; com dois elevadores seguidos, as fases são independentes e o jogador pode ter de esperar.
- Torre infinita: construção sob demanda, pad de entrada, velocidade do kit.
- Loja: aparência dos rastros e auras, e se os cards e botões cabem na tela do celular.
