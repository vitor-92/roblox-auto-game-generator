import { ArrowLeft, Bot, ClipboardCopy, ExternalLink, Image as ImageIcon, Package, Rocket } from "lucide-react";
import { useCallback, useEffect, useState } from "react";
import { core, type KitItem, type LaunchOverview, type ProductsPlan } from "../core";
import type { MessageKey } from "../i18n";
import { useErrorText, useLanguage } from "../language";
import { AdsCard } from "../components/AdsCard";
import { Badge, Button, Card, CardBody, CardHeader, PageHeader, Skeleton } from "../ui";

/** Roblox's limits for the page text (what the kit warns about). */
export const NAME_LIMIT = 50;
export const DESCRIPTION_LIMIT = 1000;

/** Problems with a text before pasting it: empty or over the limit, in characters. */
export function textProblems(text: string, limit: number): ("empty" | "too_long")[] {
  const out: ("empty" | "too_long")[] = [];
  if (!text.trim()) out.push("empty");
  if ([...text].length > limit) out.push("too_long");
  return out;
}

/** The kind of a kit item (its id without the language), for its texts. */
export function kitKind(item: Pick<KitItem, "id">): { kind: string; language?: string } {
  const [kind, language] = item.id.split(":");
  return language ? { kind, language } : { kind };
}

const KIT_STEPS: Record<string, number> = { name: 2, description: 2, translation: 3, questionnaire: 3, server_size: 2, go_public: 3 };

/** The task the agent gets to prepare the page files (it writes them in the project, like any cycle). */
export const PREPARE_TASK =
  "Prepare this game's Roblox page for launch. Write page.json at the project root with: name (at most 50 characters), description (at most 1000 characters, what the game is and why it is fun), translations for pt, es and zh-cn (languageCode, name, description), icon and thumbnails (files under assets/, with altText) if images exist, and serverSize if the game design says it. If products.json is missing and the game sells developer products, write it from the code (key, name, price in Robux, description). Do not invent features the game does not have. Run the checks and update STATE.md.";

/** The game's launch (F5.5): products, icon and thumbnails, and the copy-and-paste kit. */
export function Launch({ path, name }: { path: string; name: string }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [view, setView] = useState<LaunchOverview | null>(null);
  const [error, setError] = useState<string | null>(null);

  const load = useCallback(() => {
    core.launchOverview(path).then(setView, (reason) => setError(errorText(reason)));
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [path]);
  useEffect(load, [load]);

  const prepare = async () => {
    try {
      await core.setAgentProject(path);
      await core.startSession(PREPARE_TASK);
      window.location.hash = `#/project/${encodeURIComponent(path)}`;
    } catch (reason) {
      setError(errorText(reason));
    }
  };

  return (
    <div className="space-y-6">
      <PageHeader
        eyebrow={
          <a href={`#/project/${encodeURIComponent(path)}`} className="focus-ring inline-flex items-center gap-1 rounded hover:text-zinc-900 dark:hover:text-zinc-100">
            <ArrowLeft className="h-3.5 w-3.5" />
            {name}
          </a>
        }
        title={t("launch.title")}
        description={t("launch.hint")}
      />
      {error && <p className="rounded-lg bg-red-50 px-4 py-3 text-sm text-red-700 dark:bg-red-950/40 dark:text-red-300">{error}</p>}
      {!view ? (
        !error && <Skeleton className="h-64" />
      ) : (
        <>
          {(!view.universeId || !view.placeId) && <p className="rounded-lg bg-amber-50 px-4 py-3 text-sm text-amber-900 dark:bg-amber-500/10 dark:text-amber-200">{t("launch.noIds")}</p>}
          <Card>
            <CardHeader title={t("launch.prepare.title")} description={t("launch.prepare.hint")} icon={Bot} />
            <CardBody className="flex flex-wrap items-center gap-3">
              <Badge tone={view.page ? "green" : "amber"}>{t(view.page ? "launch.page.ready" : `launch.page.${view.pageProblem ?? "missing"}` as MessageKey)}</Badge>
              <Badge tone={view.products ? "green" : "neutral"}>{t(view.products ? "launch.products.ready" : `launch.products.${view.productsProblem ?? "missing"}` as MessageKey)}</Badge>
              <Button variant="primary" icon={Bot} onClick={() => void prepare()}>
                {t("launch.prepare.run")}
              </Button>
            </CardBody>
          </Card>
          <ImagesCard path={path} view={view} />
          <ProductsCard path={path} view={view} onDone={load} />
          <KitCard view={view} />
          <AdsCard path={path} />
        </>
      )}
    </div>
  );
}

function ImagesCard({ path, view }: { path: string; view: LaunchOverview }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [previews, setPreviews] = useState<Record<string, string>>({});
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState<{ ok: boolean; text: string } | null>(null);
  const files = [...(view.page?.icon ? [view.page.icon] : []), ...(view.page?.thumbnails.map((th) => th.file) ?? [])];

  useEffect(() => {
    for (const file of files) core.launchImage(path, file).then((url) => setPreviews((p) => ({ ...p, [file]: url })), () => undefined);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [path, files.join("|")]);

  const send = async () => {
    if (!view.placeId || !window.confirm(t("launch.images.confirm", { place: view.placeId, n: files.length }))) return;
    setBusy(true);
    setMessage(null);
    try {
      const done = await core.launchImages(path, view.placeId);
      setMessage({ ok: true, text: t("launch.images.done", { n: (done.icon ? 1 : 0) + done.thumbnails.length }) });
    } catch (reason) {
      setMessage({ ok: false, text: errorText(reason) });
    } finally {
      setBusy(false);
    }
  };

  return (
    <Card>
      <CardHeader title={t("launch.images.title")} description={t("launch.images.hint")} icon={ImageIcon} />
      <CardBody className="space-y-3">
        {files.length === 0 ? (
          <p className="text-sm text-zinc-500">{t("launch.images.none")}</p>
        ) : (
          <div className="flex flex-wrap gap-3">
            {files.map((file, i) => (
              <figure key={file} className="w-40 space-y-1">
                {previews[file] ? <img src={previews[file]} alt={file} className="aspect-video w-full rounded-lg object-cover ring-1 ring-zinc-200 dark:ring-zinc-800" /> : <Skeleton className="aspect-video w-full" />}
                <figcaption className="truncate text-xs text-zinc-500">{i === 0 && view.page?.icon ? t("launch.images.icon") : file}</figcaption>
              </figure>
            ))}
          </div>
        )}
        <Button variant="primary" icon={Rocket} disabled={busy || files.length === 0 || !view.placeId} onClick={() => void send()}>
          {t("launch.images.send")}
        </Button>
        {message && <p className={message.ok ? "text-sm text-emerald-700 dark:text-emerald-300" : "text-sm text-red-600 dark:text-red-400"}>{message.text}</p>}
      </CardBody>
    </Card>
  );
}

function ProductsCard({ path, view, onDone }: { path: string; view: LaunchOverview; onDone: () => void }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [plan, setPlan] = useState<ProductsPlan | null>(null);
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState<{ ok: boolean; text: string } | null>(null);

  const run = async (action: () => Promise<void>) => {
    setBusy(true);
    setMessage(null);
    try {
      await action();
    } catch (reason) {
      setMessage({ ok: false, text: errorText(reason) });
    } finally {
      setBusy(false);
    }
  };

  const create = () =>
    run(async () => {
      if (!plan || !window.confirm(t("launch.products.confirm", { n: plan.create.length }))) return;
      const done = await core.launchProductsApply(path, plan.token);
      setMessage({ ok: true, text: t("launch.products.done", { created: done.created, reused: done.reused }) });
      setPlan(null);
      onDone();
    });

  return (
    <Card>
      <CardHeader title={t("launch.products.title")} description={t("launch.products.hint")} icon={Package} />
      <CardBody className="space-y-3">
        {!view.products ? (
          <p className="text-sm text-zinc-500">{t(`launch.products.${view.productsProblem ?? "missing"}` as MessageKey)}</p>
        ) : (
          <ul className="divide-y divide-zinc-100 text-sm dark:divide-zinc-800">
            {view.products.map((p) => {
              const state = plan ? (plan.create.some((c) => c.key === p.key) ? "new" : "exists") : null;
              return (
                <li key={p.key} className="flex items-center gap-3 py-1.5">
                  <span className="mr-auto text-zinc-900 dark:text-zinc-100">{p.name}</span>
                  <span className="tabular-nums text-zinc-500">{t("launch.products.price", { price: p.price })}</span>
                  {state && <Badge tone={state === "new" ? "amber" : "green"}>{t(`launch.products.${state}`)}</Badge>}
                </li>
              );
            })}
          </ul>
        )}
        <div className="flex flex-wrap gap-2">
          <Button disabled={busy || !view.products || !view.universeId} onClick={() => void run(async () => setPlan(await core.launchProductsPlan(path)))}>
            {t("launch.products.check")}
          </Button>
          {plan && plan.create.length > 0 && (
            <Button variant="primary" disabled={busy} onClick={() => void create()}>
              {t("launch.products.create", { n: plan.create.length })}
            </Button>
          )}
        </div>
        {plan && plan.create.length === 0 && <p className="text-sm text-emerald-700 dark:text-emerald-300">{t("launch.products.allThere")}</p>}
        {message && <p className={message.ok ? "text-sm text-emerald-700 dark:text-emerald-300" : "text-sm text-red-600 dark:text-red-400"}>{message.text}</p>}
      </CardBody>
    </Card>
  );
}

function KitCard({ view }: { view: LaunchOverview }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [copied, setCopied] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  const copy = async (item: KitItem) => {
    if (!item.copy) return;
    await navigator.clipboard.writeText(item.copy);
    setCopied(item.id);
  };
  const problems = (item: KitItem): string[] => {
    const { kind } = kitKind(item);
    const page = view.page;
    if (!page) return [];
    const list: { field: string; issue: string }[] = [];
    if (kind === "name") textProblems(page.name, NAME_LIMIT).forEach((issue) => list.push({ field: "name", issue }));
    if (kind === "description") textProblems(page.description, DESCRIPTION_LIMIT).forEach((issue) => list.push({ field: "description", issue }));
    return list.map(({ field, issue }) => t(`launch.kit.${issue}` as MessageKey, { limit: field === "name" ? NAME_LIMIT : DESCRIPTION_LIMIT }));
  };

  return (
    <Card>
      <CardHeader title={t("launch.kit.title")} description={t("launch.kit.hint")} icon={ClipboardCopy} />
      <CardBody className="space-y-4">
        {view.kit.length === 0 ? (
          <p className="text-sm text-zinc-500">{t("launch.kit.none")}</p>
        ) : (
          view.kit.map((item) => {
            const { kind, language } = kitKind(item);
            const steps = Array.from({ length: KIT_STEPS[kind] ?? 0 }, (_, i) => t(`launch.kit.${kind}.step${i + 1}` as MessageKey, { language: language ?? "" }));
            const issues = problems(item);
            return (
              <div key={item.id} className="space-y-2 rounded-lg border border-zinc-100 p-3 dark:border-zinc-800">
                <div className="flex flex-wrap items-center gap-2">
                  <span className="mr-auto font-medium text-zinc-900 dark:text-zinc-100">{KIT_STEPS[kind] ? t(`launch.kit.${kind}.title` as MessageKey, { language: language ?? "" }) : item.title}</span>
                  {item.copy && (
                    <Button size="sm" icon={ClipboardCopy} onClick={() => void copy(item).catch((reason) => setError(errorText(reason)))}>
                      {copied === item.id ? t("launch.kit.copied") : t("launch.kit.copy")}
                    </Button>
                  )}
                  <Button size="sm" icon={ExternalLink} onClick={() => void core.openCreatorHub(item.link).catch((reason) => setError(errorText(reason)))}>
                    {t("launch.kit.open")}
                  </Button>
                </div>
                <ol className="list-decimal space-y-0.5 pl-5 text-sm text-zinc-600 dark:text-zinc-400">{(steps.length ? steps : item.steps).map((step, i) => <li key={i}>{step}</li>)}</ol>
                {issues.map((issue) => (
                  <p key={issue} className="text-sm text-amber-700 dark:text-amber-300">
                    {issue}
                  </p>
                ))}
              </div>
            );
          })
        )}
        {error && <p className="text-sm text-red-600 dark:text-red-400">{error}</p>}
      </CardBody>
    </Card>
  );
}
