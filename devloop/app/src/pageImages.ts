import { core } from "./core";

/** The image part of `page.json`: what "Send to Roblox" uploads. Other fields are kept as they are. */
export type PageImagesJson = { icon?: string; thumbnails?: { file: string; altText: string }[]; [key: string]: unknown };

/** Roblox shows at most 10 thumbnails. */
export const MAX_THUMBNAILS = 10;

/** Sets (or clears, with null) the page's icon. */
export function withIcon(page: PageImagesJson, file: string | null): PageImagesJson {
  const next = { ...page };
  if (file) next.icon = file;
  else delete next.icon;
  return next;
}

/** Puts a thumbnail on the page (at the end) or takes it off; never more than 10. */
export function toggleThumbnail(page: PageImagesJson, file: string, altText: string): PageImagesJson {
  const list = page.thumbnails ?? [];
  const thumbnails = list.some((th) => th.file === file) ? list.filter((th) => th.file !== file) : [...list, { file, altText }].slice(0, MAX_THUMBNAILS);
  return { ...page, thumbnails };
}

/** Takes an image off the page entirely (before deleting its file). */
export function withoutImage(page: PageImagesJson, file: string): PageImagesJson {
  const next = withIcon(page, page.icon === file ? null : (page.icon ?? null));
  if (page.thumbnails) next.thumbnails = page.thumbnails.filter((th) => th.file !== file);
  return next;
}

/** A gallery file name for a new image: `assets/icon-20261123-091500.png`. */
export function galleryName(kind: "icon" | "thumbnail", now: Date, used: string[]): string {
  const pad = (n: number) => String(n).padStart(2, "0");
  const stamp = `${now.getFullYear()}${pad(now.getMonth() + 1)}${pad(now.getDate())}-${pad(now.getHours())}${pad(now.getMinutes())}${pad(now.getSeconds())}`;
  let name = `assets/${kind}-${stamp}.png`;
  for (let n = 2; used.includes(name); n++) name = `assets/${kind}-${stamp}-${n}.png`;
  return name;
}

/** Reads `page.json`, applies the change and writes it back (null when the page text does not exist yet). */
export async function changePage(path: string, change: (page: PageImagesJson) => PageImagesJson): Promise<boolean> {
  const file = await core.readProjectFile(path, "page.json").catch(() => null);
  if (!file?.text) return false;
  const page = JSON.parse(file.text.replace(/^﻿/, "")) as PageImagesJson;
  await core.writeProjectFile(path, "page.json", `${JSON.stringify(change(page), null, 2)}\n`, file.hash);
  return true;
}
