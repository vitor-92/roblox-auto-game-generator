// Builds the copy-and-paste kit from Bait Buddy's real page and
// questionnaire files (read only), to prove the formats match.
#![allow(clippy::unwrap_used)]

use std::path::PathBuf;

use pilotblox_roblox::{CreatorHub, PageText, build_kit, questionnaire_from_files};

fn game_file(name: &str) -> String {
    let path: PathBuf = [
        env!("CARGO_MANIFEST_DIR"),
        "../../../games/06-bait-buddy",
        name,
    ]
    .iter()
    .collect();
    let text = std::fs::read_to_string(&path).unwrap();
    text.trim_start_matches('\u{feff}').to_owned()
}

#[test]
fn bait_buddy_kit() {
    let page: PageText = serde_json::from_str(&game_file("page.json")).unwrap();
    let questions: serde_json::Value =
        serde_json::from_str(&game_file("questionnaire.questions.json")).unwrap();
    let answers: serde_json::Value =
        serde_json::from_str(&game_file("questionnaire.answers.json")).unwrap();

    let qa = questionnaire_from_files(&questions, &answers);
    // The saved questions file holds only the first question (the Creator Hub
    // reveals the tree as it is answered), so only that one can be read back.
    // The kit for new projects keeps question and answer text instead of ids.
    assert!(!qa.is_empty(), "no answered question found");
    assert_eq!(qa[0].answers, ["Game"]);
    assert!(
        qa.iter()
            .all(|pair| !pair.question.is_empty() && !pair.answers.is_empty())
    );

    let kit = build_kit(
        &CreatorHub {
            universe_id: 1,
            place_id: 2,
        },
        &page,
        &qa,
        Some(8),
    );
    let ids: Vec<&str> = kit.iter().map(|i| i.id.as_str()).collect();
    assert!(
        ids.contains(&"translation:pt") && ids.contains(&"translation:es"),
        "{ids:?}"
    );
    assert!(ids.contains(&"questionnaire"));
    for item in &kit {
        assert!(item.warnings.is_empty(), "{}: {:?}", item.id, item.warnings);
    }
}
