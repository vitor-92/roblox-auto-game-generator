//! The one door to Roblox's web APIs. Behind a trait so tests run without
//! network, and so every call goes through the same timeout and error rules.

use std::time::Duration;

/// A request to Open Cloud. The API key, when present, goes only in the
/// `x-api-key` header and is never part of an error.
pub struct Request<'a> {
    pub method: Method,
    pub url: &'a str,
    pub api_key: Option<&'a str>,
    /// JSON body.
    pub body: Option<String>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Method {
    Get,
    Post,
    Patch,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Response {
    pub status: u16,
    pub body: String,
}

#[derive(Debug, Clone, PartialEq, Eq, thiserror::Error)]
pub enum HttpError {
    #[error("could not reach Roblox ({0})")]
    Network(String),
}

pub trait Transport {
    /// Sends the request. Any HTTP status is a `Response`; only failures to
    /// talk to the server are errors.
    fn send(&self, request: &Request<'_>) -> Result<Response, HttpError>;
}

/// The real transport (`ureq`, rustls).
pub struct UreqTransport {
    agent: ureq::Agent,
}

impl UreqTransport {
    pub fn new() -> Self {
        let config = ureq::Agent::config_builder()
            .http_status_as_error(false)
            .timeout_global(Some(Duration::from_secs(60)))
            .user_agent(concat!("DevLoop/", env!("CARGO_PKG_VERSION")))
            .build();
        Self {
            agent: config.into(),
        }
    }
}

impl Default for UreqTransport {
    fn default() -> Self {
        Self::new()
    }
}

impl Transport for UreqTransport {
    fn send(&self, request: &Request<'_>) -> Result<Response, HttpError> {
        // Error text from ureq names the host and the failure, never headers.
        let network = |error: ureq::Error| HttpError::Network(error.to_string());
        let result = match (request.method, &request.body) {
            (Method::Get, _) => with_key(self.agent.get(request.url), request.api_key).call(),
            (Method::Post, body) => with_key(self.agent.post(request.url), request.api_key)
                .header("content-type", "application/json")
                .send(body.clone().unwrap_or_default()),
            (Method::Patch, body) => with_key(self.agent.patch(request.url), request.api_key)
                .header("content-type", "application/json")
                .send(body.clone().unwrap_or_default()),
        };
        let mut response = result.map_err(network)?;
        let status = response.status().as_u16();
        let body = response.body_mut().read_to_string().map_err(network)?;
        Ok(Response { status, body })
    }
}

fn with_key<B>(builder: ureq::RequestBuilder<B>, key: Option<&str>) -> ureq::RequestBuilder<B> {
    match key {
        Some(key) => builder.header("x-api-key", key),
        None => builder,
    }
}
