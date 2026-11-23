import { describe, expect, it } from "vitest";
import {
  addCard,
  archiveCard,
  BoardError,
  cardTask,
  checkTask,
  editCard,
  emptyBoard,
  finishCard,
  markHumanDone,
  moveCard,
  outcomeOf,
  parseBoard,
  releaseStale,
  removeCard,
  reorderCard,
  runnable,
  scheduleDue,
  scheduledCards,
  serializeBoard,
  startCard,
  toggleNext,
  undoneCard,
  unpublished,
  type Board,
} from "./board";

const NOW = new Date(2026, 10, 23, 10, 0, 0);
const code = (fn: () => unknown) => {
  try {
    fn();
  } catch (error) {
    return (error as BoardError).code;
  }
  return null;
};

function sample(): Board {
  let board = emptyBoard();
  board = addCard(board, { title: "Faster trail" }, "todo", NOW);
  board = addCard(board, { title: "Bigger shop button", size: "S" }, "todo", NOW);
  board = addCard(board, { title: "Create the passes", human: true }, "backlog", NOW);
  return board;
}

describe("improvement board", () => {
  it("reads whatever the agent or the creator left, never failing", () => {
    expect(parseBoard(null)).toEqual(emptyBoard());
    expect(parseBoard("{broken")).toEqual(emptyBoard());
    const board = parseBoard(
      JSON.stringify({
        cards: [
          { id: "ai-a", title: "A", column: "weird", size: "XL", source: "ai_player" },
          { id: "ai-a", title: "A again", column: "todo" },
          { title: "  " },
          { title: "No id", column: "done", done: { at: "2026-11-20T10:00:00.000Z", summary: "ok" } },
        ],
        dismissed: ["Old idea", 3],
        schedule: { enabled: true, hour: 25, days: [1, 1, 9], max: 99 },
      }),
      NOW.toISOString(),
    );
    expect(board.cards.map((c) => [c.id, c.column, c.size, c.source])).toEqual([
      ["ai-a", "backlog", "M", "ai_player"],
      ["ai-a-2", "todo", "M", "ai_code"],
      ["no-id", "done", "M", "ai_code"],
    ]);
    expect(board.dismissed).toEqual(["Old idea"]);
    expect(board.schedule).toMatchObject({ enabled: true, hour: 2, days: [1], max: 3 });
    expect(parseBoard(serializeBoard(board), NOW.toISOString())).toEqual(board);
  });

  it("the creator adds, edits, moves, orders and picks cards", () => {
    let board = sample();
    expect(board.cards.map((c) => c.id)).toEqual(["you-faster-trail", "you-bigger-shop-button", "you-create-the-passes"]);
    board = editCard(board, "you-faster-trail", { detail: "Run 10% faster after 400 m", size: "S" });
    expect(board.cards[0]).toMatchObject({ detail: "Run 10% faster after 400 m", size: "S" });
    board = reorderCard(board, "you-bigger-shop-button", -1);
    expect(runnable(board, "all").map((c) => c.id)).toEqual(["you-bigger-shop-button", "you-faster-trail"]);
    board = toggleNext(board, "you-faster-trail");
    expect(runnable(board, "picked").map((c) => c.id)).toEqual(["you-faster-trail"]);
    board = moveCard(board, "you-faster-trail", "backlog");
    expect(board.cards[board.cards.length - 1]).toMatchObject({ id: "you-faster-trail", column: "backlog" });
    expect(board.cards[board.cards.length - 1]?.next).toBeUndefined();
    expect(code(() => moveCard(board, "you-faster-trail", "doing"))).toBe("not_allowed");
    // Work only the creator can do never goes to the agent.
    expect(code(() => toggleNext(board, "you-create-the-passes"))).toBe("not_allowed");
    board = markHumanDone(board, "you-create-the-passes", NOW);
    expect(board.cards.find((c) => c.id === "you-create-the-passes")?.column).toBe("done");
  });

  it("a card being worked on is locked; finished cards are archived, not deleted", () => {
    let board = startCard(sample(), "you-faster-trail", NOW);
    expect(board.cards[0]).toMatchObject({ column: "doing", running: { since: NOW.toISOString() } });
    for (const fn of [() => moveCard(board, "you-faster-trail", "todo"), () => editCard(board, "you-faster-trail", { title: "x" }), () => removeCard(board, "you-faster-trail")]) expect(code(fn)).toBe("locked");
    board = finishCard(board, "you-faster-trail", { kind: "done", commit: "abc123", shortId: "abc1", summary: "Faster after 400 m." }, NOW);
    expect(board.cards[0]).toMatchObject({ column: "done", done: { commit: "abc123", summary: "Faster after 400 m." } });
    expect(board.cards[0].running).toBeUndefined();
    expect(code(() => removeCard(board, "you-faster-trail"))).toBe("not_allowed");
    board = archiveCard(board, "you-faster-trail");
    expect(board.cards[0].archived).toBe(true);
    board = undoneCard(board, "you-faster-trail", "Undone");
    expect(board.cards[0]).toMatchObject({ column: "todo", note: "Undone" });
  });

  it("deleting an AI suggestion remembers it, so a check does not suggest it again", () => {
    const board = parseBoard(JSON.stringify({ cards: [{ id: "ai-x", title: "Add a daily reward", source: "ai_player", column: "backlog" }] }));
    expect(removeCard(board, "ai-x")).toMatchObject({ cards: [], dismissed: ["Add a daily reward"] });
    expect(removeCard(sample(), "you-faster-trail").dismissed).toEqual([]);
  });

  it("a run that ends tells Done, Blocked with why, or back to To do", () => {
    expect(outcomeOf({ status: "done", finalText: "Made it faster." }, [], false)).toEqual({ kind: "done", summary: "Made it faster." });
    expect(outcomeOf({ status: "done", finalText: "ok" }, ["Lint"], false)).toMatchObject({ kind: "blocked", code: "checks_failed", reason: "Lint" });
    expect(outcomeOf({ status: "done", finalText: "Shop ready.\nBLOCKED: create the VIP pass in the Creator Hub" }, [], false)).toMatchObject({
      kind: "blocked",
      code: "needs_you",
      reason: "create the VIP pass in the Creator Hub",
    });
    expect(outcomeOf({ status: "stopped", stopCode: "claude_limit", finalText: "limit" }, [], false)).toMatchObject({ kind: "blocked", code: "claude_limit" });
    expect(outcomeOf({ status: "stopped", finalText: "" }, [], true)).toEqual({ kind: "back" });
    let board = startCard(sample(), "you-faster-trail", NOW);
    board = releaseStale(board, "The app closed during the run.", NOW);
    expect(board.cards[0]).toMatchObject({ column: "blocked", blocked: { code: "interrupted" } });
    expect(runnable(board, ["you-faster-trail"]).length).toBe(1);
  });

  it("tells finished cards players do not have yet", () => {
    let board = finishCard(startCard(sample(), "you-faster-trail", NOW), "you-faster-trail", { kind: "done", summary: "" }, NOW);
    expect(unpublished(board).length).toBe(1);
    board = { ...board, lastLivePublish: new Date(NOW.getTime() + 1000).toISOString() };
    expect(unpublished(board).length).toBe(0);
  });

  it("a schedule runs once a day, on its days, within two hours of its time, at most max cards", () => {
    const schedule = { enabled: true, hour: 9, minute: 30, days: [1], max: 1, scope: "all" as const };
    const monday = (h: number, m: number) => new Date(2026, 10, 23, h, m);
    expect(scheduleDue(schedule, monday(9, 29))).toBe(false);
    expect(scheduleDue(schedule, monday(9, 30))).toBe(true);
    expect(scheduleDue(schedule, monday(11, 31))).toBe(false);
    expect(scheduleDue({ ...schedule, lastRun: monday(9, 31).toISOString() }, monday(10, 0))).toBe(false);
    expect(scheduleDue({ ...schedule, days: [2] }, monday(9, 30))).toBe(false);
    expect(scheduleDue({ ...schedule, enabled: false }, monday(9, 30))).toBe(false);
    expect(scheduledCards({ ...sample(), schedule }).map((c) => c.id)).toEqual(["you-faster-trail"]);
  });

  it("writes the requests the agent gets", () => {
    const card = editCard(sample(), "you-faster-trail", { detail: "After 400 m", why: "Gets dull" }).cards[0];
    const task = cardTask(card, { audience: "9-12, likes pets", language: "pt" });
    expect(task.split("\n")[0]).toBe("Board card: Faster trail");
    expect(task).toContain("Card id: you-faster-trail");
    expect(task).toContain("Players the game is for: 9-12, likes pets");
    expect(task).toContain("Brazilian Portuguese");
    expect(checkTask(sample(), { audience: "", language: "en" })).toContain("not set");
  });
});
