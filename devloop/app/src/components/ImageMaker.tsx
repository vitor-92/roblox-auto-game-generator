import { formatCredits } from "../credits";
import clsx from "clsx";
import { Check, Loader2, Sparkles, Wand2 } from "lucide-react";
import { useEffect, useState } from "react";
import { core, type ImageAccount, type LaunchOverview, type MadeImage } from "../core";
import { useErrorText, useLanguage } from "../language";
import { readConcept } from "../notebook";
import { Button } from "../ui";
import { Term } from "./Term";

type Kind = "icon" | "thumbnail";

/** Output size Roblox wants: a 512 square icon, 16:9 thumbnails. */
const TARGET: Record<Kind, { width: number; height: number }> = { icon: { width: 512, height: 512 }, thumbnail: { width: 1536, height: 864 } };

/** Scales and center-crops the model's PNG to Roblox's shape; returns base64 without the data URL prefix. */
export async function fitForRoblox(png: string, kind: Kind): Promise<string> {
  const image = new Image();
  image.src = `data:image/png;base64,${png}`;
  await image.decode();
  const { width, height } = TARGET[kind];
  const scale = Math.max(width / image.naturalWidth, height / image.naturalHeight);
  const drawn = { w: image.naturalWidth * scale, h: image.naturalHeight * scale };
  const canvas = document.createElement("canvas");
  canvas.width = width;
  canvas.height = height;
  const context = canvas.getContext("2d");
  if (!context) return png;
  context.imageSmoothingQuality = "high";
  context.drawImage(image, (width - drawn.w) / 2, (height - drawn.h) / 2, drawn.w, drawn.h);
  return canvas.toDataURL("image/png").split(",")[1] ?? png;
}

/** A file name in assets/ not used by the page yet. */
export function freeName(kind: Kind, used: string[]): string {
  if (kind === "icon") return "assets/icon.png";
  for (let n = 1; ; n++) {
    const name = `assets/thumbnail-${n}.png`;
    if (!used.includes(name)) return name;
  }
}

/** Makes an icon or a thumbnail with AI and adds it to the game page (page.json). */
export function ImageMaker({ path, view, onSaved }: { path: string; view: LaunchOverview; onSaved: () => void }) {
  const { t, language } = useLanguage();
  const errorText = useErrorText();
  const [kind, setKind] = useState<Kind>(view.page?.icon ? "thumbnail" : "icon");
  const [scene, setScene] = useState("");
  const [made, setMade] = useState<MadeImage | null>(null);
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState<{ ok: boolean; text: string } | null>(null);
  const [account, setAccount] = useState<ImageAccount>("credits");
  useEffect(() => {
    core.imageAccount().then(setAccount, () => undefined);
  }, []);

  // What the game is: the page text if written, otherwise the concept from step 1.
  const concept = readConcept(path);
  const title = view.page?.name || concept.idea?.title || "";
  const about = view.page?.description || [concept.idea?.pitch, concept.idea?.sections.coreAction, concept.note].filter(Boolean).join(" ");
  const ready = Boolean(title || about || scene.trim());

  const generate = async () => {
    setBusy(true);
    setMessage(null);
    setMade(null);
    try {
      setMade(await core.newImage(kind, title, about, scene));
    } catch (reason) {
      setMessage({ ok: false, text: errorText(reason) });
    } finally {
      setBusy(false);
    }
  };

  const use = async () => {
    if (!made) return;
    setBusy(true);
    try {
      const used = [...(view.page?.icon ? [view.page.icon] : []), ...(view.page?.thumbnails.map((th) => th.file) ?? [])];
      if (kind === "icon" && view.page?.icon && !window.confirm(t("images.replaceIcon"))) return;
      const file = freeName(kind, used);
      await core.saveProjectImage(path, file, await fitForRoblox(made.png, kind));
      // The page lists it, so "Send to Roblox" picks it up.
      const page = await core.readProjectFile(path, "page.json").catch(() => null);
      if (page?.text) {
        const json = JSON.parse(page.text) as { icon?: string; thumbnails?: { file: string; altText: string }[] };
        if (kind === "icon") json.icon = file;
        else json.thumbnails = [...(json.thumbnails ?? []).filter((th) => th.file !== file), { file, altText: scene.trim() || title }].slice(0, 10);
        await core.writeProjectFile(path, "page.json", `${JSON.stringify(json, null, 2)}\n`, page.hash);
        setMessage({ ok: true, text: t("images.saved", { file }) });
      } else {
        setMessage({ ok: true, text: t("images.savedNoPage", { file }) });
      }
      setMade(null);
      onSaved();
    } catch (reason) {
      setMessage({ ok: false, text: errorText(reason) });
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="space-y-3 rounded-xl border border-dashed border-indigo-200 bg-indigo-50/50 p-4 dark:border-indigo-500/30 dark:bg-indigo-500/5">
      <div className="flex flex-wrap items-center gap-2">
        <Wand2 className="h-4 w-4 text-indigo-600 dark:text-indigo-300" />
        <p className="text-sm font-semibold text-zinc-900 dark:text-zinc-100">{t("images.title")}</p>
        <span className="inline-flex rounded-lg bg-white p-0.5 text-xs shadow-sm ring-1 ring-zinc-200 dark:bg-zinc-900 dark:ring-zinc-700">
          {(["icon", "thumbnail"] as const).map((k) => (
            <button key={k} type="button" onClick={() => setKind(k)} className={clsx("focus-ring rounded-md px-2.5 py-1 font-medium", kind === k ? "bg-indigo-600 text-white" : "text-zinc-600 hover:text-zinc-900 dark:text-zinc-300")}>
              {t(`images.kind.${k}`)}
            </button>
          ))}
        </span>
      </div>
      <p className="text-xs text-zinc-600 dark:text-zinc-400">
        {kind === "icon" ? t("images.iconHint") : <>{t("images.thumbHint")} <Term id="thumbnail">{t("glossary.thumbnail.term")}</Term></>}
      </p>
      <textarea className="input min-h-16 w-full text-sm" maxLength={500} placeholder={t(`images.scene.${kind}`)} value={scene} onChange={(e) => setScene(e.target.value)} />
      <div className="flex flex-wrap items-center gap-3">
        <Button variant="primary" icon={busy && !made ? Loader2 : Sparkles} disabled={busy || !ready} onClick={() => void generate()}>
          {busy && !made ? t("images.making") : t("images.make")}
        </Button>
        <span className="text-xs text-zinc-500 dark:text-zinc-400">{t(account === "codex" ? "images.costCodex" : "images.cost")}</span>
      </div>
      {!ready && <p className="text-xs text-amber-700 dark:text-amber-400">{t("images.needBrief")}</p>}
      {made && (
        <div className="space-y-2">
          <img src={`data:image/png;base64,${made.png}`} alt={t(`images.kind.${made.kind}`)} className={clsx("rounded-lg ring-1 ring-zinc-200 dark:ring-zinc-700", made.kind === "icon" ? "w-48" : "aspect-video w-full max-w-xl object-cover")} />
          <div className="flex flex-wrap items-center gap-2">
            <Button variant="primary" icon={Check} disabled={busy} onClick={() => void use()}>
              {t("images.use")}
            </Button>
            <Button variant="ghost" disabled={busy} onClick={() => void generate()}>
              {t("images.again")}
            </Button>
            <span className="text-xs text-zinc-500">{made.own === "codex" ? t("images.ownMade") : t("images.charged", { price: formatCredits(made.priceUsd, language) })}</span>
          </div>
        </div>
      )}
      {message && <p className={message.ok ? "text-sm text-emerald-700 dark:text-emerald-300" : "text-sm text-red-600 dark:text-red-400"}>{message.text}</p>}
    </div>
  );
}
