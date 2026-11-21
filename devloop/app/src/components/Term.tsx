import { useId, useState, type ReactNode } from "react";
import { useLanguage } from "../language";

/** Technical words that get a plain explanation on hover or focus. */
export const TERMS = ["experience", "place", "ids", "openCloud", "studio", "checks", "savePoint", "rojo", "devProduct", "secret", "token", "telemetry", "thumbnail", "repository"] as const;
export type TermId = (typeof TERMS)[number];

/** A word with a dotted underline; hovering, focusing or tapping it shows what it means. */
export function Term({ id, children }: { id: TermId; children: ReactNode }) {
  const { t } = useLanguage();
  const [open, setOpen] = useState(false);
  const tip = useId();
  return (
    <span className="relative inline-block">
      <button
        type="button"
        className="cursor-help border-b border-dotted border-current font-inherit text-inherit focus:outline-none focus-visible:rounded focus-visible:ring-2 focus-visible:ring-indigo-400"
        aria-describedby={tip}
        onMouseEnter={() => setOpen(true)}
        onMouseLeave={() => setOpen(false)}
        onFocus={() => setOpen(true)}
        onBlur={() => setOpen(false)}
        onClick={() => setOpen((o) => !o)}
      >
        {children}
      </button>
      <span
        id={tip}
        role="tooltip"
        className={`pointer-events-none absolute bottom-full left-0 z-40 mb-2 w-72 rounded-lg bg-zinc-900 px-3 py-2 text-left text-xs font-normal normal-case leading-relaxed tracking-normal text-white shadow-lg transition-opacity dark:bg-zinc-700 ${open ? "opacity-100" : "sr-only opacity-0"}`}
      >
        <span className="mb-0.5 block font-semibold">{t(`glossary.${id}.term`)}</span>
        {t(`glossary.${id}`)}
      </span>
    </span>
  );
}
