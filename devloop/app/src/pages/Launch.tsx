import clsx from "clsx";
import { ArrowLeft, ArrowRight, Bot, Check, ClipboardCopy, ExternalLink, Globe, Image as ImageIcon, Package, Rocket, Send, UserRound } from "lucide-react";
import { useCallback, useEffect, useState } from "react";
import { core, type GalleryImage, type KitItem, type LaunchOverview, type ProductsPlan, type SessionKind } from "../core";
import type { MessageKey } from "../i18n";
import { useErrorText, useLanguage } from "../language";
import { AdsCard } from "../components/AdsCard";
import { projectHref, settingsHref } from "../routes";
import { useRobloxStatus } from "../components/RobloxSignIn";
import { Badge, Button, Callout, Card, CardBody, CardHeader, LinkButton, Skeleton } from "../ui";
import { ImageMaker } from "../components/ImageMaker";
import { ImageGallery } from "../components/ImageGallery";
import { Term } from "../components/Term";
import { LAUNCH_STEPS, launchStepsOf, useLaunchMarks, type LaunchMarks, type LaunchStep, type LaunchStepView, isPageTextItem, pageTextChanged, pageTextPrint, pastedNow } from "../launchSteps";
import { confirmed } from "../confirm";
import { parseRoadmap, ROADMAP_FILE, serializeRoadmap, withLaunchDone } from "../roadmap";
import { publishedHere } from "../journey";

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

/** The game's launch (F5.5), in numbered parts like the journey: one part on screen at a time. */
export function Launch({ path, onChanged }: { path: string; onChanged?: () => void }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [view, setView] = useState<LaunchOverview | null>(null);
  const [error, setError] = useState<string | null>(null);
  const { marks, mark } = useLaunchMarks(path);
  const [picked, setPicked] = useState<LaunchStep | null>(null);

  const load = useCallback(() => {
    core.launchOverview(path).then(setView, (reason) => setError(errorText(reason)));
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [path]);
  useEffect(load, [load]);
  // After a change here (an image saved), the step's status at the top reads the files again too.
  const changed = useCallback(() => {
    load();
    onChanged?.();
  }, [load, onChanged]);
  useEffect(() => setPicked(null), [path]);

  const prepare = async () => {
    try {
      await core.setAgentProject(path);
      // Only the kind and a title go: what to write and how is the server's.
      await core.startSession(t("launch.prepare.title"), "launch_prepare", path);
      window.location.hash = projectHref(path, "build");
    } catch (reason) {
      setError(errorText(reason));
    }
  };

  const steps = view ? launchStepsOf(view, marks) : null;
  // The part the creator picked, or the first one still open; all done, the last one (the game is public).
  const current: LaunchStep = picked ?? steps?.next ?? (steps ? "public" : "prepare");
  const at = LAUNCH_STEPS.indexOf(current);
  const before = at > 0 ? LAUNCH_STEPS[at - 1] : null;
  const after = at < LAUNCH_STEPS.length - 1 ? LAUNCH_STEPS[at + 1] : null;
  const go = (step: LaunchStep) => {
    setPicked(step);
    document.getElementById("launch-steps")?.scrollIntoView({ block: "nearest" });
  };

  return (
    <div className="space-y-6">
      {error && <p className="rounded-lg bg-red-50 px-4 py-3 text-sm text-red-700 dark:bg-red-950/40 dark:text-red-300">{error}</p>}
      {!view || !steps ? (
        !error && <Skeleton className="h-64" />
      ) : (
        <>
          {(!view.universeId || !view.placeId) && (
            <Callout tone="amber" icon={Rocket} action={<LinkButton href={projectHref(path, "publish")}>{t("journey.publish.title")}</LinkButton>}>
              {t("launch.noIds")}
            </Callout>
          )}
          <LaunchStepper steps={steps.steps} current={current} onPick={go} />
          <div className="space-y-3">
            <p className="text-xs font-semibold uppercase tracking-wider text-indigo-600 dark:text-indigo-300">{t("launch.step.of", { n: at + 1, total: LAUNCH_STEPS.length })}</p>
            {current === "prepare" && (
              <Card>
                <CardHeader title={t("launch.prepare.title")} description={t("launch.prepare.hint")} icon={Bot} />
                <CardBody className="flex flex-wrap items-center gap-3">
                  <Badge tone={view.page ? "green" : "amber"}>{t(view.page ? "launch.page.ready" : (`launch.page.${view.pageProblem ?? "missing"}` as MessageKey))}</Badge>
                  <Badge tone={view.products ? "green" : "neutral"}>{t(view.products ? "launch.products.ready" : (`launch.products.${view.productsProblem ?? "missing"}` as MessageKey))}</Badge>
                  <Button variant="primary" icon={Bot} onClick={() => void prepare()}>
                    {t("launch.prepare.run")}
                  </Button>
                </CardBody>
              </Card>
            )}
            {current === "images" && <ImagesCard path={path} view={view} onChanged={changed} onSent={() => mark({ imagesSent: true })} />}
            {current === "products" && (
              <>
                <ProductsCard path={path} view={view} onDone={load} onAllThere={(made) => (setPicked("products"), mark(made ? { productsDone: true, idsToWire: true } : { productsDone: true }))} />
                {view.passes && <PassesCard path={path} view={view} onDone={load} onAllThere={(made) => (setPicked("products"), mark(made ? { passesDone: true, idsToWire: true } : { passesDone: true }))} />}
                {(view.products || view.passes) && <WireIdsCard path={path} waiting={Boolean(marks.idsToWire)} onAsked={() => mark({ idsToWire: false })} />}
              </>
            )}
            {current === "paste" && <KitCard path={path} view={view} marks={marks} mark={mark} />}
            {current === "public" && <PublicCard path={path} view={view} marks={marks} mark={mark} />}
            {current === "ads" && <AdsCard path={path} />}
          </div>
          <div className="flex items-center justify-between gap-3">
            {before ? (
              <Button variant="ghost" icon={ArrowLeft} onClick={() => go(before)}>
                {t("launch.step.back", { step: t(`launch.step.${before}.title`) })}
              </Button>
            ) : (
              <span />
            )}
            {after && (
              <Button onClick={() => go(after)}>
                {t("launch.step.next", { step: t(`launch.step.${after}.title`) })}
                <ArrowRight className="h-4 w-4" />
              </Button>
            )}
          </div>
        </>
      )}
    </div>
  );
}

/** The launch parts in a row, numbered, with what closes each one. */
function LaunchStepper({ steps, current, onPick }: { steps: LaunchStepView[]; current: LaunchStep; onPick: (step: LaunchStep) => void }) {
  const { t } = useLanguage();
  return (
    <ol id="launch-steps" aria-label={t("launch.steps.label")} className="grid grid-cols-1 gap-2 sm:grid-cols-5">
      {steps.map((view, index) => {
        const active = view.step === current;
        return (
          <li key={view.step}>
            <button
              type="button"
              onClick={() => onPick(view.step)}
              aria-current={active ? "step" : undefined}
              className={clsx(
                "focus-ring flex h-full w-full items-start gap-2.5 rounded-xl border px-3 py-2.5 text-left transition-colors",
                active
                  ? "border-indigo-500 bg-indigo-50 dark:border-indigo-400 dark:bg-indigo-500/10"
                  : "border-zinc-200 bg-white hover:border-zinc-300 hover:bg-zinc-50 dark:border-zinc-800 dark:bg-zinc-900 dark:hover:border-zinc-700 dark:hover:bg-zinc-800/60",
              )}
            >
              <span
                className={clsx(
                  "mt-0.5 flex h-6 w-6 shrink-0 items-center justify-center rounded-full text-xs font-semibold",
                  view.state === "done" ? "bg-emerald-500 text-white" : view.state === "next" ? "bg-brand-yellow text-zinc-950" : "bg-zinc-100 text-zinc-500 dark:bg-zinc-800 dark:text-zinc-400",
                )}
              >
                {view.state === "done" ? <Check className="h-3.5 w-3.5" strokeWidth={3.5} /> : index + 1}
              </span>
              <span className="min-w-0">
                <span className="block text-sm font-medium text-zinc-900 dark:text-zinc-100">{t(`launch.step.${view.step}.title`)}</span>
                <span className={clsx("block text-xs", view.state === "next" ? "font-medium text-amber-700 dark:text-brand-yellow" : "text-zinc-500 dark:text-zinc-400")}>{t(view.status, view.params)}</span>
              </span>
            </button>
          </li>
        );
      })}
    </ol>
  );
}

function ImagesCard({ path, view, onChanged, onSent }: { path: string; view: LaunchOverview; onChanged: () => void; onSent: () => void }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [images, setImages] = useState<GalleryImage[] | null>(null);
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState<{ ok: boolean; text: string } | null>(null);
  const picked = (view.page?.icon ? 1 : 0) + (view.page?.thumbnails.length ?? 0);

  const loadImages = useCallback(() => {
    core.projectImages(path).then(setImages, () => setImages([]));
  }, [path]);
  useEffect(loadImages, [loadImages]);
  // A new, picked or deleted image: the gallery and the page text are read again.
  const changed = () => {
    loadImages();
    onChanged();
  };

  const send = async () => {
    if (!view.placeId || !(await confirmed(t("launch.images.confirm", { place: view.placeId, n: picked })))) return;
    setBusy(true);
    setMessage(null);
    try {
      const done = await core.launchImages(path, view.placeId);
      setMessage({ ok: true, text: t("launch.images.done", { n: (done.icon ? 1 : 0) + done.thumbnails.length }) });
      onSent();
    } catch (reason) {
      setMessage({ ok: false, text: errorText(reason) });
    } finally {
      setBusy(false);
    }
  };

  return (
    <Card>
      <CardHeader title={t("launch.images.title")} description={t("launch.images.hint")} icon={ImageIcon} />
      <CardBody className="space-y-4">
        <ImageMaker path={path} view={view} images={images} onSaved={changed} />
        <ImageGallery path={path} view={view} images={images} onChanged={changed} />
        <div className="flex flex-wrap items-center gap-3">
          <Button variant="primary" icon={Rocket} disabled={busy || picked === 0 || !view.placeId} onClick={() => void send()}>
            {t("launch.images.send")}
          </Button>
          <span className="text-xs text-zinc-500 dark:text-zinc-400">{picked === 0 ? t("launch.images.none") : t("gallery.sendHint", { n: picked })}</span>
        </div>
        {message && <p className={message.ok ? "text-sm text-emerald-700 dark:text-emerald-300" : "text-sm text-red-600 dark:text-red-400"}>{message.text}</p>}
      </CardBody>
    </Card>
  );
}

function ProductsCard({ path, view, onDone, onAllThere }: { path: string; view: LaunchOverview; onDone: () => void; onAllThere: (made: boolean) => void }) {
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
      if (!plan || !(await confirmed(t("launch.products.confirm", { n: plan.create.length })))) return;
      const done = await core.launchProductsApply(path, plan.token);
      setMessage({ ok: true, text: t("launch.products.done", { created: done.created, reused: done.reused }) });
      setPlan(null);
      onAllThere(true);
      onDone();
    });

  return (
    <Card>
      <CardHeader title={<Term id="devProduct">{t("launch.products.title")}</Term>} description={t("launch.products.hint")} icon={Package} />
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
          <Button disabled={busy || !view.products || !view.universeId} onClick={() => void run(async () => {
                const checked = await core.launchProductsPlan(path);
                setPlan(checked);
                if (checked.create.length === 0) onAllThere(false);
              })}>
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

/**
 * Game passes (bought once, kept for good) from `passes.json`, made with the
 * Roblox sign-in after a confirmation; passes already there with the same
 * name are kept. The ids go to `passes.ids.json`.
 */
function PassesCard({ path, view, onDone, onAllThere }: { path: string; view: LaunchOverview; onDone: () => void; onAllThere: (made: boolean) => void }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const roblox = useRobloxStatus();
  const [plan, setPlan] = useState<ProductsPlan | null>(null);
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState<{ ok: boolean; text: string } | null>(null);
  const signedIn = roblox.status?.signedIn === true;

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
      if (!plan || !(await confirmed(t("launch.passes.confirm", { n: plan.create.length, names: plan.create.map((p) => `${p.name} (${p.price} R$)`).join(", ") })))) return;
      const done = await core.launchPassesApply(path, plan.token);
      setMessage({ ok: true, text: t("launch.passes.done", { created: done.created, reused: done.reused }) });
      setPlan(null);
      onAllThere(true);
      onDone();
    });

  return (
    <Card>
      <CardHeader title={t("launch.passes.title")} description={t("launch.passes.hint")} icon={Package} />
      <CardBody className="space-y-3">
        <ul className="divide-y divide-zinc-100 text-sm dark:divide-zinc-800">
          {(view.passes ?? []).map((p) => {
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
        {!signedIn && <p className="text-sm text-amber-700 dark:text-amber-300">{t("launch.passes.signIn")}</p>}
        <div className="flex flex-wrap gap-2">
          <Button
            disabled={busy || !view.universeId || !signedIn}
            onClick={() =>
              void run(async () => {
                const checked = await core.launchPassesPlan(path);
                setPlan(checked);
                if (checked.create.length === 0) onAllThere(false);
              })
            }
          >
            {t("launch.products.check")}
          </Button>
          {plan && plan.create.length > 0 && (
            <Button variant="primary" disabled={busy} onClick={() => void create()}>
              {t("launch.passes.create", { n: plan.create.length })}
            </Button>
          )}
        </div>
        {plan && plan.create.length === 0 && <p className="text-sm text-emerald-700 dark:text-emerald-300">{t("launch.passes.allThere")}</p>}
        {message && <p className={message.ok ? "text-sm text-emerald-700 dark:text-emerald-300" : "text-sm text-red-600 dark:text-red-400"}>{message.text}</p>}
      </CardBody>
    </Card>
  );
}

/**
 * Starts the agent on a request the app wrote (no text for the creator to
 * check first, like "Prepare the page"), then shows it working on Build.
 */
async function startAgent(path: string, task: string, kind: SessionKind): Promise<void> {
  await core.setAgentProject(path);
  await core.startSession(task, kind, path);
  window.location.hash = projectHref(path, "build");
}

/** After creating products or passes: the agent copies their ids into the game's code. */
function WireIdsCard({ path, waiting, onAsked }: { path: string; waiting: boolean; onAsked: () => void }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [error, setError] = useState<string | null>(null);
  return (
    <Callout
      icon={Bot}
      tone={waiting ? "amber" : undefined}
      action={
        <Button
          variant={waiting ? "primary" : undefined}
          onClick={() =>
            void startAgent(path, t("launch.wire.task"), "cycle").then(onAsked, (reason) => setError(errorText(reason)))
          }
        >
          {t("launch.wire.run")}
        </Button>
      }
    >
      {t("launch.wire.hint")}
      {error && <span className="mt-1 block text-red-600 dark:text-red-400">{error}</span>}
    </Callout>
  );
}

/**
 * With the creator signed in to Roblox (decision 14): the page text and going
 * public are sent from here, each after a confirmation, instead of pasted.
 */
function AccountActions({ path, view, marks, mark }: { path: string; view: LaunchOverview; marks: LaunchMarks; mark: (change: Partial<LaunchMarks>) => void }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const { status } = useRobloxStatus();
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState<{ ok: boolean; text: string } | null>(null);
  if (!status) return null;
  if (!status.signedIn || !status.account) {
    return (
      <Callout tone="brand" icon={UserRound} action={<LinkButton href={settingsHref("key")}>{t("robloxAccount.signIn")}</LinkButton>}>
        {t("launch.account.signIn")}
      </Callout>
    );
  }
  const universe = view.universeId;
  const textIds = view.kit.map((item) => item.id).filter(isPageTextItem);
  const changed = pageTextChanged(view, marks);
  const run = async (confirmText: string, action: (universe: number) => Promise<string>, done: string[], extra: Partial<LaunchMarks> = {}) => {
    if (!universe || !(await confirmed(confirmText))) return;
    setBusy(true);
    setMessage(null);
    try {
      setMessage({ ok: true, text: await action(universe) });
      mark({ pasted: [...new Set([...marks.pasted, ...done])], ...extra });
    } catch (reason) {
      setMessage({ ok: false, text: errorText(reason) });
    } finally {
      setBusy(false);
    }
  };
  return (
    <div className="space-y-3 rounded-lg border border-emerald-200 bg-emerald-50/60 p-3 dark:border-emerald-500/30 dark:bg-emerald-500/5">
      <p className="font-medium text-zinc-900 dark:text-zinc-100">{t("launch.account.title")}</p>
      <p className="text-sm text-zinc-600 dark:text-zinc-400">{t("launch.account.hint", { name: status.account.displayName })}</p>
      {changed && <p className="text-sm font-medium text-amber-700 dark:text-amber-300">{t("launch.account.textChanged")}</p>}
      <div className="flex flex-wrap gap-2">
        <Button
          variant="primary"
          icon={Send}
          disabled={busy || !universe || !view.page}
          onClick={() =>
            void run(
              t("launch.account.textConfirm", { universe: universe ?? 0, n: view.page?.languages.length ?? 0 }),
              async (id) => {
                const sent = await core.robloxPageText(path, id);
                return t("launch.account.textDone", { languages: sent.languages.join(", ") || "—" });
              },
              textIds,
              { pageText: pageTextPrint(view.page) },
            )
          }
        >
          {t("launch.account.text")}
        </Button>
        {view.kit.some((item) => item.id === "server_size") && (
          <Button
            icon={UserRound}
            disabled={busy || !universe}
            onClick={() =>
              void run(
                t("launch.account.sizeConfirm", { universe: universe ?? 0 }),
                async (id) => t("launch.account.sizeDone", { n: await core.robloxServerSize(path, id) }),
                ["server_size"],
              )
            }
          >
            {t("launch.account.size")}
          </Button>
        )}
      </div>
      {message && <p className={message.ok ? "text-sm text-emerald-700 dark:text-emerald-300" : "text-sm text-red-600 dark:text-red-400"}>{message.text}</p>}
    </div>
  );
}

/** The game is public: the roadmap's launch step is done (saved at once when it is the only change). */
async function tickLaunchStep(path: string, message: string): Promise<void> {
  const file = await core.readProjectFile(path, ROADMAP_FILE).catch(() => null);
  const roadmap = parseRoadmap(file?.text ?? null);
  const changed = roadmap && withLaunchDone(roadmap);
  if (!changed) return;
  await core.writeProjectFile(path, ROADMAP_FILE, serializeRoadmap(changed), file?.hash ?? null).catch(() => undefined);
  const pending = await core.workingChanges(path).catch(() => null);
  if (pending && pending.length === 1 && pending[0].path === ROADMAP_FILE) await core.commitChanges(path, message).catch(() => undefined);
}

/**
 * The Maturity & Compliance questionnaire (an experience cannot go public
 * without it): fetch the questions, let the agent answer them from the code,
 * see the rating Roblox would give, then send, each after the creator sees it.
 */
/**
 * The last part: what a public game needs (a live version, the page, the
 * pictures, the questionnaire), each ticked or with where to do it, then
 * the questionnaire and "Make the game public" (after a confirmation).
 */
function PublicCard({ path, view, marks, mark }: { path: string; view: LaunchOverview; marks: LaunchMarks; mark: (change: Partial<LaunchMarks>) => void }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const { status } = useRobloxStatus();
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState<{ ok: boolean; text: string } | null>(null);
  const universe = view.universeId;
  const isPublic = marks.pasted.includes("go_public");
  const checks: { ok: boolean; label: MessageKey; href?: string }[] = [
    { ok: publishedHere(path), label: "launch.public.live", href: projectHref(path, "publish") },
    { ok: marks.pasted.includes("name"), label: "launch.public.page" },
    { ok: marks.imagesSent, label: "launch.public.images" },
    { ok: Boolean(marks.questionnaireSent), label: "launch.public.quiz" },
  ];
  const makePublic = async () => {
    if (!universe || !(await confirmed(t("launch.account.publicConfirm", { universe })))) return;
    setBusy(true);
    setMessage(null);
    try {
      await core.robloxMakePublic(path, universe);
      mark({ pasted: [...new Set([...marks.pasted, "go_public"])] });
      await tickLaunchStep(path, t("roadmap.tickedCommit", { title: t("roadmap.item.launch") }));
      setMessage({ ok: true, text: t("launch.account.publicDone") });
    } catch (reason) {
      setMessage({ ok: false, text: errorText(reason) });
    } finally {
      setBusy(false);
    }
  };
  return (
    <Card>
      <CardHeader title={t("launch.step.public.title")} description={t("launch.public.hint")} icon={Globe} />
      <CardBody className="space-y-4">
        <ul className="space-y-1.5 text-sm">
          {checks.map((c) => (
            <li key={c.label} className="flex items-center gap-2">
              <span className={clsx("flex h-5 w-5 shrink-0 items-center justify-center rounded-full", c.ok ? "bg-emerald-500 text-white" : "bg-zinc-200 dark:bg-zinc-700")}>{c.ok && <Check className="h-3 w-3" strokeWidth={3.5} />}</span>
              <span className={c.ok ? "text-zinc-800 dark:text-zinc-200" : "text-zinc-600 dark:text-zinc-400"}>{t(c.label)}</span>
              {!c.ok && c.href && (
                <a href={c.href} className="focus-ring rounded text-xs font-medium text-indigo-600 hover:text-indigo-500 dark:text-indigo-300">
                  {t("launch.public.go")}
                </a>
              )}
            </li>
          ))}
        </ul>
        {!status?.signedIn ? (
          <Callout tone="brand" icon={UserRound} action={<LinkButton href={settingsHref("key")}>{t("robloxAccount.signIn")}</LinkButton>}>
            {t("launch.account.signIn")}
          </Callout>
        ) : (
          <>
            <Questionnaire path={path} view={view} onSent={() => mark({ questionnaireSent: true })} />
            {isPublic ? (
              <p className="text-sm font-medium text-emerald-700 dark:text-emerald-300">{t("launch.public.isPublic")}</p>
            ) : (
              <Button variant="primary" icon={Globe} disabled={busy || !universe} onClick={() => void makePublic()}>
                {t("launch.account.public")}
              </Button>
            )}
          </>
        )}
        {message && <p className={message.ok ? "text-sm text-emerald-700 dark:text-emerald-300" : "text-sm text-red-600 dark:text-red-400"}>{message.text}</p>}
      </CardBody>
    </Card>
  );
}

function Questionnaire({ path, view, onSent }: { path: string; view: LaunchOverview; onSent?: () => void }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState<{ ok: boolean; text: string } | null>(null);
  const [rating, setRating] = useState<{ labels: string[]; canSubmit: boolean; notes: string } | null>(null);
  const universe = view.universeId;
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
  return (
    <div className="space-y-2 rounded-md bg-white/70 p-3 dark:bg-zinc-900/60">
      <p className="text-sm font-medium text-zinc-900 dark:text-zinc-100">{t("launch.quiz.title")}</p>
      <p className="text-xs text-zinc-600 dark:text-zinc-400">{t("launch.quiz.hint")}</p>
      <div className="flex flex-wrap gap-2">
        <Button
          size="sm"
          disabled={busy || !universe}
          onClick={() =>
            void run(async () => {
              const got = await core.robloxQuestionnaireFetch(path);
              setMessage({ ok: true, text: t("launch.quiz.fetched", { n: got.questions }) });
            })
          }
        >
          {t("launch.quiz.fetch")}
        </Button>
        <Button
          size="sm"
          icon={Bot}
          disabled={busy}
          onClick={() => void run(() => startAgent(path, t("launch.quiz.task"), "launch_prepare"))}
        >
          {t("launch.quiz.answer")}
        </Button>
        <Button
          size="sm"
          disabled={busy || !universe}
          onClick={() =>
            void run(async () => {
              setRating(await core.robloxQuestionnairePreview(path));
            })
          }
        >
          {t("launch.quiz.preview")}
        </Button>
        {rating?.canSubmit && universe && (
          <Button
            size="sm"
            variant="primary"
            icon={Send}
            disabled={busy}
            onClick={() =>
              void run(async () => {
                if (!(await confirmed(t("launch.quiz.confirm", { universe, rating: rating.labels.join(", ") || "—" })))) return;
                await core.robloxQuestionnaireSubmit(path, universe);
                setMessage({ ok: true, text: t("launch.quiz.sent") });
                onSent?.();
              })
            }
          >
            {t("launch.quiz.submit")}
          </Button>
        )}
      </div>
      {rating && (
        <div className="space-y-1 text-sm">
          <p className="text-zinc-800 dark:text-zinc-200">{t("launch.quiz.rating", { labels: rating.labels.join(" · ") || "—" })}</p>
          {rating.notes && <p className="text-xs text-amber-700 dark:text-amber-300">{t("launch.quiz.notes", { notes: rating.notes })}</p>}
          {!rating.canSubmit && <p className="text-xs text-red-600 dark:text-red-400">{t("launch.quiz.blocked")}</p>}
        </div>
      )}
      {message && <p className={message.ok ? "text-sm text-emerald-700 dark:text-emerald-300" : "text-sm text-red-600 dark:text-red-400"}>{message.text}</p>}
    </div>
  );
}

function KitCard({ path, view, marks, mark }: { path: string; view: LaunchOverview; marks: LaunchMarks; mark: (change: Partial<LaunchMarks>) => void }) {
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
        {/* Signed in: the questionnaire and going public do not wait for the page text (sending the text does). */}
        {view.universeId && <AccountActions path={path} view={view} marks={marks} mark={mark} />}
        {view.kit.length === 0 ? (
          <p className="text-sm text-zinc-500">{t("launch.kit.none")}</p>
        ) : (
          view.kit.map((item) => {
            const { kind, language } = kitKind(item);
            const steps = Array.from({ length: KIT_STEPS[kind] ?? 0 }, (_, i) => t(`launch.kit.${kind}.step${i + 1}` as MessageKey, { language: language ?? "" }));
            const issues = problems(item);
            const pasted = pastedNow(view, marks).includes(item.id);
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
                <label className="flex w-fit cursor-pointer items-center gap-2 text-sm text-zinc-700 dark:text-zinc-300">
                  <input
                    type="checkbox"
                    className="h-4 w-4 rounded border-zinc-300 text-indigo-600 focus:ring-indigo-500 dark:border-zinc-700"
                    checked={pasted}
                    onChange={(event) => {
                      // Ticking a text item after the text changed: the other text items wait for the new text too.
                      const kept = pastedNow(view, marks);
                      mark({
                        pasted: event.target.checked ? [...new Set([...kept, item.id])] : kept.filter((id) => id !== item.id),
                        ...(event.target.checked && isPageTextItem(item.id) ? { pageText: pageTextPrint(view.page) } : {}),
                      });
                    }}
                  />
                  {t("launch.kit.pasted")}
                </label>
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
