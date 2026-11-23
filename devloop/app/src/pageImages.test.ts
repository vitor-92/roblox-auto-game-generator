import { describe, expect, it } from "vitest";
import { galleryName, toggleThumbnail, withIcon, withoutImage, type PageImagesJson } from "./pageImages";

const page: PageImagesJson = { name: "Sky", icon: "assets/icon.png", thumbnails: [{ file: "assets/t1.png", altText: "a" }] };

describe("page images", () => {
  it("sets and clears the icon, keeping the other fields", () => {
    expect(withIcon(page, "assets/icon-2.png")).toEqual({ ...page, icon: "assets/icon-2.png" });
    expect(withIcon(page, null)).toEqual({ name: "Sky", thumbnails: page.thumbnails });
  });

  it("toggles thumbnails, at most 10", () => {
    expect(toggleThumbnail(page, "assets/t2.png", "b").thumbnails?.map((th) => th.file)).toEqual(["assets/t1.png", "assets/t2.png"]);
    expect(toggleThumbnail(page, "assets/t1.png", "a").thumbnails).toEqual([]);
    const full: PageImagesJson = { thumbnails: Array.from({ length: 10 }, (_, i) => ({ file: `assets/${i}.png`, altText: "" })) };
    expect(toggleThumbnail(full, "assets/new.png", "").thumbnails).toHaveLength(10);
  });

  it("takes an image off the page before it is deleted", () => {
    expect(withoutImage(page, "assets/icon.png")).toEqual({ name: "Sky", thumbnails: page.thumbnails });
    expect(withoutImage(page, "assets/t1.png")).toEqual({ ...page, thumbnails: [] });
  });

  it("names new images by kind and time, never over an existing one", () => {
    const now = new Date(2026, 10, 23, 9, 5, 7);
    expect(galleryName("icon", now, [])).toBe("assets/icon-20261123-090507.png");
    expect(galleryName("thumbnail", now, ["assets/thumbnail-20261123-090507.png"])).toBe("assets/thumbnail-20261123-090507-2.png");
  });
});
