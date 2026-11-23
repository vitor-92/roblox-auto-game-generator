import clsx from "clsx";
import { Check, Images, Trash2 } from "lucide-react";
import { useEffect, useState } from "react";
import { core, type GalleryImage, type LaunchOverview } from "../core";
import { useErrorText, useLanguage } from "../language";
import { changePage, MAX_THUMBNAILS, toggleThumbnail, withIcon, withoutImage } from "../pageImages";
import { Badge, Button, Skeleton } from "../ui";
import { confirmed } from "../confirm";

/**
 * Every picture of the game (the images in its `assets/` folder): the creator
 * picks the icon and up to 10 thumbnails (what "Send to Roblox" uploads) and
 * deletes the ones they do not want.
 */
export function ImageGallery({ path, view, images, onChanged }: { path: string; view: LaunchOverview; images: GalleryImage[] | null; onChanged: () => void }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [previews, setPreviews] = useState<Record<string, string>>({});
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const files = images?.map((image) => image.file) ?? [];
  useEffect(() => {
    for (const file of files) {
      if (previews[file]) continue;
      core.launchImage(path, file).then((url) => setPreviews((p) => ({ ...p, [file]: url })), () => undefined);
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [path, files.join("|")]);

  const page = view.page;
  const thumbs = page?.thumbnails.map((th) => th.file) ?? [];

  const act = async (action: () => Promise<unknown>) => {
    setBusy(true);
    setError(null);
    try {
      await action();
      onChanged();
    } catch (reason) {
      setError(errorText(reason));
    } finally {
      setBusy(false);
    }
  };

  const remove = async (file: string) => {
    if (!(await confirmed(t("gallery.deleteConfirm", { file })))) return;
    void act(async () => {
      await changePage(path, (json) => withoutImage(json, file));
      await core.deleteProjectImage(path, file);
    });
  };

  return (
    <div className="space-y-3">
      <div className="flex flex-wrap items-center gap-2">
        <Images className="h-4 w-4 text-zinc-500" />
        <p className="text-sm font-semibold text-zinc-900 dark:text-zinc-100">{t("gallery.title")}</p>
        <span className="text-xs text-zinc-500 dark:text-zinc-400">{t("gallery.picked", { icon: page?.icon ? 1 : 0, thumbs: thumbs.length, max: MAX_THUMBNAILS })}</span>
      </div>
      <p className="text-xs text-zinc-600 dark:text-zinc-400">{t(page ? "gallery.hint" : "gallery.noPage")}</p>
      {images === null ? (
        <Skeleton className="h-32" />
      ) : images.length === 0 ? (
        <p className="text-sm text-zinc-500">{t("gallery.empty")}</p>
      ) : (
        <ul className="grid grid-cols-2 gap-3 sm:grid-cols-3 lg:grid-cols-4">
          {images.map((image) => {
            const isIcon = page?.icon === image.file;
            const thumbAt = thumbs.indexOf(image.file);
            const picked = isIcon || thumbAt >= 0;
            const square = image.kind === "icon";
            return (
              <li key={image.file} className={clsx("space-y-2 rounded-lg border p-2", picked ? "border-emerald-400 bg-emerald-50/50 dark:border-emerald-500/50 dark:bg-emerald-500/5" : "border-zinc-200 dark:border-zinc-800")}>
                <div className={clsx("flex items-center justify-center overflow-hidden rounded-md bg-zinc-100 dark:bg-zinc-800", square ? "aspect-square" : "aspect-video")}>
                  {previews[image.file] ? <img src={previews[image.file]} alt={image.file} className="h-full w-full object-cover" /> : <Skeleton className="h-full w-full" />}
                </div>
                <div className="flex flex-wrap items-center gap-1">
                  {isIcon && <Badge tone="green" icon={Check}>{t("gallery.isIcon")}</Badge>}
                  {thumbAt >= 0 && <Badge tone="green" icon={Check}>{t("gallery.isThumb", { n: thumbAt + 1 })}</Badge>}
                  {!picked && <Badge>{t(square ? "images.kind.icon" : "images.kind.thumbnail")}</Badge>}
                </div>
                <p className="truncate font-mono text-[11px] text-zinc-500" title={image.file}>
                  {image.file.replace(/^assets\//, "")}
                </p>
                <div className="flex items-center gap-1">
                  {square ? (
                    <Button size="sm" variant={isIcon ? "ghost" : "secondary"} disabled={busy || !page} onClick={() => void act(() => changePage(path, (json) => withIcon(json, isIcon ? null : image.file)))}>
                      {t(isIcon ? "gallery.unsetIcon" : "gallery.setIcon")}
                    </Button>
                  ) : (
                    <Button
                      size="sm"
                      variant={thumbAt >= 0 ? "ghost" : "secondary"}
                      disabled={busy || !page || (thumbAt < 0 && thumbs.length >= MAX_THUMBNAILS)}
                      onClick={() => void act(() => changePage(path, (json) => toggleThumbnail(json, image.file, page?.name ?? "")))}
                    >
                      {t(thumbAt >= 0 ? "gallery.unsetThumb" : "gallery.setThumb")}
                    </Button>
                  )}
                  <Button size="sm" variant="ghost" icon={Trash2} aria-label={t("gallery.delete")} title={t("gallery.delete")} disabled={busy} onClick={() => void remove(image.file)} />
                </div>
              </li>
            );
          })}
        </ul>
      )}
      {error && <p className="text-sm text-red-600 dark:text-red-400">{error}</p>}
    </div>
  );
}
