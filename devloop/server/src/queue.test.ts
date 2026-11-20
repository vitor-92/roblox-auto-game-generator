import { describe, expect, it } from "vitest";
import { ModelQueue } from "./queue.js";

function deferred<T = string>() {
  let resolve!: (value: T) => void;
  const promise = new Promise<T>((done) => (resolve = done));
  return { promise, resolve };
}

const tick = () => new Promise((done) => setTimeout(done, 5));

describe("model queue", () => {
  it("runs at most `global` calls at once, the rest wait in order", async () => {
    const queue = new ModelQueue({ global: 2, perAccount: 1 });
    const calls = ["a", "b", "c", "d"].map((account) => ({ account, gate: deferred(), waited: [] as number[], started: false }));
    const done = calls.map((c) =>
      queue.run(
        c.account,
        () => {
          c.started = true;
          return c.gate.promise;
        },
        { onWait: (position) => c.waited.push(position) },
      ),
    );
    await tick();
    expect(calls.map((c) => c.started)).toEqual([true, true, false, false]);
    expect(calls[2].waited).toEqual([1]);
    expect(calls[3].waited).toEqual([2]);
    expect(queue.length).toBe(2);
    calls[1].gate.resolve("b");
    await tick();
    expect(calls.map((c) => c.started)).toEqual([true, true, true, false]);
    for (const c of calls) c.gate.resolve(c.account);
    expect(await Promise.all(done)).toEqual(["a", "b", "c", "d"]);
    expect(queue.length).toBe(0);
  });

  it("one call per account at a time, while other accounts go ahead", async () => {
    const queue = new ModelQueue({ global: 4, perAccount: 1 });
    const first = deferred();
    const order: string[] = [];
    let started = false;
    const a1 = queue.run("a", () => (order.push("a1"), first.promise));
    const a2 = queue.run("a", async () => (order.push("a2"), "a2"), { onStart: () => (started = true) });
    const b1 = queue.run("b", async () => (order.push("b1"), "b1"));
    await tick();
    expect(order).toEqual(["a1", "b1"]);
    first.resolve("a1");
    expect(await Promise.all([a1, a2, b1])).toEqual(["a1", "a2", "b1"]);
    expect(order).toEqual(["a1", "b1", "a2"]);
    expect(started).toBe(true);
  });

  it("a 429 pauses the whole line for its retry-after and the call is retried", async () => {
    const queue = new ModelQueue({ global: 4, perAccount: 1 });
    let attempts = 0;
    const at: number[] = [];
    const t0 = Date.now();
    const limited = queue.run("a", async () => {
      attempts += 1;
      if (attempts === 1) throw Object.assign(new Error("rate limited"), { status: 429, headers: { "retry-after": "0.1" } });
      return "ok";
    });
    await tick();
    // Another account's call during the pause waits for it too.
    const other = queue.run("b", async () => (at.push(Date.now() - t0), "b"));
    expect(await limited).toBe("ok");
    expect(await other).toBe("b");
    expect(attempts).toBe(2);
    expect(at[0]).toBeGreaterThanOrEqual(90);
  });

  it("gives up after its retries and passes other errors straight on", async () => {
    const queue = new ModelQueue({ retries: 1, defaultPauseMs: 10 });
    let attempts = 0;
    await expect(
      queue.run("a", async () => {
        attempts += 1;
        throw Object.assign(new Error("still limited"), { status: 429 });
      }),
    ).rejects.toThrow("still limited");
    expect(attempts).toBe(2);
    await expect(queue.run("a", async () => Promise.reject(Object.assign(new Error("bad request"), { status: 400 })))).rejects.toThrow("bad request");
    // Slots were released: the next call runs at once.
    expect(await queue.run("a", async () => "free")).toBe("free");
  });
});
