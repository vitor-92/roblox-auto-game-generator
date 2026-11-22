//! The app side of the remote tools: connect to the server over WebSocket
//! (`wss` with rustls in production), sign the upgrade with the device's
//! access token, answer each tool call, and stop when the connection ends.

use std::net::TcpStream;
use std::sync::{Arc, mpsc};
use std::time::{Duration, Instant};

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

type Socket = tungstenite::WebSocket<MaybeTlsStream<TcpStream>>;

/// Opens the WebSocket, signed with `token`, with reads that give up after `read_timeout`.
fn connect(url: &str, token: Option<&str>, read_timeout: Duration) -> Result<Socket, BridgeError> {
    ensure_crypto_provider();
    let mut request = url.into_client_request()?;
    if let Some(token) = token {
        let value = HeaderValue::from_str(&format!("Bearer {token}"))
            .map_err(|_| BridgeError::Unauthorized)?;
        request.headers_mut().insert("authorization", value);
    }
    let (socket, _response) = match tungstenite::connect(request) {
        Ok(connected) => connected,
        Err(tungstenite::Error::Http(response)) if response.status() == 401 => {
            return Err(BridgeError::Unauthorized);
        }
        Err(error) => return Err(error.into()),
    };
    match socket.get_ref() {
        MaybeTlsStream::Plain(stream) => stream.set_read_timeout(Some(read_timeout)),
        MaybeTlsStream::Rustls(stream) => stream.get_ref().set_read_timeout(Some(read_timeout)),
        _ => Ok(()),
    }
    .map_err(tungstenite::Error::Io)?;
    Ok(socket)
}

fn timed_out(error: &tungstenite::Error) -> bool {
    matches!(error, tungstenite::Error::Io(e) if matches!(e.kind(), std::io::ErrorKind::WouldBlock | std::io::ErrorKind::TimedOut))
}

/// Serves tool calls from `url` with `handler` until the server closes.
/// `token` goes in `Authorization: Bearer`. Returns how many calls were answered.
/// One call at a time, on this thread (the prototype's loop; the app uses
/// [`serve_with_events`], which keeps the link alive during long calls).
pub fn serve_with(
    url: &str,
    token: Option<&str>,
    mut handler: impl FnMut(&str) -> String,
) -> Result<usize, BridgeError> {
    // A read timeout turns a silently dead link into an error the caller can
    // retry, instead of a read that blocks forever.
    let mut socket = connect(url, token, SILENCE_LIMIT)?;
    let mut answered = 0;
    loop {
        let message = match socket.read() {
            Ok(message) => message,
            Err(tungstenite::Error::ConnectionClosed | tungstenite::Error::AlreadyClosed) => {
                return Ok(answered);
            }
            Err(error) if timed_out(&error) => return Err(BridgeError::Silent(SILENCE_LIMIT)),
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

/// How often the app's loop looks at the link while a call runs elsewhere.
const POLL: Duration = Duration::from_millis(200);

/// Like [`serve_with`], calling `on_open` once the WebSocket is open, and
/// running each call on its own thread: the loop keeps reading meanwhile, so
/// the server's pings are answered while a long call (an approval the creator
/// takes minutes to give, a publish, a cloud test) is still running, and the
/// link is not dropped as dead.
pub fn serve_with_events(
    url: &str,
    token: Option<&str>,
    on_open: impl FnOnce(),
    handler: impl Fn(&str) -> String + Send + Sync + 'static,
) -> Result<usize, BridgeError> {
    let mut socket = connect(url, token, POLL)?;
    on_open();
    let handler = Arc::new(handler);
    let (done, replies) = mpsc::channel::<String>();
    let mut answered = 0;
    let mut heard = Instant::now();
    loop {
        // Replies of calls that finished since the last look.
        while let Ok(reply) = replies.try_recv() {
            socket.send(Message::text(reply))?;
            answered += 1;
        }
        match socket.read() {
            Ok(message) => {
                heard = Instant::now();
                if let Message::Text(text) = message {
                    let text = text.as_str().to_owned();
                    let handler = Arc::clone(&handler);
                    let done = done.clone();
                    std::thread::spawn(move || {
                        let _ = done.send(handler(&text));
                    });
                }
            }
            Err(tungstenite::Error::ConnectionClosed | tungstenite::Error::AlreadyClosed) => {
                return Ok(answered);
            }
            Err(error) if timed_out(&error) => {
                // Nothing to read now; pongs queued by the last read go out with the next one.
                if heard.elapsed() > SILENCE_LIMIT {
                    return Err(BridgeError::Silent(SILENCE_LIMIT));
                }
            }
            Err(err) => return Err(err.into()),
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

    /// A slow call (an approval, a publish) does not stop the app from
    /// answering the server's pings, so the link is not dropped meanwhile.
    #[test]
    fn pings_are_answered_while_a_slow_call_runs() {
        let listener = std::net::TcpListener::bind("127.0.0.1:0").unwrap();
        let url = format!("ws://{}", listener.local_addr().unwrap());
        let server = std::thread::spawn(move || {
            let (stream, _) = listener.accept().unwrap();
            stream
                .set_read_timeout(Some(Duration::from_secs(10)))
                .unwrap();
            let mut ws = tungstenite::accept(stream).unwrap();
            ws.send(Message::text(r#"{"id":"1","tool":"slow"}"#))
                .unwrap();
            let mut pongs = 0;
            let mut reply = None;
            for n in 0..6 {
                std::thread::sleep(Duration::from_millis(150));
                ws.send(Message::Ping(vec![n].into())).unwrap();
            }
            while reply.is_none() {
                match ws.read().unwrap() {
                    Message::Pong(_) => pongs += 1,
                    Message::Text(text) => reply = Some(text.as_str().to_owned()),
                    _ => {}
                }
            }
            let _ = ws.close(None);
            (pongs, reply.unwrap())
        });
        let started = Instant::now();
        let answered = serve_with_events(
            &url,
            None,
            || {},
            |raw| {
                std::thread::sleep(Duration::from_millis(1500));
                format!("done:{raw}")
            },
        )
        .unwrap_or(1);
        let (pongs, reply) = server.join().unwrap();
        assert_eq!(answered, 1);
        assert!(reply.starts_with("done:"), "{reply}");
        // Every ping sent during the 1.5 s call came back before the reply.
        assert_eq!(pongs, 6, "pongs while the call ran");
        assert!(started.elapsed() >= Duration::from_millis(1500));
    }

    #[test]
    fn retry_delays_grow_and_cap() {
        let delays: Vec<u64> = (0..8).map(|n| retry_delay(n).as_secs()).collect();
        assert_eq!(delays, [1, 2, 4, 8, 16, 30, 30, 30]);
        assert_eq!(retry_delay(200).as_secs(), 30);
    }
}
