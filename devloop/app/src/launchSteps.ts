// The launch step in numbered parts, like the journey: prepare the page, the
// images, the products, the by-hand kit and the ads. What closes each part is
// a pure function of the launch overview and what this computer remembers
// doing (Roblox has no API to read back the kit), so it can be tested.
import { useCallback, useEffect, useRef, useState } from "react";
import type { LaunchOverview } from "./core";
import type { MessageKey } from "./i18n";
import { changeBoard, loadBoard } from "./boardRunner";

export const LAUNCH_STEPS = ["prepare", "images", "products", "paste", "public", "ads"] as const;
export type LaunchStep = (typeof LAUNCH_STEPS)[number];

/** What this computer did for the game's launch. */
// passesDone: every pass is on Roblox. idsToWire: products or passes were just made and their ids are not in the code yet.
// pageText: a fingerprint of the page text when it was last sent or pasted, so a later change to page.json reopens the part.
export type LaunchMarks = { imagesSent: boolean; productsDone: boolean; pasted: string[]; questionnaireSent?: boolean; passesDone?: boolean; idsToWire?: boolean; pageText?: string };
export const NO_MARKS: LaunchMarks = { imagesSent: false, productsDone: false, pasted: [], questionnaireSent: false };

export type LaunchStepState = "done" | "next" | "todo" | "optional";
export type LaunchStepView = { step: LaunchStep; state: LaunchStepState; status: MessageKey; params?: Record<string, number> };
export type LaunchView = { steps: LaunchStepView[]; next: LaunchStep | null };

type Status = { done: boolean | "optional"; status: MessageKey; params?: Record<string, number> };

/** The kit items that carry the page text (name, description, translations). */
export const isPageTextItem = (id: string): boolean => id === "name" || id === "description" || id.startsWith("translation:");

/** A short fingerprint of the page text (FNV-1a over name and description). */
export function pageTextPrint(page: { name: string; description: string } | null): string | undefined {
  if (!page) return undefined;
  let h = 0x811c9dc5;
  for (const ch of page.name + "\n" + page.description) {
    h ^= ch.codePointAt(0) ?? 0;
    h = Math.imul(h, 0x01000193) >>> 0;
  }
  return h.toString(16);
}

/** Has the page text changed since it was last sent or pasted? */
export function pageTextChanged(view: LaunchOverview, marks: LaunchMarks): boolean {
  return Boolean(marks.pageText && view.page && pageTextPrint(view.page) !== marks.pageText);
}

/** The kit items still counted as pasted: the text ones drop out when the text changed since. */
export function pastedNow(view: LaunchOverview, marks: LaunchMarks): string[] {
  return pageTextChanged(view, marks) ? marks.pasted.filter((id) => !isPageTextItem(id)) : marks.pasted;
}

export function launchStepsOf(view: LaunchOverview, marks: LaunchMarks): LaunchView {
  const page = view.page;
  const images = page ? (page.icon ? 1 : 0) + page.thumbnails.length : 0;
  // Going public has its own part; the page part is the rest of the kit.
  const kit = view.kit.map((item) => item.id).filter((id) => id !== "go_public");
  const done = pastedNow(view, marks);
  const pasted = kit.filter((id) => done.includes(id)).length;
  const status: Record<LaunchStep, Status> = {
    prepare: page ? { done: true, status: "launch.step.prepare.done" } : { done: false, status: view.pageProblem === "invalid" ? "launch.page.invalid" : "launch.step.prepare.todo" },
    images: !page
      ? { done: false, status: "launch.step.needsPage" }
      : marks.imagesSent
        ? { done: true, status: "launch.step.images.done" }
        : { done: false, status: images ? "launch.step.images.todo" : "launch.images.none" },
    // A game that sells nothing has no products.json once its page is ready.
    products:
      view.productsProblem === "invalid"
        ? { done: false, status: "launch.products.invalid" }
        : !view.products
          ? page
            ? { done: true, status: "launch.step.products.none" }
            : { done: false, status: "launch.step.needsPage" }
          : !marks.productsDone
            ? { done: false, status: "launch.step.products.todo", params: { n: view.products.length } }
            : view.passes && !marks.passesDone
              ? { done: false, status: "launch.step.products.passes", params: { n: view.passes.length } }
              : marks.idsToWire
                ? { done: false, status: "launch.step.products.wire" }
                : { done: true, status: "launch.step.products.done" },
    paste: !kit.length
      ? { done: false, status: "launch.kit.none" }
      : pasted === kit.length
        ? { done: true, status: "launch.step.paste.done" }
        : pageTextChanged(view, marks)
          ? { done: false, status: "launch.step.paste.changed" }
        : { done: false, status: "launch.step.paste.todo", params: { done: pasted, total: kit.length } },
    // The end of the launch: the questionnaire sent, then the game made public.
    public: marks.pasted.includes("go_public")
      ? { done: true, status: "launch.step.public.done" }
      : { done: false, status: marks.questionnaireSent ? "launch.step.public.ready" : "launch.step.public.todo" },
    ads: { done: "optional", status: "launch.step.ads.optional" },
  };
  const next = LAUNCH_STEPS.find((step) => status[step].done === false) ?? null;
  const steps = LAUNCH_STEPS.map((step): LaunchStepView => {
    const { done, status: key, params } = status[step];
    const state: LaunchStepState = done === "optional" ? "optional" : done ? "done" : step === next ? "next" : "todo";
    return params ? { step, state, status: key, params } : { step, state, status: key };
  });
  return { steps, next };
}

const MARKS_KEY = "pilotblox.launch";

function readAll(): Record<string, LaunchMarks> {
  try {
    return JSON.parse(localStorage.getItem(MARKS_KEY) ?? "{}") as Record<string, LaunchMarks>;
  } catch {
    return {};
  }
}

/** Two records of the same launch, joined: anything either says was done. */
export function mergeMarks(a: Partial<LaunchMarks> | undefined, b: Partial<LaunchMarks> | undefined): LaunchMarks {
  return {
    imagesSent: Boolean(a?.imagesSent || b?.imagesSent),
    productsDone: Boolean(a?.productsDone || b?.productsDone),
    pasted: [...new Set([...(a?.pasted ?? []), ...(b?.pasted ?? [])])],
    questionnaireSent: Boolean(a?.questionnaireSent || b?.questionnaireSent),
    passesDone: Boolean(a?.passesDone || b?.passesDone),
    // The newest record says whether ids still wait (the game's own first).
    idsToWire: Boolean(a?.idsToWire ?? b?.idsToWire),
    ...(a?.pageText || b?.pageText ? { pageText: a?.pageText ?? b?.pageText } : {}),
  };
}

/**
 * What was done for the game's launch, and a way to add to it. Kept in the
 * game's folder (board.json, out of git), so the installed app and any other
 * copy see the same; marks this computer kept before are carried over.
 */
export function useLaunchMarks(path: string): { marks: LaunchMarks; mark: (change: Partial<LaunchMarks>) => void } {
  const [marks, setMarks] = useState<LaunchMarks>(() => mergeMarks(NO_MARKS, readAll()[path]));
  useEffect(() => {
    let alive = true;
    const legacy = readAll()[path];
    setMarks(mergeMarks(NO_MARKS, legacy));
    void loadBoard(path).then(({ board }) => {
      if (!alive) return;
      const merged = mergeMarks(board.launch, legacy);
      setMarks(merged);
      // Old marks from this computer move into the game once.
      if (legacy && JSON.stringify(merged) !== JSON.stringify(mergeMarks(board.launch, undefined))) void changeBoard(path, (b) => ({ ...b, launch: merged })).catch(() => undefined);
    });
    return () => {
      alive = false;
    };
  }, [path]);
  // Saved outside React's state updater: a mark made just before the screen
  // changes (starting an agent run opens Build) is still written.
  const current = useRef(marks);
  current.current = marks;
  const mark = useCallback(
    (change: Partial<LaunchMarks>) => {
      const next = { ...current.current, ...change };
      current.current = next;
      setMarks(next);
      void changeBoard(path, (b) => ({ ...b, launch: { ...(b.launch ?? NO_MARKS), ...change } })).catch(() => undefined);
    },
    [path],
  );
  return { marks, mark };
}
