// Calls Roblox's real API with a made-up key (no secret involved). Ignored
// by default because it needs the network:
//
//   cargo test -p devloop-roblox --test live_roblox -- --ignored
#![allow(clippy::unwrap_used)]

use devloop_roblox::{OpenCloudKey, Problem, UreqTransport, check_key};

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
