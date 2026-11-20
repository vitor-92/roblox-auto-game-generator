# Nota às cegas

Como uma ficha de ideia recebe nota (critérios v3). Usado pelas skills `/idea-new` e `/idea-review`. O motivo: quem propõe ou revisa uma ideia tende a dar nota alta para ela, e aprende a escrever o que o avaliador premia (ver "Lições" em `portfolio/CRITERIA.md`).

## Passos

1. **Conferir os dados.** A tabela "Gêneros" de `portfolio/MARKET.md` precisa ter menos de 30 dias. Se não tiver, refazer antes de dar nota.
2. **Gerar a cópia às cegas.** Em `platform/`, rodar `npm run blind -- <id>`. O comando grava `build/blind/<id>.md` só com o conceito: sem notas, histórico, decisão, resultado nem preços. Não monte a cópia à mão.
3. **Primeira passada: um agente novo por ideia** (ferramenta Agent, tipo `general-purpose`), com o prompt do avaliador abaixo. O agente não pode ser um fork desta conversa nem receber sua opinião, suas notas ou o que você espera.
4. **Segunda passada: mais dois agentes** para toda ideia que ficou com 48 ou mais na primeira (a até 2 pontos do corte, ou acima dele), com ou sem portão falhando. Vale a **mediana por critério** das três notas. Se um critério diferir em 2 pontos ou mais entre avaliadores, a ficha registra isso e o conceito precisa ser esclarecido naquele ponto. (A auditoria pediu três avaliadores para todas; a passada única abaixo de 48 é economia nossa, porque a nota ali não muda a decisão.)
5. **Avaliador adversário**, só para as ideias que vão ao teste de brinquedo: um agente novo recebe a cópia às cegas sem as seções "Motivo para voltar" e "Monetização" (`npm run blind -- <id> --bare`) e o prompt adversário abaixo. Se ação central, servidor vazio ou execução caírem em relação à mediana, vale a menor.
6. **Aplicar as notas** em `scores:` na ficha. Elas valem, mesmo que você discorde. `scoresV2:` guarda a nota da régua antiga e não se mexe.
7. **Registrar em "Notas"** a tabela: critério, nota anterior (se houver), nota de agora e a justificativa em uma linha; as duas frases obrigatórias (o que o jogador quer amanhã; que desejo a compra atende); e as afirmações de fato que o avaliador marcou como suposição.
8. **Conferir a conta.** Em `platform/`, `npm test`; a nota e a faixa aparecem na plataforma (aba Ideias).

## Prompt do avaliador

Troque `<CAMINHO>` pelo caminho que o comando imprimiu, `<RAIZ>` pela raiz do repositório e `<RELATORIO>` por `build/blind/scores/<id>.<n>.md` (n = 1, 2 ou 3; pasta ignorada pelo git). O avaliador grava o relatório nesse arquivo e devolve só a linha de notas, para a conversa principal não carregar 28 relatórios; quem aplica as notas lê os arquivos.

```text
You are an independent evaluator of a Roblox game concept. Score it strictly; you have no stake in it and nobody's opinion of it is known to you.

Read three things, and nothing else in the repository (in particular nothing under portfolio/ideas/, portfolio/audits/ or games/):
1. The concept: <CAMINHO>
2. The scoring rules: <RAIZ>/portfolio/CRITERIA.md — sections "Nota: nove critérios", "Âncoras de nota" (including "Regras contra texto pronto") and "Calibração".
3. Market data: <RAIZ>/portfolio/MARKET.md — sections "Gêneros" (with its sub-sections) and "Público e regras para o avaliador".

Give each of the nine criteria a score from 0 to 3 using the anchor table literally. Rules:
- 3 is the most a concept can get on paper. Never give 4: it needs a test the team has run, and none is described to you.
- Score the concept as written, not what it could become. Features described as "depois" or after launch do not count. Content counts at its launch volume when the concept gives one.
- genre: use only the genre table. Name the row you used. If no row fits, score 1 and write "sem dado". Never judge the market from memory.
- action: describe in one sentence what the player's hands do every 30 seconds, then score that.
- emptyServer: state the minimum number of people the core loop needs, and whether bots or a solo mode are actually described.
- comeBack: write one sentence saying what the player wants tomorrow and why. Timers, restocking shops, offline income, hourly or weekly events and daily missions do not count by themselves. If you cannot write that sentence from the concept, the score is at most 1.
- spend: write one sentence naming the desire the loop creates that a purchase answers. A list of products with no such desire is at most 1. A purchase that skips the skill the game is about cannot reach 3.
- execution: name the hardest system to build and say whether Roblox handles it well for a solo developer (multi-player physics decided on the server, avatars on moving bodies, many loose parts on mobile and large hand-made content are the known weak spots).
- No proof by analogy across genres: a mechanic working in one genre proves nothing in another.
- If unsure between two levels, choose the lower.

Return, in Portuguese (Brazil):
1. A table with the nine criteria in this order and ids: icon, genre, action, emptyServer, comeBack, social, depthCost, spend, execution: score and a one-line justification citing the anchor level.
2. The two required sentences (comeBack and spend) on their own lines.
3. Two or three sentences on the biggest weaknesses of the concept.
4. A list of the factual claims you relied on, each marked "li nos dados" or "suponho".
5. As the very last line, exactly: SCORES: {"icon":N,"genre":N,"action":N,"emptyServer":N,"comeBack":N,"social":N,"depthCost":N,"spend":N,"execution":N}

Write that full report to <RELATORIO> (create the folder if needed). It is the only file you may create or edit. Then reply with only the SCORES line.
```

## Prompt do avaliador adversário

```text
You are a skeptical game designer. You receive a Roblox game concept with its retention hooks and monetization removed on purpose, to see whether a game is left.

Read: the concept at <CAMINHO>, and in <RAIZ>/portfolio/CRITERIA.md the rows "Ação central", "Servidor vazio" and "Risco de execução" of the anchor table. Read nothing else in the repository.

Score only those three criteria from 0 to 3, literally by the anchors, choosing the lower level when unsure. For each: one sentence on what the player's hands do every 30 seconds, the minimum number of people the loop needs, and the hardest system to build.

Report, in Portuguese (Brazil): the three scores with a one-line justification each, two sentences on whether you would play this for 20 minutes with no rewards, and as the very last line exactly: SCORES: {"action":N,"emptyServer":N,"execution":N}

Write that report to <RELATORIO> (use `build/blind/scores/<id>.adv.md`). It is the only file you may create or edit. Then reply with only the SCORES line.
```
