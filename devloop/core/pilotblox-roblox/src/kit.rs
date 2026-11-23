//! The copy-and-paste kit: what has no Open Cloud API (name, description,
//! translations, the Maturity & Compliance questionnaire, server size,
//! going public) becomes ready text plus the Creator Hub page to paste it
//! in. Without the Roblox sign-in (decision 14, [`crate::session`]) the
//! creator does these steps by hand, with everything prepared; with it, the
//! page text and going public are sent by the app and the questionnaire and
//! server size stay here.

use std::collections::HashMap;

use serde::{Deserialize, Serialize};
use serde_json::Value;

/// Roblox's limits for the experience name and description.
pub const NAME_LIMIT: usize = 50;
pub const DESCRIPTION_LIMIT: usize = 1000;

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Translation {
    #[serde(rename = "languageCode")]
    pub language_code: String,
    pub name: String,
    pub description: String,
}

/// The game page text, as the project's `page.json` keeps it.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct PageText {
    pub name: String,
    pub description: String,
    #[serde(default)]
    pub translations: Vec<Translation>,
}

/// One questionnaire question with the answer to pick.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct QuestionAnswer {
    pub question: String,
    /// Option texts to tick (several for check-box questions).
    pub answers: Vec<String>,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct KitItem {
    /// Stable id for the interface (`name`, `description`, `translation:pt`...).
    pub id: String,
    pub title: String,
    /// Text to copy, if any.
    pub copy: Option<String>,
    pub link: String,
    pub steps: Vec<String>,
    /// Problems to fix before pasting (over a limit, empty...).
    pub warnings: Vec<String>,
}

/// Creator Hub pages of one experience.
pub struct CreatorHub {
    pub universe_id: u64,
    pub place_id: u64,
}

impl CreatorHub {
    fn experience(&self, page: &str) -> String {
        format!(
            "https://create.roblox.com/dashboard/creations/experiences/{}/{page}",
            self.universe_id
        )
    }
    pub fn basic_settings(&self) -> String {
        self.experience("configure")
    }
    pub fn localization(&self) -> String {
        self.experience("localization")
    }
    pub fn questionnaire(&self) -> String {
        self.experience("questionnaire")
    }
    pub fn overview(&self) -> String {
        self.experience("overview")
    }
    pub fn place_settings(&self) -> String {
        self.experience(&format!("places/{}/configure", self.place_id))
    }
}

fn length_warnings(what: &str, text: &str, limit: usize) -> Vec<String> {
    let count = text.chars().count();
    let mut out = Vec::new();
    if text.trim().is_empty() {
        out.push(format!("The {what} is empty."));
    }
    if count > limit {
        out.push(format!(
            "The {what} has {count} characters; Roblox allows {limit}. Shorten it before pasting."
        ));
    }
    out
}

/// Builds the kit. `questionnaire` may be empty when the answers are not
/// ready yet; `server_size` is the number of players per server to set.
pub fn build_kit(
    hub: &CreatorHub,
    page: &PageText,
    questionnaire: &[QuestionAnswer],
    server_size: Option<u32>,
) -> Vec<KitItem> {
    let mut kit = vec![
        KitItem {
            id: "name".into(),
            title: "Experience name".into(),
            copy: Some(page.name.clone()),
            link: hub.basic_settings(),
            steps: vec![
                "Open Basic Settings.".into(),
                "Paste into Name and save.".into(),
            ],
            warnings: length_warnings("name", &page.name, NAME_LIMIT),
        },
        KitItem {
            id: "description".into(),
            title: "Experience description".into(),
            copy: Some(page.description.clone()),
            link: hub.basic_settings(),
            steps: vec![
                "Open Basic Settings.".into(),
                "Paste into Description and save.".into(),
            ],
            warnings: length_warnings("description", &page.description, DESCRIPTION_LIMIT),
        },
    ];

    for translation in &page.translations {
        let code = &translation.language_code;
        let mut warnings = length_warnings(&format!("{code} name"), &translation.name, NAME_LIMIT);
        warnings.extend(length_warnings(
            &format!("{code} description"),
            &translation.description,
            DESCRIPTION_LIMIT,
        ));
        kit.push(KitItem {
            id: format!("translation:{code}"),
            title: format!("Translation ({code})"),
            copy: Some(format!("{}\n\n{}", translation.name, translation.description)),
            link: hub.localization(),
            steps: vec![
                format!("Open Localization and turn on the language \"{code}\" if it is off."),
                "Under the experience information, paste the first line as the name and the rest as the description.".into(),
                "Save.".into(),
            ],
            warnings,
        });
    }

    if !questionnaire.is_empty() {
        let text = questionnaire
            .iter()
            .enumerate()
            .map(|(i, qa)| {
                format!(
                    "{}. {}\n   → {}",
                    i + 1,
                    qa.question.trim(),
                    qa.answers.join(" + ")
                )
            })
            .collect::<Vec<_>>()
            .join("\n");
        kit.push(KitItem {
            id: "questionnaire".into(),
            title: "Maturity & Compliance questionnaire".into(),
            copy: Some(text),
            link: hub.questionnaire(),
            steps: vec![
                "Open the questionnaire.".into(),
                "Answer each question as listed; follow-up questions appear as you go.".into(),
                "Check the age rating shown before submitting.".into(),
            ],
            warnings: Vec::new(),
        });
    }

    if let Some(size) = server_size {
        kit.push(KitItem {
            id: "server_size".into(),
            title: "Players per server".into(),
            copy: Some(size.to_string()),
            link: hub.place_settings(),
            steps: vec![
                "Open the start place's settings.".into(),
                "Set the server size (custom) and save.".into(),
            ],
            warnings: if (1..=700).contains(&size) {
                Vec::new()
            } else {
                vec!["Roblox allows 1 to 700 players per server.".into()]
            },
        });
    }

    kit.push(KitItem {
        id: "go_public".into(),
        title: "Make the experience public".into(),
        copy: None,
        link: hub.overview(),
        steps: vec![
            "Only when you decide to launch.".into(),
            "The questionnaire must be submitted first, or Roblox will not allow it.".into(),
            "In the experience's settings, set it to Public.".into(),
        ],
        warnings: Vec::new(),
    });
    kit
}

/// Turns the questionnaire files kept by a project (questions as fetched
/// from the Creator Hub, answers by question and option id) into readable
/// question-and-answer pairs, in the questionnaire's order, follow-ups
/// included. Answers to unknown questions or options are skipped.
pub fn questionnaire_from_files(questions: &Value, answers: &Value) -> Vec<QuestionAnswer> {
    // Either the map itself or `{ "notes", "answers": { ... } }` as projects keep it.
    let answers = answers
        .get("answers")
        .filter(|a| a.is_object())
        .unwrap_or(answers);
    let answers: HashMap<&str, Vec<&str>> = answers
        .as_object()
        .map(|map| {
            map.iter()
                .filter_map(|(id, value)| {
                    let picked = match value {
                        Value::String(option) => vec![option.as_str()],
                        Value::Array(options) => options.iter().filter_map(Value::as_str).collect(),
                        _ => return None,
                    };
                    Some((id.as_str(), picked))
                })
                .collect()
        })
        .unwrap_or_default();

    let mut out = Vec::new();
    for section in questions
        .get("sections")
        .and_then(Value::as_array)
        .into_iter()
        .flatten()
    {
        for question in section
            .get("questions")
            .and_then(Value::as_array)
            .into_iter()
            .flatten()
        {
            walk(question, &answers, &mut out);
        }
    }
    out
}

fn walk(question: &Value, answers: &HashMap<&str, Vec<&str>>, out: &mut Vec<QuestionAnswer>) {
    let id = question
        .get("id")
        .and_then(Value::as_str)
        .unwrap_or_default();
    let Some(picked) = answers.get(id) else {
        return;
    };
    let options = question
        .get("options")
        .and_then(Value::as_array)
        .cloned()
        .unwrap_or_default();
    let chosen: Vec<&Value> = options
        .iter()
        .filter(|option| {
            option
                .get("id")
                .and_then(Value::as_str)
                .is_some_and(|o| picked.contains(&o))
        })
        .collect();
    if chosen.is_empty() {
        return;
    }
    out.push(QuestionAnswer {
        question: question
            .get("text")
            .and_then(Value::as_str)
            .unwrap_or_default()
            .trim()
            .to_owned(),
        answers: chosen
            .iter()
            .map(|o| {
                o.get("text")
                    .and_then(Value::as_str)
                    .unwrap_or_default()
                    .trim()
                    .to_owned()
            })
            .collect(),
    });
    for option in chosen {
        for follow_up in option
            .get("followUps")
            .and_then(Value::as_array)
            .into_iter()
            .flatten()
        {
            walk(follow_up, answers, out);
        }
    }
}

#[cfg(test)]
mod tests {
    use serde_json::json;

    use super::*;

    const HUB: CreatorHub = CreatorHub {
        universe_id: 10,
        place_id: 20,
    };

    fn page() -> PageText {
        PageText {
            name: "Fish Quest".into(),
            description: "Catch fish.".into(),
            translations: vec![Translation {
                language_code: "pt".into(),
                name: "Missão Peixe".into(),
                description: "Pegue peixes.".into(),
            }],
        }
    }

    #[test]
    fn kit_has_text_links_and_steps_for_each_manual_step() {
        let qa = [QuestionAnswer {
            question: "Violence?".into(),
            answers: vec!["Mild".into()],
        }];
        let kit = build_kit(&HUB, &page(), &qa, Some(8));
        let ids: Vec<&str> = kit.iter().map(|i| i.id.as_str()).collect();
        assert_eq!(
            ids,
            [
                "name",
                "description",
                "translation:pt",
                "questionnaire",
                "server_size",
                "go_public"
            ]
        );
        assert_eq!(kit[0].copy.as_deref(), Some("Fish Quest"));
        assert_eq!(
            kit[0].link,
            "https://create.roblox.com/dashboard/creations/experiences/10/configure"
        );
        assert_eq!(
            kit[2].copy.as_deref(),
            Some("Missão Peixe\n\nPegue peixes.")
        );
        assert!(kit[2].link.ends_with("/10/localization"));
        assert_eq!(kit[3].copy.as_deref(), Some("1. Violence?\n   → Mild"));
        assert!(kit[4].link.ends_with("/10/places/20/configure"));
        assert!(
            kit.iter()
                .all(|i| i.warnings.is_empty() && !i.steps.is_empty())
        );
        assert!(kit[5].copy.is_none());
    }

    #[test]
    fn limits_are_warned_in_characters_not_bytes() {
        let mut long = page();
        long.name = "é".repeat(50);
        assert!(
            build_kit(&HUB, &long, &[], None)[0].warnings.is_empty(),
            "50 accented letters fit"
        );
        long.name = "x".repeat(51);
        long.description = String::new();
        long.translations[0].description = "d".repeat(1001);
        let kit = build_kit(&HUB, &long, &[], Some(0));
        assert_eq!(kit[0].warnings.len(), 1);
        assert_eq!(kit[1].warnings, ["The description is empty."]);
        assert!(kit[2].warnings[0].contains("1001 characters"));
        assert!(
            kit.iter()
                .any(|i| i.id == "server_size" && !i.warnings.is_empty())
        );
        assert!(
            !kit.iter().any(|i| i.id == "questionnaire"),
            "no questionnaire item without answers"
        );
    }

    #[test]
    fn questionnaire_files_become_readable_pairs_with_follow_ups() {
        let questions = json!({ "sections": [{ "questions": [
            { "id": "q1", "text": "Kind of app?\n", "options": [
                { "id": "o1", "text": "Game\n", "followUps": [] },
                { "id": "o2", "text": "Social", "followUps": [] } ] },
            { "id": "q2", "text": "Violence?", "options": [
                { "id": "o3", "text": "None", "followUps": [] },
                { "id": "o4", "text": "Cartoon", "followUps": [
                    { "id": "q3", "text": "Blood?", "options": [ { "id": "o5", "text": "No" } ] } ] } ] },
            { "id": "q4", "text": "Purchases?", "options": [
                { "id": "o6", "text": "Developer products" }, { "id": "o7", "text": "Random items" }, { "id": "o8", "text": "Passes" } ] },
            { "id": "q5", "text": "Unanswered", "options": [ { "id": "o9", "text": "x" } ] } ] }] });
        let answers = json!({ "notes": "why", "answers": { "q1": "o1", "q2": "o4", "q3": "o5", "q4": ["o6", "o8"], "q9": "o1" } });
        let pairs = questionnaire_from_files(&questions, &answers);
        let flat: Vec<(String, String)> = pairs
            .into_iter()
            .map(|p| (p.question, p.answers.join(" + ")))
            .collect();
        assert_eq!(
            flat,
            [
                ("Kind of app?".to_owned(), "Game".to_owned()),
                ("Violence?".to_owned(), "Cartoon".to_owned()),
                ("Blood?".to_owned(), "No".to_owned()),
                (
                    "Purchases?".to_owned(),
                    "Developer products + Passes".to_owned()
                ),
            ]
        );
    }
}
