//! The local MCP server that gives Claude Code PilotBlox's tools during a run
//! on the creator's own Claude account.
//!
//! Plain HTTP on 127.0.0.1 with a random port and a random bearer token per
//! run (Claude Code's "http" MCP transport: one JSON-RPC message per POST,
//! answered as JSON). Every call goes through the same executor as the
//! server's bridge, so the project-folder checks, the approvals on screen and
//! the tool list are the same as on a server run.

use std::io::{BufRead, BufReader, Write};
use std::net::{TcpListener, TcpStream};
use std::sync::Arc;
use std::sync::atomic::{AtomicBool, Ordering};
use std::thread::JoinHandle;
use std::time::Duration;

use serde_json::{Value, json};

/// The MCP protocol version answered when the client does not ask for one.
pub const PROTOCOL_VERSION: &str = "2025-06-18";
/// Largest request body accepted (a tool call's input: a file being written).
pub const MAX_BODY: usize = 4 * 1024 * 1024;

/// Answers one JSON-RPC message (or a batch); `None` for notifications.
/// `call(name, arguments)` runs a tool and gives back `(ok, text)`.
pub fn rpc(
    message: &Value,
    tools: &[Value],
    call: &(dyn Fn(&str, &Value) -> (bool, String) + Sync),
) -> Option<Value> {
    if let Some(batch) = message.as_array() {
        let replies: Vec<Value> = batch.iter().filter_map(|m| rpc(m, tools, call)).collect();
        return (!replies.is_empty()).then(|| Value::Array(replies));
    }
    let id = message.get("id").cloned()?;
    let method = message.get("method").and_then(Value::as_str).unwrap_or("");
    let params = message.get("params").cloned().unwrap_or(Value::Null);
    let result = match method {
        "initialize" => json!({
            "protocolVersion": params.get("protocolVersion").and_then(Value::as_str).unwrap_or(PROTOCOL_VERSION),
            "capabilities": { "tools": { "listChanged": false } },
            "serverInfo": { "name": "pilotblox", "version": env!("CARGO_PKG_VERSION") },
        }),
        "ping" => json!({}),
        "tools/list" => json!({ "tools": tools }),
        "tools/call" => {
            let name = params.get("name").and_then(Value::as_str).unwrap_or("");
            let known = tools
                .iter()
                .any(|t| t.get("name").and_then(Value::as_str) == Some(name));
            let (ok, text) = if known {
                let arguments = params.get("arguments").cloned().unwrap_or(json!({}));
                call(name, &arguments)
            } else {
                (
                    false,
                    format!("unknown_tool: {name} is not a PilotBlox tool"),
                )
            };
            json!({ "content": [{ "type": "text", "text": text }], "isError": !ok })
        }
        _ => {
            return Some(json!({
                "jsonrpc": "2.0",
                "id": id,
                "error": { "code": -32601, "message": format!("method not found: {method}") },
            }));
        }
    };
    Some(json!({ "jsonrpc": "2.0", "id": id, "result": result }))
}

/// A running MCP server; stops when dropped.
pub struct McpServer {
    pub port: u16,
    stop: Arc<AtomicBool>,
    thread: Option<JoinHandle<()>>,
}

impl Drop for McpServer {
    fn drop(&mut self) {
        self.stop.store(true, Ordering::SeqCst);
        if let Some(thread) = self.thread.take() {
            let _ = thread.join();
        }
    }
}

pub type Handler = dyn Fn(&Value) -> Option<Value> + Send + Sync;

/// Starts the server on 127.0.0.1 (a free port); only requests with `token` are answered.
pub fn serve(token: String, handler: Arc<Handler>) -> std::io::Result<McpServer> {
    let listener = TcpListener::bind(("127.0.0.1", 0))?;
    listener.set_nonblocking(true)?;
    let port = listener.local_addr()?.port();
    let stop = Arc::new(AtomicBool::new(false));
    let flag = stop.clone();
    let token = Arc::new(token);
    let thread = std::thread::spawn(move || {
        while !flag.load(Ordering::SeqCst) {
            match listener.accept() {
                Ok((stream, _)) => {
                    let handler = handler.clone();
                    let token = token.clone();
                    // A tool call can wait minutes for an approval: one thread per request.
                    std::thread::spawn(move || {
                        let _ = answer(stream, &token, handler.as_ref());
                    });
                }
                Err(e) if e.kind() == std::io::ErrorKind::WouldBlock => {
                    std::thread::sleep(Duration::from_millis(40));
                }
                Err(_) => std::thread::sleep(Duration::from_millis(200)),
            }
        }
    });
    Ok(McpServer {
        port,
        stop,
        thread: Some(thread),
    })
}

/// A parsed request: method, path, bearer token and body.
#[derive(Debug, PartialEq, Eq)]
pub struct Request {
    pub method: String,
    pub path: String,
    pub bearer: Option<String>,
    pub body: Vec<u8>,
}

/// Reads one HTTP/1.1 request; `None` when it is malformed or too large.
pub fn read_request(reader: &mut dyn BufRead) -> Option<Request> {
    let mut line = String::new();
    reader.read_line(&mut line).ok()?;
    let mut parts = line.split_whitespace();
    let method = parts.next()?.to_owned();
    let path = parts.next()?.to_owned();
    let mut length = 0usize;
    let mut bearer = None;
    loop {
        let mut header = String::new();
        if reader.read_line(&mut header).ok()? == 0 {
            return None;
        }
        let header = header.trim_end();
        if header.is_empty() {
            break;
        }
        let (name, value) = header.split_once(':')?;
        let value = value.trim();
        match name.trim().to_ascii_lowercase().as_str() {
            "content-length" => length = value.parse().ok()?,
            "authorization" => {
                bearer = value.strip_prefix("Bearer ").map(|t| t.trim().to_owned());
            }
            _ => {}
        }
    }
    if length > MAX_BODY {
        return None;
    }
    let mut body = vec![0; length];
    reader.read_exact(&mut body).ok()?;
    Some(Request {
        method,
        path,
        bearer,
        body,
    })
}

/// Same length and same bytes, without stopping at the first difference.
fn same_token(given: &str, expected: &str) -> bool {
    given.len() == expected.len()
        && given
            .bytes()
            .zip(expected.bytes())
            .fold(0u8, |acc, (a, b)| acc | (a ^ b))
            == 0
}

/// Status and body for one request.
pub fn respond(request: &Request, token: &str, handler: &Handler) -> (u16, Option<String>) {
    if !request
        .bearer
        .as_deref()
        .is_some_and(|b| same_token(b, token))
    {
        return (401, None);
    }
    if request.path != "/mcp" {
        return (404, None);
    }
    if request.method != "POST" {
        // No server-to-client stream: everything is answered in the POST.
        return (405, None);
    }
    let Ok(message) = serde_json::from_slice::<Value>(&request.body) else {
        let error = json!({ "jsonrpc": "2.0", "id": null, "error": { "code": -32700, "message": "parse error" } });
        return (400, Some(error.to_string()));
    };
    match handler(&message) {
        Some(reply) => (200, Some(reply.to_string())),
        None => (202, None),
    }
}

fn answer(stream: TcpStream, token: &str, handler: &Handler) -> std::io::Result<()> {
    stream.set_nonblocking(false)?;
    stream.set_read_timeout(Some(Duration::from_secs(30)))?;
    let mut reader = BufReader::new(stream.try_clone()?);
    let (status, body) = match read_request(&mut reader) {
        Some(request) => respond(&request, token, handler),
        None => (400, None),
    };
    let reason = match status {
        200 => "OK",
        202 => "Accepted",
        401 => "Unauthorized",
        404 => "Not Found",
        405 => "Method Not Allowed",
        _ => "Bad Request",
    };
    let body = body.unwrap_or_default();
    let mut out = stream;
    write!(
        out,
        "HTTP/1.1 {status} {reason}\r\nContent-Type: application/json\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{body}",
        body.len()
    )?;
    out.flush()
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::Read;

    fn tools() -> Vec<Value> {
        vec![
            json!({ "name": "read_file", "description": "Read", "inputSchema": { "type": "object" } }),
        ]
    }

    fn echo(name: &str, args: &Value) -> (bool, String) {
        (true, format!("{name} {args}"))
    }

    #[test]
    fn answers_the_mcp_handshake_list_and_calls() {
        let init = json!({ "jsonrpc": "2.0", "id": 1, "method": "initialize", "params": { "protocolVersion": "2025-03-26" } });
        let reply = rpc(&init, &tools(), &echo).unwrap();
        assert_eq!(reply["result"]["protocolVersion"], "2025-03-26");
        assert_eq!(reply["result"]["serverInfo"]["name"], "pilotblox");
        assert!(
            rpc(
                &json!({ "jsonrpc": "2.0", "method": "notifications/initialized" }),
                &tools(),
                &echo
            )
            .is_none()
        );

        let list = rpc(
            &json!({ "jsonrpc": "2.0", "id": 2, "method": "tools/list" }),
            &tools(),
            &echo,
        )
        .unwrap();
        assert_eq!(list["result"]["tools"][0]["name"], "read_file");

        let call = json!({ "jsonrpc": "2.0", "id": "c", "method": "tools/call", "params": { "name": "read_file", "arguments": { "path": "a.luau" } } });
        let reply = rpc(&call, &tools(), &echo).unwrap();
        assert_eq!(reply["id"], "c");
        assert_eq!(reply["result"]["isError"], false);
        assert_eq!(
            reply["result"]["content"][0]["text"],
            "read_file {\"path\":\"a.luau\"}"
        );
    }

    #[test]
    fn refuses_tools_that_are_not_listed_and_unknown_methods() {
        let call = json!({ "jsonrpc": "2.0", "id": 3, "method": "tools/call", "params": { "name": "git_commit", "arguments": {} } });
        let reply = rpc(&call, &tools(), &|_, _| panic!("must not run")).unwrap();
        assert_eq!(reply["result"]["isError"], true);
        let other = rpc(
            &json!({ "jsonrpc": "2.0", "id": 4, "method": "resources/list" }),
            &tools(),
            &echo,
        )
        .unwrap();
        assert_eq!(other["error"]["code"], -32601);
        let batch = json!([{ "jsonrpc": "2.0", "id": 5, "method": "ping" }, { "jsonrpc": "2.0", "method": "notifications/x" }]);
        assert_eq!(
            rpc(&batch, &tools(), &echo)
                .unwrap()
                .as_array()
                .unwrap()
                .len(),
            1
        );
    }

    #[test]
    fn reads_requests_and_checks_the_token() {
        let raw = b"POST /mcp HTTP/1.1\r\nHost: x\r\nAuthorization: Bearer abc\r\nContent-Length: 2\r\n\r\n{}";
        let request = read_request(&mut &raw[..]).unwrap();
        assert_eq!(request.bearer.as_deref(), Some("abc"));
        assert_eq!(request.body, b"{}");
        let handler: Arc<Handler> = Arc::new(|_: &Value| Some(json!({ "ok": true })));
        assert_eq!(respond(&request, "abc", handler.as_ref()).0, 200);
        assert_eq!(respond(&request, "abd", handler.as_ref()).0, 401);
        assert_eq!(respond(&request, "abcd", handler.as_ref()).0, 401);
        let get = Request {
            method: "GET".into(),
            ..request
        };
        assert_eq!(respond(&get, "abc", handler.as_ref()).0, 405);

        let huge = format!(
            "POST /mcp HTTP/1.1\r\nContent-Length: {}\r\n\r\n",
            MAX_BODY + 1
        );
        assert!(read_request(&mut huge.as_bytes()).is_none());
    }

    #[test]
    fn serves_over_localhost() {
        let handler: Arc<Handler> = Arc::new(move |m: &Value| rpc(m, &tools(), &echo));
        let server = serve("tok".into(), handler).unwrap();
        let send = |auth: &str| {
            let mut s = TcpStream::connect(("127.0.0.1", server.port)).unwrap();
            let body = r#"{"jsonrpc":"2.0","id":1,"method":"tools/list"}"#;
            write!(s, "POST /mcp HTTP/1.1\r\nAuthorization: Bearer {auth}\r\nContent-Length: {}\r\n\r\n{body}", body.len()).unwrap();
            let mut text = String::new();
            s.read_to_string(&mut text).unwrap();
            text
        };
        let ok = send("tok");
        assert!(ok.starts_with("HTTP/1.1 200"), "{ok}");
        assert!(ok.contains("read_file"));
        assert!(send("nope").starts_with("HTTP/1.1 401"));
    }
}
