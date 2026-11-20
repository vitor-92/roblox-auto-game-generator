//! The one door to Roblox's web APIs. Behind a trait so tests run without
//! network, and so every call goes through the same timeout and error rules.

use std::time::Duration;

/// A request to Open Cloud. The API key, when present, goes only in the
/// `x-api-key` header and is never part of an error.
pub struct Request<'a> {
    pub method: Method,
    pub url: &'a str,
    pub api_key: Option<&'a str>,
    /// `Authorization: Bearer` token, for PilotBlox's own server.
    pub bearer: Option<&'a str>,
    pub body: Body<'a>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Method {
    Get,
    Post,
    Patch,
    Delete,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Body<'a> {
    Empty,
    Json(String),
    Bytes {
        content_type: &'a str,
        data: &'a [u8],
    },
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

/// Roblox's error answers look like `{"code": "...", "message": "..."}`
/// (sometimes `errors: [{message}]`). Returns the message, cut to 300
/// characters, or the raw body cut the same way.
pub fn error_message(body: &str) -> String {
    let parsed: Option<String> = serde_json::from_str::<serde_json::Value>(body)
        .ok()
        .and_then(|value| {
            value
                .get("message")
                .and_then(|m| m.as_str())
                .or_else(|| value.get("errors")?.get(0)?.get("message")?.as_str())
                .map(str::to_owned)
        });
    let text = parsed.unwrap_or_else(|| body.trim().to_owned());
    text.chars().take(300).collect()
}

/// One part of a `multipart/form-data` body.
pub struct Part<'a> {
    pub name: &'a str,
    /// Set for file parts.
    pub filename: Option<&'a str>,
    pub content_type: Option<&'a str>,
    pub data: &'a [u8],
}

impl<'a> Part<'a> {
    pub fn text(name: &'a str, value: &'a str) -> Self {
        Self {
            name,
            filename: None,
            content_type: None,
            data: value.as_bytes(),
        }
    }
}

/// Builds a `multipart/form-data` body; returns its content type and bytes.
/// The boundary is lengthened until no part contains it.
pub fn multipart(parts: &[Part<'_>]) -> (String, Vec<u8>) {
    let mut boundary = "devloop-form-7f3a9c".to_owned();
    let contains = |data: &[u8], needle: &[u8]| data.windows(needle.len()).any(|w| w == needle);
    while parts
        .iter()
        .any(|part| contains(part.data, boundary.as_bytes()))
    {
        boundary.push('x');
    }
    let mut body = Vec::new();
    for part in parts {
        body.extend_from_slice(
            format!(
                "--{boundary}\r\nContent-Disposition: form-data; name=\"{}\"",
                part.name
            )
            .as_bytes(),
        );
        if let Some(filename) = part.filename {
            body.extend_from_slice(format!("; filename=\"{filename}\"").as_bytes());
        }
        body.extend_from_slice(b"\r\n");
        if let Some(content_type) = part.content_type {
            body.extend_from_slice(format!("Content-Type: {content_type}\r\n").as_bytes());
        }
        body.extend_from_slice(b"\r\n");
        body.extend_from_slice(part.data);
        body.extend_from_slice(b"\r\n");
    }
    body.extend_from_slice(format!("--{boundary}--\r\n").as_bytes());
    (format!("multipart/form-data; boundary={boundary}"), body)
}

/// The real transport (`ureq`, rustls).
pub struct UreqTransport {
    agent: ureq::Agent,
}

impl UreqTransport {
    pub fn new() -> Self {
        let config = ureq::Agent::config_builder()
            .http_status_as_error(false)
            .timeout_global(Some(Duration::from_secs(300)))
            .user_agent(concat!("PilotBlox/", env!("CARGO_PKG_VERSION")))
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
        let result = match request.method {
            Method::Get => with_auth(self.agent.get(request.url), request).call(),
            Method::Delete => with_auth(self.agent.delete(request.url), request).call(),
            Method::Post => send_body(
                with_auth(self.agent.post(request.url), request),
                &request.body,
            ),
            Method::Patch => send_body(
                with_auth(self.agent.patch(request.url), request),
                &request.body,
            ),
        };
        let mut response = result.map_err(network)?;
        let status = response.status().as_u16();
        let body = response.body_mut().read_to_string().map_err(network)?;
        Ok(Response { status, body })
    }
}

fn send_body(
    builder: ureq::RequestBuilder<ureq::typestate::WithBody>,
    body: &Body<'_>,
) -> Result<ureq::http::Response<ureq::Body>, ureq::Error> {
    match body {
        Body::Empty => builder.send_empty(),
        Body::Json(text) => builder
            .header("content-type", "application/json")
            .send(text.as_str()),
        Body::Bytes { content_type, data } => {
            builder.header("content-type", *content_type).send(*data)
        }
    }
}

fn with_auth<B>(
    mut builder: ureq::RequestBuilder<B>,
    request: &Request<'_>,
) -> ureq::RequestBuilder<B> {
    if let Some(key) = request.api_key {
        builder = builder.header("x-api-key", key);
    }
    if let Some(token) = request.bearer {
        builder = builder.header("authorization", format!("Bearer {token}"));
    }
    builder
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn error_messages_from_roblox_answers() {
        assert_eq!(
            error_message(r#"{"code":"FORBIDDEN","message":"Scope not authorized"}"#),
            "Scope not authorized"
        );
        assert_eq!(
            error_message(r#"{"errors":[{"code":0,"message":"Server is busy"}]}"#),
            "Server is busy"
        );
        assert_eq!(error_message("  plain text\n"), "plain text");
        assert_eq!(error_message(&"x".repeat(1000)).len(), 300);
    }
}
