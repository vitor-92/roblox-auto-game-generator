import type { GameOverview, PortfolioOverview } from "../../shared/types";
import { PromptBox } from "./components/PromptBox";
import { Verdict } from "./components/Verdict";
import { STATUS_LABEL, minutes, number, percent } from "./format";

function GameCard({ game }: { game: GameOverview }) {
  const { slot, state, summary, recommendation } = game;
  const open = state?.tasks.filter((task) => !task.done).length ?? 0;
  const done = state?.tasks.filter((task) => task.done).length ?? 0;
  return (
    <article className="card game-card">
      <header>
        <div>
          <a className="game-name" href={`#/game/${slot.slot}`}>
            {slot.game ?? "Sem jogo"}
          </a>
          <div className="muted">
            {slot.slot} · <span className={`status status-${slot.status}`}>{STATUS_LABEL[slot.status]}</span>
          </div>
        </div>
        <Verdict recommendation={recommendation} />
      </header>
      {state?.milestone && <p className="milestone">{state.milestone.replace(/\*\*/g, "")}</p>}
      {summary ? (
        <dl className="kpis">
          <div>
            <dt>Jogadores (7d)</dt>
            <dd>{number(summary.players)}</dd>
          </div>
          <div>
            <dt>D1</dt>
            <dd>{percent(summary.d1Retention)}</dd>
          </div>
          <div>
            <dt>Sessão</dt>
            <dd>{minutes(summary.avgSessionMinutes)}</dd>
          </div>
          <div>
            <dt>CCU pico</dt>
            <dd>{number(summary.peakCcu)}</dd>
          </div>
          <div>
            <dt>Robux (7d)</dt>
            <dd>{number(summary.robux)}</dd>
          </div>
          <div>
            <dt>Erros/sessão</dt>
            <dd>{summary.errorsPerSession ?? "—"}</dd>
          </div>
        </dl>
      ) : (
        <p className="muted">
          {game.metricsError ? `Métricas indisponíveis: ${game.metricsError}` : "Ainda sem jogadores: métricas aparecem quando o jogo for ao ar."}
        </p>
      )}
      <p className="muted">
        Tarefas: {done} feitas, {open} abertas
        {state && state.bugs.length > 0 ? ` · ${state.bugs.length} bug(s)` : ""}
      </p>
      <p>
        <strong>{recommendation.title}.</strong> {recommendation.reason}
      </p>
      <PromptBox prompt={recommendation.prompt} id={slot.slot} />
    </article>
  );
}

export function Portfolio({ data }: { data: PortfolioOverview }) {
  const { focus, finance, portfolio } = data;
  const earnedUsd = finance.earnedRobux30d * finance.devExRate;
  const goalProgress = Math.min(earnedUsd / finance.monthlyGoalUsd, 1);
  const devExProgress = Math.min(finance.earnedRobux30d / finance.devExMinimum, 1);
  return (
    <>
      {focus && (
        <section className="card focus">
          <h2>Próximo passo do portfólio</h2>
          <p>
            <a href={`#/game/${focus.slot.slot}`}>{focus.slot.game}</a> · <Verdict recommendation={focus.recommendation} />{" "}
            <strong>{focus.recommendation.title}.</strong> {focus.recommendation.reason}
          </p>
          <PromptBox prompt={focus.recommendation.prompt} id={`focus-${focus.slot.slot}`} />
        </section>
      )}

      <div className="layout">
        <section className="games">
          {data.games.map((game) => (
            <GameCard key={game.slot.slot} game={game} />
          ))}
        </section>

        <aside>
          <section className="card">
            <h2>Renda</h2>
            <p className="muted">Estimativa de 30 dias a partir dos últimos 7.</p>
            <dl className="kpis single">
              <div>
                <dt>Robux gastos pelos jogadores</dt>
                <dd>{number(finance.robux30d)}</dd>
              </div>
              <div>
                <dt>Robux ganhos (70%)</dt>
                <dd>{number(finance.earnedRobux30d)}</dd>
              </div>
              <div>
                <dt>Em dólares (DevEx)</dt>
                <dd>US$ {earnedUsd.toFixed(2)}</dd>
              </div>
            </dl>
            <label className="progress-label">
              Meta de US$ {number(finance.monthlyGoalUsd)}/mês
              <progress value={goalProgress} max={1} />
            </label>
            <label className="progress-label">
              Mínimo do DevEx ({number(finance.devExMinimum)} Robux)
              <progress value={devExProgress} max={1} />
            </label>
          </section>

          <section className="card">
            <h2>Aguardando você</h2>
            {portfolio.waitingOnHuman.length === 0 ? (
              <p className="muted">Nada pendente.</p>
            ) : (
              <ol className="human">
                {portfolio.waitingOnHuman.map((item, index) => (
                  <li key={index}>{item}</li>
                ))}
              </ol>
            )}
          </section>

          {portfolio.focus && (
            <section className="card">
              <h2>Foco registrado</h2>
              <p className="pre-line">{portfolio.focus}</p>
            </section>
          )}
        </aside>
      </div>
    </>
  );
}
