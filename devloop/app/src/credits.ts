// Credits: what the creator buys and spends on the agent, the idea writer and
// the images. 100 credits = US$ 1. The server sends prices in dollars; the app
// shows them as credits. Real money appears only where money moves: buying,
// the purchase ceilings and refunds.

export const CREDITS_PER_USD = 100;

/** A price in dollars as credits (two decimals kept for small amounts). */
export function toCredits(usd: number): number {
  return Math.round(usd * CREDITS_PER_USD * 100) / 100;
}

/** Credits for a person: whole above 10, one decimal below, "< 0.1" for a trace. */
export function formatCredits(usd: number, language: string): string {
  const credits = Math.abs(toCredits(usd));
  const format = (n: number, digits: number) => new Intl.NumberFormat(language, { maximumFractionDigits: digits }).format(n);
  if (credits > 0 && credits < 0.1) return `< ${format(0.1, 1)}`;
  return format(credits, credits >= 10 ? 0 : 1);
}

/** Dollars with two decimals, for the places where real money moves. */
export function formatUsd(usd: number, language: string): string {
  return new Intl.NumberFormat(language, { minimumFractionDigits: 2, maximumFractionDigits: 2 }).format(usd);
}
