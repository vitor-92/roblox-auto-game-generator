import { describe, expect, it } from "vitest";
import { findSounds } from "./sounds.js";

const asset = (id: number, opts: { price?: number; type?: string; seconds?: number; verified?: boolean; votes?: number } = {}) => ({
  voting: { upVotes: opts.votes ?? 0 },
  creator: { name: `maker${id}`, verified: opts.verified ?? false },
  creatorStoreProduct: { purchasePrice: { quantity: { significand: opts.price ?? 0 } } },
  asset: { id, title: `sound ${id}`, durationSeconds: opts.seconds ?? 1, audioType: opts.type ?? "SoundEffect" },
});

describe("find_sound", () => {
  it("keeps free short sound effects, best first", async () => {
    let asked = "";
    const fake = async (url: string) => {
      asked = url;
      return {
        ok: true,
        status: 200,
        json: async () => ({
          creatorStoreAssets: [asset(1), asset(2, { price: 5 }), asset(3, { type: "Music" }), asset(4, { seconds: 90 }), asset(5, { verified: true }), asset(6, { votes: 9 })],
        }),
      };
    };
    const found = await findSounds("water splash", fake);
    expect(asked).toContain("searchCategoryType=Audio");
    expect(asked).toContain("query=water%20splash");
    expect(found.sounds.map((s) => s.id)).toEqual([5, 6, 1]);
  });

  it("says what went wrong instead of failing the run", async () => {
    expect((await findSounds("", async () => ({ ok: true, status: 200, json: async () => ({}) }))).sounds).toEqual([]);
    expect((await findSounds("x", async () => ({ ok: false, status: 503, json: async () => ({}) }))).note).toContain("503");
    expect(
      (
        await findSounds("x", async () => {
          throw new Error("offline");
        })
      ).note,
    ).toContain("could not be reached");
  });
});
