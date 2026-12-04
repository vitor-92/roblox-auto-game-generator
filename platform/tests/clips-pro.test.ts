import { describe, expect, it } from "vitest";
import { proPlan, proTimeline, reviewStats } from "../server/clip-pro.js";

const edit = { start: 10, end: 22, impact: 16, hook: "Olha ISSO", caption: "", template: "surprise" as const, style: "pro" as const };

describe("pro clip timeline", () => {
  it("opens on a glimpse of the payoff, then plays the clip with the impact in slow motion", () => {
    const { pieces, plan } = proTimeline({ ...edit, beats: [{ at: 13, label: "grab" }, { at: 15.9, label: "too late" }] });
    expect(pieces).toEqual([
      { from: 15.75, to: 16.45, rate: 1 },
      { from: 10, to: 15.6, rate: 1 },
      { from: 15.6, to: 16.8, rate: 0.5 },
      { from: 16.8, to: 22, rate: 1 },
    ]);
    expect(plan.coldOpen).toBeCloseTo(0.7);
    // 0.7 tease + 5.6 + 2.4 slow + 5.2
    expect(plan.duration).toBeCloseTo(13.9);
    expect(plan.slow.from).toBeCloseTo(6.3);
    expect(plan.slow.to).toBeCloseTo(8.7);
    expect(plan.impact).toBeCloseTo(7.1);
    // A beat right on top of the impact is dropped; the earlier one moves with the cut.
    expect(plan.beats).toEqual([{ at: 3.7, label: "grab" }]);
  });

  it("skips the tease when the payoff comes early and clamps the slow motion to the clip", () => {
    const { pieces, plan } = proTimeline({ ...edit, start: 0, impact: 1, end: 1.5 });
    expect(plan.coldOpen).toBe(0);
    expect(pieces).toEqual([{ from: 0, to: 0.6, rate: 1 }, { from: 0.6, to: 1.5, rate: 0.5 }]);
    expect(plan.duration).toBeCloseTo(2.4);
  });

  it("shows the payoff's words only when they add to the hook", () => {
    expect(proPlan({ ...edit, payoff: "40 kg" }, "u")).toMatchObject({ hook: "Olha ISSO", payoff: "40 kg", src: "u", sound: true });
    expect(proPlan({ ...edit, payoff: "Olha ISSO", sound: false }, "u")).toMatchObject({ payoff: "", sound: false });
  });
});

describe("finished clip review", () => {
  const frame = (motion: number, brightness = 120, contrast = 40) => ({ motion, brightness, contrast });
  it("passes a clip with sound, motion and a feed length", () => {
    expect(reviewStats(14, true, Array.from({ length: 28 }, () => frame(8)))).toEqual({ score: 5, notes: [] });
  });
  it("marks down silence, empty frames, a frozen picture and a bad length", () => {
    const frozen = [frame(8), ...Array.from({ length: 8 }, () => frame(0.5))];
    expect(reviewStats(14, true, frozen).notes.join()).toMatch(/parada/);
    expect(reviewStats(14, false, [frame(8)]).notes).toContain("sem som");
    expect(reviewStats(4, true, [frame(8)]).notes.join()).toMatch(/curto/);
    const dark = Array.from({ length: 10 }, () => frame(8, 5, 2));
    expect(reviewStats(14, true, dark).score).toBeLessThanOrEqual(3);
  });
});
