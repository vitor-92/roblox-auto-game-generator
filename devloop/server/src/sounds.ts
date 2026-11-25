// The agent's `find_sound` tool: free sound effects from Roblox's Creator
// Store, so a game never ships with its sound ids at 0 (Wobble Movers did:
// the agent had no way to find any). Roblox's own public search, the one the
// Toolbox uses; nothing is bought or uploaded.

export type FoundSound = { id: number; title: string; seconds: number; creator: string; verified: boolean; votes: number };

const SEARCH = "https://apis.roblox.com/toolbox-service/v2/assets:search";
const MAX_RESULTS = 8;

type Fetch = (url: string, init?: { signal?: AbortSignal }) => Promise<{ ok: boolean; status: number; json(): Promise<unknown> }>;

const num = (value: unknown) => (typeof value === "number" && Number.isFinite(value) ? value : 0);
const text = (value: unknown, max: number) => (typeof value === "string" ? value.trim().slice(0, max) : "");

/** Free sound effects for `query`, best first (verified creators and votes). */
export async function findSounds(rawQuery: unknown, fetchImpl: Fetch = fetch as unknown as Fetch): Promise<{ sounds: FoundSound[]; note: string }> {
  const query = text(rawQuery, 60);
  if (!query) return { sounds: [], note: "Give a short query, like 'coin pickup' or 'water splash'." };
  const url = `${SEARCH}?searchCategoryType=Audio&query=${encodeURIComponent(query)}&maxPageSize=30`;
  let body: unknown;
  try {
    const response = await fetchImpl(url, { signal: AbortSignal.timeout(15_000) });
    if (!response.ok) return { sounds: [], note: `The Creator Store did not answer (${response.status}); try again or another query.` };
    body = await response.json();
  } catch {
    return { sounds: [], note: "The Creator Store could not be reached; try again." };
  }
  const items = (body as { creatorStoreAssets?: unknown })?.creatorStoreAssets;
  const sounds: FoundSound[] = [];
  for (const item of Array.isArray(items) ? items : []) {
    const entry = item as Record<string, Record<string, unknown> | undefined>;
    const asset = entry.asset ?? {};
    const price = (entry.creatorStoreProduct?.purchasePrice as { quantity?: { significand?: number } } | undefined)?.quantity?.significand ?? 0;
    const id = num(asset.id);
    const seconds = num(asset.durationSeconds);
    // Free sound effects only, short enough for a game event.
    if (!id || price !== 0 || asset.audioType !== "SoundEffect" || seconds > 20) continue;
    sounds.push({
      id,
      title: text(asset.title ?? asset.name, 80),
      seconds,
      creator: text(entry.creator?.name, 40),
      verified: entry.creator?.verified === true,
      votes: num((entry.voting as Record<string, unknown> | undefined)?.upVotes),
    });
  }
  sounds.sort((a, b) => Number(b.verified) - Number(a.verified) || b.votes - a.votes);
  return {
    sounds: sounds.slice(0, MAX_RESULTS),
    note: "Use the id as \"rbxassetid://<id>\". Free to use; play each once in a Studio test to hear it and see that it loads.",
  };
}
