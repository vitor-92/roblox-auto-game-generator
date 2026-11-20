//! The app side of the remote tools: connect to the server over WebSocket,
//! answer each tool call with [`devloop_core::tools::handle_message`], and
//! stop when the server closes the connection.

use devloop_core::project::ProjectRoot;
use devloop_core::tools::handle_message;
use thiserror::Error;
use tungstenite::Message;

#[derive(Debug, Error)]
pub enum BridgeError {
    #[error("websocket: {0}")]
    Socket(#[from] tungstenite::Error),
}

/// Serves tool calls from `url` until the server closes. Returns how many
/// calls were answered.
pub fn serve(url: &str, root: &ProjectRoot) -> Result<usize, BridgeError> {
    let (mut socket, _response) = tungstenite::connect(url)?;
    let mut answered = 0;
    loop {
        let message = match socket.read() {
            Ok(message) => message,
            Err(tungstenite::Error::ConnectionClosed | tungstenite::Error::AlreadyClosed) => {
                return Ok(answered);
            }
            Err(err) => return Err(err.into()),
        };
        match message {
            Message::Text(text) => {
                let reply = handle_message(root, text.as_str());
                socket.send(Message::text(reply))?;
                answered += 1;
            }
            Message::Close(_) => {
                // tungstenite answers the close handshake on the next read.
                continue;
            }
            // Pings are answered by tungstenite; binary frames are not part of the protocol.
            _ => {}
        }
    }
}
