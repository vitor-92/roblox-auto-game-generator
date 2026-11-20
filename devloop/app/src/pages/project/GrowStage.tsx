import { AutonomyCard } from "../../components/AutonomyCard";
import { SchedulesCard } from "../../components/SchedulesCard";

/** Step 6: let the agent keep improving the game, in cycles you start or on a schedule. */
export function GrowStage({ path, onChanged }: { path: string; onChanged: () => void }) {
  return (
    <div className="space-y-6">
      <AutonomyCard path={path} onChanged={onChanged} />
      <SchedulesCard path={path} />
    </div>
  );
}
