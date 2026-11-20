//! The app side of the remote tools: connect to the server over WebSocket
//! (`wss` with rustls in production), sign the upgrade with the device's
//! access token, answer each tool call, and stop when the connection ends.

use std::time::Duration;

use pilotblox_core::project::ProjectRoot;
use pilotblox_core::tools::handle_message;
use thiserror::Error;
use tungstenite::Message;
use tungstenite::client::IntoClientRequest;
use tungstenite::http::HeaderValue;
use tungstenite::stream::MaybeTlsStream;

#[derive(Debug, Error)]
pub enum BridgeError {
    #[error("websocket: {0}")]
    Socket(#[from] tungstenite::Error),
    #[error("the server refused the connection (sign in again)")]
    Unauthorized,
    #[error("no message from the server for {0:?}; the connection is presumed dead")]
    Silent(Duration),
}

/// The server pings every 30 s; this much silence means the link is dead.
pub const SILENCE_LIMIT: Duration = Duration::from_secs(90);

/// Wait before reconnection attempt `attempt` (0-based): 1, 2, 4, 8, 16, then 30 s.
pub fn retry_delay(attempt: u32) -> Duration {
    Duration::from_secs(1u64.checked_shl(attempt).unwrap_or(u64::MAX).min(30))
}

/// Serves tool calls from `url` with `handler` until the server closes.
/// `token` goes in `Authorization: Bearer`. Returns how many calls were answered.
pub fn serve_with(
    url: &str,
    token: Option<&str>,
    handler: impl FnMut(&str) -> String,
) -> Result<usize, BridgeError> {
    serve_with_events(url, token, || {}, handler)
}

/// Like [`serve_with`], calling `on_open` once the WebSocket is open.
pub fn serve_with_events(
    url: &str,
    token: Option<&str>,
    on_open: impl FnOnce(),
    mut handler: impl FnMut(&str) -> String,
) -> Result<usize, BridgeError> {
    ensure_crypto_provider();
    let mut request = url.into_client_request()?;
    if let Some(token) = token {
        let value = HeaderValue::from_str(&format!("Bearer {token}"))
            .map_err(|_| BridgeError::Unauthorized)?;
        request.headers_mut().insert("authorization", value);
    }
    let (mut socket, _response) = match tungstenite::connect(request) {
        Ok(connected) => connected,
        Err(tungstenite::Error::Http(response)) if response.status() == 401 => {
            return Err(BridgeError::Unauthorized);
        }
        Err(error) => return Err(error.into()),
    };
    // A read timeout turns a silently dead link into an error the caller can
    // retry, instead of a read that blocks forever.
    match socket.get_ref() {
        MaybeTlsStream::Plain(stream) => stream.set_read_timeout(Some(SILENCE_LIMIT)),
        MaybeTlsStream::Rustls(stream) => stream.get_ref().set_read_timeout(Some(SILENCE_LIMIT)),
        _ => Ok(()),
    }
    .map_err(tungstenite::Error::Io)?;
    on_open();

    let mut answered = 0;
    loop {
        let message = match socket.read() {
            Ok(message) => message,
            Err(tungstenite::Error::ConnectionClosed | tungstenite::Error::AlreadyClosed) => {
                return Ok(answered);
            }
            Err(tungstenite::Error::Io(error))
                if matches!(
                    error.kind(),
                    std::io::ErrorKind::WouldBlock | std::io::ErrorKind::TimedOut
                ) =>
            {
                return Err(BridgeError::Silent(SILENCE_LIMIT));
            }
            Err(err) => return Err(err.into()),
        };
        // tungstenite answers close and ping frames on the next read; binary
        // frames are not part of the protocol.
        if let Message::Text(text) = message {
            let reply = handler(text.as_str());
            socket.send(Message::text(reply))?;
            answered += 1;
        }
    }
}

/// Installs ring as rustls' process-wide crypto provider (once; a provider
/// installed earlier by someone else is kept).
pub fn ensure_crypto_provider() {
    let _ = rustls::crypto::ring::default_provider().install_default();
}

/// Serves tool calls in one project folder (the F0.3 prototype's loop).
pub fn serve(url: &str, token: Option<&str>, root: &ProjectRoot) -> Result<usize, BridgeError> {
    serve_with(url, token, |text| handle_message(root, text))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn retry_delays_grow_and_cap() {
        let delays: Vec<u64> = (0..8).map(|n| retry_delay(n).as_secs()).collect();
        assert_eq!(delays, [1, 2, 4, 8, 16, 30, 30, 30]);
        assert_eq!(retry_delay(200).as_secs(), 30);
    }
}
