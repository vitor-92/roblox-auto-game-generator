# Bait Buddy — plano

Pescaria em dupla: um jogador segura a vara e o outro é a isca. Conceito, notas e testes em `portfolio/ideas/bait-buddy.md`; regras comuns em `portfolio/PLAN.md`. Escolhida pelo usuário em 2026-11-19, depois de passar nos dois testes de brinquedo (`toys/bait-buddy/`, `toys/bait-buddy-duo/`).

- Chave do jogo: `baitbuddy`. DataStores: `baitbuddy_v1` (jogadores), `baitbuddy_metrics_v1`, `baitbuddy_king_<ponto>_v1` (placar semanal).
- Público de validação: 16+ (ver "Obstáculos" no plano do portfólio).

## Como funciona (código)

| Módulo | O que faz |
|---|---|
| `src/shared/Fishing.luau` | Regras puras da pescaria: nado, fisgada, cabo de guerra, engolir e cuspir, pontos de pesca (`SPOTS`), tubarão, espécies e peixe de revanche |
| `src/shared/Bots.luau` | Robô da vara e robô da isca (o parceiro de quem joga sozinho) |
| `src/shared/Session.luau` | Uma dupla no servidor: dois assentos, robô no assento vazio, troca de papel e de ponto, agarrão com compensação de atraso, tolerância de linha pelo ping de quem segura a vara |
| `src/shared/Net.luau` | Foto da sessão em buffer, 20 por segundo |
| `src/shared/Species.luau` | As 24 espécies (nome, cor, formato) |
| `src/shared/Progress.luau` | Álbum, pontos abertos, peixe que escapou, recorde por ponto (salvo em `PlayerData`) |
| `src/server/Main.server.luau` | Sessões, entrada pela rede, progresso, recordes, telemetria |
| `src/client/Main.client.luau` | Cena vista de lado, HUD, controles de toque, previsão do nado da isca |

Testes: `tests/BaitBuddy.spec.luau` (no `lune run tests/run`); equilíbrio por ponto em `lune run toys/bait-buddy/run.spec`.

## Marcos

### M1 — jogo jogável (2026-11-19, feito)

- Pescaria em dupla no servidor, robô no lugar vazio, JOIN/LEAVE/SWAP.
- Três pontos: Píer, Recife (abre com 5 espécies do píer, "Reef Line"), Abismo (abre com 5 do recife, "Abyss Suit"); tubarão, avisos e blefes nos pontos difíceis.
- 24 espécies e brilhantes, álbum salvo, recorde pessoal por ponto, recorde do servidor, placar semanal global enviado (ainda não mostrado).
- Peixe que escapou (grande, enorme ou brilhante) volta na próxima sessão com o anzol na boca.
- Telemetria: `fish_caught` (com kg), por tamanho e em dupla, `fish_lost_<motivo>`, `duo_join`, `spot_<id>`, `spot_opened_<id>`, `revenge_caught`; onboarding `first_hook`, `first_catch`, `five_catches`.

### M2 — loja e exibição

- Produtos: Revanche agora (15), trajes de isca (49 a 199), cor de linha e boia (25 a 49), molduras do aquário e placa (25 a 99). Criar pela Open Cloud, passar por `Monetization` (um `ProcessReceipt`), nada que mude tensão, fôlego, fisgada ou tubarão.
- Aquário de casa à vista de quem visita; placa do rei do ponto com o placar global.
- Isca com a cabeça do avatar do jogador.
- Convites: "chamar amigo para ser a isca" e "revanche: agora você é a isca".

### M3 — lançamento para teste

- Traduções PT e ES, ícone e miniaturas, configuração de idade e questionário (usuário), anúncio de teto baixo com aprovação.
- Critério de seguir: os da tabela do plano do portfólio, com 14 dias e 200 sessões.

## Riscos

- O cabo de guerra depende da compensação de atraso: sem ela, quebra com o ping de um celular (medido no `toys/bait-buddy-duo/run.spec`).
- Equilíbrio dos pontos foi medido com robôs, não com pessoas.
- Arte em formas simples; ícone e miniaturas precisam de arte melhor antes do anúncio.
