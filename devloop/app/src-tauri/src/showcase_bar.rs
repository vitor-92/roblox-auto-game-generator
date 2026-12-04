//! The quality bar of the automatic clips (see `showcase.rs`): which take may
//! become a clip, how a scene that fails is fixed and replaced, and what each
//! scene has done before (`pilotblox/scenes.json`, so a session starts with
//! the scenes that work and never shows one the study could not prove).
//!
//! A take becomes a clip only when its payoff marker fired, its main moment
//! has room on both sides (at least [`LEAD`] seconds before it, [`ROOM`]
//! after, [`MIN_TAKE`] in all), the camera kept the subject on screen and the
//! critique scored it [`PASS_SCORE`] or more. A scene whose takes all fail is
//! given to the agent to fix (at most [`MAX_FIXES`] rounds), then recorded
//! again; one that still fails is reported with its reason, never dropped in
//! silence, and the next scene of the driver is recorded in its place.

use std::collections::BTreeMap;
use std::path::Path;

use serde::{Deserialize, Serialize};
use serde_json::Value;
use sha2::{Digest, Sha256};

use crate::showcase::{MAX_RETAKES, Metrics, Scene, Take, metric_problems};

/// The critique score a take needs to become a clip (1 to 5).
pub const PASS_SCORE: f64 = 4.0;
/// Shortest take that can make a clip, in seconds.
pub const MIN_TAKE: f64 = 8.0;
/// Seconds the take must run before its main moment (the viewer needs the setup).
pub const LEAD: f64 = 2.0;
/// Seconds the take must run after its main moment (the reaction).
pub const ROOM: f64 = 2.0;
/// Agent fixes of one scene per session.
pub const MAX_FIXES: u32 = 2;
/// Takes recorded after each fix (the agent already saw the scene pass).
const TAKES_AFTER_FIX: u32 = 2;
/// Where the scenes' history lives in a game.
pub const HISTORY_FILE: &str = "pilotblox/scenes.json";

/// Seconds into the take where the payoff (the last marker with a hook) fired.
pub fn payoff_at(take: &Take) -> Option<f64> {
    take.markers
        .iter()
        .rev()
        .find(|(_, label)| label.contains(" | "))
        .map(|(ms, _)| (*ms as f64 - take.capture.started_ms as f64) / 1000.0)
}

/// The critique's score, if the clips service gave one.
pub fn critique_score(take: &Take) -> Option<f64> {
    take.critique
        .as_ref()
        .and_then(|c| c.get("score"))
        .and_then(Value::as_f64)
}

fn critique_notes(take: &Take) -> String {
    take.critique
        .as_ref()
        .and_then(|c| c.get("notes"))
        .and_then(Value::as_str)
        .unwrap_or_default()
        .to_owned()
}

/// Problems of the scene's script, the same on every take: recording again does not help.
fn timing_problems(take: &Take) -> Vec<String> {
    let mut problems = Vec::new();
    let seconds = take.capture.seconds;
    if seconds < MIN_TAKE {
        problems.push(format!(
            "a tomada tem {seconds:.1} s; precisa de pelo menos {MIN_TAKE:.0} s"
        ));
    }
    if let Some(at) = payoff_at(take) {
        if at < LEAD {
            problems.push(format!(
                "o momento principal chega em {at:.1} s; precisa de pelo menos {LEAD:.0} s de preparo antes"
            ));
        }
        if seconds - at < ROOM {
            problems.push(format!(
                "a tomada acaba {:.1} s depois do momento principal; precisa de pelo menos {ROOM:.0} s depois",
                (seconds - at).max(0.0)
            ));
        }
    }
    problems
}

/// Why a take cannot become a clip (empty: it passes the bar).
pub fn take_problems(take: &Take) -> Vec<String> {
    let mut problems = Vec::new();
    if payoff_at(take).is_none() {
        problems
            .push("o momento da cena não aconteceu (o marcador do desfecho não disparou)".into());
    }
    problems.extend(timing_problems(take));
    if let Some(metrics) = &take.metrics {
        problems.extend(metric_problems(metrics));
    }
    match critique_score(take) {
        Some(score) if score >= PASS_SCORE => {}
        Some(score) => {
            let notes = critique_notes(take);
            problems.push(if notes.is_empty() {
                format!("nota {score:.0}/5 na crítica")
            } else {
                format!("nota {score:.0}/5 na crítica: {notes}")
            });
        }
        None => problems.push("a crítica da tomada não respondeu".into()),
    }
    problems
}

/// Whether recording the scene again could help: not when the only problems are its script's timing.
fn worth_retaking(take: &Take, problems: &[String]) -> bool {
    let timing = timing_problems(take);
    problems.iter().any(|p| !timing.contains(p))
}

/// Orders takes: passing first, then by critique score, payoff and clean measurements.
fn rank(take: &Take) -> (bool, i64, bool, bool) {
    (
        take_problems(take).is_empty(),
        (critique_score(take).unwrap_or(0.0) * 10.0) as i64,
        payoff_at(take).is_some(),
        take.metrics
            .as_ref()
            .is_none_or(|m| metric_problems(m).is_empty()),
    )
}

/// What became of one scene in a session (the creator sees each one, with its reason).
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct SceneReport {
    pub id: String,
    pub title: String,
    /// approved, fixed (passed after the agent fixed it) or failed.
    pub state: String,
    pub takes: u32,
    pub fixes: u32,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub score: Option<f64>,
    /// One sentence: why it failed, or what passed.
    pub reason: String,
}

/// What the agent gets when a scene fails: its best take and why it failed.
pub struct Failure<'a> {
    pub take: Option<&'a Take>,
    pub problems: &'a [String],
    /// What the creator asked for ("closer to the toaster"), if anything.
    pub hint: Option<&'a str>,
}

/// Where a session is, for the screen.
pub enum Progress<'a> {
    Recording {
        scene: &'a Scene,
        attempt: u32,
    },
    Fixing {
        scene: &'a Scene,
        round: u32,
    },
    Done {
        report: &'a SceneReport,
        passed: bool,
    },
}

/// What [`direct`] needs from the world: Studio, the clips service and the agent.
pub trait Director {
    fn cancelled(&self) -> bool;
    /// Records one take of the scene, critiqued.
    fn take(&mut self, scene: &Scene, attempt: u32) -> Result<Take, String>;
    /// The agent fixes the scene after `failure`; its summary when it is done.
    fn fix(&mut self, scene: &Scene, round: u32, failure: &Failure) -> Result<String, String>;
    /// The scene's files back as they were before its fixes (they did not make it pass).
    fn restore(&mut self, scene: &Scene);
    /// A take that is not kept (its video is deleted).
    fn discard(&mut self, take: Take);
    fn progress(&mut self, progress: Progress);
}

/// How one scene went: its best take and its report.
pub struct Directed {
    pub take: Option<Take>,
    pub report: SceneReport,
}

fn sentence(problems: &[String]) -> String {
    let text = problems
        .iter()
        .take(3)
        .cloned()
        .collect::<Vec<_>>()
        .join("; ");
    let mut cut: String = text.chars().take(280).collect();
    if cut.len() < text.len() {
        cut.push('…');
    }
    cut
}

/// Up to `limit` takes of a scene, keeping the best; stops at the first that passes.
fn takes(
    director: &mut dyn Director,
    scene: &Scene,
    limit: u32,
    attempt: &mut u32,
    best: &mut Option<Take>,
    error: &mut Option<String>,
) {
    for _ in 0..limit {
        if director.cancelled() {
            return;
        }
        *attempt += 1;
        director.progress(Progress::Recording {
            scene,
            attempt: *attempt,
        });
        let take = match director.take(scene, *attempt) {
            Ok(take) => take,
            Err(reason) => {
                // A scene that cannot even start: retakes will not help, a fix might.
                *error = Some(reason);
                return;
            }
        };
        *error = None;
        let problems = take_problems(&take);
        let again = worth_retaking(&take, &problems);
        match best.take() {
            Some(previous) if rank(&previous) >= rank(&take) => {
                director.discard(take);
                *best = Some(previous);
            }
            previous => {
                if let Some(previous) = previous {
                    director.discard(previous);
                }
                *best = Some(take);
            }
        }
        if problems.is_empty() || !again {
            return;
        }
    }
}

/// One scene until a take passes: its takes (with retakes), then up to
/// `fixes` agent fixes, each followed by new takes. With `fix_first` (the
/// creator asked for a fix, or the scene's history rejected it) the agent
/// works before the first take; `known` says why, when no take does.
pub fn direct_scene(
    director: &mut dyn Director,
    scene: &Scene,
    fixes: u32,
    hint: Option<&str>,
    fix_first: bool,
    known: &[String],
) -> Directed {
    let mut attempt = 0;
    let mut best: Option<Take> = None;
    let mut error: Option<String> = None;
    let mut fixed = 0;
    let mut summary = String::new();
    let mut agent_error: Option<String> = None;
    if !fix_first {
        takes(
            director,
            scene,
            1 + MAX_RETAKES,
            &mut attempt,
            &mut best,
            &mut error,
        );
    }
    let passed = |best: &Option<Take>| best.as_ref().is_some_and(|t| take_problems(t).is_empty());
    while !passed(&best) && fixed < fixes && !director.cancelled() {
        fixed += 1;
        director.progress(Progress::Fixing {
            scene,
            round: fixed,
        });
        let problems = match (&best, &error) {
            (Some(take), _) => take_problems(take),
            (None, Some(error)) => vec![format!("a cena não pôde ser gravada: {error}")],
            (None, None) if !known.is_empty() => known.to_vec(),
            (None, None) => vec!["o criador pediu um conserto".into()],
        };
        let failure = Failure {
            take: best.as_ref(),
            problems: &problems,
            hint,
        };
        match director.fix(scene, fixed, &failure) {
            Ok(text) => summary = text,
            Err(reason) => {
                agent_error = Some(reason);
                break;
            }
        }
        takes(
            director,
            scene,
            TAKES_AFTER_FIX,
            &mut attempt,
            &mut best,
            &mut error,
        );
    }
    let ok = passed(&best);
    if !ok && fixed > 0 {
        director.restore(scene);
    }
    let score = best.as_ref().and_then(critique_score);
    let reason = if ok {
        if fixed > 0 {
            let what: String = summary.chars().take(200).collect();
            if what.is_empty() {
                "passou depois do conserto da IA".into()
            } else {
                format!("passou depois do conserto da IA: {what}")
            }
        } else {
            let notes = best.as_ref().map(critique_notes).unwrap_or_default();
            notes.chars().take(200).collect()
        }
    } else {
        let mut why = match (&best, &error) {
            (Some(take), _) => sentence(&take_problems(take)),
            (None, Some(error)) => format!("a cena não pôde ser gravada: {error}"),
            (None, None) if director.cancelled() => "geração cancelada".into(),
            (None, None) => "nenhuma tomada foi gravada".into(),
        };
        if let Some(agent) = &agent_error {
            why.push_str(&format!(
                " (o conserto pela IA não terminou: {agent}; a cena voltou a ser como era)"
            ));
        } else if fixed > 0 {
            why.push_str(&format!(
                " (a IA tentou consertar {fixed} {}; a cena voltou a ser como era)",
                if fixed == 1 { "vez" } else { "vezes" }
            ));
        }
        why
    };
    let report = SceneReport {
        id: scene.id.clone(),
        title: if scene.title.is_empty() {
            scene.id.clone()
        } else {
            scene.title.clone()
        },
        state: if !ok {
            "failed"
        } else if fixed > 0 {
            "fixed"
        } else {
            "approved"
        }
        .into(),
        takes: attempt,
        fixes: fixed,
        score,
        reason,
    };
    director.progress(Progress::Done {
        report: &report,
        passed: ok,
    });
    let take = if ok {
        best
    } else {
        if let Some(take) = best {
            director.discard(take);
        }
        None
    };
    Directed { take, report }
}

/// The scenes in `order` until `count` pass, each failing one fixed by the
/// agent (up to `fixes` rounds) or replaced by the next; when every scene was
/// tried and fewer passed, more takes of the ones that passed (a new take is a
/// new clip). Returns the passing takes and one report per scene tried.
pub fn direct(
    director: &mut dyn Director,
    order: &[Scene],
    rejected: &[(Scene, String)],
    count: u32,
    fixes: u32,
) -> (Vec<Take>, Vec<SceneReport>) {
    let count = count as usize;
    let mut kept = Vec::new();
    let mut reports: Vec<SceneReport> = Vec::new();
    for scene in order {
        if kept.len() >= count || director.cancelled() {
            break;
        }
        let directed = direct_scene(director, scene, fixes, None, false, &[]);
        reports.push(directed.report);
        kept.extend(directed.take);
    }
    // Scenes their history rejected never go in as they are: only after the
    // agent fixes them, while clips are still missing.
    for (scene, why) in rejected {
        let short = kept.len() < count && fixes > 0 && !director.cancelled();
        if !short {
            reports.push(SceneReport {
                id: scene.id.clone(),
                title: if scene.title.is_empty() {
                    scene.id.clone()
                } else {
                    scene.title.clone()
                },
                state: "failed".into(),
                takes: 0,
                fixes: 0,
                score: None,
                reason: format!("não entrou no roteiro (não passou na prova das tomadas): {why}"),
            });
            continue;
        }
        let known = [format!("a cena não passou na prova das tomadas: {why}")];
        let directed = direct_scene(director, scene, fixes, None, true, &known);
        reports.push(directed.report);
        kept.extend(directed.take);
    }
    let passed: Vec<&Scene> = order
        .iter()
        .chain(rejected.iter().map(|(scene, _)| scene))
        .filter(|s| reports.iter().any(|r| r.id == s.id && r.state != "failed"))
        .collect();
    while kept.len() < count && !passed.is_empty() && !director.cancelled() {
        let before = kept.len();
        for scene in &passed {
            if kept.len() >= count || director.cancelled() {
                break;
            }
            let directed = direct_scene(director, scene, 0, None, false, &[]);
            if let Some(report) = reports.iter_mut().find(|r| r.id == scene.id) {
                report.takes += directed.report.takes;
            }
            kept.extend(directed.take);
        }
        if kept.len() == before {
            break;
        }
    }
    (kept, reports)
}

// ---- history of each scene (pilotblox/scenes.json)

/// One take of a scene as the history keeps it.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
#[serde(rename_all = "camelCase", default)]
pub struct Tried {
    /// Unix seconds.
    pub at: u64,
    /// The scene's hash when it was recorded (see [`scene_hash`]).
    pub hash: String,
    pub payoff: bool,
    pub seconds: f64,
    /// Seconds from the start to the payoff.
    pub lead: Option<f64>,
    pub visible: Option<f64>,
    pub centered: Option<f64>,
    pub score: Option<f64>,
    pub passed: bool,
    /// "study" (the agent's showcase_take) or "session".
    pub by: String,
}

impl Default for Tried {
    fn default() -> Self {
        Tried {
            at: 0,
            hash: String::new(),
            payoff: false,
            seconds: 0.0,
            lead: None,
            visible: None,
            centered: None,
            score: None,
            passed: false,
            by: String::new(),
        }
    }
}

impl Tried {
    pub fn of(take: &Take, hash: &str, by: &str) -> Tried {
        let metrics: Option<&Metrics> = take.metrics.as_ref().filter(|m| m.samples >= 10);
        Tried {
            at: std::time::SystemTime::now()
                .duration_since(std::time::UNIX_EPOCH)
                .map(|d| d.as_secs())
                .unwrap_or(0),
            hash: hash.to_owned(),
            payoff: payoff_at(take).is_some(),
            seconds: take.capture.seconds,
            lead: payoff_at(take),
            visible: metrics.map(|m| m.visible),
            centered: metrics.map(|m| m.centered),
            score: critique_score(take),
            passed: take_problems(take).is_empty(),
            by: by.to_owned(),
        }
    }
}

/// What the history says about a scene now.
#[derive(Debug, Clone, PartialEq)]
pub enum Standing {
    /// Proven at its current code: it may be recorded, best first.
    Approved,
    /// Not enough takes of its current code to tell.
    Unproven,
    /// Its current code failed the proof: left out, with why.
    Rejected(String),
}

/// The proof a scene needs to be in the driver, from its takes at its current
/// code (the last three): the payoff fired in 2 of 3, in those takes the
/// subject was visible 80% and centred 60% of the time, one take had room
/// around its moment ([`MIN_TAKE`], [`LEAD`], [`ROOM`]) and one scored
/// [`PASS_SCORE`] or more in the critique.
pub fn standing(tried: &[Tried], hash: &str) -> Standing {
    let current: Vec<&Tried> = tried.iter().filter(|t| t.hash == hash).collect();
    let last: Vec<&Tried> = current.iter().rev().take(3).copied().collect();
    if last.iter().any(|t| t.passed) && last.len() >= 2 {
        let marked = last.iter().filter(|t| t.payoff).count();
        if marked >= 2 {
            return Standing::Approved;
        }
    }
    if last.len() < 3 {
        return Standing::Unproven;
    }
    let marked: Vec<&&Tried> = last.iter().filter(|t| t.payoff).collect();
    let mut missing = Vec::new();
    if marked.len() < 2 {
        missing.push(format!(
            "o marcador disparou em {} de 3 tomadas (precisa de 2)",
            marked.len()
        ));
    }
    let framed = marked
        .iter()
        .filter(|t| t.visible.unwrap_or(1.0) >= 0.8 && t.centered.unwrap_or(1.0) >= 0.6)
        .count();
    if !marked.is_empty() && framed < marked.len().min(2) {
        missing.push("o assunto ficou fora da tela ou longe do centro".into());
    }
    let roomy = last.iter().any(|t| {
        t.seconds >= MIN_TAKE
            && t.lead
                .is_some_and(|lead| lead >= LEAD && t.seconds - lead >= ROOM)
    });
    if !roomy {
        missing.push(format!(
            "nenhuma tomada teve {MIN_TAKE:.0} s com {LEAD:.0} s antes e {ROOM:.0} s depois do momento"
        ));
    }
    let best = last.iter().filter_map(|t| t.score).fold(0.0_f64, f64::max);
    if best < PASS_SCORE {
        missing.push(format!(
            "a melhor nota da crítica foi {best:.0}/5 (precisa de {PASS_SCORE:.0})"
        ));
    }
    if missing.is_empty() {
        Standing::Approved
    } else {
        Standing::Rejected(missing.join("; "))
    }
}

#[derive(Debug, Clone, Default, Serialize, Deserialize, PartialEq)]
#[serde(rename_all = "camelCase", default)]
pub struct SceneHistory {
    pub tried: Vec<Tried>,
}

/// Every scene's takes, kept in the game's `pilotblox/scenes.json`.
#[derive(Debug, Clone, Default, Serialize, Deserialize, PartialEq)]
#[serde(rename_all = "camelCase", default)]
pub struct History {
    pub version: u32,
    pub scenes: BTreeMap<String, SceneHistory>,
}

/// Takes kept per scene.
const KEPT: usize = 12;

impl History {
    pub fn load(root: &Path) -> History {
        std::fs::read_to_string(root.join(HISTORY_FILE))
            .ok()
            .and_then(|text| serde_json::from_str(&text).ok())
            .unwrap_or_default()
    }

    pub fn save(&self, root: &Path) {
        let _ = std::fs::create_dir_all(root.join("pilotblox"));
        if let Ok(text) = serde_json::to_string_pretty(self) {
            let _ = std::fs::write(root.join(HISTORY_FILE), text + "\n");
        }
    }

    pub fn record(&mut self, scene: &str, tried: Tried) {
        self.version = 1;
        let entry = self.scenes.entry(scene.to_owned()).or_default();
        entry.tried.push(tried);
        let extra = entry.tried.len().saturating_sub(KEPT);
        entry.tried.drain(..extra);
    }

    pub fn standing(&self, scene: &str, hash: &str) -> Standing {
        self.scenes
            .get(scene)
            .map_or(Standing::Unproven, |h| standing(&h.tried, hash))
    }

    /// How well a scene did before, at any code: share of takes that passed, then the best score.
    fn record_of(&self, scene: &str) -> (i64, i64) {
        let Some(history) = self.scenes.get(scene) else {
            return (0, 0);
        };
        let total = history.tried.len().max(1) as f64;
        let passed = history.tried.iter().filter(|t| t.passed).count() as f64;
        let best = history
            .tried
            .iter()
            .filter_map(|t| t.score)
            .fold(0.0_f64, f64::max);
        (((passed / total) * 100.0) as i64, (best * 10.0) as i64)
    }

    /// The scenes a session records, best first: approved ones by their record,
    /// then the unproven by the driver's weight; rejected ones are left out and
    /// returned apart with why.
    pub fn order(
        &self,
        scenes: &[Scene],
        hash: impl Fn(&Scene) -> String,
    ) -> (Vec<Scene>, Vec<(Scene, String)>) {
        let mut approved = Vec::new();
        let mut unproven = Vec::new();
        let mut rejected = Vec::new();
        for scene in scenes {
            match self.standing(&scene.id, &hash(scene)) {
                Standing::Approved => approved.push(scene.clone()),
                Standing::Unproven => unproven.push(scene.clone()),
                Standing::Rejected(why) => rejected.push((scene.clone(), why)),
            }
        }
        approved.sort_by(|a, b| {
            self.record_of(&b.id)
                .cmp(&self.record_of(&a.id))
                .then(b.weight.total_cmp(&a.weight))
        });
        unproven.sort_by(|a, b| {
            b.weight
                .total_cmp(&a.weight)
                .then(self.record_of(&b.id).cmp(&self.record_of(&a.id)))
        });
        approved.extend(unproven);
        (approved, rejected)
    }
}

/// A scene's hash: its own entry in the driver and the driver and stage it
/// runs with. Changing the scripts makes every scene prove itself again.
pub fn scene_hash(scene: &Scene, driver: &str, stage: &str) -> String {
    let mut hasher = Sha256::new();
    hasher.update(serde_json::to_string(scene).unwrap_or_default().as_bytes());
    for text in [driver, stage] {
        hasher.update([0]);
        hasher.update(text.bytes().filter(|b| *b != b'\r').collect::<Vec<u8>>());
    }
    hasher
        .finalize()
        .iter()
        .take(8)
        .map(|b| format!("{b:02x}"))
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::showcase::Capture;
    use serde_json::json;

    fn scene(id: &str) -> Scene {
        Scene {
            id: id.into(),
            title: id.to_uppercase(),
            hook: String::new(),
            weight: 1.0,
            seconds: 14.0,
            subject: String::new(),
            promise: String::new(),
        }
    }

    /// A take of `seconds`, its payoff at `payoff` (none: no marker), critiqued `score`.
    fn take(id: &str, seconds: f64, payoff: Option<f64>, score: f64) -> Take {
        let started = 1_000_000;
        Take {
            scene: scene(id),
            attempt: 1,
            capture: Capture {
                video: format!("{id}.mp4"),
                started_ms: started,
                seconds,
            },
            markers: payoff
                .map(|at| vec![(started + (at * 1000.0) as u64, "hit | Pegou!".to_owned())])
                .unwrap_or_default(),
            ended: "done".into(),
            actions: 3,
            metrics: Some(Metrics {
                samples: 100,
                visible: 1.0,
                centered: 1.0,
                ..Metrics::default()
            }),
            critique: Some(json!({ "score": score, "notes": format!("nota {score}") })),
        }
    }

    #[test]
    fn a_take_needs_its_payoff_room_around_it_and_a_critique_of_four() {
        assert!(take_problems(&take("a", 12.0, Some(5.0), 4.0)).is_empty());
        // The Duck Blasters case: payoff fired, but the critique gave 2.
        let low = take_problems(&take("a", 12.0, Some(5.0), 2.0));
        assert_eq!(low.len(), 1, "{low:?}");
        assert!(low[0].contains("2/5"), "{low:?}");
        assert!(take_problems(&take("a", 12.0, None, 5.0))[0].contains("não aconteceu"));
        let short = take_problems(&take("a", 6.1, Some(3.0), 5.0));
        assert!(short.iter().any(|p| p.contains("8 s")), "{short:?}");
        let early = take_problems(&take("a", 12.0, Some(1.0), 5.0));
        assert!(early.iter().any(|p| p.contains("preparo")), "{early:?}");
        let late = take_problems(&take("a", 12.0, Some(11.0), 5.0));
        assert!(late.iter().any(|p| p.contains("depois")), "{late:?}");
        let mut lost = take("a", 12.0, Some(5.0), 5.0);
        lost.metrics.as_mut().unwrap().visible = 0.5;
        assert!(!take_problems(&lost).is_empty());
        let mut silent = take("a", 12.0, Some(5.0), 5.0);
        silent.critique = None;
        assert!(take_problems(&silent)[0].contains("não respondeu"));
    }

    /// A Studio that plays back scripted takes and fixes.
    struct Fake {
        /// Per scene: the takes it gives, in order (scores; 0 = no payoff), then repeats the last.
        takes: BTreeMap<String, Vec<f64>>,
        /// Per scene: the takes after a fix.
        fixed: BTreeMap<String, Vec<f64>>,
        fix_works: bool,
        given: BTreeMap<String, usize>,
        fixes: Vec<(String, u32)>,
        restored: Vec<String>,
        discarded: u32,
        failures: Vec<String>,
    }

    impl Fake {
        fn new(takes: &[(&str, &[f64])]) -> Fake {
            Fake {
                takes: takes
                    .iter()
                    .map(|(id, scores)| ((*id).to_owned(), scores.to_vec()))
                    .collect(),
                fixed: BTreeMap::new(),
                fix_works: true,
                given: BTreeMap::new(),
                fixes: Vec::new(),
                restored: Vec::new(),
                discarded: 0,
                failures: Vec::new(),
            }
        }
    }

    impl Director for Fake {
        fn cancelled(&self) -> bool {
            false
        }
        fn take(&mut self, scene: &Scene, attempt: u32) -> Result<Take, String> {
            let fixed = self.fixes.iter().any(|(id, _)| id == &scene.id);
            let list = if fixed {
                self.fixed.get(&scene.id)
            } else {
                self.takes.get(&scene.id)
            }
            .cloned()
            .unwrap_or_else(|| vec![2.0]);
            let n = self.given.entry(scene.id.clone()).or_default();
            let score = list[(*n).min(list.len() - 1)];
            *n += 1;
            let mut t = take(
                &scene.id,
                12.0,
                (score > 0.0).then_some(5.0),
                score.max(1.0),
            );
            t.attempt = attempt;
            Ok(t)
        }
        fn fix(&mut self, scene: &Scene, round: u32, failure: &Failure) -> Result<String, String> {
            self.failures.push(failure.problems.join("; "));
            if !self.fix_works {
                return Err("sem agente".into());
            }
            self.fixes.push((scene.id.clone(), round));
            self.given.insert(scene.id.clone(), 0);
            Ok("câmera mais perto".into())
        }
        fn restore(&mut self, scene: &Scene) {
            self.restored.push(scene.id.clone());
        }
        fn discard(&mut self, _take: Take) {
            self.discarded += 1;
        }
        fn progress(&mut self, _progress: Progress) {}
    }

    #[test]
    fn a_failing_scene_is_replaced_by_the_next_and_reported_with_its_reason() {
        let order = [scene("a"), scene("b"), scene("c"), scene("d")];
        let mut fake = Fake::new(&[("a", &[4.0]), ("b", &[2.0]), ("c", &[5.0]), ("d", &[4.0])]);
        fake.fix_works = false;
        let (kept, reports) = direct(&mut fake, &order, &[], 3, MAX_FIXES);
        assert_eq!(
            kept.iter().map(|t| t.scene.id.as_str()).collect::<Vec<_>>(),
            ["a", "c", "d"]
        );
        assert_eq!(reports.len(), 4);
        let b = &reports[1];
        assert_eq!(b.state, "failed");
        assert_eq!(b.takes, 1 + MAX_RETAKES);
        assert!(b.reason.contains("2/5"), "{}", b.reason);
        assert!(b.reason.contains("sem agente"), "{}", b.reason);
        // Every take that was not kept was deleted.
        assert_eq!(fake.discarded, 1 + MAX_RETAKES);
    }

    #[test]
    fn a_scene_is_fixed_at_most_twice_and_put_back_when_the_fixes_do_not_pass() {
        let order = [scene("a")];
        let mut fake = Fake::new(&[("a", &[3.0])]);
        fake.fixed.insert("a".into(), vec![3.0]);
        let (kept, reports) = direct(&mut fake, &order, &[], 1, MAX_FIXES);
        assert!(kept.is_empty());
        assert_eq!(fake.fixes, [("a".to_owned(), 1), ("a".to_owned(), 2)]);
        assert_eq!(fake.restored, ["a"]);
        assert_eq!(reports[0].state, "failed");
        assert_eq!(reports[0].fixes, MAX_FIXES);
        assert_eq!(
            reports[0].takes,
            1 + MAX_RETAKES + MAX_FIXES * TAKES_AFTER_FIX
        );
        assert!(
            reports[0].reason.contains("voltou"),
            "{}",
            reports[0].reason
        );
        // The agent got why the scene failed.
        assert!(fake.failures[0].contains("3/5"), "{:?}", fake.failures);
    }

    #[test]
    fn a_rejected_scene_goes_in_only_after_a_fix_and_only_when_clips_are_missing() {
        let rejected = [(scene("r"), "a melhor nota da crítica foi 3/5".to_owned())];
        // Enough clips from the proven scene: the rejected one stays out, with its reason.
        let mut fake = Fake::new(&[("a", &[4.0]), ("r", &[5.0])]);
        let (kept, reports) = direct(&mut fake, &[scene("a")], &rejected, 1, MAX_FIXES);
        assert_eq!(kept.len(), 1);
        assert!(fake.fixes.is_empty());
        assert_eq!(reports[1].state, "failed");
        assert!(
            reports[1].reason.contains("não entrou no roteiro"),
            "{}",
            reports[1].reason
        );
        // Clips missing: the agent fixes it before its first take, knowing why it was rejected.
        let mut fake = Fake::new(&[("a", &[4.0]), ("r", &[5.0])]);
        fake.fixed.insert("r".into(), vec![4.0]);
        let (kept, reports) = direct(&mut fake, &[scene("a")], &rejected, 2, MAX_FIXES);
        assert_eq!(
            kept.iter().map(|t| t.scene.id.as_str()).collect::<Vec<_>>(),
            ["a", "r"]
        );
        assert_eq!(fake.fixes, [("r".to_owned(), 1)]);
        assert!(
            fake.failures[0].contains("prova das tomadas"),
            "{:?}",
            fake.failures
        );
        assert_eq!(reports[1].state, "fixed");
        // Without the agent it is not recorded at all.
        let mut fake = Fake::new(&[("r", &[5.0])]);
        let (kept, reports) = direct(&mut fake, &[], &rejected, 1, 0);
        assert!(kept.is_empty());
        assert!(reports[0].reason.contains("não entrou no roteiro"));
    }

    #[test]
    fn a_fix_that_passes_is_kept_and_reported_as_fixed() {
        let order = [scene("a"), scene("b")];
        let mut fake = Fake::new(&[("a", &[2.0]), ("b", &[4.0])]);
        fake.fixed.insert("a".into(), vec![4.0]);
        let (kept, reports) = direct(&mut fake, &order, &[], 2, MAX_FIXES);
        assert_eq!(kept.len(), 2);
        assert_eq!(reports[0].state, "fixed");
        assert_eq!(reports[0].fixes, 1);
        assert!(fake.restored.is_empty());
        assert!(reports[0].reason.contains("câmera mais perto"));
    }

    #[test]
    fn a_take_with_only_timing_problems_is_not_recorded_again_before_the_fix() {
        struct Short(u32);
        impl Director for Short {
            fn cancelled(&self) -> bool {
                false
            }
            fn take(&mut self, scene: &Scene, _: u32) -> Result<Take, String> {
                self.0 += 1;
                Ok(take(&scene.id, 6.1, Some(3.0), 5.0))
            }
            fn fix(&mut self, _: &Scene, _: u32, _: &Failure) -> Result<String, String> {
                Err("sem agente".into())
            }
            fn restore(&mut self, _: &Scene) {}
            fn discard(&mut self, _: Take) {}
            fn progress(&mut self, _: Progress) {}
        }
        let mut short = Short(0);
        let directed = direct_scene(&mut short, &scene("a"), MAX_FIXES, None, false, &[]);
        assert!(directed.take.is_none());
        assert_eq!(short.0, 1);
        assert!(
            directed.report.reason.contains("8 s"),
            "{}",
            directed.report.reason
        );
    }

    #[test]
    fn with_fewer_scenes_than_clips_the_passing_ones_are_recorded_again() {
        let order = [scene("a"), scene("b")];
        let mut fake = Fake::new(&[("a", &[4.0]), ("b", &[2.0])]);
        fake.fix_works = false;
        let (kept, reports) = direct(&mut fake, &order, &[], 3, MAX_FIXES);
        assert_eq!(
            kept.iter().map(|t| t.scene.id.as_str()).collect::<Vec<_>>(),
            ["a", "a", "a"]
        );
        assert_eq!(reports.len(), 2);
        assert_eq!(reports[0].takes, 3);
    }

    #[test]
    fn the_study_proof_needs_two_markers_framing_room_and_a_four() {
        let hash = "h";
        let ok = |score: f64| Tried {
            hash: hash.into(),
            payoff: true,
            seconds: 12.0,
            lead: Some(5.0),
            visible: Some(0.95),
            centered: Some(0.9),
            score: Some(score),
            passed: score >= PASS_SCORE,
            ..Tried::default()
        };
        assert_eq!(standing(&[], hash), Standing::Unproven);
        assert_eq!(standing(&[ok(4.0), ok(3.0)], hash), Standing::Approved);
        assert_eq!(standing(&[ok(3.0), ok(3.0)], hash), Standing::Unproven);
        let Standing::Rejected(why) = standing(&[ok(3.0), ok(3.0), ok(2.0)], hash) else {
            panic!("three takes under 4 must reject");
        };
        assert!(why.contains("3/5"), "{why}");
        let silent = Tried {
            payoff: false,
            lead: None,
            ..ok(4.0)
        };
        let Standing::Rejected(why) = standing(&[silent.clone(), silent.clone(), ok(4.0)], hash)
        else {
            panic!("one marker in three must reject");
        };
        assert!(why.contains("1 de 3"), "{why}");
        // Takes of older code do not count.
        let old = Tried {
            hash: "old".into(),
            ..ok(5.0)
        };
        assert_eq!(standing(&[old.clone(), old], hash), Standing::Unproven);
    }

    #[test]
    fn the_history_orders_proven_scenes_first_and_leaves_rejected_ones_out() {
        let mut history = History::default();
        let hash = |s: &Scene| format!("h-{}", s.id);
        let tried = |id: &str, score: f64| Tried {
            hash: format!("h-{id}"),
            payoff: true,
            seconds: 12.0,
            lead: Some(5.0),
            visible: Some(1.0),
            centered: Some(1.0),
            score: Some(score),
            passed: score >= PASS_SCORE,
            ..Tried::default()
        };
        for _ in 0..3 {
            history.record("bad", tried("bad", 2.0));
        }
        history.record("good", tried("good", 5.0));
        history.record("good", tried("good", 4.0));
        let mut heavy = scene("new");
        heavy.weight = 3.0;
        let (order, rejected) = history.order(&[scene("bad"), heavy, scene("good")], hash);
        assert_eq!(
            order.iter().map(|s| s.id.as_str()).collect::<Vec<_>>(),
            ["good", "new"]
        );
        assert_eq!(rejected[0].0.id, "bad");
        for _ in 0..20 {
            history.record("good", tried("good", 4.0));
        }
        assert_eq!(history.scenes["good"].tried.len(), KEPT);
    }

    #[test]
    fn a_scene_hash_follows_its_entry_and_its_scripts() {
        let a = scene_hash(&scene("a"), "driver", "stage");
        assert_eq!(a, scene_hash(&scene("a"), "driver", "stage"));
        assert_eq!(
            scene_hash(&scene("a"), "a\nb", "stage"),
            scene_hash(&scene("a"), "a\r\nb", "stage")
        );
        assert_ne!(a, scene_hash(&scene("b"), "driver", "stage"));
        assert_ne!(a, scene_hash(&scene("a"), "driver 2", "stage"));
    }
}
