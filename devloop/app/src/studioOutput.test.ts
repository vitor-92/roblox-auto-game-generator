import { describe, expect, it } from "vitest";
import { errorLines, problemHints } from "./pages/project/StudioPlay";

describe("Studio output problems", () => {
  it("keeps errors and failed assets once each, and skips plain prints", () => {
    const output = [
      "Server started",
      "ContentId: rbxassetid://911864050 failed due to: Asset is not approved for the requester",
      "ContentId: rbxassetid://911864050 failed due to: Asset is not approved for the requester",
      "Failed to load sound rbxasset://sounds/swoosh.wav: Asset is not approved for the requester",
      "ServerScriptService.Main:12: attempt to index nil with 'Parent'",
      "coins: 40",
    ].join("\n");
    expect(errorLines(output)).toEqual([
      "ContentId: rbxassetid://911864050 failed due to: Asset is not approved for the requester",
      "Failed to load sound rbxasset://sounds/swoosh.wav: Asset is not approved for the requester",
      "ServerScriptService.Main:12: attempt to index nil with 'Parent'",
    ]);
  });

  it("explains known problems once each", () => {
    expect(
      problemHints([
        "[Save] load failed: 502: API Services rejected request with error. Error code: 7 Reason: Studio access to APIs is not allowed.",
        "ContentId: rbxassetid://203785492 failed due to: Asset type does not match requested type",
        "ContentId: rbxassetid://1 failed due to: Asset is not approved for the requester",
        "Failed to load sound rbxasset://sounds/swoosh.wav: Asset is not approved for the requester",
      ]),
    ).toEqual(["apiAccess", "template", "assetDenied"]);
  });
});

describe("template noise", () => {
  it("is Roblox's template line only", async () => {
    const { isTemplateNoise } = await import("./pages/project/StudioPlay");
    expect(isTemplateNoise("ContentId: rbxassetid://203785492 failed due to: Asset type does not match requested type")).toBe(true);
    expect(isTemplateNoise("ServerScriptService.Main:12: attempt to index nil")).toBe(false);
  });
});
