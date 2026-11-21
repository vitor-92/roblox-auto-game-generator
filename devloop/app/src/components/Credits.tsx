import clsx from "clsx";
import icon from "../assets/credit.png";
import { formatCredits } from "../credits";
import { useLanguage } from "../language";

/** The credit coin, next to an amount or a title. */
export function CreditIcon({ className }: { className?: string }) {
  const { t } = useLanguage();
  return <img src={icon} alt={t("credits.name")} className={clsx("inline-block shrink-0 select-none", className ?? "h-4 w-4")} draggable={false} />;
}

/** An amount of credits with the coin: `usd` is the price the server sent. */
export function Credits({ usd, sign, className, iconClassName }: { usd: number; sign?: boolean; className?: string; iconClassName?: string }) {
  const { language } = useLanguage();
  const prefix = sign ? (usd >= 0 ? "+" : "−") : "";
  return (
    <span className={clsx("inline-flex items-center gap-1 tabular-nums", className)}>
      <CreditIcon className={iconClassName} />
      {prefix}
      {formatCredits(usd, language)}
    </span>
  );
}
