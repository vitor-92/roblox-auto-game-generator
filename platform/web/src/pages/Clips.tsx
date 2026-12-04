import { createContext, useContext, useEffect, useState, type FormEvent, type ReactNode } from "react";
import { DEFAULT_CLIP_PROMPT, generating, type CaptureStatus, type Clip, type ClipAspect, type ClipEdit, type Creator, type Recording, type SceneReport } from "../../../shared/clips";
import type { PortfolioOverview } from "../../../shared/types";
import { Button, Card, CardBody, CardHeader } from "../ui";

type Queue = { recordings: Recording[]; configured: boolean; connected: boolean };
type Account = Creator & { account: string };
const field = "w-full rounded-lg border border-zinc-300 px-3 py-2 text-sm dark:border-zinc-700";
const input = `${field} bg-transparent`;
const selectInput = `${field} bg-white text-zinc-900 [color-scheme:light] [&>option]:bg-white [&>option]:text-zinc-900 dark:bg-zinc-900 dark:text-zinc-100 dark:[color-scheme:dark] dark:[&>option]:bg-zinc-900 dark:[&>option]:text-zinc-100`;
const grid = "grid gap-3 sm:grid-cols-3";
const labels: Record<string, string> = {
  queued: "Na fila", analyzing: "Escolhendo os melhores momentos", rendering: "Renderizando", ready: "Pronto para revisar", weak: "Abaixo da barra de qualidade",
  scheduled: "Agendado", sending: "Enviando", processing: "Processando no TikTok", published: "Publicado",
  failed: "Falhou", uncertain: "Envio a confirmar",
  PUBLIC_TO_EVERYONE: "Público", MUTUAL_FOLLOW_FRIENDS: "Amigos", FOLLOWER_OF_CREATOR: "Seguidores", SELF_ONLY: "Somente eu",
};
const timeFormat = new Intl.DateTimeFormat("pt-BR", { timeZone: "America/Sao_Paulo", dateStyle: "short", timeStyle: "short" });

export interface AutoStatus {
  state: "idle" | "running" | "done" | "failed" | "cancelled";
  step: "" | "studying" | "studio" | "loading" | "recording" | "fixing" | "proving" | "importing";
  game?: string;
  path?: string;
  count: number;
  segment: number;
  segments: number;
  /** The scene being recorded (directed scenes) and its take. */
  scene?: string | null;
  take?: number;
  /** While the agent studies the game: what it is doing now. */
  detail?: string;
  error?: string;
  recording?: string;
  /** Scenes that passed the bar so far, and every scene tried with what became of it. */
  approved?: number;
  scenes?: SceneReport[];
  /** While the agent fixes a scene: which round (of at most 2). */
  round?: number;
  /** Seconds left, as estimated now (fixes add to it). */
  eta?: number;
  /** Fewer scenes passed than asked for: why, for the creator. */
  warning?: string | null;
}

/** What a scene button asks the session to do: record the scene again, or have the agent fix it first. */
export interface SceneRequest {
  fix: boolean;
  /** What the creator wants from the fix ("closer to the toaster"). */
  hint?: string;
  /** The recording the new take joins, and the clip it may replace (none: a new recording). */
  recording?: string;
  clip?: string;
}

/** The automatic session: PilotBlox plays the game in Roblox Studio, records and hands the video over. */
interface AutoClips {
  games: { name: string; path: string }[];
  start: (path: string, count: number, prompt: string) => Promise<AutoStatus>;
  status: () => Promise<AutoStatus>;
  cancel: () => Promise<AutoStatus>;
  /** Records one scene again (after the agent fixes it, with `fix`), into an existing recording. */
  scene: (path: string, scene: string, request: SceneRequest) => Promise<AutoStatus>;
  /** Asks the game's agent to study the game and write its scenes (pilotblox/showcase.luau). */
  askShowcase: (path: string) => Promise<void>;
}

interface DesktopClips {
  origin: string;
  key: string;
  projects: string[];
  openBrowser: (url: string) => Promise<void>;
  automatic?: AutoClips;
}

const Desktop = createContext<DesktopClips | undefined>(undefined);

const sceneStates: Record<SceneReport["state"], string> = { approved: "aprovada", fixed: "consertada pela IA", failed: "não passou" };

/** Every scene the session tried: approved, fixed or failed, with why in one sentence. */
function SceneList({ scenes, actions }: { scenes: SceneReport[]; actions?: (scene: SceneReport) => ReactNode }) {
  return <ul className="space-y-2 text-sm">
    {scenes.map((scene) => <li key={scene.id} className="rounded-lg border border-zinc-200 p-2 dark:border-zinc-800">
      <p>
        <strong>{scene.title}</strong>{" · "}
        <span className={scene.state === "failed" ? "text-red-600" : "text-emerald-700 dark:text-emerald-400"}>{sceneStates[scene.state]}</span>
        {scene.score !== undefined && <> · nota {scene.score}/5</>}
        {" · "}{scene.takes} {scene.takes === 1 ? "tomada" : "tomadas"}{scene.fixes ? `, ${scene.fixes} ${scene.fixes === 1 ? "conserto" : "consertos"}` : ""}
      </p>
      {scene.reason && <p className="text-zinc-600 dark:text-zinc-400">{scene.reason}</p>}
      {actions?.(scene)}
    </li>)}
  </ul>;
}

/**
 * Regravar cena / Consertar cena com IA (with what the creator wants), for one scene of an
 * automatic recording, or of a session that ended without one (`path`: the game's folder).
 */
function SceneButtons({ recording, path, scene, clip, disabled }: { recording?: Recording; path?: string; scene: string; clip?: string; disabled?: boolean }) {
  const desktop = useContext(Desktop);
  const [hint, setHint] = useState("");
  const [asking, setAsking] = useState(false);
  const [message, setMessage] = useState("");
  const automatic = desktop?.automatic;
  const folder = recording?.projectPath ?? path;
  if (!automatic || !folder) return null;
  async function run(fix: boolean) {
    setMessage("");
    try {
      const status = await automatic!.scene(folder!, scene, { fix, hint: hint.trim() || undefined, recording: recording?.id, clip });
      setAsking(false);
      setMessage(status.state === "running" ? "Começou: acompanhe em “Gerar clipes automaticamente”." : status.error ?? "");
    } catch (reason) {
      setMessage(errorText(reason));
    }
  }
  return <div className="mt-2 space-y-2">
    <div className="flex flex-wrap gap-2">
      <Button size="sm" disabled={disabled} onClick={() => void run(false)}>Regravar cena</Button>
      <Button size="sm" disabled={disabled} onClick={() => setAsking((value) => !value)}>Consertar cena com IA</Button>
    </div>
    {asking && <div className="space-y-2">
      <label className="block text-sm">O que você quer nesta cena <span className="text-zinc-500">(opcional)</span>
        <input className={input} maxLength={300} value={hint} placeholder="Ex.: mais perto da torradeira caindo" onChange={(event) => setHint(event.target.value)} />
      </label>
      <Button size="sm" variant="primary" disabled={disabled} onClick={() => void run(true)}>Consertar e gravar de novo</Button>
    </div>}
    {message && <p role="status" className="text-sm">{message}</p>}
  </div>;
}

function useApi() {
  const desktop = useContext(Desktop);
  const base = `${desktop?.origin ?? ""}/api`;
  async function request<T>(path: string, body?: BodyInit, type = "application/json"): Promise<T> {
    const headers = new Headers();
    if (desktop) headers.set("x-pilotblox-clips", desktop.key);
    if (body !== undefined) {
      headers.set("content-type", type);
      headers.set("x-autogaming", "clips");
    }
    const response = await fetch(`${base}${path}`, { headers, method: body === undefined ? "GET" : "POST", body });
    const result = await response.json();
    if (!response.ok) throw new Error(result.error || `HTTP ${response.status}`);
    return result;
  }
  return {
    request,
    post: <T,>(path: string, value: unknown) => request<T>(path, JSON.stringify(value)),
    media: (path: string, download = false) => {
      const query = new URLSearchParams();
      if (desktop) query.set("access", desktop.key);
      if (download) query.set("download", "1");
      return `${base}${path}${query.size ? `?${query}` : ""}`;
    },
  };
}

function errorText(error: unknown) {
  return error instanceof Error ? error.message : String(error);
}

/** An error that wraps inside its card; a long tool output (FFmpeg) folds behind its first line. */
function ErrorText({ text }: { text: string }) {
  const long = text.length > 240 || text.startsWith("Command failed");
  if (!long) return <p role="alert" className="text-sm text-red-600 [overflow-wrap:anywhere]">{text}</p>;
  const tail = text.match(/\[\w+ @ [0-9a-fA-Fx]+\]\s*([^[]+?)\s*(?:\[|$)/u)?.[1];
  return <details role="alert" className="text-sm text-red-600">
    <summary className="cursor-pointer">{text.startsWith("Command failed") ? "Falha ao gerar o vídeo" : text.slice(0, 160) + "…"}{tail ? `: ${tail.slice(0, 120)}` : ""}</summary>
    <pre className="mt-1 max-h-48 overflow-auto whitespace-pre-wrap text-xs [overflow-wrap:anywhere]">{text}</pre>
  </details>;
}

/** A button that asks once more before it acts. */
function ConfirmButton({ label, confirm, yes, no, disabled, onConfirm }: {
  label: string; confirm: string; yes: string; no: string; disabled: boolean; onConfirm: () => void;
}) {
  const [asking, setAsking] = useState(false);
  if (!asking) return <Button size="sm" disabled={disabled} onClick={() => setAsking(true)}>{label}</Button>;
  return <span role="group" aria-label={confirm} className="flex flex-wrap items-center gap-2 text-sm">
    {confirm}
    <Button size="sm" variant="primary" disabled={disabled} onClick={() => { setAsking(false); onConfirm(); }}>{yes}</Button>
    <Button size="sm" onClick={() => setAsking(false)}>{no}</Button>
  </span>;
}

function DeleteButton({ label, confirm, disabled, onDelete }: { label: string; confirm: string; disabled: boolean; onDelete: () => void }) {
  return <ConfirmButton label={label} confirm={confirm} yes="Excluir" no="Cancelar" disabled={disabled} onConfirm={onDelete} />;
}

function PromptField({ value, onChange }: { value: string; onChange: (value: string) => void }) {
  return <label className="block text-sm">Prompt de edição <span className="text-zinc-500">(opcional)</span>
    <textarea className={input} rows={3} maxLength={1800} value={value} placeholder={DEFAULT_CLIP_PROMPT}
      onChange={(event) => onChange(event.target.value)} />
    <span className="text-xs text-zinc-500">Peça duração, proporção, tipo de jogada, texto na tela ou efeitos.</span>
  </label>;
}

const autoSteps: Record<string, string> = {
  studying: "Estudando o jogo… O agente lê o código, escreve as cenas e testa cada uma no Studio. A gravação começa sozinha depois.",
  studio: "Abrindo o jogo no Roblox Studio…",
  loading: "Iniciando o teste e o roteiro de vitrine…",
  proving: "Provando as cenas do estudo: cada uma precisa passar na barra antes de entrar no roteiro…",
  importing: "Juntando as gravações e escolhendo os momentos…",
};

function AutoGenerate({ automatic, update }: { automatic: AutoClips; update: () => Promise<void> }) {
  const [path, setPath] = useState(automatic.games[0]?.path ?? "");
  const [count, setCount] = useState(3);
  const [prompt, setPrompt] = useState("");
  const [status, setStatus] = useState<AutoStatus>();
  const [error, setError] = useState("");
  const [cancelling, setCancelling] = useState(false);
  const running = status?.state === "running";
  useEffect(() => {
    if (!running) setCancelling(false);
  }, [running]);
  useEffect(() => {
    let alive = true;
    const read = () => automatic.status().then((value) => {
      if (!alive) return;
      setStatus((previous) => {
        if (previous?.state === "running" && value.state !== "running") void update();
        return value;
      });
      if (value.state === "running" && value.path) setPath(value.path);
    }).catch(() => {});
    void read();
    const timer = window.setInterval(read, 2_000);
    return () => { alive = false; window.clearInterval(timer); };
  }, [automatic]);
  async function act(operation: () => Promise<AutoStatus>) {
    setError("");
    try { setStatus(await operation()); }
    catch (reason) { setError(errorText(reason)); }
  }
  const minutes = status?.eta ? ` · faltam cerca de ${Math.max(1, Math.round(status.eta / 60))} min` : "";
  const progress = status && status.approved !== undefined ? ` · ${status.approved} de ${status.count} ${status.count === 1 ? "aprovada" : "aprovadas"}` : "";
  const step = status && (status.step === "recording"
    ? status.scene
      ? `Gravando a cena “${status.scene}” (${status.segment} de ${status.segments}${status.take && status.take > 1 ? `, tomada ${status.take}` : ""})${progress}${minutes}`
      : `Jogando e gravando: trecho ${status.segment} de ${status.segments}`
    : status.step === "fixing"
      ? `A IA está consertando a cena “${status.scene ?? ""}” (rodada ${status.round ?? 1} de 2): reescreve a câmera e o tempo da cena e testa no Studio${progress}${minutes}`
      : [autoSteps[status.step] ?? "", status.detail ?? ""].filter(Boolean).join(" ") + minutes);
  return <Card>
    <CardHeader title="Gerar clipes automaticamente" description="O PilotBlox abre o jogo no Roblox Studio, monta as melhores cenas do jogo, grava cada uma de perto, dá nota a cada tomada e edita os clipes. Eles aparecem abaixo para você revisar e publicar." />
    <CardBody className="space-y-3 text-sm">
      {!automatic.games.length ? <p>Crie ou abra um jogo no PilotBlox para gerar clipes dele.</p> : <>
        <div className="grid gap-3 sm:grid-cols-[2fr_1fr]">
          <label className="block">Jogo
            <select className={selectInput} value={path} disabled={running} onChange={(event) => setPath(event.target.value)}>
              {automatic.games.map((game) => <option key={game.path} value={game.path}>{game.name}</option>)}
            </select>
          </label>
          <label className="block">Quantos clipes
            <input className={input} type="number" min={1} max={12} value={count} disabled={running}
              onChange={(event) => setCount(Math.max(1, Math.min(12, Math.round(Number(event.target.value) || 1))))} />
          </label>
        </div>
        <label className="block">Prompt de edição <span className="text-zinc-500">(opcional)</span>
          <textarea className={input} rows={3} maxLength={1800} value={prompt} disabled={running}
            placeholder="Deixe vazio e o PilotBlox cria um prompt a partir do jogo: público, ganchos, duração e hashtags."
            onChange={(event) => setPrompt(event.target.value)} />
        </label>
        <div className="flex flex-wrap items-center gap-3">
          {running
            ? <ConfirmButton label={cancelling ? "Cancelando…" : "Cancelar geração"} disabled={cancelling}
              confirm="Cancelar a geração? O que já foi gravado nesta rodada é descartado." yes="Sim, cancelar" no="Continuar gerando"
              onConfirm={() => { setCancelling(true); void act(automatic.cancel); }} />
            : <Button variant="primary" disabled={!path} onClick={() => void act(() => automatic.start(path, count, prompt))}>Gerar {count} {count === 1 ? "clipe" : "clipes"}</Button>}
          <span className="text-xs text-zinc-500">Leva cerca de {Math.ceil(count * 2 + 2)} min, mais uns 8 min por cena que a IA precisar consertar (e o estudo do jogo na primeira vez). Deixe o Roblox Studio aberto e não mexa nele enquanto grava: ele fica na frente das outras janelas para gravar liso.</span>
        </div>
        {running && <p role="status">{cancelling ? "Cancelando: o PilotBlox para o teste no Roblox Studio…" : `${step}${status.game ? ` · ${status.game}` : ""}`}</p>}
        {status?.state === "done" && <p role="status">Gravação de {status.game} pronta: {status.approved ?? 0} de {status.count} {status.count === 1 ? "cena passou" : "cenas passaram"} na barra. Os clipes estão sendo editados abaixo.</p>}
        {status?.warning && <p role="alert" className="text-amber-700 dark:text-amber-300">{status.warning}</p>}
        {!!status?.scenes?.length && (running || status.state === "done" || status.state === "failed") && <SceneList scenes={status.scenes}
          actions={(scene) => status.state === "failed" && scene.state === "failed" ? <SceneButtons path={path} scene={scene.id} /> : null} />}
        {status?.state === "cancelled" && <p role="status">Geração cancelada.</p>}
        {status?.state === "failed" && <p role="alert" className="text-red-600">{status.error}</p>}
        {error && <p role="alert" className="text-red-600">{error}</p>}
        <details>
          <summary className="cursor-pointer">Como o PilotBlox escolhe as cenas</summary>
          <p className="mt-2">Na primeira geração (e sempre que o código do jogo muda), o agente estuda o jogo: lê o código, escolhe de 4 a 8 cenas que um jogador compartilharia (o peixe gigante, o chefe, o quase), escreve o roteiro de cenas em <code>pilotblox/</code> e testa cada uma no Studio. Cada cena monta o momento com o próprio código do jogo, sem mostrar nada que o jogo não tem. O roteiro só roda nos testes do Studio e nunca vai para o jogo publicado.</p>
          <Button className="mt-2" size="sm" disabled={!path || running} onClick={() => void automatic.askShowcase(path).catch((reason) => setError(errorText(reason)))}>Estudar o jogo de novo</Button>
        </details>
      </>}
    </CardBody>
  </Card>;
}

function Capture({ projects, update }: { projects: string[]; update: () => Promise<void> }) {
  const { request, post } = useApi();
  const [status, setStatus] = useState<CaptureStatus>();
  const [game, setGame] = useState("");
  const [custom, setCustom] = useState("");
  const [password, setPassword] = useState("");
  const [prompt, setPrompt] = useState("");
  const [pending, setPending] = useState(false);
  const [error, setError] = useState("");
  const state = status?.state ?? "idle";
  const locked = pending || state === "starting" || state === "stopping";
  const stopped = state === "saved";

  useEffect(() => {
    let mounted = true;
    async function refresh() {
      try {
        const next = await request<CaptureStatus>("/clips/capture");
        if (mounted) setStatus(next);
      } catch {
        // The next poll can restore the controls after the worker reconnects.
      }
    }
    void refresh();
    const timer = window.setInterval(() => void refresh(), 2_500);
    return () => { mounted = false; window.clearInterval(timer); };
  }, []);

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setPending(true);
    setError("");
    try {
      if (state === "idle") {
        setStatus(await post<CaptureStatus>("/clips/capture/start", { game: game === "custom" ? custom : game, password, prompt }));
        setPassword("");
      } else {
        await post("/clips/capture/stop", { password: password || undefined });
        setPassword("");
        setStatus({ configured: true, state: "idle" });
        await update();
      }
    } catch (reason) {
      setError(errorText(reason));
      try { setStatus(await request<CaptureStatus>("/clips/capture")); } catch { /* Keep the current state. */ }
    } finally { setPending(false); }
  }

  return <Card>
    <CardHeader title="Gravar gameplay" description="Controle a gravação pelo PilotBlox. Ao finalizar, a sessão entra na fila de clipes do Codex." />
    <CardBody>
      <form className="space-y-3" onSubmit={(event) => void submit(event)}>
        {state === "idle" ? <>
          <label className="block text-sm">Jogo
            <select className={selectInput} required value={game} onChange={(event) => setGame(event.target.value)}>
              <option value="" disabled>Selecione o jogo</option>
              {projects.map((name) => <option key={name} value={name}>{name}</option>)}
              <option value="custom">Outro jogo</option>
            </select>
          </label>
          {game === "custom" && <label className="block text-sm">Nome do jogo
            <input className={input} required maxLength={100} value={custom} onChange={(event) => setCustom(event.target.value)} />
          </label>}
          <PromptField value={prompt} onChange={setPrompt} />
          <details className="text-sm">
            <summary className="cursor-pointer">Conectar OBS Studio</summary>
            <p className="my-2 text-zinc-500">Abra o OBS, configure a cena do Roblox com áudio e ative Ferramentas → Configurações do servidor WebSocket na porta 4455.</p>
            <label className="block">Senha do servidor WebSocket
              <input type="password" className={input} autoComplete="off" maxLength={256} value={password} onChange={(event) => setPassword(event.target.value)} />
            </label>
          </details>
        </> : <p role="status" className="text-sm font-medium">
          {stopped ? "Gravação salva no OBS. A importação pode ser retomada." : "Sessão de gameplay em andamento"}{status?.game ? ` · ${status.game}` : ""}
        </p>}
        {state === "recording" && error && <details className="text-sm">
          <summary className="cursor-pointer">Atualizar senha se o OBS tiver desconectado</summary>
          <label className="mt-2 block">Senha do servidor WebSocket
            <input type="password" className={input} autoComplete="off" maxLength={256} value={password} onChange={(event) => setPassword(event.target.value)} />
          </label>
        </details>}
        {error && <p role="alert" className="text-sm text-red-600 dark:text-red-400">{error}</p>}
        <Button variant="primary" type="submit" disabled={locked || !status}>
          {locked ? "Aguarde…" : state === "idle" ? "Iniciar gravação no OBS" : stopped ? "Tentar importar novamente" : "Parar e gerar clipes"}
        </Button>
        {stopped && <Button type="button" className="ml-2" disabled={locked} onClick={() => {
          setPending(true);
          void post<CaptureStatus>("/clips/capture/reset", {}).then(setStatus).catch((reason) => setError(errorText(reason))).finally(() => setPending(false));
        }}>Fechar sessão</Button>}
      </form>
    </CardBody>
  </Card>;
}

function Upload({ data, update }: { data: PortfolioOverview | null; update: () => Promise<void> }) {
  const desktop = useContext(Desktop);
  const { request } = useApi();
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const [game, setGame] = useState("");
  const [prompt, setPrompt] = useState("");
  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const form = event.currentTarget;
    const fields = new FormData(form);
    const file = fields.get("video");
    if (!(file instanceof File) || !file.size) return;
    setBusy(true);
    setError("");
    try {
      const query = new URLSearchParams({ game: desktop ? "custom" : game, name: file.name });
      if (desktop || game === "custom") query.set("gameName", game === "custom" ? String(fields.get("gameName")) : game);
      if (prompt.trim()) {
        const bytes = new TextEncoder().encode(prompt);
        query.set("editBrief", btoa(String.fromCharCode(...bytes)));
      }
      await request(`/clips?${query}`, file, "application/octet-stream");
      form.reset();
      setGame("");
      setPrompt("");
      await update();
    } catch (reason) { setError(errorText(reason)); }
    finally { setBusy(false); }
  }
  return <Card>
    <CardHeader title="Importar gravação" description="Importe gameplay em MP4, MOV, WebM ou MKV para gerar clipes automaticamente." />
    <CardBody>
      <form onSubmit={(event) => void submit(event)} className="space-y-3">
        <div className="grid gap-3 sm:grid-cols-2">
          <label className="space-y-1 text-sm">Jogo
            <select name="game" required className={selectInput} value={game} onChange={(event) => setGame(event.target.value)}>
              <option value="" disabled>Selecione o jogo</option>
              {data?.games.filter(({ slot }) => slot.game).map(({ slot }) => <option key={slot.slot} value={slot.slot}>{slot.game}</option>)}
              {desktop?.projects.map((name) => <option key={name} value={name}>{name}</option>)}
              <option value="custom">Outro jogo</option>
            </select>
          </label>
          <label className="space-y-1 text-sm">Gravação
            <input name="video" type="file" required accept=".mp4,.mov,.webm,.mkv" className={input} />
          </label>
        </div>
        {game === "custom" && <label className="block text-sm">Nome do jogo
          <input name="gameName" required maxLength={100} className={input} />
        </label>}
        <PromptField value={prompt} onChange={setPrompt} />
        {error && <p role="alert" className="text-sm text-red-600">{error}</p>}
        <Button variant="primary" type="submit" disabled={busy}>{busy ? "Importando…" : "Importar e gerar clipes"}</Button>
      </form>
    </CardBody>
  </Card>;
}

function readMarkers(text: string, started: string) {
  const logs = [...text.matchAll(/AUTOGAMING_CLIP\s+(\d+)\s+catch/g)];
  if (logs.length) {
    const start = Date.parse(started);
    if (!Number.isFinite(start)) throw new Error("Informe o horário de início da gravação para sincronizar o log do Studio.");
    return logs.map((match) => (Number(match[1]) - start) / 1000);
  }
  return text.trim() ? text.trim().split(/[\s,;]+/).map(Number) : [];
}

function EditForm({ duration, initial, save }: { duration: number; initial?: ClipEdit; save: (edit: ClipEdit) => Promise<void> }) {
  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const fields = new FormData(event.currentTarget);
    await save({
      start: Number(fields.get("start")), end: Number(fields.get("end")), impact: Number(fields.get("impact")),
      hook: String(fields.get("hook")), caption: String(fields.get("caption")),
      template: fields.get("template") === "challenge" ? "challenge" : "surprise",
      aspect: String(fields.get("aspect")) as ClipAspect,
      sound: fields.get("sound") === "on",
      framing: String(fields.get("framing")) as ClipEdit["framing"],
    });
  }
  return <form onSubmit={(event) => void submit(event)} className="mt-3 space-y-3">
    <div className={grid}>
      {([["start", "Início", initial?.start ?? 0], ["end", "Fim", initial?.end ?? Math.min(20, duration)], ["impact", "Momento do efeito", initial?.impact ?? Math.min(3, duration - 0.1)]] as const)
        .map(([name, label, value]) => <label key={name} className="text-sm">{label} (s)
          <input name={name} type="number" min={0} max={duration} step="any" defaultValue={value} required className={input} />
        </label>)}
    </div>
    <label className="block text-sm">Texto de abertura<input name="hook" maxLength={64} defaultValue={initial?.hook} className={input} /></label>
    <label className="block text-sm">Legenda do TikTok<textarea name="caption" maxLength={2200} defaultValue={initial?.caption} className={input} /></label>
    <label className="block text-sm">Estilo
      <select name="template" defaultValue={initial?.template ?? "surprise"} className={selectInput}>
        <option value="surprise">Surpresa</option><option value="challenge">Desafio</option>
      </select>
    </label>
    <label className="block text-sm">Proporção
      <select name="aspect" defaultValue={initial?.aspect ?? "9:16"} className={selectInput}>
        <option value="9:16">9:16 vertical</option><option value="1:1">1:1 quadrado</option><option value="16:9">16:9 horizontal</option>
      </select>
    </label>
    <label className="flex items-center gap-2 text-sm"><input name="sound" type="checkbox" defaultChecked={initial?.sound !== false} /> Efeito sonoro</label>
    <label className="block text-sm">Enquadramento
      <select name="framing" defaultValue={initial?.framing ?? "fit"} className={selectInput}>
        <option value="fit">Jogo inteiro, com fundo desfocado</option>
        <option value="zoom">Aproximar o jogo (corta as bordas)</option>
        <option value="full">Tela cheia (para gravações verticais)</option>
      </select>
    </label>
    <Button type="submit">Renderizar clipe</Button>
  </form>;
}

function PublishForm({ clip, creator, send }: { clip: Clip; creator: Account; send: (body: object) => Promise<void> }) {
  const [branded, setBranded] = useState(false);
  const [privacy, setPrivacy] = useState("");
  const [scheduled, setScheduled] = useState(false);
  const [confirmed, setConfirmed] = useState(false);
  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const fields = new FormData(event.currentTarget);
    const scheduledAt = scheduled ? (Date.parse(`${fields.get("when")}:00-03:00`) || "invalid") : null;
    await send({
      account: creator.account, caption: fields.get("caption"), privacy, scheduledAt, consent: confirmed,
      comments: fields.has("comments"), duet: fields.has("duet"), stitch: fields.has("stitch"),
      ownBrand: fields.has("ownBrand"), branded,
    });
  }
  return <form onSubmit={(event) => void submit(event)} onChange={() => setConfirmed(false)} className="space-y-3">
    <p className="text-sm font-semibold">{creator.creator_nickname} (@{creator.creator_username})</p>
    <label className="block text-sm">Legenda<textarea name="caption" defaultValue={clip.post?.caption ?? clip.edit.caption} maxLength={2200} className={input} /></label>
    <label className="block text-sm">Visibilidade
      <select name="privacy" className={selectInput} required value={privacy} onChange={(event) => setPrivacy(event.target.value)}>
        <option value="" disabled>Escolha a visibilidade</option>
        {creator.privacy_level_options.map((value) =>
          <option key={value} value={value} disabled={branded && value === "SELF_ONLY"}>{labels[value] ?? value}</option>)}
      </select>
    </label>
    <div className="flex flex-wrap gap-3 text-sm">
      <label><input name="comments" type="checkbox" disabled={creator.comment_disabled} /> Comentários</label>
      <label><input name="duet" type="checkbox" disabled={creator.duet_disabled} /> Dueto</label>
      <label><input name="stitch" type="checkbox" disabled={creator.stitch_disabled} /> Costura</label>
    </div>
    <fieldset className="space-y-1 text-sm">
      <legend>Divulgação de conteúdo comercial</legend>
      <label className="block"><input name="ownBrand" type="checkbox" /> Estou promovendo minha marca ou meus jogos</label>
      <label className="block"><input name="branded" type="checkbox" checked={branded} onChange={(event) => {
        setBranded(event.target.checked);
        if (event.target.checked && privacy === "SELF_ONLY") setPrivacy("");
      }} /> Parceria paga com terceiros</label>
    </fieldset>
    <label className="block text-sm"><input type="checkbox" checked={scheduled} onChange={(event) => setScheduled(event.target.checked)} /> Escolher horário</label>
    {scheduled && <label className="block text-sm">Horário de São Paulo
      <input name="when" type="datetime-local" required className={input} />
    </label>}
    <label className="block text-sm">
      <input type="checkbox" required checked={confirmed} onChange={(event) => {
        event.stopPropagation();
        setConfirmed(event.target.checked);
      }} /> Autorizo o envio deste clipe ao TikTok e aceito a{" "}
      <a className="underline" href="https://www.tiktok.com/legal/page/global/music-usage-confirmation/en" target="_blank" rel="noreferrer">Confirmação de uso de música</a>
      {branded && <> e a <a className="underline" href="https://www.tiktok.com/legal/page/global/bc-policy/en" target="_blank" rel="noreferrer">Política de conteúdo de marca</a></>}.
    </label>
    <Button type="submit" variant="primary" disabled={!confirmed || !privacy}>{scheduled ? "Confirmar agendamento" : "Publicar no TikTok"}</Button>
    <p className="text-xs text-zinc-500">O TikTok pode levar alguns minutos para concluir a postagem.</p>
  </form>;
}

function ClipCard({ recording, clip, connected, update }: { recording: Recording; clip: Clip; connected: boolean; update: () => Promise<void> }) {
  const { media, post, request } = useApi();
  const desktop = useContext(Desktop);
  const [account, setAccount] = useState<Account>();
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  const base = `/clips/${recording.id}/cuts/${clip.id}`;
  const video = media(`${base}/video`);
  async function act(operation: () => Promise<void>) {
    if (busy) return;
    setBusy(true);
    setError("");
    try { await operation(); }
    catch (reason) { setError(errorText(reason)); }
    finally { setBusy(false); }
  }
  return <Card>
    <CardHeader title={clip.edit.hook || "Clipe"} description={`${clip.edit.start.toFixed(1)}–${clip.edit.end.toFixed(1)} s · ${labels[clip.state]}`} />
    <CardBody className="space-y-3">
      {(clip.scene || clip.score !== undefined) && <p className="text-sm text-slate-600 dark:text-slate-300">
        {clip.scene && <>Cena: {clip.scene}</>}
        {clip.score !== undefined && <>{clip.scene ? " · " : ""}Nota da gravação: <strong>{clip.score}/5</strong></>}
        {clip.critique && <> — {clip.critique}</>}
      </p>}
      {clip.edited && <p className="text-sm text-slate-600 dark:text-slate-300">
        Nota da edição: <strong>{clip.edited.score}/5</strong> — {clip.edited.notes}
        {clip.edited.renders && clip.edited.renders > 1 ? ` (editado ${clip.edited.renders} vezes; ficou a melhor versão)` : ""}
      </p>}
      {clip.state === "weak" && <p role="alert" className="text-sm text-amber-700 dark:text-amber-300">
        {clip.missing ?? "Abaixo da barra de qualidade."} Grave a cena de novo, peça à IA para consertá-la ou refaça a edição.
      </p>}
      {(clip.state === "ready" || clip.state === "weak") && <>
        <video className="mx-auto max-h-96 max-w-full rounded-lg bg-black" controls playsInline preload="metadata" src={video} />
        <div className="flex flex-wrap items-center gap-3 text-sm">
          <a className="underline" href={media(`${base}/video`, true)}
            onClick={desktop ? (event) => {
              event.preventDefault();
              void act(async () => {
                const response = await fetch(media(`${base}/video`, true));
                if (!response.ok) throw new Error("Não foi possível baixar o MP4.");
                const url = URL.createObjectURL(await response.blob());
                const link = document.createElement("a");
                link.href = url;
                link.download = "pilotblox-tiktok.mp4";
                link.click();
                window.setTimeout(() => URL.revokeObjectURL(url), 60_000);
              });
            } : undefined}>Baixar MP4</a>
          {connected && clip.state === "ready" && (!clip.post || clip.post.state === "failed") && <Button size="sm" disabled={busy}
            onClick={() => void act(async () => setAccount(await request<Account>("/tiktok/creator")))}>Revisar postagem</Button>}
        </div>
      </>}
      {clip.error && <ErrorText text={clip.error} />}
      {clip.post && <div className="space-y-2 text-sm">
        <p>{labels[clip.post.state]} · {timeFormat.format(clip.post.due)}</p>
        {clip.post.detail && <p>{clip.post.detail}</p>}
        {clip.post.state === "scheduled" && <Button size="sm" disabled={busy}
          onClick={() => void act(async () => { await post(`${base}/cancel`, {}); await update(); })}>Cancelar agendamento</Button>}
      </div>}
      {account && connected && (!clip.post || clip.post.state === "failed") && <fieldset disabled={busy}>
        <PublishForm clip={clip} creator={account} send={(body) => act(async () => { await post(`${base}/post`, body); setAccount(undefined); await update(); })} />
      </fieldset>}
      {clip.sceneId && clip.state !== "rendering" && clip.state !== "queued" && !clip.post
        && <SceneButtons recording={recording} scene={clip.sceneId} clip={clip.id} disabled={busy || generating(recording)} />}
      {(clip.state === "ready" || clip.state === "weak" || clip.state === "failed") && <details>
        <summary className="cursor-pointer text-sm">Refazer edição (ajustar e gerar outra versão)</summary>
        <fieldset disabled={busy}>
          <EditForm duration={recording.duration} initial={clip.edit}
            save={(edit) => act(async () => { await post(`/clips/${recording.id}/cuts`, edit); await update(); })} />
        </fieldset>
      </details>}
      {clip.state !== "rendering" && <DeleteButton label="Excluir clipe" confirm="Excluir este clipe?" disabled={busy}
        onDelete={() => void act(async () => { await post(`${base}/delete`, {}); await update(); })} />}
      {error && <ErrorText text={error} />}
    </CardBody>
  </Card>;
}

function RecordingCard({ recording, game, connected, update }: { recording: Recording; game: string; connected: boolean; update: () => Promise<void> }) {
  const { media, post } = useApi();
  const [markers, setMarkers] = useState(recording.markers.join(" "));
  const [prompt, setPrompt] = useState(recording.prompt ?? "");
  const [started, setStarted] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const base = `/clips/${recording.id}`;
  async function submit(path: string, body: () => object) {
    setBusy(true);
    setError("");
    try { await post(`${base}/${path}`, body()); await update(); }
    catch (reason) { setError(errorText(reason)); }
    finally { setBusy(false); }
  }
  return <Card>
    <CardHeader title={recording.name} description={`${game} · ${recording.duration.toFixed(1)} s${recording.state !== "idle" ? ` · ${labels[recording.state]}` : ""}`} />
    <CardBody className="space-y-4">
      {recording.note && <p role="status" className="text-sm text-amber-700 dark:text-amber-300">{recording.note}</p>}
      {!!recording.scenes?.length && <details open={recording.scenes.some((scene) => scene.state === "failed")}>
        <summary className="cursor-pointer text-sm">Cenas tentadas ({recording.scenes.filter((scene) => scene.state !== "failed").length} de {recording.scenes.length} passaram)</summary>
        <div className="mt-2"><SceneList scenes={recording.scenes} actions={(scene) => scene.state === "failed"
          ? <SceneButtons recording={recording} scene={scene.id} disabled={busy || generating(recording)} /> : null} /></div>
      </details>}
      {recording.promptAuto && recording.prompt && <details className="text-sm">
        <summary className="cursor-pointer">Prompt criado pelo PilotBlox</summary>
        <p className="mt-1 text-zinc-600 dark:text-zinc-400">{recording.prompt}</p>
      </details>}
      <details>
        <summary className="cursor-pointer text-sm">Ver gravação original</summary>
        <video controls playsInline preload="none" className="mt-2 max-h-72 w-full rounded-lg bg-black" src={media(`${base}/source`)} />
      </details>
      <label className="block text-sm">Marcações opcionais (segundos separados por espaço ou linhas AUTOGAMING_CLIP do Studio)
        <textarea className={input} value={markers} onChange={(event) => setMarkers(event.target.value)} />
      </label>
      <PromptField value={prompt} onChange={setPrompt} />
      {markers.includes("AUTOGAMING_CLIP") && <label className="block text-sm">Início da gravação (horário local)
        <input className={input} type="datetime-local" step="0.001" value={started} onChange={(event) => setStarted(event.target.value)} />
      </label>}
      <Button variant="primary" disabled={busy || ["queued", "analyzing"].includes(recording.state)}
        onClick={() => void submit("analyze", () => ({ markers: readMarkers(markers, started), prompt }))}>Reanalisar</Button>
      <details>
        <summary className="cursor-pointer text-sm">Criar corte manual</summary>
        <fieldset disabled={busy}><EditForm duration={recording.duration} save={(edit) => submit("cuts", () => edit)} /></fieldset>
      </details>
      {(error || recording.error) && <ErrorText text={error || recording.error || ""} />}
      {generating(recording) && <ConfirmButton label="Cancelar geração" disabled={busy}
        confirm="Parar de escolher e editar os clipes desta gravação? Os clipes ainda não prontos são descartados; os prontos ficam."
        yes="Sim, cancelar" no="Continuar gerando" onConfirm={() => void submit("stop", () => ({}))} />}
      {recording.state !== "analyzing" && <DeleteButton label="Excluir gravação e clipes" confirm={`Excluir a gravação e ${recording.clips.length === 1 ? "o clipe" : `os ${recording.clips.length} clipes`}?`}
        disabled={busy} onDelete={() => void submit("delete", () => ({}))} />}
      {!!recording.clips.length && <div className="grid gap-4 xl:grid-cols-2">
        {recording.clips.map((clip) => <ClipCard key={clip.id} recording={recording} clip={clip} connected={connected} update={update} />)}
      </div>}
    </CardBody>
  </Card>;
}

function TikTokSettings({ configured, onSave }: {
  configured: boolean;
  onSave: (status: Pick<Queue, "configured" | "connected">) => void;
}) {
  const { post } = useApi();
  const [pending, setPending] = useState(false);
  const [message, setMessage] = useState("");
  const [error, setError] = useState("");
  const [expanded, setExpanded] = useState(!configured);

  async function save(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const form = event.currentTarget;
    const fields = new FormData(form);
    setPending(true);
    setMessage("");
    setError("");
    try {
      const status = await post<Pick<Queue, "configured" | "connected">>("/tiktok/settings", {
        clientKey: fields.get("clientKey"), clientSecret: fields.get("clientSecret"),
      });
      form.reset();
      onSave(status);
      setMessage(status.connected ? "Credenciais salvas." : "Credenciais salvas. Agora conecte sua conta do TikTok.");
    } catch (reason) {
      setError(errorText(reason));
    } finally {
      setPending(false);
    }
  }

  return <details className="w-full" open={expanded} onToggle={(event) => setExpanded(event.currentTarget.open)}>
    <summary className="cursor-pointer font-medium">Credenciais do TikTok</summary>
    <form className="mt-3 space-y-3" onSubmit={(event) => void save(event)}>
      <div className="grid gap-3 sm:grid-cols-2">
        <label className="space-y-1">Client Key
          <input className={input} name="clientKey" autoComplete="off" spellCheck={false} maxLength={256} required disabled={pending} />
        </label>
        <label className="space-y-1">Client Secret
          <input className={input} name="clientSecret" type="password" autoComplete="new-password" maxLength={256} required disabled={pending} />
        </label>
      </div>
      <Button type="submit" size="sm" disabled={pending}>{pending ? "Salvando…" : "Salvar credenciais"}</Button>
      {error && <p role="alert" className="text-red-600">{error}</p>}
      {message && <p role="status">{message}</p>}
    </form>
  </details>;
}

function ClipsPanel({ data }: { data: PortfolioOverview | null }) {
  const desktop = useContext(Desktop);
  const { request, post } = useApi();
  const [queue, setQueue] = useState<Queue>();
  const [error, setError] = useState("");
  const [accountError, setAccountError] = useState("");
  async function update() {
    try {
      setQueue(await request<Queue>("/clips"));
      setError("");
    } catch (reason) { setError(errorText(reason)); }
  }
  async function connect() {
    if (!desktop) return;
    setAccountError("");
    try {
      const result = await post<{ url: string }>("/tiktok/authorize", {});
      await desktop.openBrowser(result.url);
    } catch (reason) { setAccountError(errorText(reason)); }
  }
  useEffect(() => {
    void update();
    const timer = window.setInterval(() => void update(), 3_000);
    return () => window.clearInterval(timer);
  }, [desktop?.origin, desktop?.key]);
  return <div className="space-y-5">
    <header>
      <h1 className="text-2xl font-semibold">Clipes para TikTok</h1>
      <p className="mt-1 text-sm text-zinc-500">Gere clipes sozinho no Roblox Studio, ou grave e importe gameplay, e revise cada um antes de postar.</p>
    </header>
    {error && <p role="alert" className="text-sm text-red-600">{error}</p>}
    {queue && <Card>
      <CardHeader title="Conta do TikTok" description={
        queue.connected ? "Conta conectada. A visibilidade e a conta são exibidas na revisão de cada postagem."
          : queue.configured ? "Conecte sua conta para usar o Direct Post."
          : desktop ? "Preencha as credenciais do seu aplicativo no TikTok para habilitar o Direct Post."
            : "Configure as credenciais do TikTok no servidor para habilitar o Direct Post."
      } />
      <CardBody className="flex flex-wrap gap-4 text-sm">
        {desktop && <TikTokSettings configured={queue.configured} onSave={(status) => {
          setAccountError("");
          setQueue((current) => current && { ...current, ...status });
        }} />}
        {queue.configured && (desktop
          ? <Button size="sm" onClick={() => void connect()}>{queue.connected ? "Reconectar TikTok" : "Conectar TikTok"}</Button>
          : <a className="font-semibold underline" href="http://127.0.0.1:4310/api/tiktok/connect">{queue.connected ? "Reconectar TikTok" : "Conectar TikTok"}</a>)}
        {queue.connected && <Button size="sm" onClick={() => {
          setAccountError("");
          void post("/tiktok/disconnect", {}).then(update).catch((reason) => setAccountError(errorText(reason)));
        }}>Desconectar deste painel</Button>}
        <a className="underline" href="https://www.tiktok.com/tiktokstudio/upload" target="_blank" rel="noreferrer"
          onClick={desktop ? (event) => {
            event.preventDefault();
            void desktop.openBrowser(event.currentTarget.href).catch((reason) => setAccountError(errorText(reason)));
          } : undefined}>Abrir TikTok Studio</a>
        {accountError && <p role="alert" className="w-full text-red-600">{accountError}</p>}
      </CardBody>
    </Card>}
    {desktop?.automatic && <AutoGenerate automatic={desktop.automatic} update={update} />}
    {desktop && <details className="rounded-xl border border-zinc-200 p-4 text-sm dark:border-zinc-800">
      <summary className="cursor-pointer font-medium">Gravar pelo OBS ou importar um vídeo</summary>
      <div className="mt-4 space-y-5"><Capture projects={desktop.projects} update={update} /><Upload data={data} update={update} /></div>
    </details>}
    {!desktop && <Upload data={data} update={update} />}
    {queue?.recordings.map((recording) => <RecordingCard key={recording.id} recording={recording} connected={queue.connected}
      game={recording.gameName ?? data?.games.find(({ slot }) => slot.slot === recording.game)?.slot.game ?? recording.game} update={update} />)}
    {queue?.recordings.length === 0 && <p className="text-sm text-zinc-500">As gravações e os clipes aparecem aqui.</p>}
  </div>;
}

export function Clips({ data, desktop }: { data: PortfolioOverview | null; desktop?: DesktopClips }) {
  return <Desktop.Provider value={desktop}><ClipsPanel data={data} /></Desktop.Provider>;
}
