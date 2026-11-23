import { describe, expect, it } from "vitest";
import { formatAudience, parseAudience } from "./audience";

describe("audience", () => {
  it("keeps the ages and the note as one line and reads it back", () => {
    expect(formatAudience({ age: "9-12", note: "  likes   pets " })).toBe("9-12 years old · likes pets");
    expect(formatAudience({ age: "any", note: "" })).toBe("");
    expect(formatAudience({ age: "17+", note: "" })).toBe("17+ years old");
    expect(parseAudience("9-12 years old · likes pets")).toEqual({ age: "9-12", note: "likes pets" });
    expect(parseAudience("17+ years old")).toEqual({ age: "17+", note: "" });
    expect(parseAudience("teens who like farming")).toEqual({ age: "any", note: "teens who like farming" });
    expect(parseAudience(null)).toEqual({ age: "any", note: "" });
  });
});
