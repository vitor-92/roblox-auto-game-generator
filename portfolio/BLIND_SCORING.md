# Nota às cegas

Como uma ficha de ideia recebe nota. Usado pelas skills `/idea-new` e `/idea-review`. O motivo: quem propõe ou revisa uma ideia tende a dar nota alta para ela. Na primeira nota às cegas do portfólio (Rocket Yard, 2026-11-17), o avaliador baixou duas notas de aquisição que o proponente tinha dado e achou o ponto fraco real do conceito.

## Passos

1. **Gerar a cópia às cegas.** Em `platform/`, rodar `npm run blind -- <id>`. O comando grava `build/blind/<id>.md` só com o conceito: sem notas, histórico de notas, decisão nem resultado. Não monte a cópia à mão.
2. **Lançar um agente novo** (ferramenta Agent, tipo `general-purpose`), um por ideia, com o prompt abaixo. O agente não pode ser um fork desta conversa nem receber sua opinião, suas notas ou o que você espera.
3. **Aplicar as notas dele** em `scores:` na ficha. Elas valem, mesmo que você discorde.
4. **Registrar em "Notas"** a tabela: critério, nota do proponente (se houver), nota às cegas e a justificativa do avaliador em uma linha. Se um critério diferir em 2 pontos ou mais, dizer isso; vale a menor das duas até haver prova.
5. **Conferir afirmações de fato.** Se o avaliador citar um jogo ou dado que você não consegue confirmar, escrever na ficha que não foi confirmado.
6. **Conferir a conta.** Em `platform/`, `npm test`; a nota e a faixa aparecem na plataforma (aba Ideias).

## Prompt do avaliador

Troque `<CAMINHO>` pelo caminho que o comando imprimiu.

```text
You are an independent evaluator of a Roblox game concept. Score it strictly; you have no stake in it and nobody's opinion of it is known to you.

Read two files:
1. The concept: <CAMINHO>
2. The scoring rules: portfolio/CRITERIA.md — use the sections "Nota: três pilares, nove critérios", "Âncoras de nota" and the calibration table (to see how real games were scored). Do NOT read any other file in the repository, in particular nothing under portfolio/ideas/ or games/.

Give each of the nine criteria a score from 0 to 3 using the anchor table literally. Rules:
- Score the concept as written, not what it could become. Features described as "depois" or after launch do not count.
- A 3 requires proof: the anchor's level is met AND a comparable Roblox game working today shows the pattern works (name it). If unsure between two levels, choose the lower.
- Judge against the current Roblox market as best you know it; say so when you are unsure.

Return exactly, in Portuguese (Brazil):
- A table with the nine criteria in this order and ids: icon, shareable, market, firstMinutes, comeBack, friends, depth, repeatable, ceiling: score and a one-line justification citing the anchor level, and for any 3 the proof.
- Then two or three sentences on the biggest weaknesses of the concept.
Do not edit any file.
```
