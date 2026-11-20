//! Remote tools: the fixed list of operations the server may ask for, and
//! the JSON messages they travel in. Requests come from the network and are
//! untrusted; every path goes through [`ProjectRoot`].
//!
//! Request:  {"id":"7","tool":"read_file","input":{"path":"src/a.luau"}}
//! Response: {"id":"7","ok":true,"output":{...}}
//!           {"id":"7","ok":false,"error":{"code":"outside_project","message":"..."}}

use crate::project::{PathError, ProjectRoot};
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};

/// Largest file the agent may read or edit in one call.
pub const MAX_FILE_BYTES: u64 = 1024 * 1024;

#[derive(Debug, Deserialize)]
#[serde(
    tag = "tool",
    content = "input",
    rename_all = "snake_case",
    deny_unknown_fields
)]
pub enum ToolCall {
    ReadFile {
        path: String,
    },
    EditFile {
        path: String,
        old_text: String,
        new_text: String,
        #[serde(default)]
        replace_all: bool,
    },
}

#[derive(Debug, Deserialize)]
struct Envelope {
    id: String,
    #[serde(flatten)]
    call: Value,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum ErrorCode {
    BadRequest,
    UnknownTool,
    InvalidPath,
    OutsideProject,
    NotFound,
    TooLarge,
    NotText,
    NoMatch,
    AmbiguousMatch,
    Io,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct ToolError {
    pub code: ErrorCode,
    pub message: String,
}

impl ToolError {
    fn new(code: ErrorCode, message: impl Into<String>) -> Self {
        Self {
            code,
            message: message.into(),
        }
    }
}

impl From<PathError> for ToolError {
    fn from(err: PathError) -> Self {
        let code = match err {
            PathError::OutsideProject(_) => ErrorCode::OutsideProject,
            PathError::NotFound(_) => ErrorCode::NotFound,
            _ => ErrorCode::InvalidPath,
        };
        Self::new(code, err.to_string())
    }
}

fn read_text(root: &ProjectRoot, path: &str) -> Result<(std::path::PathBuf, String), ToolError> {
    let real = root.resolve_existing(path)?;
    let meta =
        std::fs::metadata(&real).map_err(|e| ToolError::new(ErrorCode::Io, e.to_string()))?;
    if !meta.is_file() {
        return Err(ToolError::new(
            ErrorCode::NotFound,
            format!("not a file: {path}"),
        ));
    }
    if meta.len() > MAX_FILE_BYTES {
        return Err(ToolError::new(
            ErrorCode::TooLarge,
            format!(
                "{path} has {} bytes; the limit is {MAX_FILE_BYTES}",
                meta.len()
            ),
        ));
    }
    let bytes = std::fs::read(&real).map_err(|e| ToolError::new(ErrorCode::Io, e.to_string()))?;
    let text = String::from_utf8(bytes)
        .map_err(|_| ToolError::new(ErrorCode::NotText, format!("{path} is not UTF-8 text")))?;
    Ok((real, text))
}

/// Replaces `old` with `new` in `text`. Pure. `old` must occur exactly once
/// unless `replace_all`, so an edit never lands somewhere unexpected.
pub fn apply_edit(
    text: &str,
    old: &str,
    new: &str,
    replace_all: bool,
) -> Result<(String, usize), ToolError> {
    if old.is_empty() {
        return Err(ToolError::new(ErrorCode::BadRequest, "old_text is empty"));
    }
    if old == new {
        return Err(ToolError::new(
            ErrorCode::BadRequest,
            "old_text and new_text are the same",
        ));
    }
    let count = text.matches(old).count();
    match count {
        0 => Err(ToolError::new(ErrorCode::NoMatch, "old_text was not found")),
        1 => Ok((text.replacen(old, new, 1), 1)),
        _ if replace_all => Ok((text.replace(old, new), count)),
        _ => Err(ToolError::new(
            ErrorCode::AmbiguousMatch,
            format!("old_text occurs {count} times; add context or set replace_all"),
        )),
    }
}

/// Runs one tool call inside the project.
pub fn execute(root: &ProjectRoot, call: ToolCall) -> Result<Value, ToolError> {
    match call {
        ToolCall::ReadFile { path } => {
            let (_, text) = read_text(root, &path)?;
            Ok(json!({ "path": path, "content": text }))
        }
        ToolCall::EditFile {
            path,
            old_text,
            new_text,
            replace_all,
        } => {
            let (real, text) = read_text(root, &path)?;
            let (updated, replacements) = apply_edit(&text, &old_text, &new_text, replace_all)?;
            // Write next to the file, then rename: a crash never leaves half a file.
            let temp = real.with_extension("devloop-tmp");
            std::fs::write(&temp, updated)
                .map_err(|e| ToolError::new(ErrorCode::Io, e.to_string()))?;
            std::fs::rename(&temp, &real).map_err(|e| {
                let _ = std::fs::remove_file(&temp);
                ToolError::new(ErrorCode::Io, e.to_string())
            })?;
            Ok(json!({ "path": path, "replacements": replacements }))
        }
    }
}

/// Handles one raw request message and returns the raw response message.
/// Never panics on bad input: a malformed request gets an error response.
pub fn handle_message(root: &ProjectRoot, raw: &str) -> String {
    let envelope: Envelope = match serde_json::from_str(raw) {
        Ok(envelope) => envelope,
        Err(err) => {
            return error_response(
                Value::Null,
                ToolError::new(ErrorCode::BadRequest, err.to_string()),
            );
        }
    };
    let id = Value::String(envelope.id);
    let call: ToolCall = match serde_json::from_value(envelope.call) {
        Ok(call) => call,
        Err(err) => {
            let message = err.to_string();
            let code = if message.contains("unknown variant") {
                ErrorCode::UnknownTool
            } else {
                ErrorCode::BadRequest
            };
            return error_response(id, ToolError::new(code, message));
        }
    };
    match execute(root, call) {
        Ok(output) => json!({ "id": id, "ok": true, "output": output }).to_string(),
        Err(err) => error_response(id, err),
    }
}

fn error_response(id: Value, err: ToolError) -> String {
    json!({ "id": id, "ok": false, "error": err }).to_string()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn project() -> (tempfile::TempDir, ProjectRoot) {
        let dir = tempfile::tempdir().unwrap();
        std::fs::create_dir(dir.path().join("src")).unwrap();
        std::fs::write(dir.path().join("src/a.luau"), "local x = 1\nreturn x\n").unwrap();
        let root = ProjectRoot::new(dir.path()).unwrap();
        (dir, root)
    }

    fn reply(root: &ProjectRoot, raw: &str) -> Value {
        serde_json::from_str(&handle_message(root, raw)).unwrap()
    }

    #[test]
    fn edit_rules() {
        assert_eq!(
            apply_edit("a b a", "b", "c", false).unwrap(),
            ("a c a".into(), 1)
        );
        assert_eq!(
            apply_edit("a b a", "a", "c", true).unwrap(),
            ("c b c".into(), 2)
        );
        assert_eq!(
            apply_edit("a b a", "a", "c", false).unwrap_err().code,
            ErrorCode::AmbiguousMatch
        );
        assert_eq!(
            apply_edit("a", "z", "c", false).unwrap_err().code,
            ErrorCode::NoMatch
        );
        assert_eq!(
            apply_edit("a", "", "c", false).unwrap_err().code,
            ErrorCode::BadRequest
        );
        assert_eq!(
            apply_edit("a", "a", "a", false).unwrap_err().code,
            ErrorCode::BadRequest
        );
    }

    #[test]
    fn reads_and_edits_inside_the_project() {
        let (dir, root) = project();
        let read = reply(
            &root,
            r#"{"id":"1","tool":"read_file","input":{"path":"src/a.luau"}}"#,
        );
        assert_eq!(read["ok"], true);
        assert_eq!(read["output"]["content"], "local x = 1\nreturn x\n");

        let edit = reply(
            &root,
            r#"{"id":"2","tool":"edit_file","input":{"path":"src/a.luau","old_text":"x = 1","new_text":"x = 2"}}"#,
        );
        assert_eq!(edit["ok"], true, "{edit}");
        assert_eq!(edit["output"]["replacements"], 1);
        let on_disk = std::fs::read_to_string(dir.path().join("src/a.luau")).unwrap();
        assert_eq!(on_disk, "local x = 2\nreturn x\n");
        assert!(!dir.path().join("src/a.devloop-tmp").exists());
    }

    #[test]
    fn refuses_paths_outside_and_bad_requests() {
        let (_dir, root) = project();
        let cases = [
            (
                r#"{"id":"3","tool":"read_file","input":{"path":"../secret"}}"#,
                "invalid_path",
            ),
            (
                r#"{"id":"4","tool":"read_file","input":{"path":"/etc/passwd"}}"#,
                "invalid_path",
            ),
            (
                r#"{"id":"5","tool":"read_file","input":{"path":".git/config"}}"#,
                "invalid_path",
            ),
            (
                r#"{"id":"6","tool":"read_file","input":{"path":"src/none.luau"}}"#,
                "not_found",
            ),
            (
                r#"{"id":"7","tool":"delete_file","input":{"path":"src/a.luau"}}"#,
                "unknown_tool",
            ),
            (
                r#"{"id":"8","tool":"read_file","input":{"path":"src/a.luau","extra":1}}"#,
                "bad_request",
            ),
            (r#"{"id":"9","tool":"read_file"}"#, "bad_request"),
        ];
        for (raw, code) in cases {
            let response = reply(&root, raw);
            assert_eq!(response["ok"], false, "{raw}");
            assert_eq!(response["error"]["code"], code, "{raw}: {response}");
        }
        let garbage = reply(&root, "not json");
        assert_eq!(garbage["id"], Value::Null);
        assert_eq!(garbage["error"]["code"], "bad_request");
    }

    #[test]
    fn refuses_binary_and_large_files() {
        let (dir, root) = project();
        std::fs::write(dir.path().join("bin.dat"), [0xff, 0xfe, 0x00]).unwrap();
        let bin = reply(
            &root,
            r#"{"id":"1","tool":"read_file","input":{"path":"bin.dat"}}"#,
        );
        assert_eq!(bin["error"]["code"], "not_text");
        let big = vec![b'a'; (MAX_FILE_BYTES + 1) as usize];
        std::fs::write(dir.path().join("big.txt"), big).unwrap();
        let large = reply(
            &root,
            r#"{"id":"2","tool":"read_file","input":{"path":"big.txt"}}"#,
        );
        assert_eq!(large["error"]["code"], "too_large");
    }
}
