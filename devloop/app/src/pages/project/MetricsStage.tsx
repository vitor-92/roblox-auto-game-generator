import { ArrowRight, BarChart3, Hammer } from "lucide-react";
import { TelemetryCard } from "../../components/TelemetryCard";
import type { Facts } from "../../journey";
import { useLanguage } from "../../language";
import { projectHref } from "../../routes";
import { Callout, LinkButton } from "../../ui";
import { Dashboard } from "../Dashboard";

/** Step 5: turn the game's numbers on, then read them. */
export function MetricsStage({ path, facts, onChanged }: { path: string; facts: Facts | null; onChanged: () => void }) {
  const { t } = useLanguage();
  const off = facts?.telemetry === "none";
  return (
    <div className="space-y-6">
      {off && (
        <Callout icon={BarChart3}>
          <p className="font-medium">{t("dashboard.off")}</p>
          <p className="mt-0.5 opacity-80">{t("journey.metrics.setup")}</p>
        </Callout>
      )}
      {/* Remounts when telemetry turns on, so the numbers load without leaving the screen. */}
      {!off && <Dashboard key={facts?.telemetry ?? "loading"} path={path} />}
      {!off && (
        <Callout
          icon={Hammer}
          action={
            <LinkButton href={projectHref(path, "grow")} trailing={ArrowRight}>
              {t("metrics.change.action")}
            </LinkButton>
          }
        >
          {t("metrics.change")}
        </Callout>
      )}
      <TelemetryCard path={path} onChanged={onChanged} />
    </div>
  );
}
