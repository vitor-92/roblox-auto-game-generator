// Paddle's checkout on our site (F4.5b): the server creates the transaction
// and Paddle sends the buyer to our "default payment link" with ?_ptxn=txn_...;
// this page loads Paddle.js, which opens the checkout for that transaction.
// The client-side token is public by design (it can only open checkouts).

/** Sandbox token (test_...) until the live account is approved; a build can override it. */
export const PADDLE_CLIENT_TOKEN = (import.meta.env.VITE_PADDLE_CLIENT_TOKEN as string | undefined) ?? "test_16e36a473f4395189c47856cf54";
const SCRIPT = "https://cdn.paddle.com/paddle/v2/paddle.js";

/** The transaction to pay, from the link Paddle sent the buyer to. */
export function transactionFrom(search: string): string | null {
  const id = new URLSearchParams(search).get("_ptxn");
  return id && /^txn_[a-z0-9]{10,40}$/.test(id) ? id : null;
}

export const isSandbox = (token: string) => token.startsWith("test_");

type PaddleEvent = { name?: string };
type PaddleJs = {
  Environment: { set: (env: "sandbox" | "production") => void };
  Initialize: (options: { token: string; eventCallback?: (event: PaddleEvent) => void }) => void;
  Checkout: { open: (options: { transactionId: string }) => void; close: () => void };
};

function load(): Promise<PaddleJs> {
  const ready = (window as unknown as { Paddle?: PaddleJs }).Paddle;
  if (ready) return Promise.resolve(ready);
  return new Promise((resolve, reject) => {
    const script = document.createElement("script");
    script.src = SCRIPT;
    script.async = true;
    script.onload = () => {
      const paddle = (window as unknown as { Paddle?: PaddleJs }).Paddle;
      if (paddle) resolve(paddle);
      else reject(new Error("Paddle.js did not load"));
    };
    script.onerror = () => reject(new Error("Paddle.js did not load"));
    document.head.appendChild(script);
  });
}

let started: Promise<PaddleJs> | null = null;

export const PAID_KEY = "pilotblox.paidAt";

/** Whether a payment finished here in the last minute (the account page then refreshes a few times). */
export function justPaid(now = Date.now()): boolean {
  try {
    const at = Number(sessionStorage.getItem(PAID_KEY));
    return Number.isFinite(at) && at > 0 && now - at < 60_000;
  } catch {
    return false;
  }
}

/**
 * Leaves the checkout: takes ?_ptxn out of the address (it would open the
 * checkout again) and goes to `hash`. Paddle's window, if still open, closes.
 */
export function leaveCheckout(hash: string, paid = false): void {
  // The account page watches for the new plan or credit for a little while.
  if (paid) {
    try {
      sessionStorage.setItem(PAID_KEY, String(Date.now()));
    } catch {
      // storage unavailable: the account shows the plan on the next visit
    }
  }
  void started?.then((paddle) => paddle.Checkout.close()).catch(() => undefined);
  window.history.replaceState(null, "", `${window.location.pathname}${hash}`);
  // replaceState does not announce the change: tell the pages, as a click would.
  window.dispatchEvent(new HashChangeEvent("hashchange"));
}

/** Loads Paddle.js once; with ?_ptxn in the address it opens the checkout by itself. */
export function startCheckout(onEvent: (name: string) => void): Promise<PaddleJs> {
  started ??= load().then((paddle) => {
    if (isSandbox(PADDLE_CLIENT_TOKEN)) paddle.Environment.set("sandbox");
    paddle.Initialize({ token: PADDLE_CLIENT_TOKEN, eventCallback: (event) => event.name && onEvent(event.name) });
    return paddle;
  });
  return started;
}
