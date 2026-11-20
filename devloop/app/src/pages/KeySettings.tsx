import { CheckCircle2, KeyRound, ShieldCheck, Trash2, XCircle } from "lucide-react";
import { useEffect, useState, type FormEvent } from "react";
import { core, type KeyProblem, type KeyReport, type KeyStatus } from "../core";
import { useErrorText, useLanguage } from "../language";
import { Button, Card, CardBody, CardHeader, PageHeader } from "../ui";

function ProblemLine({ problem }: { problem: KeyProblem }) {
  const { t } = useLanguage();
  const text =
    problem.code === "missing"
      ? t("key.problem.missing", { action: t(`action.${problem.action}`), scope: problem.scope, operations: problem.operations.join(" + ") })
      : t(`key.problem.${problem.code}`);
  return (
    <li className="flex items-start gap-2 text-sm text-red-700 dark:text-red-400">
      <XCircle className="mt-0.5 h-4 w-4 shrink-0" />
      {text}
    </li>
  );
}

export function KeySettings() {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [status, setStatus] = useState<KeyStatus | null>(null);
  const [pasted, setPasted] = useState("");
  const [report, setReport] = useState<KeyReport | null>(null);
  const [checking, setChecking] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    core.keyStatus().then(setStatus, (reason) => setError(errorText(reason)));
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const act = async (action: () => Promise<KeyStatus>) => {
    setError(null);
    setReport(null);
    try {
      setStatus(await action());
      setPasted("");
    } catch (reason) {
      setError(errorText(reason));
    }
  };

  const save = (event: FormEvent) => {
    event.preventDefault();
    void act(() => core.saveKey(pasted));
  };

  const check = async () => {
    setChecking(true);
    setError(null);
    try {
      setReport(await core.checkKey());
    } catch (reason) {
      setError(errorText(reason));
    } finally {
      setChecking(false);
    }
  };

  return (
    <div className="max-w-2xl space-y-6">
      <PageHeader title={t("key.title")} description={t("key.subtitle")} />
      <Card>
        <CardHeader
          title={status?.saved ? t("key.saved", { hint: status.hint ?? "" }) : t("key.none")}
          icon={KeyRound}
          action={
            status?.saved && (
              <Button size="sm" variant="ghost" icon={Trash2} onClick={() => void act(core.forgetKey)}>
                {t("key.forget")}
              </Button>
            )
          }
        />
        <CardBody className="space-y-4">
          <form className="flex gap-2" onSubmit={save}>
            <input
              className="input flex-1 font-mono"
              type="password"
              autoComplete="off"
              spellCheck={false}
              placeholder={t("key.paste")}
              value={pasted}
              onChange={(e) => setPasted(e.target.value)}
            />
            <Button type="submit" variant="primary" disabled={!pasted.trim()}>
              {t("key.save")}
            </Button>
          </form>
          <p className="text-xs text-zinc-500 dark:text-zinc-400">{t("key.how")}</p>
          {error && <p className="text-sm text-red-600 dark:text-red-400">{error}</p>}
        </CardBody>
      </Card>
      {status?.saved && (
        <Card>
          <CardHeader
            title={t("key.check")}
            icon={ShieldCheck}
            action={
              <Button size="sm" onClick={() => void check()} disabled={checking}>
                {checking ? t("key.checking") : t("key.check")}
              </Button>
            }
          />
          {report && (
            <CardBody>
              {report.problems.length === 0 ? (
                <p className="flex items-center gap-2 text-sm text-emerald-700 dark:text-emerald-400">
                  <CheckCircle2 className="h-4 w-4" />
                  {t("key.ok")}
                </p>
              ) : (
                <ul className="space-y-2">
                  {report.problems.map((problem, index) => (
                    <ProblemLine key={index} problem={problem} />
                  ))}
                </ul>
              )}
            </CardBody>
          )}
        </Card>
      )}
    </div>
  );
}
