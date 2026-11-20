// Calls Roblox's real API with a made-up key (no secret involved). Ignored
// by default because it needs the network:
//
//   cargo test -p pilotblox-roblox --test live_roblox -- --ignored
#![allow(clippy::unwrap_used)]

use pilotblox_roblox::{OpenCloudKey, Problem, UreqTransport, check_key};

#[test]
#[ignore = "calls apis.roblox.com"]
fn introspection_rejects_a_made_up_key() {
    let key = OpenCloudKey::parse("devloop-made-up-key-0000000000000000").unwrap();
    let report = check_key(&UreqTransport::new(), &key).unwrap();
    assert_eq!(report.problems, [Problem::Rejected]);
}

/// Checks a real key given in DEVLOOP_TEST_OPEN_CLOUD_KEY and prints what
/// Roblox says about it (key name, expiry and missing permissions; never
/// the key). Skips quietly when the variable is not set.
#[test]
#[ignore = "calls apis.roblox.com with a real key"]
fn report_on_a_real_key() {
    let Ok(text) = std::env::var("DEVLOOP_TEST_OPEN_CLOUD_KEY") else {
        eprintln!("DEVLOOP_TEST_OPEN_CLOUD_KEY not set; skipped");
        return;
    };
    let key = OpenCloudKey::parse(&text).unwrap();
    let report = check_key(&UreqTransport::new(), &key).unwrap();
    println!(
        "key {} ({:?}), expires {:?}",
        key.hint(),
        report.name,
        report.expiration_time
    );
    for problem in &report.problems {
        println!("problem: {}", problem.message());
    }
    assert!(
        !report.problems.contains(&Problem::Rejected),
        "Roblox did not recognise the key"
    );
}

#[test]
#[ignore = "calls apis.roblox.com"]
fn publishing_with_a_made_up_key_is_rejected() {
    use pilotblox_roblox::{PlaceTarget, PublishError, PublishMode, publish_place};
    let dir = tempfile::TempDir::new().unwrap();
    let file = dir.path().join("empty.rbxl");
    std::fs::write(&file, [0u8; 16]).unwrap();
    let key = OpenCloudKey::parse("devloop-made-up-key-0000000000000000").unwrap();
    let target = PlaceTarget {
        universe_id: 1,
        place_id: 1,
    };
    let error = publish_place(
        &UreqTransport::new(),
        &key,
        target,
        PublishMode::Saved,
        &file,
        &[],
        &|_| {},
    )
    .unwrap_err();
    assert!(
        matches!(
            error,
            PublishError::KeyRejected | PublishError::NotAllowed(_)
        ),
        "{error:?}"
    );
    println!("{error}");
}

#[test]
#[ignore = "calls apis.roblox.com"]
fn listing_products_with_a_made_up_key_is_rejected() {
    use pilotblox_roblox::{ProductError, ProductSpec, plan_products};
    let key = OpenCloudKey::parse("devloop-made-up-key-0000000000000000").unwrap();
    let catalog = [ProductSpec {
        key: "a".into(),
        name: "A".into(),
        price: 5,
        description: String::new(),
    }];
    let error = plan_products(&UreqTransport::new(), &key, 1, &catalog).unwrap_err();
    assert!(
        matches!(
            error,
            ProductError::KeyRejected | ProductError::NotAllowed(_)
        ),
        "{error:?}"
    );
}

#[test]
#[ignore = "calls apis.roblox.com"]
fn page_images_with_a_made_up_key_are_rejected() {
    use pilotblox_roblox::{PageConfirmation, PageError, Polling, set_page_images};
    let dir = tempfile::TempDir::new().unwrap();
    let icon = dir.path().join("icon.png");
    std::fs::write(&icon, b"\x89PNG\r\n\x1a\nnot-really").unwrap();
    let key = OpenCloudKey::parse("devloop-made-up-key-0000000000000000").unwrap();
    let error = set_page_images(
        &UreqTransport::new(),
        &key,
        1,
        1,
        PageConfirmation::confirmed_for(1),
        Some(&icon),
        &[],
        Polling::default(),
        &|_| {},
    )
    .unwrap_err();
    assert!(
        matches!(error, PageError::KeyRejected | PageError::NotAllowed(_)),
        "{error:?}"
    );
}
