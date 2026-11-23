import { ArrowRight, Hammer, Repeat } from "lucide-react";
import { Fragment, useState, type FormEvent } from "react";
import { AutonomyCard } from "../../components/AutonomyCard";
import { BoardCard } from "../../components/BoardCard";
import { SchedulesCard } from "../../components/SchedulesCard";
import { STEP_ICON } from "../../components/stepIcons";
import { offerTask } from "../../handoff";
import { useLanguage } from "../../language";
import { projectHref } from "../../routes";
import { Button, Card, CardBody, CardHeader } from "../../ui";

/** A live game goes round: read the numbers, change, test, send again. */
const LOOP = ["metrics", "build", "test", "publish"] as const;

/** The way back to Build: the journey is a cycle once the game is live. */
export function ChangeCard({ path }: { path: string }) {
  const { t } = useLanguage();
  const [task, setTask] = useState("");

  const send = (event: FormEvent) => {
    event.preventDefault();
    offerTask(path, task.trim());
    window.location.hash = projectHref(path, "build");
  };

  return (
    <Card>
      <CardHeader title={t("grow.loop.title")} description={t("grow.loop.hint")} icon={Repeat} />
      <CardBody className="space-y-4">
        <ol className="flex flex-wrap items-center gap-2">
          {LOOP.map((step, index) => {
            const Icon = STEP_ICON[step];
            return (
              <Fragment key={step}>
                {index > 0 && <ArrowRight aria-hidden className="h-4 w-4 text-zinc-300 dark:text-zinc-600" />}
                <li>
                  <a href={projectHref(path, step)} className="focus-ring inline-flex h-9 items-center gap-2 rounded-full bg-zinc-100 px-3.5 text-sm font-medium text-zinc-800 transition-colors hover:bg-indigo-50 hover:text-indigo-700 dark:bg-zinc-800 dark:text-zinc-200 dark:hover:bg-indigo-500/10 dark:hover:text-indigo-200">
                    <Icon className="h-4 w-4" />
                    {t(`journey.${step}.title`)}
                  </a>
                </li>
              </Fragment>
            );
          })}
          <Repeat aria-hidden className="h-4 w-4 text-zinc-300 dark:text-zinc-600" />
        </ol>
        <form className="flex flex-col gap-2 sm:flex-row" onSubmit={send}>
          <input className="input flex-1" maxLength={500} placeholder={t("grow.change.placeholder")} value={task} onChange={(event) => setTask(event.target.value)} />
          <Button type="submit" variant="primary" icon={Hammer} disabled={!task.trim()}>
            {t("grow.change.send")}
          </Button>
        </form>
      </CardBody>
    </Card>
  );
}

/** Step 7: keep the game improving: the improvement board first, then your own request or cycles the agent runs. */
export function GrowStage({ path, onChanged }: { path: string; onChanged: () => void }) {
  return (
    <div className="space-y-6">
      <BoardCard path={path} />
      <ChangeCard path={path} />
      <AutonomyCard path={path} onChanged={onChanged} />
      <SchedulesCard path={path} />
    </div>
  );
}
