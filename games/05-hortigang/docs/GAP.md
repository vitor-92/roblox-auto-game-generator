# HortiGang — o que falta trazer do original

Comparação de 2026-11-17 entre o port (feito a partir do commit `0bec9c2`, PR #44, do repositório `mobish/repositories/mobishgames`) e o `origin/main` do original (`ec0ddb5`, PR #64). São 20 PRs; aqui está cada um, o que vira no Roblox e a ordem sugerida. Tamanho é o do PR original (linhas adicionadas), para dar ideia do esforço.

## Heróis (2026-11-17)

| PR | O que é | Status |
|---|---|---|
| #46 | 4 robôs agrícolas: Enfardadeira, Irrigador, Colheitadeira, Semeadeira, com skins | feito, no ar na versão 14 |
| #61, #62, #63 | Facção Bichos: os robôs viram Galinha, Porco e Bode | **não trazer**: decisão do usuário, sem animais num jogo de briga (a skin do gato também saiu) |

## Falta trazer

| Ordem | PR | O que é | No Roblox | Tamanho |
|---|---|---|---|---|
| 1 | #59 | Curva de nível mais íngreme: 6 + 2·N + N²/4 tokens | Igual. Sem jogadores ainda, então não há save antigo a migrar | ~30 |
| 2 | #52 | O time que perde leva metade do caixote | Igual | ~44 |
| 3 | #56 | Botão "Primeira vez?" sai do Início depois de 3 partidas; tutorial fica nas configurações | Igual | ~11 |
| 4 | #49 | Missões diárias e semanais, XP de temporada, trilha grátis do Passe da Colheita, tela Temporada | Igual, com virada à meia-noite UTC (o original usa Brasília; o público do Roblox é global). É o principal motivo para voltar | ~1.840 |
| 5 | #54 | Maestria por personagem: XP, 5 graus, títulos, molduras, skin dourada no Mestre, insígnia no nome | Igual | ~1.370 |
| 6 | #50 | Cosméticos: efeito de nocaute, rastro, emotes novos, moldura, título, comemoração | Igual; vendidos por Sementes Mágicas (que se compram com Robux) | ~2.910 |
| 7 | #55 | Passe da Colheita Premium: trilha premium, 2 skins exclusivas da temporada | Por 400 Sementes Mágicas, como no original. A compra direta (Stripe R$ 14,90) vira um produto em Robux "Passe desta temporada" | ~1.940 |
| 8 | #57 | Apetrechos: 8 itens com vantagem e desvantagem, só ganhos jogando, fora da ranqueada | Igual (mexe na simulação; precisa dos testes de paridade) | ~1.640 |
| 9 | #60 | Sócio da Horta: assinatura mensal (Stripe e Google Play) | Assinatura de experiência do Roblox (Creator Hub > Monetização > Assinaturas; criar é com você) | ~2.730 |
| — | #53 | Um assento por conta; recarregar no meio da partida retoma o assento | Conferir: no Roblox cada conta já entra uma vez por servidor e o port já guarda o assento de quem cai. Provavelmente nada a fazer | ~134 |
| — | #58 | Jogo inteiro em português, inglês e espanhol | O port já tem os 3 idiomas; trazer só os textos novos de cada PR acima | — |
| — | #45, #47, #51, #64 | App Android (Capacitor), versão automática, Google Play Billing, material da Play Store | Não se aplicam ao Roblox | — |
| — | #48 | Plano da fase 8 (documento) | Referência para os itens 4 a 9 | — |

## Observações

- Os itens 4 a 9 são a "fase 8" do original e coincidem com a monetização revisada da ficha `portfolio/ideas/hortigang.md` (passe, assinatura, cosméticos, nada pago que dê poder). Trazer do original é mais barato do que desenhar de novo.
- O original grava a temporada pelo mês do calendário de Brasília; no Roblox, usar UTC em tudo (temporada, dia, semana).
- Nada do original vende item aleatório por dinheiro; manter assim.
