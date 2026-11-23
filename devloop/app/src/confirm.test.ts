import { afterEach, describe, expect, it, vi } from "vitest";
import { confirmed } from "./confirm";

describe("confirmed", () => {
  afterEach(() => vi.unstubAllGlobals());

  it("waits for the app's asynchronous confirm (Tauri's dialog plugin)", async () => {
    vi.stubGlobal("window", { confirm: () => Promise.resolve(false) });
    expect(await confirmed("Publish live?")).toBe(false);
    vi.stubGlobal("window", { confirm: () => Promise.resolve(true) });
    expect(await confirmed("Publish live?")).toBe(true);
  });

  it("takes a browser's synchronous answer too", async () => {
    vi.stubGlobal("window", { confirm: () => false });
    expect(await confirmed("Delete?")).toBe(false);
    vi.stubGlobal("window", { confirm: () => true });
    expect(await confirmed("Delete?")).toBe(true);
  });
});
