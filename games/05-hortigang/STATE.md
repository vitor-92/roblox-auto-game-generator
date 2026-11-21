# HortiGang — estado

Marco atual: **fase 6, polimento** (fases 1 a 5 feitas: sim, servidor, partida e menus). Plano em `docs/PLANO.md`; regras de port em `docs/PORTING.md`; notas de desenvolvimento em `CLAUDE.md` desta pasta. O design do jogo é o `docs/game-design.md` do repositório original (`mobish/repositories/mobishgames`).

Trazido do repositório `hortigang` em 2026-11-17 (ele não tinha nenhum commit). Este jogo não usa a base compartilhada (`shared/`): tem simulação, rede, perfis e produtos próprios, testes próprios em `tests/` e publicação por `node scripts/cloud.mjs`.

## Tarefas

- [x] Fase 1: fundação (Rojo, Lune, Open Cloud, núcleo da sim, Scene3)
- [x] Fase 2: simulação portada, 271 testes no Lune
- [x] Fase 3: servidor (salas, bots, matchmaking, ranqueada, caixotes, perfis, loja, ranking, produtos)
- [x] Fase 4: cliente da partida (13 personagens, 39 skins, 7 mapas, HUD, controles de PC e toque)
- [x] Fase 5: menus em português, inglês e espanhol
- [x] Fase 6: jogo aberto no Roblox em PC e celular, visual e desempenho conferidos pelo usuário (2026-11-17)
- [x] Fase 6: sons no Roblox (2026-11-17): 17 efeitos e 4 músicas enviados como assets de áudio da conta 11999386957 (`tools/audio/assets.json`), ids em `src/client/SoundAssets.luau`; versão salva 12. Áudio novo passa pela moderação do Roblox antes de tocar; conferir no Studio
- [x] Fase 6: 4 produtos de Sementes Mágicas criados no universo pelo Open Cloud em 2026-11-17 (100, 500+50, 1000+200, 2000+600 por 80, 400, 800 e 1600 Robux); o servidor os acha pelo nome
- [ ] Fase 6: ícone e miniaturas
- [x] Métricas do portfólio (2026-11-17): `src/server/Metrics.luau` grava em `hortigang_metrics_v1` no formato da base compartilhada (usa o `Core` de `shared/src/Metrics`, montado em `ServerStorage.MetricsCore`): sessões, segundos de sessão, jogadores do dia, novos, retorno D1 e D7, pico de simultâneos, Robux e compras por pacote, erros de script, e o funil de partida (`match_<modo>`, `match_training`, `match_tutorial`, `match_end`, `match_win`, `ranked_<resultado>`), contado pelas mensagens que o servidor manda. Campos novos no `meta` do perfil: `firstDay` e `metricsDay`; perfis anteriores contam como legado (jogador do dia, mas não novo nem D1/D7). Nada é gravado a partir do Studio. Teste: `lune run tests/server/metrics`. `gameKey` = `hortigang`. Publicado como versão salva 11
- [x] Fase 7, parte 1: versão 13 publicada ao vivo em 2026-11-17, com autorização do usuário (antes, todos os módulos do servidor carregaram sem erro num servidor real na nuvem). Modo padrão da tela inicial: Guerra de Comida
- [x] Heróis novos do original (2026-11-17): os 4 robôs agrícolas do PR #46 (Enfardadeira, Irrigador, Colheitadeira, Semeadeira) com 12 skins, kits, IA de bot, projéteis, zona de chuva, efeitos e testes (305 testes da sim). A facção Bichos do original (#61 a #63) ficou de fora por decisão do usuário: nada de animais num jogo de briga. Pelo mesmo motivo a skin Carona do Gato virou Faxina Disco (`vacuum-disco`). Versão 14 no ar. Lista do resto que falta trazer em `docs/GAP.md`
- [x] Visual novo (2026-11-17, versão 16 no ar): os 17 heróis, todas as skins e as unidades da Colheita refeitos no estilo "boneco de blocos" da arte dos anúncios (`assets/ads/final`), com regras em `docs/ART-STYLE.md` e peças comuns em `Models/parts.luau`; menos peças que antes (40 a 144 por modelo). Sem animais no jogo (decisão do usuário: briga contra animal é violência contra animal): Minhoca, Corvo e Lesma Rainha da Colheita viraram Mato Bravo, Espantalhinho e Espantalho Rei (ids internos iguais); a skin Ovelha Clonada virou Clone Dourado (`cloner-gold`); papagaio, corvo do espantalho e minhocas do chão saíram. Pacotes de Sementes Mágicas por Robux criados no universo (100, 500+50, 1000+200, 2000+600 por 80, 400, 800, 1600 Robux)
- [x] Bots médios levemente mais fáceis (2026-11-18, versão 17 no ar): erro máximo de mira aumentado de 0,15 para 0,20 radiano; frequência de ataque, supers, movimentação e decisões de objetivo preservadas. Validação: 305 testes da sim, cenários dos 7 modos, métricas e sintaxe passaram; Selene sem erros (avisos preexistentes)
- [x] Fase 7, parte 2: universo aberto ao público pelo usuário em 2026-11-17, com anúncios no Roblox Ads aguardando aprovação
- [ ] Porta de entrada revisada em 2026-11-17 (`portfolio/ideas/hortigang.md`), ainda só no conceito: Batata Quente em todos contra todos com 8 jogadores e rodadas de 90 s, entrada direta na arena sem menu nem tutorial antes, cabeça e acessórios do avatar do Roblox no herói, replay em câmera lenta da última explosão, modos 3 contra 3 liberados depois da terceira rodada. Construir só depois de o usuário decidir e de o jogo atual rodar no Studio
- [ ] Monetização revisada em 2026-11-17 (`portfolio/ideas/hortigang.md`), ainda só no conceito: Passe da Horta com missões diárias e semanais, compras de fim de partida (dobrar recompensa), Adubo de Recompensa, Festa da Colheita, loja diária, cosméticos novos (emotes animados, rastros, efeitos de nocaute, poses), skins de temporada, numeradas e de rank, bônus de passe em grupo, presentes, assinatura Clube da Horta. Nada disso dá poder em combate. Construir só depois de o usuário decidir o destino do jogo

## Experimentos

Nenhum.

## Métricas

- 2026-11-17 (dia do lançamento, só o usuário jogando): 1 jogador, 4 sessões, 10,6 min de média, 2 partidas de Guerra de Comida, 0 erros. Gravação das métricas em produção confirmada. Ler todo dia com `./scripts/metrics.ps1 05-hortigang`.

## Bugs

Nenhum registrado.

## Não verificado no Studio

- O jogo inteiro: só foi testado sem Roblox (Lune e harness do servidor e do cliente).
- Sons: se tocam e com que volume (depende da moderação dos áudios).
- Execução de Luau na nuvem funciona (2026-11-17), mas num teste só de leitura nenhum remote existia: parece que os scripts do place não rodam nessa sessão. Um teste de fumaça terá de exigir os módulos à mão.
- Métricas: a gravação no DataStore só acontece num servidor real; o teste em Lune cobre a lógica com serviços falsos.
