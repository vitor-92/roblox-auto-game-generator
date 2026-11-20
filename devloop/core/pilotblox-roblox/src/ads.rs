//! Ad campaigns through Open Cloud's Ads Management API (F5.7, beta), with the
//! creator's own key (`ad.campaign:read`, `ad.campaign:write`). Creating a
//! campaign or raising its budget spends money: both need a confirmation of
//! exactly what was shown, and the daily budget can never pass the ceiling
//! the creator set for the game (zero by default, so nothing runs until they
//! choose one). Pausing never needs either.
//!
//! Performance is not read here: the effect is measured by PilotBlox's own
//! telemetry (visits and retention by day of the campaign).

use serde::Serialize;
use serde_json::{Value, json};

use crate::http::{Body, HttpError, Method, Request, Transport, error_message};
use crate::vault::OpenCloudKey;

const ADS: &str = "https://apis.roblox.com/ads-management/v1";

#[derive(Debug, Clone, PartialEq, thiserror::Error)]
pub enum AdsError {
    #[error(
        "the API key cannot manage ads for this game: add ad.campaign:read and ad.campaign:write"
    )]
    Forbidden,
    #[error("the daily budget is above the ceiling you set for this game (US$ {ceiling_usd})")]
    OverCeiling { ceiling_usd: f64 },
    #[error("the campaign changed since you confirmed it; check it again")]
    ConfirmationMismatch,
    #[error("Roblox did not accept the campaign: {0}")]
    Invalid(String),
    #[error("Roblox answered {status}: {message}")]
    Api { status: u16, message: String },
    #[error(transparent)]
    Http(#[from] HttpError),
}

/// What the creator asks for: a visits campaign for one game.
#[derive(Debug, Clone, PartialEq, Serialize)]
pub struct CampaignDraft {
    pub universe_id: u64,
    pub name: String,
    /// US dollars a day.
    pub daily_budget_usd: f64,
    pub days: u32,
    /// Images already uploaded (Assets API), as asset ids.
    pub creative_asset_ids: Vec<u64>,
    /// RFC 3339; a future start lets the creator review before it serves.
    pub start_time: String,
    /// "ADS_CREDIT" or "CREDIT_CARD", from the campaign options.
    pub payment_type: String,
}

impl CampaignDraft {
    fn micros(&self) -> u64 {
        (self.daily_budget_usd * 1_000_000.0).round() as u64
    }

    /// What the confirmation screen showed, as one string.
    pub fn fingerprint(&self) -> String {
        format!(
            "{}|{}|{}|{}|{:?}|{}|{}",
            self.universe_id,
            self.name,
            self.micros(),
            self.days,
            self.creative_asset_ids,
            self.start_time,
            self.payment_type
        )
    }

    fn body(&self, idempotency_key: &str) -> Value {
        json!({
            "idempotencyKey": idempotency_key,
            "name": self.name,
            "objective": "PLAYS",
            "paymentType": self.payment_type,
            "targetUniverseId": self.universe_id.to_string(),
            "creativeAssetIds": self.creative_asset_ids.iter().map(u64::to_string).collect::<Vec<_>>(),
            "budget": { "type": "DAILY", "amountMicros": self.micros().to_string() },
            "schedule": { "startTime": self.start_time, "durationInDays": self.days }
        })
    }
}

/// The creator agreed to exactly this draft.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct AdsConfirmation(String);

impl AdsConfirmation {
    pub fn confirmed_for(draft: &CampaignDraft) -> Self {
        Self(draft.fingerprint())
    }
}

#[derive(Debug, Clone, PartialEq, Serialize)]
pub struct Campaign {
    pub id: String,
    pub name: String,
    /// ACTIVE, PAUSED or CANCELLED.
    pub status: String,
    /// SERVING, IN_REVIEW, NOT_SERVING or REJECTED.
    pub delivery_status: String,
    pub daily_budget_usd: f64,
}

fn send(
    transport: &dyn Transport,
    key: &OpenCloudKey,
    method: Method,
    url: &str,
    body: Option<Value>,
) -> Result<Value, AdsError> {
    let response = transport.send(&Request {
        bearer: None,
        method,
        url,
        api_key: Some(key.expose()),
        body: body.map_or(Body::Empty, |b| Body::Json(b.to_string())),
    })?;
    match response.status {
        200..=299 => Ok(serde_json::from_str(&response.body).unwrap_or(Value::Null)),
        401 | 403 => Err(AdsError::Forbidden),
        400 | 422 => Err(AdsError::Invalid(error_message(&response.body))),
        status => Err(AdsError::Api {
            status,
            message: error_message(&response.body),
        }),
    }
}

fn campaign(value: &Value) -> Campaign {
    let text = |key: &str| {
        value
            .get(key)
            .and_then(Value::as_str)
            .unwrap_or_default()
            .to_owned()
    };
    let micros = value
        .get("budget")
        .and_then(|b| b.get("amountMicros"))
        .and_then(|m| {
            m.as_str()
                .map(str::to_owned)
                .or_else(|| m.as_u64().map(|n| n.to_string()))
        })
        .and_then(|m| m.parse::<f64>().ok())
        .unwrap_or(0.0);
    Campaign {
        id: text("id"),
        name: text("name"),
        status: text("status"),
        delivery_status: text("deliveryStatus"),
        daily_budget_usd: micros / 1_000_000.0,
    }
}

/// Games the key's owner can advertise.
pub fn advertisable_universes(
    transport: &dyn Transport,
    key: &OpenCloudKey,
) -> Result<Vec<u64>, AdsError> {
    let answer = send(
        transport,
        key,
        Method::Get,
        &format!("{ADS}/advertisable-universes"),
        None,
    )?;
    Ok(answer
        .get("advertisableUniverses")
        .and_then(Value::as_array)
        .into_iter()
        .flatten()
        .filter_map(|u| {
            u.get("universeId").and_then(|id| {
                id.as_str()
                    .and_then(|s| s.parse().ok())
                    .or_else(|| id.as_u64())
            })
        })
        .collect())
}

/// The game's campaigns.
pub fn list_campaigns(
    transport: &dyn Transport,
    key: &OpenCloudKey,
    universe_id: u64,
) -> Result<Vec<Campaign>, AdsError> {
    let answer = send(
        transport,
        key,
        Method::Get,
        &format!("{ADS}/campaigns?targetUniverseIds={universe_id}&maxPageSize=100"),
        None,
    )?;
    Ok(answer
        .get("campaigns")
        .and_then(Value::as_array)
        .into_iter()
        .flatten()
        .map(campaign)
        .collect())
}

/// Validates, then creates the campaign the creator confirmed, within their
/// ceiling; `paused` pauses it right after, so nothing serves until they resume.
pub fn create_campaign(
    transport: &dyn Transport,
    key: &OpenCloudKey,
    draft: &CampaignDraft,
    confirmation: &AdsConfirmation,
    ceiling_usd: f64,
    idempotency_key: &str,
    paused: bool,
) -> Result<Campaign, AdsError> {
    if confirmation.0 != draft.fingerprint() {
        return Err(AdsError::ConfirmationMismatch);
    }
    if draft.daily_budget_usd <= 0.0 || draft.daily_budget_usd > ceiling_usd {
        return Err(AdsError::OverCeiling { ceiling_usd });
    }
    let body = draft.body(idempotency_key);
    let check = send(
        transport,
        key,
        Method::Post,
        &format!("{ADS}/campaigns:validate"),
        Some(body.clone()),
    )?;
    if check.get("valid").and_then(Value::as_bool) == Some(false) {
        let reasons = check
            .get("errors")
            .and_then(Value::as_array)
            .into_iter()
            .flatten()
            .filter_map(|e| e.get("message").and_then(Value::as_str))
            .collect::<Vec<_>>()
            .join("; ");
        return Err(AdsError::Invalid(reasons));
    }
    let created = campaign(&send(
        transport,
        key,
        Method::Post,
        &format!("{ADS}/campaigns"),
        Some(body),
    )?);
    if paused {
        return set_status(transport, key, &created.id, false);
    }
    Ok(created)
}

/// Pauses (`active = false`) or resumes a campaign.
pub fn set_status(
    transport: &dyn Transport,
    key: &OpenCloudKey,
    campaign_id: &str,
    active: bool,
) -> Result<Campaign, AdsError> {
    if !campaign_id
        .chars()
        .all(|c| c.is_ascii_alphanumeric() || c == '-')
        || campaign_id.is_empty()
    {
        return Err(AdsError::Invalid("not a campaign id".into()));
    }
    let status = if active { "ACTIVE" } else { "PAUSED" };
    Ok(campaign(&send(
        transport,
        key,
        Method::Patch,
        &format!("{ADS}/campaigns/{campaign_id}"),
        Some(json!({ "status": status })),
    )?))
}

/// Changes the daily budget, within the ceiling (a decrease on a running
/// campaign takes effect at the account's next midnight).
pub fn set_daily_budget(
    transport: &dyn Transport,
    key: &OpenCloudKey,
    campaign_id: &str,
    daily_budget_usd: f64,
    ceiling_usd: f64,
) -> Result<Campaign, AdsError> {
    if daily_budget_usd <= 0.0 || daily_budget_usd > ceiling_usd {
        return Err(AdsError::OverCeiling { ceiling_usd });
    }
    if !campaign_id
        .chars()
        .all(|c| c.is_ascii_alphanumeric() || c == '-')
        || campaign_id.is_empty()
    {
        return Err(AdsError::Invalid("not a campaign id".into()));
    }
    let micros = (daily_budget_usd * 1_000_000.0).round() as u64;
    Ok(campaign(&send(
        transport,
        key,
        Method::Patch,
        &format!("{ADS}/campaigns/{campaign_id}"),
        Some(json!({ "budget": { "amountMicros": micros.to_string() } })),
    )?))
}

#[cfg(test)]
mod tests {
    use std::cell::RefCell;

    use super::*;
    use crate::http::Response;

    struct Scripted {
        answers: RefCell<Vec<(u16, String)>>,
        seen: RefCell<Vec<(Method, String, Option<Value>)>>,
    }

    impl Scripted {
        fn new(answers: &[(u16, Value)]) -> Self {
            Self {
                answers: RefCell::new(
                    answers
                        .iter()
                        .rev()
                        .map(|(s, v)| (*s, v.to_string()))
                        .collect(),
                ),
                seen: RefCell::new(Vec::new()),
            }
        }
    }

    impl Transport for Scripted {
        fn send(&self, request: &Request<'_>) -> Result<Response, HttpError> {
            let body = match &request.body {
                Body::Json(text) => serde_json::from_str(text).ok(),
                _ => None,
            };
            self.seen
                .borrow_mut()
                .push((request.method, request.url.to_owned(), body));
            let (status, body) = self.answers.borrow_mut().pop().expect("an answer");
            Ok(Response { status, body })
        }
    }

    fn key() -> OpenCloudKey {
        OpenCloudKey::parse("test-key-0123456789-abcdefghij").unwrap()
    }

    fn draft() -> CampaignDraft {
        CampaignDraft {
            universe_id: 111,
            name: "Fish Quest launch".into(),
            daily_budget_usd: 5.0,
            days: 7,
            creative_asset_ids: vec![999],
            start_time: "2026-12-01T00:00:00Z".into(),
            payment_type: "ADS_CREDIT".into(),
        }
    }

    #[test]
    fn creates_a_confirmed_campaign_within_the_ceiling_and_pauses_it() {
        let net = Scripted::new(&[
            (200, json!({ "valid": true, "errors": [] })),
            (
                200,
                json!({ "id": "c-1", "name": "Fish Quest launch", "status": "ACTIVE", "deliveryStatus": "IN_REVIEW", "budget": { "type": "DAILY", "amountMicros": "5000000" } }),
            ),
            (
                200,
                json!({ "id": "c-1", "name": "Fish Quest launch", "status": "PAUSED", "deliveryStatus": "NOT_SERVING", "budget": { "amountMicros": "5000000" } }),
            ),
        ]);
        let d = draft();
        let made = create_campaign(
            &net,
            &key(),
            &d,
            &AdsConfirmation::confirmed_for(&d),
            10.0,
            "idem-1",
            true,
        )
        .unwrap();
        assert_eq!(made.status, "PAUSED");
        assert_eq!(made.daily_budget_usd, 5.0);
        let seen = net.seen.borrow();
        assert_eq!(
            seen[0].1,
            "https://apis.roblox.com/ads-management/v1/campaigns:validate"
        );
        assert_eq!(
            seen[1].1,
            "https://apis.roblox.com/ads-management/v1/campaigns"
        );
        let body = seen[1].2.as_ref().unwrap();
        assert_eq!(body["objective"], "PLAYS");
        assert_eq!(
            body["budget"],
            json!({ "type": "DAILY", "amountMicros": "5000000" })
        );
        assert_eq!(body["targetUniverseId"], "111");
        assert_eq!(body["creativeAssetIds"], json!(["999"]));
        assert_eq!(
            body["schedule"],
            json!({ "startTime": "2026-12-01T00:00:00Z", "durationInDays": 7 })
        );
        assert_eq!(
            seen[2],
            (
                Method::Patch,
                "https://apis.roblox.com/ads-management/v1/campaigns/c-1".into(),
                Some(json!({ "status": "PAUSED" }))
            )
        );
    }

    #[test]
    fn nothing_is_sent_over_the_ceiling_or_without_the_same_confirmation() {
        let net = Scripted::new(&[]);
        let d = draft();
        // The default ceiling is zero: nothing runs until the creator picks one.
        assert_eq!(
            create_campaign(
                &net,
                &key(),
                &d,
                &AdsConfirmation::confirmed_for(&d),
                0.0,
                "i",
                true
            )
            .unwrap_err(),
            AdsError::OverCeiling { ceiling_usd: 0.0 }
        );
        assert_eq!(
            create_campaign(
                &net,
                &key(),
                &d,
                &AdsConfirmation::confirmed_for(&d),
                4.99,
                "i",
                true
            )
            .unwrap_err(),
            AdsError::OverCeiling { ceiling_usd: 4.99 }
        );
        let mut changed = d.clone();
        changed.daily_budget_usd = 9.0;
        assert_eq!(
            create_campaign(
                &net,
                &key(),
                &changed,
                &AdsConfirmation::confirmed_for(&d),
                10.0,
                "i",
                true
            )
            .unwrap_err(),
            AdsError::ConfirmationMismatch
        );
        assert_eq!(
            set_daily_budget(&net, &key(), "c-1", 20.0, 10.0).unwrap_err(),
            AdsError::OverCeiling { ceiling_usd: 10.0 }
        );
        assert!(net.seen.borrow().is_empty());
    }

    #[test]
    fn validation_errors_refusals_and_listing() {
        let invalid = Scripted::new(&[(
            200,
            json!({ "valid": false, "errors": [{ "message": "budget below minimum" }] }),
        )]);
        let d = draft();
        assert_eq!(
            create_campaign(
                &invalid,
                &key(),
                &d,
                &AdsConfirmation::confirmed_for(&d),
                10.0,
                "i",
                false
            )
            .unwrap_err(),
            AdsError::Invalid("budget below minimum".into())
        );
        assert_eq!(invalid.seen.borrow().len(), 1);
        let forbidden = Scripted::new(&[(403, json!({ "title": "Forbidden" }))]);
        assert_eq!(
            advertisable_universes(&forbidden, &key()).unwrap_err(),
            AdsError::Forbidden
        );
        let list = Scripted::new(&[(
            200,
            json!({ "campaigns": [{ "id": "c-1", "name": "A", "status": "PAUSED", "deliveryStatus": "NOT_SERVING", "budget": { "amountMicros": "2500000" } }] }),
        )]);
        let campaigns = list_campaigns(&list, &key(), 111).unwrap();
        assert_eq!(campaigns[0].daily_budget_usd, 2.5);
        assert!(list.seen.borrow()[0].1.contains("targetUniverseIds=111"));
        let universes = Scripted::new(&[(
            200,
            json!({ "advertisableUniverses": [{ "universeId": "111" }, { "universeId": "222" }] }),
        )]);
        assert_eq!(
            advertisable_universes(&universes, &key()).unwrap(),
            vec![111, 222]
        );
        assert!(set_status(&Scripted::new(&[]), &key(), "../x", true).is_err());
    }
}
