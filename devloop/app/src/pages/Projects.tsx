import { open } from "@tauri-apps/plugin-dialog";
import { AlertTriangle, FolderOpen, FolderPlus, Gamepad2, Plus, Trash2 } from "lucide-react";
import { useCallback, useEffect, useState, type FormEvent } from "react";
import { core, type ProjectRow } from "../core";
import { useErrorText, useLanguage } from "../language";
import { Badge, Button, Card, CardBody, CardHeader, EmptyState, PageHeader, Skeleton } from "../ui";

/** Asks the system for a folder; null when cancelled or outside the app. */
async function pickFolder(): Promise<string | null> {
  try {
    const chosen = await open({ directory: true, multiple: false });
    return typeof chosen === "string" ? chosen : null;
  } catch {
    return null;
  }
}

export function projectHref(path: string): string {
  return `#/project/${encodeURIComponent(path)}`;
}

function FolderField({ label, value, onChange }: { label: string; value: string; onChange: (value: string) => void }) {
  const { t } = useLanguage();
  return (
    <label className="block">
      <span className="text-sm font-medium text-zinc-700 dark:text-zinc-300">{label}</span>
      <div className="mt-1 flex gap-2">
        <input className="input flex-1" value={value} onChange={(e) => onChange(e.target.value)} spellCheck={false} />
        <Button
          type="button"
          icon={FolderOpen}
          onClick={async () => {
            const folder = await pickFolder();
            if (folder) onChange(folder);
          }}
        >
          {t("projects.choose")}
        </Button>
      </div>
    </label>
  );
}

function NewProjectForm({ onDone }: { onDone: () => void }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [mode, setMode] = useState<"create" | "add">("create");
  const [name, setName] = useState("");
  const [folder, setFolder] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const submit = async (event: FormEvent) => {
    event.preventDefault();
    setBusy(true);
    setError(null);
    try {
      const made = mode === "create" ? await core.createProject(folder, name) : await core.addProject(folder);
      window.location.hash = projectHref(made.path);
      onDone();
    } catch (reason) {
      setError(errorText(reason));
    } finally {
      setBusy(false);
    }
  };

  return (
    <Card>
      <CardHeader
        title={mode === "create" ? t("projects.new") : t("projects.add")}
        icon={mode === "create" ? Plus : FolderPlus}
        action={
          <Button size="sm" variant="ghost" onClick={() => setMode(mode === "create" ? "add" : "create")}>
            {mode === "create" ? t("projects.add") : t("projects.new")}
          </Button>
        }
      />
      <CardBody>
        <form className="space-y-4" onSubmit={submit}>
          {mode === "create" && (
            <label className="block">
              <span className="text-sm font-medium text-zinc-700 dark:text-zinc-300">{t("projects.name")}</span>
              <input className="input mt-1 w-full" value={name} onChange={(e) => setName(e.target.value)} maxLength={80} autoFocus />
            </label>
          )}
          <FolderField label={mode === "create" ? t("projects.parent") : t("projects.folder")} value={folder} onChange={setFolder} />
          {error && <p className="text-sm text-red-600 dark:text-red-400">{error}</p>}
          <div className="flex justify-end gap-2">
            <Button type="button" variant="ghost" onClick={onDone}>
              {t("common.cancel")}
            </Button>
            <Button type="submit" variant="primary" disabled={busy || !folder.trim() || (mode === "create" && !name.trim())}>
              {mode === "create" ? t("projects.create") : t("projects.addButton")}
            </Button>
          </div>
        </form>
      </CardBody>
    </Card>
  );
}

export function Projects({ onChanged }: { onChanged: () => void }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [rows, setRows] = useState<ProjectRow[] | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [adding, setAdding] = useState(false);

  const load = useCallback(async () => {
    setError(null);
    try {
      setRows(await core.listProjects());
    } catch (reason) {
      setError(errorText(reason));
    }
    // errorText changes with the language only
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  useEffect(() => {
    void load();
  }, [load]);

  const forget = async (path: string) => {
    await core.forgetProject(path).catch((reason) => setError(errorText(reason)));
    await load();
    onChanged();
  };

  return (
    <div className="space-y-6">
      <PageHeader
        title={t("projects.title")}
        description={t("projects.subtitle")}
        actions={
          !adding && (
            <Button variant="primary" icon={Plus} onClick={() => setAdding(true)}>
              {t("projects.new")}
            </Button>
          )
        }
      />
      {adding && (
        <NewProjectForm
          onDone={() => {
            setAdding(false);
            void load();
            onChanged();
          }}
        />
      )}
      {error && (
        <Card>
          <EmptyState icon={AlertTriangle} title={error}>
            <Button size="sm" onClick={() => void load()}>
              {t("common.retry")}
            </Button>
          </EmptyState>
        </Card>
      )}
      {!rows && !error && <Skeleton className="h-32" />}
      {rows && rows.length === 0 && !adding && (
        <Card>
          <EmptyState icon={Gamepad2} title={t("projects.empty")}>
            {t("projects.emptyHint")}
          </EmptyState>
        </Card>
      )}
      {rows && rows.length > 0 && (
        <div className="grid grid-cols-1 gap-4 md:grid-cols-2">
          {rows.map((row) => (
            <Card key={row.path}>
              <div className="flex items-start justify-between gap-3 px-5 py-4">
                <a href={row.exists ? projectHref(row.path) : undefined} className="focus-ring min-w-0 flex-1 rounded-lg">
                  <div className="flex items-center gap-2">
                    <Gamepad2 className="h-4 w-4 shrink-0 text-indigo-500" />
                    <span className="truncate font-semibold text-zinc-900 dark:text-zinc-50">{row.name}</span>
                  </div>
                  <p className="mt-1 truncate text-xs text-zinc-500 dark:text-zinc-400" title={row.path}>
                    {row.path}
                  </p>
                  <div className="mt-3 flex flex-wrap gap-2 text-sm">
                    {!row.exists && <Badge tone="red">{t("projects.missing")}</Badge>}
                    {row.uncommitted > 0 && <Badge tone="amber">{t("projects.uncommitted", { count: row.uncommitted })}</Badge>}
                    {row.exists && (
                      <span className="text-zinc-600 dark:text-zinc-400">
                        {row.last_commit ? t("projects.lastChange", { summary: row.last_commit.summary }) : t("projects.noHistory")}
                      </span>
                    )}
                  </div>
                </a>
                <Button size="sm" variant="ghost" icon={Trash2} title={t("projects.forgetHint")} aria-label={t("projects.forget")} onClick={() => void forget(row.path)} />
              </div>
            </Card>
          ))}
        </div>
      )}
    </div>
  );
}
