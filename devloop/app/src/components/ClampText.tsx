import clsx from "clsx";
import { ChevronDown, ChevronUp } from "lucide-react";
import { useState } from "react";
import { useLanguage } from "../language";

/** Long text shown in a few lines, with "Show all" when there is more. */
export function ClampText({ text, className, lines = 3, limit = 220 }: { text: string; className?: string; lines?: 2 | 3 | 4; limit?: number }) {
  const { t } = useLanguage();
  const [open, setOpen] = useState(false);
  const long = text.length > limit;
  const clamp = { 2: "line-clamp-2", 3: "line-clamp-3", 4: "line-clamp-4" }[lines];
  return (
    <div className={className}>
      <p className={clsx("whitespace-pre-wrap", long && !open && clamp)}>{text}</p>
      {long && (
        <button
          type="button"
          onClick={(event) => {
            event.stopPropagation();
            setOpen((v) => !v);
          }}
          className="focus-ring mt-0.5 inline-flex items-center gap-1 rounded text-xs font-medium text-indigo-600 hover:text-indigo-500 dark:text-indigo-300"
        >
          {open ? <ChevronUp className="h-3.5 w-3.5" /> : <ChevronDown className="h-3.5 w-3.5" />}
          {open ? t("agent.showLess") : t("agent.showAll")}
        </button>
      )}
    </div>
  );
}
