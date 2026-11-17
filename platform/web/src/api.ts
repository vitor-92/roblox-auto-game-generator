import type { GameDetail, IdeasOverview, Knowledge, PortfolioOverview } from "../../shared/types";

async function get<T>(path: string): Promise<T> {
  const response = await fetch(path);
  const body = await response.json();
  if (!response.ok) throw new Error(body.error ?? `HTTP ${response.status}`);
  return body as T;
}

export const api = {
  portfolio: () => get<PortfolioOverview>("/api/portfolio"),
  game: (slot: string, days: number) => get<GameDetail>(`/api/games/${slot}?days=${days}`),
  ideas: () => get<IdeasOverview & { prompts: Record<string, string | null> }>("/api/ideas"),
  knowledge: () => get<Knowledge>("/api/knowledge"),
  setIdeaStatus: async (id: string, status: "rejected" | "candidate", reason: string) => {
    const response = await fetch(`/api/ideas/${id}/status`, {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ status, reason }),
    });
    const body = await response.json();
    if (!response.ok) throw new Error(body.error ?? `HTTP ${response.status}`);
  },
  refresh: () => fetch("/api/refresh", { method: "POST" }),
};
