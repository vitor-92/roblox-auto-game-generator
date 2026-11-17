import type { GameDetail, PortfolioOverview } from "../../shared/types";

async function get<T>(path: string): Promise<T> {
  const response = await fetch(path);
  const body = await response.json();
  if (!response.ok) throw new Error(body.error ?? `HTTP ${response.status}`);
  return body as T;
}

export const api = {
  portfolio: () => get<PortfolioOverview>("/api/portfolio"),
  game: (slot: string, days: number) => get<GameDetail>(`/api/games/${slot}?days=${days}`),
  refresh: () => fetch("/api/refresh", { method: "POST" }),
};
