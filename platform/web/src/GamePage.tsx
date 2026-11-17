import { useEffect, useState } from "react";
import type { DayMetrics, GameDetail } from "../../shared/types";
import { api } from "./api";
import { PromptBox } from "./components/PromptBox";
import { Sparkline } from "./components/Sparkline";
import { Verdict } from "./components/Verdict";
import { STATUS_LABEL, minutes, number, percent } from "./format";

function topEvents(days: DayMetrics[]): [string, number][] {
  const totals = new Map<string, number>();
  for (const day of days) {
    for (const [name, value] of Object.entries(day.events)) {
      if (name.endsWith("_sum")) continue;
      totals.set(name, (totals.get(name) ?? 0) + value);
    }
  }
  return [...totals.entries()].sort((a, b) => b[1] - a[1]).slice(0, 25);
}

function topErrors(days: DayMetrics[]): [string, number][] {
  const totals = new Map<string, number>();
  for (const day of days) for (const error of day.topErrors) totals.set(error.message, (totals.get(error.message) ?? 0) + error.count);
  return [...totals.entries()].sort((a, b) => b[1] - a[1]).slice(0, 10);
}

export function GamePage({ slot }: { slot: string }) {
  const [days, setDays] = useState(14);
  const [game, setGame] = useState<GameDetail | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    setGame(null);
    setError(null);
    api
      .game(slot, days)
      .then(setGame)
      .catch((reason: Error) => setError(reason.message));
  }, [slot, days]);

  if (error) return <p className="error">Erro: {error}</p>;
  if (!game) return <p className="muted">Carregando {slot}...</p>;

  const oldestFirst = [...game.days].reverse();
  const series = (pick: (day: DayMetrics) => number | null) => oldestFirst.map(pick);

  return (
    <>
      <p>
        <a href="#/">← Portfólio</a>
      </p>
      <section className="card">
        <header className="game-header">
          <div>
            <h1>{game.slot.game}</h1>
            <div className="muted">
              {game.slot.slot} · {STATUS_LABEL[game.slot.status]} · universe {game.slot.universeId}
            </div>
          </div>
          <Verdict recommendation={game.recommendation} />
        </header>
        {game.state?.milestone && <p className="milestone">{game.state.milestone.replace(/\*\*/g, "")}</p>}
        <p>
          <strong>{game.recommendation.title}.</strong> {game.recommendation.reason}
        </p>
        <PromptBox prompt={game.recommendation.prompt} id={game.slot.slot} />
      </section>

      {game.days.length > 0 ? (
        <section className="card">
          <header className="game-header">
            <h2>Métricas por dia</h2>
            <select value={days} onChange={(event) => setDays(Number(event.target.value))} aria-label="Período">
              {[7, 14, 30, 60].map((option) => (
                <option key={option} value={option}>
                  {option} dias
                </option>
              ))}
            </select>
          </header>
          <div className="trends">
            <div>
              Jogadores <Sparkline values={series((day) => day.players)} label="Jogadores por dia" />
            </div>
            <div>
              D1 <Sparkline values={series((day) => day.d1Retention)} label="D1 por dia" />
            </div>
            <div>
              Sessão <Sparkline values={series((day) => day.avgSessionMinutes)} label="Sessão por dia" />
            </div>
            <div>
              Robux <Sparkline values={series((day) => day.robux)} label="Robux por dia" />
            </div>
          </div>
          <div className="table-wrap">
            <table>
              <thead>
                <tr>
                  <th>Dia</th>
                  <th>Jogadores</th>
                  <th>Novos</th>
                  <th>Sessões</th>
                  <th>Sessão</th>
                  <th>D1</th>
                  <th>D7</th>
                  <th>CCU</th>
                  <th>Robux</th>
                  <th>Erros</th>
                </tr>
              </thead>
              <tbody>
                {game.days.map((day) => (
                  <tr key={day.day}>
                    <td>{day.day}</td>
                    <td>{number(day.players)}</td>
                    <td>{number(day.newPlayers)}</td>
                    <td>{number(day.sessions)}</td>
                    <td>{minutes(day.avgSessionMinutes)}</td>
                    <td>{percent(day.d1Retention)}</td>
                    <td>{percent(day.d7Retention)}</td>
                    <td>{number(day.peakCcu)}</td>
                    <td>{number(day.robux)}</td>
                    <td>{number(day.errors)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
          <div className="two-columns">
            <div>
              <h3>Eventos mais frequentes</h3>
              <ul className="compact">
                {topEvents(game.days).map(([name, value]) => (
                  <li key={name}>
                    <code>{name}</code> {number(value)}
                  </li>
                ))}
              </ul>
            </div>
            <div>
              <h3>Erros mais frequentes</h3>
              {topErrors(game.days).length === 0 ? (
                <p className="muted">Nenhum erro registrado.</p>
              ) : (
                <ul className="compact">
                  {topErrors(game.days).map(([message, count]) => (
                    <li key={message}>
                      {number(count)}× <code>{message}</code>
                    </li>
                  ))}
                </ul>
              )}
            </div>
          </div>
        </section>
      ) : (
        <section className="card">
          <p className="muted">
            {game.metricsError ? `Métricas indisponíveis: ${game.metricsError}` : "Ainda sem jogadores: as métricas aparecem quando o jogo estiver em teste privado ou no ar."}
          </p>
        </section>
      )}

      {game.state && (
        <section className="card two-columns">
          <div>
            <h2>Tarefas</h2>
            <ul className="tasks">
              {game.state.tasks.map((task, index) => (
                <li key={index} className={task.done ? "done" : ""}>
                  <span aria-hidden>{task.done ? "✓" : "○"}</span> {task.text}
                </li>
              ))}
            </ul>
          </div>
          <div>
            <h2>Bugs</h2>
            {game.state.bugs.length === 0 ? <p className="muted">Nenhum aberto.</p> : <ul>{game.state.bugs.map((bug, index) => <li key={index}>{bug}</li>)}</ul>}
            <h2>Não verificado no Studio</h2>
            {game.state.notVerified.length === 0 ? (
              <p className="muted">Nada pendente.</p>
            ) : (
              <ul>
                {game.state.notVerified.map((item, index) => (
                  <li key={index}>{item}</li>
                ))}
              </ul>
            )}
          </div>
        </section>
      )}

      {game.plan && (
        <details className="card">
          <summary>Plano do jogo (PLAN.md)</summary>
          <pre className="plan">{game.plan}</pre>
        </details>
      )}
    </>
  );
}
