import { describe, expect, it } from "vitest";
import { errorLines } from "./pages/project/StudioPlay";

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
});
