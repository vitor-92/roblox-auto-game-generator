import { ArrowRight, Lightbulb, NotebookPen, Save, Users } from "lucide-react";
import { useEffect, useState } from "react";
import { isMessageKey } from "../../i18n";
import { useErrorText, useLanguage } from "../../language";
import { formatAudience, parseAudience, type Audience } from "../../audience";
import { AudiencePicker } from "../../components/AudiencePicker";
import { core } from "../../core";
import { readConcept, saveConcept, type Concept } from "../../notebook";
import { Button, Card, CardBody, CardHeader, EmptyState, LinkButton } from "../../ui";

/** Step 1: what this game is, kept in sight while it is built. */
/** Who the game is for, kept in its pilotblox.json for ideas, builds and the improvement board. */
function AudienceCard({ path }: { path: string }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [value, setValue] = useState<Audience>(parseAudience(""));
  const [stored, setStored] = useState("");
  const [state, setState] = useState<{ ok: boolean; text: string } | null>(null);

  useEffect(() => {
    core.projectSettings(path).then(
      (settings) => {
        setStored(settings.audience ?? "");
        setValue(parseAudience(settings.audience));
      },
      () => undefined,
    );
  }, [path]);

  const save = async () => {
    try {
      const saved = await core.setProjectAudience(path, formatAudience(value));
      setStored(saved.audience ?? "");
      setState({ ok: true, text: t("audience.saved") });
    } catch (reason) {
      setState({ ok: false, text: errorText(reason) });
    }
  };

  return (
    <Card className="h-fit xl:col-span-2">
      <CardHeader title={t("audience.title")} description={t("audience.hint")} icon={Users} />
      <CardBody className="space-y-3">
        <AudiencePicker value={value} onChange={(next) => (setValue(next), setState(null))} />
        <div className="flex items-center gap-3">
          <Button variant="primary" icon={Save} onClick={() => void save()} disabled={formatAudience(value) === stored}>
            {t("audience.save")}
          </Button>
          {state && <span className={state.ok ? "text-sm text-emerald-700 dark:text-emerald-400" : "text-sm text-red-600 dark:text-red-400"}>{state.text}</span>}
        </div>
      </CardBody>
    </Card>
  );
}

export function IdeaStage({ path, onChanged }: { path: string; onChanged: () => void }) {
  const { t } = useLanguage();
  const [concept, setConcept] = useState<Concept>(() => readConcept(path));
  const [note, setNote] = useState(concept.note);
  const [saved, setSaved] = useState(false);

  useEffect(() => {
    const next = readConcept(path);
    setConcept(next);
    setNote(next.note);
    setSaved(false);
  }, [path]);

  const save = () => {
    const next = { ...concept, note: note.trim() };
    saveConcept(path, next);
    setConcept(next);
    setSaved(true);
    onChanged();
  };

  const idea = concept.idea;
  return (
    <div className="grid grid-cols-1 gap-6 xl:grid-cols-5">
      <Card className="xl:col-span-3">
        {idea ? (
          <>
            <CardHeader title={idea.title} description={idea.pitch} icon={Lightbulb} />
            <CardBody>
              <dl className="grid gap-4 sm:grid-cols-2">
                {Object.entries(idea.sections).map(([section, text]) => {
                  const key = `ideas.section.${section}`;
                  return (
                    <div key={section}>
                      <dt className="text-xs font-medium uppercase tracking-wide text-zinc-500">{isMessageKey(key) ? t(key) : section}</dt>
                      <dd className="mt-1 text-sm text-zinc-800 dark:text-zinc-200">{text}</dd>
                    </div>
                  );
                })}
              </dl>
            </CardBody>
          </>
        ) : (
          <CardBody>
            <EmptyState icon={Lightbulb} title={t("idea.none.title")}>
              <p>{t("idea.none.hint")}</p>
              <LinkButton href="#/ideas" className="mt-4" trailing={ArrowRight}>
                {t("idea.pick")}
              </LinkButton>
            </EmptyState>
          </CardBody>
        )}
      </Card>

      <div className="space-y-6 xl:col-span-2">
      <AudienceCard path={path} />
      <Card className="h-fit">
        <CardHeader title={t("idea.notes.title")} description={t("idea.notes.hint")} icon={NotebookPen} />
        <CardBody className="space-y-3">
          <textarea
            className="input min-h-40 w-full resize-y py-2 leading-relaxed"
            maxLength={2000}
            placeholder={t("idea.notes.placeholder")}
            value={note}
            onChange={(event) => {
              setNote(event.target.value);
              setSaved(false);
            }}
          />
          <div className="flex items-center gap-3">
            <Button variant="primary" icon={Save} onClick={save} disabled={note.trim() === concept.note}>
              {t("idea.notes.save")}
            </Button>
            {saved && <span className="text-sm text-emerald-700 dark:text-emerald-400">{t("idea.notes.saved")}</span>}
          </div>
        </CardBody>
      </Card>
      </div>
    </div>
  );
}
