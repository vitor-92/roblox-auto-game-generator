// Queue for model calls (DESKTOP.md gaps 9 and 17). Our Anthropic account has
// one request limit for every creator, so calls wait here: at most `global`
// at a time across the server and `perAccount` per account, first come first
// served. A rate limit answer (429) pauses everyone for its retry-after and
// the call goes back in line, a few times at most.

export type QueueOptions = {
  global?: number;
  perAccount?: number;
  /** Times a call is retried after a 429 before the error is passed on. */
  retries?: number;
  /** Pause when a 429 carries no retry-after, in ms. */
  defaultPauseMs?: number;
  now?: () => number;
};

type Waiter = { account: string; start: () => void };

export type QueueHooks = {
  /** The call has to wait (position in line, 1 = next). */
  onWait?: (position: number) => void;
  /** The call got its slot after waiting. */
  onStart?: () => void;
};

function retryAfterMs(error: unknown): number | null {
  const e = error as { status?: number; headers?: { get?: (name: string) => string | null } | Record<string, string> };
  if (e?.status !== 429) return null;
  const header = typeof e.headers?.get === "function" ? e.headers.get("retry-after") : (e.headers as Record<string, string> | undefined)?.["retry-after"];
  const seconds = Number(header);
  return Number.isFinite(seconds) && seconds > 0 ? seconds * 1000 : 0;
}

export class ModelQueue {
  private active = 0;
  private readonly activeBy = new Map<string, number>();
  private readonly waiting: Waiter[] = [];
  private pausedUntil = 0;
  private timer: ReturnType<typeof setTimeout> | undefined;
  private readonly global: number;
  private readonly perAccount: number;
  private readonly retries: number;
  private readonly defaultPauseMs: number;
  private readonly now: () => number;

  constructor(options: QueueOptions = {}) {
    this.global = options.global ?? 4;
    this.perAccount = options.perAccount ?? 1;
    this.retries = options.retries ?? 3;
    this.defaultPauseMs = options.defaultPauseMs ?? 15_000;
    this.now = options.now ?? Date.now;
  }

  /** Calls waiting in line right now. */
  get length(): number {
    return this.waiting.length;
  }

  async run<T>(account: string, call: () => Promise<T>, hooks: QueueHooks = {}): Promise<T> {
    for (let attempt = 0; ; attempt++) {
      await this.acquire(account, hooks);
      try {
        return await call();
      } catch (error) {
        const pause = retryAfterMs(error);
        if (pause === null || attempt >= this.retries) throw error;
        this.pausedUntil = Math.max(this.pausedUntil, this.now() + (pause || this.defaultPauseMs));
      } finally {
        this.release(account);
      }
    }
  }

  private canStart(account: string): boolean {
    return this.active < this.global && (this.activeBy.get(account) ?? 0) < this.perAccount && this.now() >= this.pausedUntil;
  }

  private acquire(account: string, hooks: QueueHooks): Promise<void> {
    if (this.waiting.length === 0 && this.canStart(account)) {
      this.take(account);
      return Promise.resolve();
    }
    return new Promise<void>((resolve) => {
      this.waiting.push({
        account,
        start: () => {
          hooks.onStart?.();
          resolve();
        },
      });
      hooks.onWait?.(this.waiting.length);
      this.pump();
    });
  }

  private take(account: string) {
    this.active += 1;
    this.activeBy.set(account, (this.activeBy.get(account) ?? 0) + 1);
  }

  private release(account: string) {
    this.active -= 1;
    const n = (this.activeBy.get(account) ?? 1) - 1;
    if (n > 0) this.activeBy.set(account, n);
    else this.activeBy.delete(account);
    this.pump();
  }

  /** Starts every waiter that may start, oldest first. */
  private pump() {
    const wait = this.pausedUntil - this.now();
    if (wait > 0) {
      if (!this.timer) {
        this.timer = setTimeout(() => {
          this.timer = undefined;
          this.pump();
        }, wait);
      }
      return;
    }
    for (let i = 0; i < this.waiting.length; ) {
      const waiter = this.waiting[i];
      if (this.canStart(waiter.account)) {
        this.waiting.splice(i, 1);
        this.take(waiter.account);
        waiter.start();
      } else {
        i++;
      }
    }
  }
}
