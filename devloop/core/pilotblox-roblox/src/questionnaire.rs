//! Roblox's Maturity & Compliance questionnaire, answered with the creator's
//! Roblox sign-in through the Creator Hub's own endpoints (there is no Open
//! Cloud one). Three steps, each after the creator sees it: fetch the
//! questions (written to the project for the agent to answer from the code),
//! preview the age rating Roblox would give the answers, and submit them.
//! An experience cannot go public before it is submitted.

use serde::Serialize;

use crate::http::Method;
use crate::session::{Result, SessionError, Web, WebConfirmation, check};

const BASE: &str = "https://apis.roblox.com/experience-questionnaire/v1";

/// One question, flat: options list the ids of the questions they open.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct Question {
    pub id: String,
    pub text: String,
    #[serde(rename = "type")]
    pub kind: String,
    pub options: Vec<QuestionOption>,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct QuestionOption {
    pub id: String,
    pub text: String,
    pub follow_ups: Vec<String>,
}

/// `questionnaire.questions.json`: the questions in the order Roblox asks them.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Questions {
    pub questionnaire_id: String,
    /// The questions every game answers (the rest open from an option).
    pub first: Vec<String>,
    pub questions: Vec<Question>,
}

fn text_of(value: &serde_json::Value, key: &str) -> String {
    value
        .get(key)
        .and_then(|v| v.as_str())
        .unwrap_or("")
        .trim()
        .to_owned()
}

/// Each question once (Roblox repeats follow-ups under many branches).
fn collect(question: &serde_json::Value, out: &mut Vec<Question>) {
    let id = text_of(question, "id");
    if id.is_empty() || out.iter().any(|q| q.id == id) {
        return;
    }
    // Placeholder first, so a follow-up that points back is not collected twice.
    let at = out.len();
    out.push(Question {
        id: id.clone(),
        text: text_of(question, "text"),
        kind: text_of(question, "type"),
        options: Vec::new(),
    });
    let mut options = Vec::new();
    for option in question
        .get("options")
        .and_then(|v| v.as_array())
        .into_iter()
        .flatten()
    {
        let mut children: Vec<&serde_json::Value> = Vec::new();
        children.extend(
            option
                .get("childQuestions")
                .and_then(|v| v.as_array())
                .into_iter()
                .flatten(),
        );
        for section in option
            .get("childSections")
            .and_then(|v| v.as_array())
            .into_iter()
            .flatten()
        {
            children.extend(
                section
                    .get("questions")
                    .and_then(|v| v.as_array())
                    .into_iter()
                    .flatten(),
            );
        }
        for child in &children {
            collect(child, out);
        }
        options.push(QuestionOption {
            id: text_of(option, "id"),
            text: text_of(option, "text"),
            follow_ups: children
                .iter()
                .map(|c| text_of(c, "id"))
                .filter(|s| !s.is_empty())
                .collect(),
        });
    }
    out[at].options = options;
}

/// The flat list from Roblox's nested questionnaire.
pub fn flatten(questionnaire_id: &str, questionnaire: &serde_json::Value) -> Questions {
    let mut questions = Vec::new();
    let mut first = Vec::new();
    for section in questionnaire
        .get("sections")
        .and_then(|v| v.as_array())
        .into_iter()
        .flatten()
    {
        for question in section
            .get("questions")
            .and_then(|v| v.as_array())
            .into_iter()
            .flatten()
        {
            first.push(text_of(question, "id"));
            collect(question, &mut questions);
        }
    }
    Questions {
        questionnaire_id: questionnaire_id.to_owned(),
        first,
        questions,
    }
}

fn latest_id(web: &Web<'_>, universe_id: u64) -> Result<String> {
    let latest = web.get(
        "Open the questionnaire",
        &format!("{BASE}/questionnaires/{universe_id}/latest"),
    )?;
    latest
        .get("questionnaireId")
        .and_then(|v| v.as_str())
        .map(str::to_owned)
        .ok_or(SessionError::Unexpected("Open the questionnaire"))
}

/// The questions (flat) and everything Roblox sent (for questions the flat list does not show).
pub fn fetch(web: &Web<'_>, universe_id: u64) -> Result<(Questions, serde_json::Value)> {
    let id = latest_id(web, universe_id)?;
    let full = web.get(
        "Read the questionnaire",
        &format!("{BASE}/questionnaires/{id}?localeCode=en_us"),
    )?;
    let questionnaire = full
        .get("questionnaire")
        .cloned()
        .ok_or(SessionError::Unexpected("Read the questionnaire"))?;
    Ok((flatten(&id, &questionnaire), questionnaire))
}

/// `questionnaire.answers.json`'s `answers` (question id -> option id, or a
/// list of option ids for check-box questions) as Roblox's response: each
/// value is JSON text.
pub fn response_of(answers: &serde_json::Value) -> Result<serde_json::Value> {
    let map = answers
        .as_object()
        .ok_or_else(|| invalid("the answers must map question ids to option ids"))?;
    let mut list = Vec::new();
    for (question, value) in map {
        let text = match value {
            serde_json::Value::String(option) => {
                serde_json::Value::String(option.clone()).to_string()
            }
            serde_json::Value::Array(options) if options.iter().all(|o| o.is_string()) => {
                serde_json::Value::Array(options.clone()).to_string()
            }
            _ => {
                return Err(invalid(&format!(
                    "the answer to {question} is not an option id or a list of them"
                )));
            }
        };
        list.push(serde_json::json!({ "questionId": question, "value": text }));
    }
    if list.is_empty() {
        return Err(invalid("there are no answers yet"));
    }
    Ok(serde_json::json!({ "answers": list }))
}

fn invalid(message: &str) -> SessionError {
    SessionError::Failed {
        what: "questionnaire.answers.json",
        status: 0,
        message: message.to_owned(),
    }
}

/// What Roblox would give the answers: the labels it shows (the age rating
/// and content descriptors) and whether it would let them be sent.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Preview {
    pub questionnaire_id: String,
    pub labels: Vec<String>,
    pub can_submit: bool,
}

/// Every `displayName` in Roblox's preview, once each, in order.
pub fn labels_of(preview: &serde_json::Value) -> Vec<String> {
    fn walk(value: &serde_json::Value, out: &mut Vec<String>) {
        match value {
            serde_json::Value::Object(map) => {
                for (key, inner) in map {
                    if key == "displayName"
                        && let Some(text) = inner.as_str()
                        && !text.trim().is_empty()
                        && !out.iter().any(|t| t == text.trim())
                    {
                        out.push(text.trim().to_owned());
                    }
                    walk(inner, out);
                }
            }
            serde_json::Value::Array(items) => items.iter().for_each(|i| walk(i, out)),
            _ => {}
        }
    }
    let mut out = Vec::new();
    walk(preview, &mut out);
    out
}

/// Checks the answers with Roblox and shows the rating they would get.
pub fn preview(web: &Web<'_>, universe_id: u64, answers: &serde_json::Value) -> Result<Preview> {
    let id = latest_id(web, universe_id)?;
    let response = response_of(answers)?;
    let valid = web.call_json(
        "Check the answers",
        Method::Post,
        &format!("{BASE}/responses/validate"),
        serde_json::json!({ "questionnaireId": id, "response": response }),
    )?;
    if valid.get("isValid").and_then(|v| v.as_bool()) != Some(true) {
        let failures = valid
            .get("failures")
            .map(|f| f.to_string())
            .unwrap_or_default();
        return Err(SessionError::Failed {
            what: "Check the answers",
            status: 0,
            message: format!(
                "Roblox did not accept the answers: {}",
                failures.chars().take(600).collect::<String>()
            ),
        });
    }
    let shown = web.call_json(
        "Preview the rating",
        Method::Post,
        &format!("{BASE}/responses/preview?localeCode=en_us"),
        serde_json::json!({ "universeId": universe_id, "questionnaireId": id, "response": response }),
    )?;
    Ok(Preview {
        questionnaire_id: id,
        labels: labels_of(&shown),
        can_submit: shown.get("disableSubmitButton").and_then(|v| v.as_bool()) != Some(true),
    })
}

/// Sends the answers (after the creator saw the rating and confirmed). Its submission id.
pub fn submit(
    web: &Web<'_>,
    universe_id: u64,
    answers: &serde_json::Value,
    confirmation: WebConfirmation,
) -> Result<String> {
    check(confirmation, universe_id)?;
    let seen = preview(web, universe_id, answers)?;
    if !seen.can_submit {
        return Err(SessionError::Failed {
            what: "Send the questionnaire",
            status: 0,
            message: "Roblox does not let these answers be sent".to_owned(),
        });
    }
    let filed = web.call_json(
        "Send the questionnaire",
        Method::Post,
        &format!("{BASE}/responses/{universe_id}/submissions"),
        serde_json::json!({ "questionnaireId": seen.questionnaire_id, "response": response_of(answers)? }),
    )?;
    Ok(filed
        .get("submissionId")
        .map(|v| {
            v.as_str()
                .map(str::to_owned)
                .unwrap_or_else(|| v.to_string())
        })
        .unwrap_or_default())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn flattens_nested_questions_once_each() {
        let nested = serde_json::json!({ "sections": [{ "questions": [
            { "id": "q1", "text": " Violence? ", "type": "SingleSelect", "options": [
                { "id": "no", "text": "No" },
                { "id": "yes", "text": "Yes", "childQuestions": [{ "id": "q2", "text": "How real?", "type": "SingleSelect", "options": [{ "id": "cartoon", "text": "Cartoon" }] }] }
            ]},
            { "id": "q3", "text": "Chat?", "type": "MultiSelect", "options": [
                { "id": "text", "text": "Text", "childSections": [{ "questions": [{ "id": "q2", "text": "again" }] }] }
            ]}
        ]}]});
        let flat = flatten("Q", &nested);
        assert_eq!(flat.first, vec!["q1", "q3"]);
        assert_eq!(
            flat.questions
                .iter()
                .map(|q| q.id.as_str())
                .collect::<Vec<_>>(),
            vec!["q1", "q2", "q3"]
        );
        assert_eq!(flat.questions[0].text, "Violence?");
        assert_eq!(flat.questions[0].options[1].follow_ups, vec!["q2"]);
        assert_eq!(flat.questions[2].options[0].follow_ups, vec!["q2"]);
    }

    #[test]
    fn answers_become_json_text_values() {
        let response =
            response_of(&serde_json::json!({ "q1": "no", "q3": ["text", "voice"] })).unwrap();
        let answers = response["answers"].as_array().unwrap();
        assert!(answers.contains(&serde_json::json!({ "questionId": "q1", "value": "\"no\"" })));
        assert!(
            answers.contains(
                &serde_json::json!({ "questionId": "q3", "value": "[\"text\",\"voice\"]" })
            )
        );
        assert!(response_of(&serde_json::json!({})).is_err());
        assert!(response_of(&serde_json::json!({ "q1": 3 })).is_err());
    }

    #[test]
    fn reads_the_labels_of_the_preview() {
        let preview = serde_json::json!({ "rating": { "displayName": "Minimal" }, "descriptors": [{ "displayName": "Mild Violence" }, { "displayName": "Minimal" }] });
        let mut labels = labels_of(&preview);
        labels.sort();
        // Each label once.
        assert_eq!(labels, vec!["Mild Violence", "Minimal"]);
    }
}
