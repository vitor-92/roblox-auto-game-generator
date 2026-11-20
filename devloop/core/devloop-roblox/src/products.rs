//! Developer products through Open Cloud (port of `scripts/create-products.ps1`).
//!
//! Two steps, because creating products changes the creator's game:
//! [`plan_products`] reads what exists and says what would be created (shown
//! on screen), and [`apply_plan`] creates it only with a
//! [`ProductsConfirmation`] made for that same plan. Products are matched by
//! name, so running it twice creates nothing new.

use std::collections::{BTreeMap, HashSet};
use std::time::Duration;

use serde::{Deserialize, Serialize};

use crate::http::{Body, HttpError, Method, Request, Response, Transport, error_message};
use crate::vault::OpenCloudKey;

/// One product as the project's `products.json` lists it.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct ProductSpec {
    /// The game's own name for it (what the code looks up).
    pub key: String,
    pub name: String,
    /// Robux.
    pub price: u64,
    #[serde(default)]
    pub description: String,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct ProductPlan {
    pub universe_id: u64,
    /// Already on Roblox: key and product id.
    pub reuse: Vec<(String, u64)>,
    pub create: Vec<ProductSpec>,
}

impl ProductPlan {
    fn fingerprint(&self) -> String {
        let names: Vec<String> = self
            .create
            .iter()
            .map(|p| format!("{}={}@{}", p.key, p.name, p.price))
            .collect();
        format!("{}:{}", self.universe_id, names.join("|"))
    }
}

/// The creator agreed to create exactly this plan's products.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ProductsConfirmation(String);

impl ProductsConfirmation {
    pub fn confirmed_for(plan: &ProductPlan) -> Self {
        Self(plan.fingerprint())
    }
}

#[derive(Debug, Clone, PartialEq, Eq, thiserror::Error)]
pub enum ProductError {
    #[error("product list problem: {0}")]
    BadCatalog(String),
    #[error("the confirmation was for a different list of products; review the plan again")]
    ConfirmationMismatch,
    #[error("Roblox does not recognise the API key; paste it again")]
    KeyRejected,
    #[error(
        "the API key cannot manage this game's products. In the Creator Hub, add this experience to the key with \"developer-product\" read and write. (Roblox said: {0})"
    )]
    NotAllowed(String),
    #[error("Roblox did not find this experience; check that the key covers it")]
    NotFound,
    #[error(
        "Roblox is busy or failing (HTTP {status}); try again in a few minutes. (Roblox said: {message})"
    )]
    Unavailable { status: u16, message: String },
    #[error("Roblox refused the product \"{name}\" (HTTP {status}): {message}")]
    Refused {
        name: String,
        status: u16,
        message: String,
    },
    #[error("Roblox's answer could not be read")]
    BadAnswer,
    #[error(transparent)]
    Http(#[from] HttpError),
}

/// Checks the catalog before anything is sent.
pub fn validate_catalog(catalog: &[ProductSpec]) -> Result<(), ProductError> {
    let mut keys = HashSet::new();
    let mut names = HashSet::new();
    for product in catalog {
        let bad = |why: &str| {
            Err(ProductError::BadCatalog(format!(
                "\"{}\": {why}",
                product.key
            )))
        };
        if product.key.trim().is_empty() {
            return Err(ProductError::BadCatalog("a product has no key".to_owned()));
        }
        if product.name.trim().is_empty() || product.name.chars().count() > 50 {
            return bad("the name must have 1 to 50 characters");
        }
        if product.description.chars().count() > 1000 {
            return bad("the description is longer than 1000 characters");
        }
        if !(1..=1_000_000_000).contains(&product.price) {
            return bad("the price must be at least 1 Robux");
        }
        if !keys.insert(product.key.as_str()) {
            return bad("the key appears twice");
        }
        if !names.insert(product.name.as_str()) {
            return bad("another product has the same name");
        }
    }
    Ok(())
}

fn base_url(universe_id: u64) -> String {
    format!(
        "https://apis.roblox.com/developer-products/v2/universes/{universe_id}/developer-products"
    )
}

fn fail(response: &Response, name: Option<&str>) -> ProductError {
    let message = error_message(&response.body);
    match response.status {
        401 => ProductError::KeyRejected,
        403 => ProductError::NotAllowed(message),
        404 => ProductError::NotFound,
        429 | 500..=599 => ProductError::Unavailable {
            status: response.status,
            message,
        },
        status => ProductError::Refused {
            name: name.unwrap_or_default().to_owned(),
            status,
            message,
        },
    }
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Page {
    #[serde(default)]
    developer_products: Vec<Existing>,
    #[serde(default)]
    next_page_token: Option<String>,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Existing {
    product_id: u64,
    name: String,
}

/// Products already in the experience, by name. At most 100 pages of 50.
pub fn existing_products(
    transport: &dyn Transport,
    key: &OpenCloudKey,
    universe_id: u64,
) -> Result<BTreeMap<String, u64>, ProductError> {
    let mut found = BTreeMap::new();
    let mut token: Option<String> = None;
    for _ in 0..100 {
        let mut url = format!("{}/creator?pageSize=50", base_url(universe_id));
        if let Some(token) = &token {
            url.push_str("&pageToken=");
            url.push_str(&encode(token));
        }
        let response = transport.send(&Request {
            method: Method::Get,
            url: &url,
            api_key: Some(key.expose()),
            body: Body::Empty,
        })?;
        if response.status != 200 {
            return Err(fail(&response, None));
        }
        let page: Page =
            serde_json::from_str(&response.body).map_err(|_| ProductError::BadAnswer)?;
        for product in page.developer_products {
            found.insert(product.name, product.product_id);
        }
        match page.next_page_token.filter(|t| !t.is_empty()) {
            Some(next) => token = Some(next),
            None => return Ok(found),
        }
    }
    Ok(found)
}

/// Reads what exists and splits the catalog into reused and to-create.
pub fn plan_products(
    transport: &dyn Transport,
    key: &OpenCloudKey,
    universe_id: u64,
    catalog: &[ProductSpec],
) -> Result<ProductPlan, ProductError> {
    validate_catalog(catalog)?;
    let existing = existing_products(transport, key, universe_id)?;
    let mut plan = ProductPlan {
        universe_id,
        reuse: Vec::new(),
        create: Vec::new(),
    };
    for product in catalog {
        match existing.get(&product.name) {
            Some(id) => plan.reuse.push((product.key.clone(), *id)),
            None => plan.create.push(product.clone()),
        }
    }
    Ok(plan)
}

/// Creates the plan's new products, pausing `spacing` between them (Roblox
/// allows about 3 requests a second), and returns every key's product id.
/// Products created before a failure stay created; running again reuses them.
pub fn apply_plan(
    transport: &dyn Transport,
    key: &OpenCloudKey,
    plan: &ProductPlan,
    confirmation: &ProductsConfirmation,
    spacing: Duration,
    sleep: &dyn Fn(Duration),
) -> Result<BTreeMap<String, u64>, ProductError> {
    if confirmation.0 != plan.fingerprint() {
        return Err(ProductError::ConfirmationMismatch);
    }
    let mut ids: BTreeMap<String, u64> = plan.reuse.iter().cloned().collect();
    let url = base_url(plan.universe_id);
    for (index, product) in plan.create.iter().enumerate() {
        if index > 0 {
            sleep(spacing);
        }
        let price = product.price.to_string();
        let fields = [
            ("name", product.name.as_str()),
            ("description", product.description.as_str()),
            ("price", price.as_str()),
            ("isForSale", "true"),
        ];
        let (content_type, data) = multipart(&fields);
        let response = transport.send(&Request {
            method: Method::Post,
            url: &url,
            api_key: Some(key.expose()),
            body: Body::Bytes {
                content_type: &content_type,
                data: &data,
            },
        })?;
        if !(200..300).contains(&response.status) {
            return Err(fail(&response, Some(&product.name)));
        }
        let value: serde_json::Value =
            serde_json::from_str(&response.body).map_err(|_| ProductError::BadAnswer)?;
        let id = value
            .get("productId")
            .and_then(serde_json::Value::as_u64)
            .ok_or(ProductError::BadAnswer)?;
        ids.insert(product.key.clone(), id);
    }
    Ok(ids)
}

/// `multipart/form-data` with text fields only.
fn multipart(fields: &[(&str, &str)]) -> (String, Vec<u8>) {
    let mut boundary = "devloop-form-7f3a9c".to_owned();
    while fields.iter().any(|(_, value)| value.contains(&boundary)) {
        boundary.push('x');
    }
    let mut body = String::new();
    for (name, value) in fields {
        body.push_str(&format!(
            "--{boundary}\r\nContent-Disposition: form-data; name=\"{name}\"\r\n\r\n{value}\r\n"
        ));
    }
    body.push_str(&format!("--{boundary}--\r\n"));
    (
        format!("multipart/form-data; boundary={boundary}"),
        body.into_bytes(),
    )
}

/// Percent-encodes a page token for a query string.
fn encode(text: &str) -> String {
    text.bytes()
        .map(|b| match b {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'-' | b'_' | b'.' | b'~' => {
                (b as char).to_string()
            }
            _ => format!("%{b:02X}"),
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use std::cell::RefCell;

    use super::*;

    fn spec(key: &str, name: &str, price: u64) -> ProductSpec {
        ProductSpec {
            key: key.into(),
            name: name.into(),
            price,
            description: format!("{name} description"),
        }
    }

    #[test]
    fn catalog_validation() {
        assert!(validate_catalog(&[spec("a", "A", 10), spec("b", "B", 20)]).is_ok());
        let cases = [
            vec![spec("", "A", 1)],
            vec![spec("a", "", 1)],
            vec![spec("a", &"n".repeat(51), 1)],
            vec![spec("a", "A", 0)],
            vec![spec("a", "A", 1), spec("a", "B", 1)],
            vec![spec("a", "A", 1), spec("b", "A", 1)],
        ];
        for catalog in cases {
            assert!(
                matches!(validate_catalog(&catalog), Err(ProductError::BadCatalog(_))),
                "{catalog:?}"
            );
        }
    }

    type Seen = (Method, String, String);

    struct Script {
        answers: RefCell<Vec<(u16, String)>>,
        seen: RefCell<Vec<Seen>>,
    }

    impl Transport for Script {
        fn send(&self, request: &Request<'_>) -> Result<Response, HttpError> {
            let body = match &request.body {
                Body::Bytes { data, .. } => String::from_utf8_lossy(data).into_owned(),
                _ => String::new(),
            };
            self.seen
                .borrow_mut()
                .push((request.method, request.url.to_owned(), body));
            let (status, body) = self.answers.borrow_mut().remove(0);
            Ok(Response { status, body })
        }
    }

    fn script(answers: &[(u16, &str)]) -> Script {
        Script {
            answers: RefCell::new(answers.iter().map(|(s, b)| (*s, (*b).to_owned())).collect()),
            seen: RefCell::new(Vec::new()),
        }
    }

    fn key() -> OpenCloudKey {
        OpenCloudKey::parse("products-test-key-0123456789").unwrap()
    }

    const PAGE_1: &str = r#"{"developerProducts":[{"productId":11,"name":"Shipwreck","price":99}],"nextPageToken":"a b/c"}"#;
    const PAGE_2: &str =
        r#"{"developerProducts":[{"productId":12,"name":"Royal Castle"}],"nextPageToken":""}"#;

    #[test]
    fn plan_reads_every_page_and_reuses_by_name() {
        let roblox = script(&[(200, PAGE_1), (200, PAGE_2)]);
        let catalog = [
            spec("shipwreck", "Shipwreck", 99),
            spec("castle", "Royal Castle", 199),
            spec("aurora", "Aurora Water", 49),
        ];
        let plan = plan_products(&roblox, &key(), 555, &catalog).unwrap();
        assert_eq!(
            plan.reuse,
            [("shipwreck".to_owned(), 11), ("castle".to_owned(), 12)]
        );
        assert_eq!(
            plan.create
                .iter()
                .map(|p| p.key.as_str())
                .collect::<Vec<_>>(),
            ["aurora"]
        );
        let seen = roblox.seen.borrow();
        assert_eq!(
            seen[0].1,
            "https://apis.roblox.com/developer-products/v2/universes/555/developer-products/creator?pageSize=50"
        );
        assert!(seen[1].1.ends_with("&pageToken=a%20b%2Fc"), "{}", seen[1].1);
    }

    #[test]
    fn apply_creates_only_with_the_matching_confirmation() {
        let plan = ProductPlan {
            universe_id: 555,
            reuse: vec![("shipwreck".into(), 11)],
            create: vec![
                spec("aurora", "Aurora Water", 49),
                spec("lava", "Lava Paint", 25),
            ],
        };
        let other = ProductPlan {
            create: vec![spec("aurora", "Aurora Water", 49)],
            ..plan.clone()
        };
        let roblox = script(&[]);
        let wrong = ProductsConfirmation::confirmed_for(&other);
        assert_eq!(
            apply_plan(&roblox, &key(), &plan, &wrong, Duration::ZERO, &|_| {}).err(),
            Some(ProductError::ConfirmationMismatch)
        );
        assert!(roblox.seen.borrow().is_empty());

        let roblox = script(&[(200, r#"{"productId":21}"#), (200, r#"{"productId":22}"#)]);
        let pauses = RefCell::new(0);
        let ids = apply_plan(
            &roblox,
            &key(),
            &plan,
            &ProductsConfirmation::confirmed_for(&plan),
            Duration::from_millis(400),
            &|_| *pauses.borrow_mut() += 1,
        )
        .unwrap();
        assert_eq!(
            ids,
            BTreeMap::from([
                ("aurora".into(), 21),
                ("lava".into(), 22),
                ("shipwreck".into(), 11)
            ])
        );
        assert_eq!(
            *pauses.borrow(),
            1,
            "a pause between creations, none before the first"
        );
        let seen = roblox.seen.borrow();
        assert_eq!(seen[0].0, Method::Post);
        assert!(
            seen[0].2.contains("name=\"name\"\r\n\r\nAurora Water\r\n"),
            "{}",
            seen[0].2
        );
        assert!(seen[0].2.contains("name=\"price\"\r\n\r\n49\r\n"));
        assert!(seen[0].2.contains("name=\"isForSale\"\r\n\r\ntrue\r\n"));
    }

    #[test]
    fn errors_say_what_to_fix() {
        let catalog = [spec("a", "A", 1)];
        let forbidden = script(&[(403, r#"{"message":"Scope not authorized"}"#)]);
        let error = plan_products(&forbidden, &key(), 1, &catalog).unwrap_err();
        assert!(
            error
                .to_string()
                .contains("\"developer-product\" read and write"),
            "{error}"
        );
        assert!(!error.to_string().contains("products-test-key"));

        let plan = ProductPlan {
            universe_id: 1,
            reuse: vec![],
            create: vec![spec("a", "A", 1)],
        };
        let refused = script(&[(400, r#"{"message":"Name is moderated"}"#)]);
        match apply_plan(
            &refused,
            &key(),
            &plan,
            &ProductsConfirmation::confirmed_for(&plan),
            Duration::ZERO,
            &|_| {},
        ) {
            Err(ProductError::Refused {
                name,
                status: 400,
                message,
            }) => assert_eq!(
                (name.as_str(), message.as_str()),
                ("A", "Name is moderated")
            ),
            other => panic!("{other:?}"),
        }
        assert_eq!(
            plan_products(&script(&[(200, "nope")]), &key(), 1, &catalog).err(),
            Some(ProductError::BadAnswer)
        );
    }

    #[test]
    fn multipart_boundary_never_collides() {
        let (content_type, body) = multipart(&[("name", "a --devloop-form-7f3a9c b")]);
        assert!(content_type.ends_with("devloop-form-7f3a9cx"));
        assert!(
            String::from_utf8(body)
                .unwrap()
                .ends_with("--devloop-form-7f3a9cx--\r\n")
        );
    }
}
