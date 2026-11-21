// The launch step in numbered parts, like the journey: prepare the page, the
// images, the products, the by-hand kit and the ads. What closes each part is
// a pure function of the launch overview and what this computer remembers
// doing (Roblox has no API to read back the kit), so it can be tested.
import { useCallback, useEffect, useState } from "react";
import type { LaunchOverview } from "./core";
import type { MessageKey } from "./i18n";

export const LAUNCH_STEPS = ["prepare", "images", "products", "paste", "ads"] as const;
export type LaunchStep = (typeof LAUNCH_STEPS)[number];

/** What this computer did for the game's launch. */
export type LaunchMarks = { imagesSent: boolean; productsDone: boolean; pasted: string[] };
export const NO_MARKS: LaunchMarks = { imagesSent: false, productsDone: false, pasted: [] };

export type LaunchStepState = "done" | "next" | "todo" | "optional";
export type LaunchStepView = { step: LaunchStep; state: LaunchStepState; status: MessageKey; params?: Record<string, number> };
export type LaunchView = { steps: LaunchStepView[]; next: LaunchStep | null };

type Status = { done: boolean | "optional"; status: MessageKey; params?: Record<string, number> };

export function launchStepsOf(view: LaunchOverview, marks: LaunchMarks): LaunchView {
  const page = view.page;
  const images = page ? (page.icon ? 1 : 0) + page.thumbnails.length : 0;
  const kit = view.kit.map((item) => item.id);
  const pasted = kit.filter((id) => marks.pasted.includes(id)).length;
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
          : marks.productsDone
            ? { done: true, status: "launch.step.products.done" }
            : { done: false, status: "launch.step.products.todo", params: { n: view.products.length } },
    paste: !kit.length
      ? { done: false, status: "launch.kit.none" }
      : pasted === kit.length
        ? { done: true, status: "launch.step.paste.done" }
        : { done: false, status: "launch.step.paste.todo", params: { done: pasted, total: kit.length } },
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

/** What this computer remembers doing for the game's launch, and a way to add to it. */
export function useLaunchMarks(path: string): { marks: LaunchMarks; mark: (change: Partial<LaunchMarks>) => void } {
  const [marks, setMarks] = useState<LaunchMarks>(() => ({ ...NO_MARKS, ...readAll()[path] }));
  useEffect(() => setMarks({ ...NO_MARKS, ...readAll()[path] }), [path]);
  const mark = useCallback(
    (change: Partial<LaunchMarks>) => {
      setMarks((current) => {
        const next = { ...current, ...change };
        try {
          localStorage.setItem(MARKS_KEY, JSON.stringify({ ...readAll(), [path]: next }));
        } catch {
          // storage unavailable: the marks last until the screen closes
        }
        return next;
      });
    },
    [path],
  );
  return { marks, mark };
}
