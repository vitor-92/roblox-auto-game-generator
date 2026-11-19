import { readFileSync } from "node:fs";
import { join } from "node:path";
import { describe, expect, it } from "vitest";
import { blindCopy } from "../server/blind.js";
import { decide, pickFocus, type Rules } from "../server/decision.js";
import {
  frontMatter,
  failedCriteria,
  judgeIdea,
  parseIdea,
  pillarScores,
  readCriteria,
  readIdeas,
  scoreIdea,
  withStatus,
} from "../server/ideas.js";
import { addShard, dayMetrics, emptyDay, type RawDay, shiftDay, summarize } from "../server/metrics.js";
import { ROOT, parseGameState, parsePortfolioState, readSlots } from "../server/repo.js";
import type { MetricsSummary, Slot } from "../shared/types.js";

const rules = JSON.parse(readFileSync(join(ROOT, "platform", "rules.json"), "utf8")) as Rules;

const slot = (status: Slot["status"], rounds = 0): Slot => ({
  slot: "09-test-game",
  universeId: 1,
  placeId: 1,
  status,
  game: "Test Game",
  gameKey: "testgame",
  since: null,
  rounds,
});

const summary = (overrides: Partial<MetricsSummary>): MetricsSummary => ({
  days: 7,
  players: 1000,
  sessions: 1500,
  avgSessionMinutes: 10,
  d1Retention: 0.2,
  d7Retention: 0.05,
  peakCcu: 40,
  robux: 500,
  payerRate: 0.01,
  errorsPerSession: 0.001,
  ...overrides,
});

describe("repository parsing", () => {
  it("reads tasks, bugs and milestone from a game STATE.md", () => {
    const state = parseGameState(
      [
        "# Game — estado",
        "",
        "Marco atual: **M2**.",
        "",
        "## Tarefas",
        "",
        "- [x] Done thing",
        "- [ ] Next thing: details",
        "  continued line",
        "",
        "## Bugs",
        "",
        "Nenhum aberto.",
        "",
        "- Resolvido em 2026: old bug",
        "- Real bug here",
      ].join("\n"),
    );
    expect(state.milestone).toContain("M2");
    expect(state.tasks).toHaveLength(2);
    expect(state.tasks[1]).toEqual({ done: false, text: "Next thing: details continued line" });
    expect(state.bugs).toEqual(["Real bug here"]);
  });

  it("reads focus and human tasks from portfolio STATE.md", () => {
    const state = parsePortfolioState(
      "# Estado\n\n## Foco atual\n\nStar Garden.\n\n## Aguardando humano\n\n- Create products\n- Test in Studio\n",
    );
    expect(state.focus).toBe("Star Garden.");
    expect(state.waitingOnHuman).toEqual(["Create products", "Test in Studio"]);
  });

  it("reads the real repository files", () => {
    const slots = readSlots();
    expect(slots.length).toBeGreaterThan(0);
    expect(slots[0].slot).toMatch(/^\d\d-[a-z-]+$/);
  });
});

describe("ideas and criteria", () => {
  it("parses front matter with nested maps", () => {
    const { data, body } = frontMatter("---\nid: x\nscores:\n  retention: 2\n  social: 3 # note\nok: yes\n---\n# Body\n");
    expect(data).toEqual({ id: "x", scores: { retention: 2, social: 3 }, ok: true });
    expect(body).toBe("# Body\n");
  });

  it("weights sum to 100 and every criterion is asked", () => {
    const criteria = readCriteria();
    expect(criteria.criteria.reduce((total, criterion) => total + criterion.weight, 0)).toBe(100);
    expect(criteria.thresholds.prototype).toBeGreaterThan(criteria.thresholds.review);
    const pillarIds = criteria.pillars.map((pillar) => pillar.id);
    for (const criterion of criteria.criteria) {
      expect(pillarIds).toContain(criterion.pillar);
      expect(criterion.anchors).toHaveLength((criteria.maxScore ?? 3) + 1);
    }
  });

  it("scores the real idea files the way CRITERIA.md calibrates them", () => {
    const ideas = new Map(readIdeas().map((idea) => [idea.id, idea]));
    // Meteor Rush must stay out of the top band, and for the real reason:
    // its core action is not a game (criteria v3).
    expect(ideas.get("meteor-rush")?.verdict).not.toBe("prototype");
    expect(ideas.get("meteor-rush")?.failedGates).toContain("Ação central");
    // Candidates move as their concepts are revised; only calibration games are pinned.
    const criteria = readCriteria();
    for (const idea of ideas.values()) {
      expect(idea.missingScores).toEqual([]);
      expect(idea.failedRequirements).toEqual([]);
      // On paper nothing scores above paperMax; a 4 needs evidence recorded by hand.
      for (const value of Object.values(idea.scores)) expect(value).toBeLessThanOrEqual(criteria.maxScore ?? 3);
    }
  });

  it("blocks ideas that fail a hard requirement", () => {
    const criteria = readCriteria();
    const idea = parseIdea(criteria, "x.md", "---\nid: x\nrequirements:\n  original: no\nscores:\n  comeBack: 3\n---\n");
    expect(idea.verdict).toBe("blocked");
    expect(idea.failedRequirements).toContain("original");
    expect(scoreIdea(criteria, Object.fromEntries(criteria.criteria.map((c) => [c.id, criteria.maxScore ?? 3])))).toBe(100);
    expect(scoreIdea(criteria, Object.fromEntries(criteria.criteria.map((c) => [c.id, criteria.paperMax ?? 3])))).toBe(75);
  });
});

describe("changing an idea's status", () => {
  const file = "---\nid: x\nname: X\nstatus: candidate\nscores:\n  icon: 1\n---\n\n# X\n\n## Gancho\n\nstatus: fake line in the body\n\n## Decisão\n\n2026-01-01: criada.\n";

  it("rejects with the reason recorded in the decision section", () => {
    const result = withStatus(file, "rejected", "  gênero\nsaturado  ", "2026-11-17");
    expect(frontMatter(result).data.status).toBe("rejected");
    expect(result).toContain("status: fake line in the body");
    expect(result.trimEnd().endsWith("2026-11-17: descartada pelo usuário na plataforma. Motivo: gênero saturado")).toBe(true);
    expect(result).toContain("2026-01-01: criada.");
    expect(frontMatter(result).data.scores).toEqual({ icon: 1 });
  });

  it("reactivates and creates the decision section when missing", () => {
    const bare = "---\nid: y\nstatus: rejected\n---\n\n# Y\n";
    const result = withStatus(bare, "candidate", "", "2026-11-18");
    expect(frontMatter(result).data.status).toBe("candidate");
    expect(result).toContain("## Decisão\n\n2026-11-18: reativada pelo usuário na plataforma.");
  });
});

describe("blind copy for the independent scorer", () => {
  it("keeps the concept and hides scores, history, decisions and results", () => {
    const copy = blindCopy(
      [
        "---",
        "id: x",
        "scores:",
        "  icon: 3",
        "---",
        "# Game",
        "",
        "Primeira avaliação: nota 59, fraca em tudo.",
        "",
        "## Gancho",
        "",
        "Foguetes em tripulação.",
        "",
        "## Notas",
        "",
        "- Promessa no ícone 3: ótimo.",
        "",
        "## Riscos",
        "",
        "Escopo grande.",
        "",
        "## Decisão",
        "",
        "Aprovada pelo usuário.",
      ].join("\n"),
    );
    expect(copy).toContain("Foguetes em tripulação.");
    expect(copy).toContain("Escopo grande.");
    expect(copy).not.toContain("icon: 3");
    expect(copy).not.toContain("59");
    expect(copy).not.toContain("ótimo");
    expect(copy).not.toContain("Aprovada");
  });

  it("leaves no score in any real idea file", () => {
    for (const idea of readIdeas()) {
      const source = readFileSync(join(ROOT, "portfolio", "ideas", idea.file), "utf8");
      const copy = blindCopy(source);
      expect(copy).not.toMatch(/^scores:/m);
      expect(copy).not.toMatch(/## (Notas|Decisão|Resultado)/);
    }
  });
});

describe("criterion gates (calibration cases from CRITERIA.md, v3)", () => {
  const criteria = readCriteria();
  const order = ["icon", "genre", "action", "emptyServer", "comeBack", "social", "depthCost", "spend", "execution"];
  const judge = (values: number[]) => {
    const scores = Object.fromEntries(order.map((id, index) => [id, values[index]]));
    const failed = failedCriteria(criteria, scores);
    const score = scoreIdea(criteria, scores);
    return { score, failed, verdict: judgeIdea(criteria, score, [], failed) };
  };

  it("sends a game with a strong core action to the toy test", () => {
    expect(judge([2, 2, 3, 3, 2, 2, 2, 2, 2])).toMatchObject({ score: 56.3, failed: [], verdict: "prototype" });
  });

  it("stops a late garden clone at the genre and action gates whatever its hooks", () => {
    expect(judge([1, 0, 0, 3, 3, 2, 2, 3, 3])).toMatchObject({ failed: ["Gênero e momento", "Ação central"], verdict: "review" });
  });

  it("stops a game that needs a full server", () => {
    expect(judge([3, 2, 3, 0, 2, 3, 3, 2, 2])).toMatchObject({ failed: ["Servidor vazio"], verdict: "review" });
  });

  it("stops a game one person cannot build", () => {
    expect(judge([3, 2, 3, 3, 2, 3, 2, 2, 0])).toMatchObject({ failed: ["Risco de execução"], verdict: "review" });
  });

  it("marks the pillar of a failed criterion as not passed", () => {
    const scores = Object.fromEntries(order.map((id, index) => [id, [2, 2, 1, 3, 2, 2, 2, 2, 2][index]]));
    const failedPillars = pillarScores(criteria, scores)
      .filter((pillar) => !pillar.passed)
      .map((pillar) => pillar.id);
    expect(failedPillars).toEqual(["game"]);
  });
});

describe("blind copy details", () => {
  const source = [
    "---",
    "id: x",
    "---",
    "# Game",
    "",
    "## Motivo para voltar",
    "",
    "Loja que renova.",
    "",
    "## Monetização",
    "",
    "| Produto | Tipo | Preço (Robux) | Quando aparece |",
    "|---|---|---|---|",
    "| Reviver | Produto | 15, depois 30 e 60 | Ao cair |",
    "",
    "Skins por 75 a 250 Robux.",
    "",
    "## Riscos",
    "",
    "Física.",
  ].join("\n");

  it("drops prices from the monetization section", () => {
    const copy = blindCopy(source);
    expect(copy).toContain("- Reviver: Ao cair");
    expect(copy).not.toMatch(/\b(15|30|60|75|250)\b/);
    expect(copy).not.toContain("Preço");
  });

  it("hides return hooks and monetization from the adversarial scorer", () => {
    const copy = blindCopy(source, { bare: true });
    expect(copy).not.toContain("Loja que renova");
    expect(copy).not.toContain("Reviver");
    expect(copy).toContain("Física.");
  });
});

describe("metrics math", () => {
  const day = "2026-11-10";
  const raw = new Map<string, RawDay>();
  raw.set(shiftDay(day, -1), addShard(emptyDay(), { sums: { new_players: 100 } }));
  const today = emptyDay();
  addShard(today, { sums: { sessions: 10, session_seconds: 3000, dau: 8, d1_return: 25, robux: 99 }, maxes: { ccu: 3 } });
  addShard(today, { sums: { sessions: 10, session_seconds: 3000, dau: 7 }, maxes: { ccu: 5 }, errors: { boom: 2 } });
  raw.set(day, today);

  it("sums shards, keeps maxima and derives rates", () => {
    const report = dayMetrics(day, raw);
    expect(report.sessions).toBe(20);
    expect(report.players).toBe(15);
    expect(report.avgSessionMinutes).toBe(5);
    expect(report.peakCcu).toBe(5);
    expect(report.d1Retention).toBe(0.25);
    expect(report.topErrors[0]).toEqual({ message: "boom", count: 2 });
  });

  it("summarizes a window with retention over the previous day's cohort", () => {
    const days = [dayMetrics(day, raw), dayMetrics(shiftDay(day, -1), raw)];
    const result = summarize(days);
    expect(result.sessions).toBe(20);
    expect(result.d1Retention).toBe(0.25);
    expect(result.robux).toBe(99);
  });
});

describe("decision engine", () => {
  it("keeps building games building, bugs first", () => {
    const state = parseGameState("## Tarefas\n\n- [ ] Build the thing\n");
    expect(decide(slot("building"), state, null, rules).verdict).toBe("build");
    const buggy = parseGameState("## Tarefas\n\n- [ ] Task\n\n## Bugs\n\n- Crash on join\n");
    expect(decide(slot("building"), buggy, null, rules).verdict).toBe("fix");
    const minor = parseGameState("## Tarefas\n\n- [ ] Task\n\n## Bugs\n\n- Baixo: cosmetic glitch\n");
    expect(decide(slot("building"), minor, null, rules).verdict).toBe("build");
  });

  it("asks to wire metrics for a live game that does not record them", () => {
    const imported = { ...slot("private-test"), gameKey: null };
    const result = decide(imported, null, null, rules);
    expect(result.verdict).toBe("collect");
    expect(result.title).toBe("Ligar as métricas");
  });

  it("asks for data before judging a live game", () => {
    expect(decide(slot("live"), null, summary({ sessions: 50 }), rules).verdict).toBe("collect");
  });

  it("scales winners, iterates the middle and kills after three rounds", () => {
    const winner = summary({ d1Retention: 0.35, avgSessionMinutes: 14 });
    expect(decide(slot("live"), null, winner, rules).verdict).toBe("scale");
    expect(decide(slot("live"), null, summary({}), rules).verdict).toBe("iterate");
    const weak = summary({ d1Retention: 0.05, avgSessionMinutes: 3 });
    expect(decide(slot("live", 1), null, weak, rules).verdict).toBe("iterate");
    expect(decide(slot("live", 3), null, weak, rules).verdict).toBe("kill");
  });

  it("puts error storms above everything except scaling", () => {
    const broken = summary({ errorsPerSession: 0.4, d1Retention: 0.35, avgSessionMinutes: 14 });
    expect(decide(slot("live"), null, broken, rules).verdict).toBe("fix");
  });

  it("focuses the portfolio on the most urgent game", () => {
    const games = [
      { name: "a", summary: null, recommendation: decide(slot("building"), null, null, rules) },
      { name: "b", summary: summary({}), recommendation: decide(slot("live"), null, summary({ d1Retention: 0.35, avgSessionMinutes: 14 }), rules) },
    ];
    expect(pickFocus(games)?.name).toBe("b");
  });
});
