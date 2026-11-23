import clsx from "clsx";
import {
  ArrowDown,
  ArrowUp,
  Check,
  ChevronDown,
  ChevronRight,
  Code2,
  FileCode2,
  FileText,
  Folder,
  FolderOpen,
  GitBranch,
  KeyRound,
  Loader2,
  RefreshCw,
  Save,
  Search,
  Settings2,
  Undo2,
  Unplug,
} from "lucide-react";
import { useCallback, useEffect, useMemo, useRef, useState, type FormEvent } from "react";
import { CodeView, DiffView } from "../../components/CodeEditor";
import { Term } from "../../components/Term";
import { buildTree, CHANGE_LETTER, changedFolders, type TreeNode } from "../../codeTree";
import { asCoreError, core, type ChangeKind, type FileChange, type FileList, type FileText as OpenText, type KeyStatus, type RemoteStatus } from "../../core";
import { useErrorText, useLanguage } from "../../language";
import { Button, EmptyState, Skeleton } from "../../ui";
import { confirmed } from "../../confirm";

const KIND_COLOR: Record<ChangeKind, string> = {
  added: "text-emerald-600 dark:text-emerald-400",
  modified: "text-amber-600 dark:text-amber-400",
  deleted: "text-rose-600 dark:text-rose-400",
  renamed: "text-sky-600 dark:text-sky-400",
};

type Opened = {
  path: string;
  /** The file on disk; `null` when it was deleted. */
  file: OpenText | null;
  /** Its text at the last save point, for the diff; `null` when new. */
  before: string | null;
  mode: "code" | "diff";
};

type Notice = { ok: boolean; text: string; reload?: boolean };

function shortUrl(url: string): string {
  return url.replace(/^https:\/\//, "").replace(/\.git$/, "");
}

function baseName(path: string): string {
  return path.slice(path.lastIndexOf("/") + 1);
}

function FileIcon({ path, className }: { path: string; className?: string }) {
  const Icon = /\.(luau?|json|ts|js)$/i.test(path) ? FileCode2 : FileText;
  return <Icon className={clsx("h-4 w-4 shrink-0", className)} />;
}

/** The game's files as a tree; changed files carry their letter. */
function Tree({ nodes, depth, expanded, toggle, open, selected, changes, folders }: { nodes: TreeNode[]; depth: number; expanded: Set<string>; toggle: (path: string) => void; open: (path: string) => void; selected: string | null; changes: Map<string, ChangeKind>; folders: Set<string> }) {
  return (
    <ul>
      {nodes.map((node) => {
        const pad = { paddingLeft: `${depth * 12 + 8}px` };
        if (node.children) {
          const isOpen = expanded.has(node.path);
          return (
            <li key={node.path}>
              <button onClick={() => toggle(node.path)} style={pad} className="focus-ring flex w-full items-center gap-1.5 py-1 pr-2 text-left text-[13px] text-zinc-700 hover:bg-zinc-100 dark:text-zinc-300 dark:hover:bg-zinc-800/60">
                {isOpen ? <ChevronDown className="h-3.5 w-3.5 shrink-0 text-zinc-400" /> : <ChevronRight className="h-3.5 w-3.5 shrink-0 text-zinc-400" />}
                {isOpen ? <FolderOpen className="h-4 w-4 shrink-0 text-indigo-500 dark:text-indigo-300" /> : <Folder className="h-4 w-4 shrink-0 text-indigo-500 dark:text-indigo-300" />}
                <span className="truncate">{node.name}</span>
                {folders.has(node.path) && <span className="ml-auto h-1.5 w-1.5 shrink-0 rounded-full bg-amber-500" />}
              </button>
              {isOpen && <Tree nodes={node.children} depth={depth + 1} expanded={expanded} toggle={toggle} open={open} selected={selected} changes={changes} folders={folders} />}
            </li>
          );
        }
        const kind = changes.get(node.path);
        return (
          <li key={node.path}>
            <button
              onClick={() => open(node.path)}
              style={{ paddingLeft: `${depth * 12 + 26}px` }}
              className={clsx(
                "focus-ring flex w-full items-center gap-1.5 py-1 pr-2 text-left text-[13px]",
                selected === node.path ? "bg-indigo-50 text-indigo-900 dark:bg-indigo-500/15 dark:text-indigo-100" : "text-zinc-700 hover:bg-zinc-100 dark:text-zinc-300 dark:hover:bg-zinc-800/60",
              )}
            >
              <FileIcon path={node.path} className="text-zinc-400" />
              <span className={clsx("truncate", kind && KIND_COLOR[kind])}>{node.name}</span>
              {kind && <span className={clsx("ml-auto shrink-0 font-mono text-[11px] font-semibold", KIND_COLOR[kind])}>{CHANGE_LETTER[kind]}</span>}
            </button>
          </li>
        );
      })}
    </ul>
  );
}

/** Where the game's code lives besides this computer, and the panel to set it. */
function RepositoryBar({ path, remote, token, onChanged, onNotice }: { path: string; remote: RemoteStatus | null; token: KeyStatus | null; onChanged: () => void; onNotice: (notice: Notice) => void }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [editing, setEditing] = useState(false);
  const [url, setUrl] = useState("");
  const [secret, setSecret] = useState("");
  const [auto, setAuto] = useState(true);
  const [busy, setBusy] = useState(false);
  const [syncing, setSyncing] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const startEditing = () => {
    setUrl(remote?.url ?? "");
    setAuto(remote?.url ? remote.autoSync : true);
    setSecret("");
    setError(null);
    setEditing(true);
  };

  const save = async (event: FormEvent) => {
    event.preventDefault();
    setBusy(true);
    setError(null);
    try {
      if (secret.trim()) await core.saveGitToken(secret);
      await core.setRepoRemote(path, url, auto);
      setEditing(false);
      onChanged();
    } catch (reason) {
      setError(errorText(reason));
    } finally {
      setBusy(false);
    }
  };

  const disconnect = async () => {
    if (!remote?.url || !(await confirmed(t("code.repo.removeConfirm", { url: shortUrl(remote.url) })))) return;
    await core.setRepoRemote(path, null, false).catch((reason) => setError(errorText(reason)));
    setEditing(false);
    onChanged();
  };

  const forgetToken = async () => {
    await core.forgetGitToken().catch((reason) => setError(errorText(reason)));
    onChanged();
  };

  const sync = async () => {
    setSyncing(true);
    try {
      const report = await core.syncRepo(path, false);
      if (report) onNotice({ ok: true, text: report.outcome === "up_to_date" ? t("code.sync.upToDate") : t(`code.sync.${report.outcome}`, { n: report.commits }) });
    } catch (reason) {
      onNotice({ ok: false, text: errorText(reason) });
    } finally {
      setSyncing(false);
      onChanged();
    }
  };

  return (
    <div className="rounded-xl border border-zinc-200 bg-white dark:border-zinc-800 dark:bg-zinc-900">
      <div className="flex flex-wrap items-center gap-3 px-4 py-2.5 text-sm">
        <GitBranch className="h-4 w-4 shrink-0 text-indigo-500 dark:text-indigo-300" />
        {!remote ? (
          <Skeleton className="h-4 w-48" />
        ) : remote.url ? (
          <>
            <span className="font-mono text-xs text-zinc-500 dark:text-zinc-400">{remote.branch}</span>
            <span className="min-w-0 truncate font-medium text-zinc-900 dark:text-zinc-100" title={remote.url}>
              {shortUrl(remote.url)}
            </span>
            <span className="flex items-center gap-2 text-xs text-zinc-500 dark:text-zinc-400">
              {remote.ahead === 0 && remote.behind === 0 ? (
                <span className="inline-flex items-center gap-1 text-emerald-600 dark:text-emerald-400">
                  <Check className="h-3.5 w-3.5" /> {t("code.repo.inSync")}
                </span>
              ) : (
                <>
                  {remote.ahead > 0 && (
                    <span className="inline-flex items-center gap-0.5">
                      <ArrowUp className="h-3.5 w-3.5" /> {t("code.repo.ahead", { n: remote.ahead })}
                    </span>
                  )}
                  {remote.behind > 0 && (
                    <span className="inline-flex items-center gap-0.5">
                      <ArrowDown className="h-3.5 w-3.5" /> {t("code.repo.behind", { n: remote.behind })}
                    </span>
                  )}
                </>
              )}
              {remote.autoSync && <span className="rounded-full bg-indigo-50 px-2 py-0.5 text-indigo-700 dark:bg-indigo-500/10 dark:text-indigo-200">{t("code.repo.autoOn")}</span>}
            </span>
            <span className="ml-auto flex items-center gap-1">
              <Button size="sm" variant="primary" icon={syncing ? Loader2 : RefreshCw} onClick={() => void sync()} disabled={syncing}>
                {syncing ? t("code.repo.syncing") : t("code.repo.sync")}
              </Button>
              <Button size="sm" variant="ghost" icon={Settings2} onClick={() => (editing ? setEditing(false) : startEditing())} aria-label={t("code.repo.settings")}>
                {t("code.repo.title")}
              </Button>
            </span>
          </>
        ) : (
          <>
            <span className="text-zinc-500 dark:text-zinc-400">{t("code.repo.none")}</span>
            <Button size="sm" className="ml-auto" icon={GitBranch} onClick={() => (editing ? setEditing(false) : startEditing())}>
              {t("code.repo.connect")}
            </Button>
          </>
        )}
      </div>

      {editing && (
        <form onSubmit={save} className="space-y-4 border-t border-zinc-100 px-4 py-4 dark:border-zinc-800">
          <p className="max-w-3xl text-sm text-zinc-600 dark:text-zinc-400">
            <Term id="repository">{t("glossary.repository.term")}</Term>: {t("code.repo.hint")}
          </p>
          <div className="grid gap-4 lg:grid-cols-2">
            <label className="block">
              <span className="text-sm font-medium text-zinc-700 dark:text-zinc-300">{t("code.repo.url")}</span>
              <input className="input mt-1 w-full font-mono" placeholder={t("code.repo.urlPlaceholder")} value={url} onChange={(e) => setUrl(e.target.value)} />
              <span className="mt-1 block text-xs text-zinc-500 dark:text-zinc-400">{t("code.repo.empty")}</span>
            </label>
            <div>
              <span className="text-sm font-medium text-zinc-700 dark:text-zinc-300">
                <Term id="token">{t("code.repo.token")}</Term>
              </span>
              {token?.saved && !secret ? (
                <div className="mt-1 flex h-9 items-center gap-2 text-sm">
                  <KeyRound className="h-4 w-4 text-emerald-600 dark:text-emerald-400" />
                  <span className="text-zinc-700 dark:text-zinc-300">{t("code.repo.tokenSaved", { hint: token.hint ?? "" })}</span>
                  <Button type="button" size="sm" variant="ghost" onClick={() => void forgetToken()}>
                    {t("code.repo.tokenForget")}
                  </Button>
                </div>
              ) : (
                <input className="input mt-1 w-full font-mono" type="password" autoComplete="off" value={secret} onChange={(e) => setSecret(e.target.value)} />
              )}
              <span className="mt-1 block text-xs text-zinc-500 dark:text-zinc-400">{t("code.repo.tokenHint")}</span>
            </div>
          </div>
          <label className="flex items-center gap-2 text-sm text-zinc-700 dark:text-zinc-300">
            <input type="checkbox" className="h-4 w-4 accent-indigo-600" checked={auto} onChange={(e) => setAuto(e.target.checked)} />
            {t("code.repo.auto")}
          </label>
          {error && <p className="text-sm text-red-600 dark:text-red-400">{error}</p>}
          <div className="flex flex-wrap gap-2">
            <Button type="submit" variant="primary" disabled={busy || !url.trim()}>
              {t("code.repo.save")}
            </Button>
            <Button type="button" variant="ghost" onClick={() => setEditing(false)}>
              {t("common.cancel")}
            </Button>
            {remote?.url && (
              <Button type="button" variant="ghost" icon={Unplug} className="ml-auto" onClick={() => void disconnect()}>
                {t("code.repo.remove")}
              </Button>
            )}
          </div>
        </form>
      )}
    </div>
  );
}

/** The game's code: files, what changed, an editor, and the repository it syncs with. */
export function CodeStage({ path, file, onChanged }: { path: string; file?: string; onChanged: () => void }) {
  const { t } = useLanguage();
  const errorText = useErrorText();
  const [files, setFiles] = useState<FileList | null>(null);
  const [diff, setDiff] = useState<FileChange[]>([]);
  const [remote, setRemote] = useState<RemoteStatus | null>(null);
  const [token, setToken] = useState<KeyStatus | null>(null);
  const [side, setSide] = useState<"files" | "changes">("files");
  const [filter, setFilter] = useState("");
  const [expanded, setExpanded] = useState<Set<string>>(() => new Set(["src"]));
  const [opened, setOpened] = useState<Opened | null>(null);
  const [draft, setDraft] = useState<string | null>(null);
  const [message, setMessage] = useState("");
  const [notice, setNotice] = useState<Notice | null>(null);
  const [busy, setBusy] = useState(false);

  const dirty = draft !== null && opened?.file?.text !== undefined && draft !== opened.file.text;
  const dirtyRef = useRef(false);
  dirtyRef.current = dirty;
  const openedRef = useRef<Opened | null>(null);
  openedRef.current = opened;

  const refresh = useCallback(async () => {
    const [list, changes, status, saved] = await Promise.all([core.projectFiles(path), core.workingDiff(path), core.repoRemote(path).catch(() => null), core.gitTokenStatus().catch(() => null)]);
    setFiles(list);
    setDiff(changes);
    setRemote(status);
    setToken(saved);
    // The open file follows the disk (the agent may be editing it), unless the creator is.
    const current = openedRef.current;
    if (current?.file && !dirtyRef.current) {
      const fresh = await core.readProjectFile(path, current.path).catch(() => null);
      if (fresh && fresh.hash !== current.file.hash) {
        setOpened({ ...current, file: fresh });
        setDraft(null);
      }
    }
  }, [path]);

  useEffect(() => {
    setOpened(null);
    setDraft(null);
    setFiles(null);
    refresh().catch((reason) => setNotice({ ok: false, text: errorText(reason) }));
    const timer = setInterval(() => void refresh().catch(() => undefined), 5000);
    return () => clearInterval(timer);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [refresh]);

  // A link to one file (from Build's change list, say) opens it, with its changes when it has some.
  const linked = useRef<string | null>(null);
  useEffect(() => {
    if (!file || !files || linked.current === file) return;
    linked.current = file;
    void open(file, "diff");
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [file, files]);

  const changeKinds = useMemo(() => new Map(diff.map((c) => [c.path, c.kind])), [diff]);
  const folders = useMemo(() => changedFolders(diff), [diff]);
  const tree = useMemo(() => {
    const needle = filter.trim().toLowerCase();
    const shown = (files?.files ?? []).filter((f) => !needle || f.path.toLowerCase().includes(needle));
    return buildTree(shown);
  }, [files, filter]);
  // While filtering, every folder with a match is open.
  const expandedNow = useMemo(() => (filter.trim() ? new Set(tree.flatMap(function all(n: TreeNode): string[] { return n.children ? [n.path, ...n.children.flatMap(all)] : []; })) : expanded), [filter, tree, expanded]);

  const toggle = (folder: string) =>
    setExpanded((now) => {
      const next = new Set(now);
      if (next.has(folder)) next.delete(folder);
      else next.add(folder);
      return next;
    });

  const open = async (file: string, mode: "code" | "diff" = "code") => {
    if (dirty && opened && !(await confirmed(t("code.leaveDraft", { file: baseName(opened.path) })))) return;
    setNotice(null);
    const change = diff.find((c) => c.path === file);
    try {
      const [text, before] = await Promise.all([change?.kind === "deleted" ? Promise.resolve(null) : core.readProjectFile(path, file), change ? core.headFile(path, file).catch(() => null) : Promise.resolve(null)]);
      setOpened({ path: file, file: text, before, mode: change && (mode === "diff" || change.kind === "deleted") ? "diff" : "code" });
      setDraft(null);
      // Reveal the file in the tree.
      const parts = file.split("/");
      setExpanded((now) => new Set([...now, ...parts.slice(0, -1).map((_, i) => parts.slice(0, i + 1).join("/"))]));
    } catch (reason) {
      setNotice({ ok: false, text: errorText(reason) });
    }
  };

  const saveFile = async () => {
    if (!opened?.file || draft === null || !dirtyRef.current) return;
    setBusy(true);
    try {
      const saved = await core.writeProjectFile(path, opened.path, draft, opened.file.hash);
      setOpened({ ...opened, file: saved });
      setDraft(null);
      setNotice({ ok: true, text: t("code.fileSaved") });
      setDiff(await core.workingDiff(path));
      onChanged();
    } catch (reason) {
      const changed = asCoreError(reason).code === "file_changed";
      setNotice({ ok: false, text: errorText(reason), reload: changed });
    } finally {
      setBusy(false);
    }
  };

  const reload = async () => {
    if (!opened) return;
    setDraft(null);
    await open(opened.path, opened.mode);
  };

  const discard = async (file: string) => {
    if (!(await confirmed(t("code.discardConfirm", { file: baseName(file) })))) return;
    try {
      await core.discardChange(path, file);
      if (opened?.path === file) {
        setDraft(null);
        setOpened(null);
      }
      await refresh();
      onChanged();
    } catch (reason) {
      setNotice({ ok: false, text: errorText(reason) });
    }
  };

  const commit = async (event: FormEvent) => {
    event.preventDefault();
    setBusy(true);
    try {
      await core.commitChanges(path, message);
      setMessage("");
      // Saved changes go up on their own when the creator turned that on.
      const report = await core.syncRepo(path, true).catch((reason) => {
        setNotice({ ok: false, text: errorText(reason) });
        return undefined;
      });
      if (report) setNotice({ ok: true, text: t(`code.sync.${report.outcome === "up_to_date" ? "upToDate" : report.outcome}`, { n: report.commits }) });
      await refresh();
      onChanged();
    } catch (reason) {
      setNotice({ ok: false, text: errorText(reason) });
    } finally {
      setBusy(false);
    }
  };

  const change = opened ? diff.find((c) => c.path === opened.path) : undefined;
  const added = diff.reduce((sum, c) => sum + c.additions, 0);
  const removed = diff.reduce((sum, c) => sum + c.deletions, 0);

  return (
    <div className="space-y-3">
      <RepositoryBar path={path} remote={remote} token={token} onChanged={() => void refresh()} onNotice={setNotice} />

      {notice && (
        <div className={clsx("flex flex-wrap items-center gap-3 rounded-lg px-4 py-2 text-sm", notice.ok ? "bg-emerald-50 text-emerald-800 dark:bg-emerald-500/10 dark:text-emerald-200" : "bg-red-50 text-red-700 dark:bg-red-950/40 dark:text-red-300")}>
          <span className="min-w-0 flex-1">{notice.text}</span>
          {notice.reload && (
            <Button size="sm" icon={RefreshCw} onClick={() => void reload()}>
              {t("code.reload")}
            </Button>
          )}
        </div>
      )}

      <div className="grid h-[calc(100vh-15rem)] min-h-[30rem] grid-cols-1 overflow-hidden rounded-xl border border-zinc-200 bg-white md:grid-cols-[17rem_1fr] dark:border-zinc-800 dark:bg-zinc-900">
        <aside className="flex min-h-0 flex-col border-b border-zinc-200 md:border-b-0 md:border-r dark:border-zinc-800">
          <div className="flex border-b border-zinc-200 text-sm dark:border-zinc-800" role="tablist">
            {(["files", "changes"] as const).map((tab) => (
              <button
                key={tab}
                role="tab"
                aria-selected={side === tab}
                onClick={() => setSide(tab)}
                className={clsx("focus-ring flex flex-1 items-center justify-center gap-1.5 border-b-2 py-2.5 font-medium", side === tab ? "border-indigo-500 text-zinc-900 dark:text-zinc-50" : "border-transparent text-zinc-500 hover:text-zinc-800 dark:text-zinc-400 dark:hover:text-zinc-200")}
              >
                {t(`code.${tab}`)}
                {tab === "changes" && diff.length > 0 && <span className="rounded-full bg-amber-100 px-1.5 text-[11px] text-amber-800 dark:bg-amber-500/20 dark:text-amber-200">{diff.length}</span>}
              </button>
            ))}
          </div>

          {side === "files" ? (
            <>
              <div className="relative border-b border-zinc-100 p-2 dark:border-zinc-800">
                <Search className="pointer-events-none absolute left-4 top-1/2 h-3.5 w-3.5 -translate-y-1/2 text-zinc-400" />
                <input className="input h-8 w-full pl-7 text-xs" placeholder={t("code.filter")} value={filter} onChange={(e) => setFilter(e.target.value)} />
              </div>
              <div className="min-h-0 flex-1 overflow-y-auto py-1">
                {!files ? (
                  <div className="space-y-2 p-3">
                    <Skeleton className="h-4" />
                    <Skeleton className="h-4 w-2/3" />
                    <Skeleton className="h-4 w-3/4" />
                  </div>
                ) : (
                  <Tree nodes={tree} depth={0} expanded={expandedNow} toggle={toggle} open={(file) => void open(file)} selected={opened?.path ?? null} changes={changeKinds} folders={folders} />
                )}
                {files?.truncated && <p className="px-3 py-2 text-xs text-amber-600">{t("code.truncated", { n: files.files.length })}</p>}
              </div>
            </>
          ) : (
            <div className="flex min-h-0 flex-1 flex-col">
              <form onSubmit={commit} className="space-y-2 border-b border-zinc-100 p-3 dark:border-zinc-800">
                <input className="input h-8 w-full text-sm" placeholder={t("project.message")} value={message} onChange={(e) => setMessage(e.target.value)} disabled={diff.length === 0} />
                <Button type="submit" variant="primary" size="sm" icon={Check} className="w-full" disabled={busy || diff.length === 0 || !message.trim()}>
                  {t("project.save")}
                </Button>
                {diff.length > 0 && (
                  <p className="text-center text-xs text-zinc-500 dark:text-zinc-400">
                    {t("code.summary", { files: diff.length })} · <span className="text-emerald-600">+{added}</span> <span className="text-rose-600">−{removed}</span>
                  </p>
                )}
              </form>
              <ul className="min-h-0 flex-1 overflow-y-auto py-1">
                {diff.length === 0 && <li className="px-4 py-6 text-center text-sm text-zinc-500 dark:text-zinc-400">{t("project.noChanges")}</li>}
                {diff.map((c) => (
                  <li key={c.path} className="group flex items-center">
                    <button onClick={() => void open(c.path, "diff")} className={clsx("focus-ring flex min-w-0 flex-1 items-center gap-1.5 px-3 py-1.5 text-left text-[13px]", opened?.path === c.path ? "bg-indigo-50 dark:bg-indigo-500/15" : "hover:bg-zinc-100 dark:hover:bg-zinc-800/60")}>
                      <FileIcon path={c.path} className="text-zinc-400" />
                      <span className="min-w-0 flex-1">
                        <span className={clsx("block truncate", KIND_COLOR[c.kind], c.kind === "deleted" && "line-through")}>{baseName(c.path)}</span>
                        <span className="block truncate text-[11px] text-zinc-400">{c.path.includes("/") ? c.path.slice(0, c.path.lastIndexOf("/")) : ""}</span>
                      </span>
                      {!c.binary && (
                        <span className="shrink-0 font-mono text-[11px]">
                          <span className="text-emerald-600">+{c.additions}</span> <span className="text-rose-600">−{c.deletions}</span>
                        </span>
                      )}
                      <span className={clsx("w-3 shrink-0 text-right font-mono text-[11px] font-semibold", KIND_COLOR[c.kind])}>{CHANGE_LETTER[c.kind]}</span>
                    </button>
                    <button onClick={() => void discard(c.path)} className="focus-ring mr-1 rounded p-1 text-zinc-400 opacity-0 hover:bg-zinc-100 hover:text-zinc-700 group-hover:opacity-100 focus-visible:opacity-100 dark:hover:bg-zinc-800 dark:hover:text-zinc-200" title={t("code.discard")} aria-label={t("code.discard")}>
                      <Undo2 className="h-3.5 w-3.5" />
                    </button>
                  </li>
                ))}
              </ul>
            </div>
          )}
        </aside>

        <section className="flex min-h-0 min-w-0 flex-col">
          {!opened ? (
            <div className="flex flex-1 items-center justify-center">
              <EmptyState icon={Code2} title={t("code.pick.title")}>
                {t("code.pick.hint")}
              </EmptyState>
            </div>
          ) : (
            <>
              <div className="flex flex-wrap items-center gap-2 border-b border-zinc-200 px-3 py-1.5 dark:border-zinc-800">
                <FileIcon path={opened.path} className="text-zinc-400" />
                <span className="min-w-0 truncate font-mono text-xs text-zinc-500 dark:text-zinc-400">
                  {opened.path.includes("/") && <span>{opened.path.slice(0, opened.path.lastIndexOf("/") + 1)}</span>}
                  <span className="font-semibold text-zinc-900 dark:text-zinc-100">{baseName(opened.path)}</span>
                </span>
                {dirty && <span className="h-2 w-2 shrink-0 rounded-full bg-indigo-500" title={t("code.edited")} />}
                {change && <span className={clsx("font-mono text-[11px] font-semibold", KIND_COLOR[change.kind])}>{CHANGE_LETTER[change.kind]}</span>}
                <span className="ml-auto flex items-center gap-1.5">
                  {change && change.kind !== "deleted" && opened.file?.text != null && (
                    <span className="inline-flex rounded-lg bg-zinc-100 p-0.5 text-xs dark:bg-zinc-800">
                      {(["code", "diff"] as const).map((mode) => (
                        <button key={mode} onClick={() => setOpened({ ...opened, mode })} className={clsx("focus-ring rounded-md px-2.5 py-1 font-medium", opened.mode === mode ? "bg-white text-zinc-900 shadow-sm dark:bg-zinc-700 dark:text-zinc-50" : "text-zinc-500 hover:text-zinc-800 dark:text-zinc-400")}>
                          {t(`code.view.${mode}`)}
                        </button>
                      ))}
                    </span>
                  )}
                  {change && (
                    <Button size="sm" variant="ghost" icon={Undo2} onClick={() => void discard(opened.path)}>
                      {t("code.discard")}
                    </Button>
                  )}
                  {opened.mode === "code" && opened.file?.text != null && (
                    <Button size="sm" variant={dirty ? "primary" : "secondary"} icon={busy ? Loader2 : Save} onClick={() => void saveFile()} disabled={!dirty || busy}>
                      {t("code.saveFile")}
                    </Button>
                  )}
                </span>
              </div>
              <div className="min-h-0 flex-1">
                {opened.file === null ? (
                  <DiffView path={opened.path} before={opened.before ?? ""} after="" />
                ) : opened.file.text == null ? (
                  <div className="flex h-full items-center justify-center">
                    <EmptyState icon={FileText} title={baseName(opened.path)}>
                      {t(opened.file.tooLarge ? "code.tooLarge" : "code.binary")}
                    </EmptyState>
                  </div>
                ) : opened.mode === "diff" ? (
                  <DiffView path={opened.path} before={opened.before ?? ""} after={draft ?? opened.file.text} />
                ) : (
                  <CodeView key={opened.file.hash} path={opened.path} value={opened.file.text} readOnly={false} onChange={setDraft} onSave={() => void saveFile()} />
                )}
              </div>
            </>
          )}
        </section>
      </div>
    </div>
  );
}
