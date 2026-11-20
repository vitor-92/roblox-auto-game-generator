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
/// Most entries a folder listing returns.
pub const MAX_LIST_ENTRIES: usize = 1000;
/// Most lines a search returns, and how much of each line.
pub const MAX_SEARCH_RESULTS: usize = 500;
pub const MAX_SEARCH_LINE: usize = 300;
/// Folders a search never enters (besides hidden ones).
const SEARCH_SKIPS: [&str; 5] = ["build", "node_modules", "Packages", "DevPackages", "target"];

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
    /// Lists a folder (`"` is the project).
    ListDir {
        #[serde(default)]
        path: String,
    },
    /// Finds lines containing `query` (plain text, case sensitive).
    SearchText {
        query: String,
        #[serde(default)]
        path: String,
        #[serde(default)]
        max_results: Option<usize>,
    },
    /// Creates a file, or replaces its whole content.
    WriteFile {
        path: String,
        content: String,
    },
    DeleteFile {
        path: String,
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
            root.check_writable(&real, &path)?;
            let (updated, replacements) = apply_edit(&text, &old_text, &new_text, replace_all)?;
            // Write next to the file, then rename: a crash never leaves half a file.
            let temp = real.with_extension("pilotblox-tmp");
            std::fs::write(&temp, updated)
                .map_err(|e| ToolError::new(ErrorCode::Io, e.to_string()))?;
            std::fs::rename(&temp, &real).map_err(|e| {
                let _ = std::fs::remove_file(&temp);
                ToolError::new(ErrorCode::Io, e.to_string())
            })?;
            Ok(json!({ "path": path, "replacements": replacements }))
        }
        ToolCall::ListDir { path } => {
            let dir = root.resolve_dir(&path)?;
            if !dir.is_dir() {
                return Err(ToolError::new(
                    ErrorCode::NotFound,
                    format!("not a folder: {path}"),
                ));
            }
            let mut entries = Vec::new();
            for entry in std::fs::read_dir(&dir)
                .map_err(|e| ToolError::new(ErrorCode::Io, e.to_string()))?
                .flatten()
            {
                let name = entry.file_name().to_string_lossy().into_owned();
                if name == ".git" {
                    continue;
                }
                let Ok(meta) = entry.metadata() else { continue };
                let kind = if meta.is_dir() { "dir" } else { "file" };
                entries.push(json!({ "name": name, "kind": kind, "size": if meta.is_dir() { Value::Null } else { json!(meta.len()) } }));
            }
            entries.sort_by(|a, b| {
                (a["kind"] != "dir", a["name"].as_str())
                    .cmp(&(b["kind"] != "dir", b["name"].as_str()))
            });
            let truncated = entries.len() > MAX_LIST_ENTRIES;
            entries.truncate(MAX_LIST_ENTRIES);
            Ok(json!({ "path": path, "entries": entries, "truncated": truncated }))
        }
        ToolCall::SearchText {
            query,
            path,
            max_results,
        } => {
            if query.is_empty() {
                return Err(ToolError::new(ErrorCode::BadRequest, "query is empty"));
            }
            let start = root.resolve_dir(&path)?;
            let limit = max_results.unwrap_or(100).clamp(1, MAX_SEARCH_RESULTS);
            let mut results = Vec::new();
            let mut truncated = false;
            let mut pending = vec![start];
            'walk: while let Some(dir) = pending.pop() {
                let Ok(read) = std::fs::read_dir(&dir) else {
                    continue;
                };
                let mut entries: Vec<_> = read.flatten().collect();
                entries.sort_by_key(|e| e.file_name());
                for entry in entries {
                    let name = entry.file_name().to_string_lossy().into_owned();
                    let Ok(kind) = entry.file_type() else {
                        continue;
                    };
                    let full = entry.path();
                    if kind.is_dir() {
                        if !name.starts_with('.') && !SEARCH_SKIPS.contains(&name.as_str()) {
                            pending.push(full);
                        }
                        continue;
                    }
                    if !kind.is_file()
                        || entry
                            .metadata()
                            .map(|m| m.len() > MAX_FILE_BYTES)
                            .unwrap_or(true)
                    {
                        continue;
                    }
                    let Ok(text) = std::fs::read_to_string(&full) else {
                        continue;
                    };
                    let shown = full
                        .strip_prefix(root.path())
                        .unwrap_or(&full)
                        .to_string_lossy()
                        .replace('\\', "/");
                    for (number, line) in text.lines().enumerate() {
                        if line.contains(&query) {
                            if results.len() == limit {
                                truncated = true;
                                break 'walk;
                            }
                            let line: String = line.trim().chars().take(MAX_SEARCH_LINE).collect();
                            results
                                .push(json!({ "path": shown, "line": number + 1, "text": line }));
                        }
                    }
                }
            }
            Ok(json!({ "query": query, "results": results, "truncated": truncated }))
        }
        ToolCall::WriteFile { path, content } => {
            if content.len() as u64 > MAX_FILE_BYTES {
                return Err(ToolError::new(
                    ErrorCode::TooLarge,
                    format!(
                        "content has {} bytes; the limit is {MAX_FILE_BYTES}",
                        content.len()
                    ),
                ));
            }
            let target = root.resolve_for_write(&path)?;
            root.check_writable(&target, &path)?;
            if target.is_dir() {
                return Err(ToolError::new(
                    ErrorCode::BadRequest,
                    format!("{path} is a folder"),
                ));
            }
            let created = !target.exists();
            if let Some(parent) = target.parent() {
                std::fs::create_dir_all(parent)
                    .map_err(|e| ToolError::new(ErrorCode::Io, e.to_string()))?;
            }
            let temp = target.with_extension("pilotblox-tmp");
            std::fs::write(&temp, content.as_bytes())
                .map_err(|e| ToolError::new(ErrorCode::Io, e.to_string()))?;
            std::fs::rename(&temp, &target).map_err(|e| {
                let _ = std::fs::remove_file(&temp);
                ToolError::new(ErrorCode::Io, e.to_string())
            })?;
            Ok(json!({ "path": path, "created": created, "bytes": content.len() }))
        }
        ToolCall::DeleteFile { path } => {
            let real = root.resolve_existing(&path)?;
            root.check_writable(&real, &path)?;
            if !real.is_file() {
                return Err(ToolError::new(
                    ErrorCode::BadRequest,
                    format!("{path} is not a file; folders are not deleted"),
                ));
            }
            std::fs::remove_file(&real)
                .map_err(|e| ToolError::new(ErrorCode::Io, e.to_string()))?;
            Ok(json!({ "path": path, "deleted": true }))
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
        assert!(!dir.path().join("src/a.pilotblox-tmp").exists());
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
                r#"{"id":"7","tool":"run_shell","input":{"command":"rm -rf /"}}"#,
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
    fn call(root: &ProjectRoot, tool: &str, input: Value) -> Value {
        reply(
            root,
            &json!({ "id": "t", "tool": tool, "input": input }).to_string(),
        )
    }

    #[test]
    fn lists_folders_without_git() {
        let (_dir, root) = project();
        std::fs::create_dir_all(root.path().join("src/server")).unwrap();
        std::fs::create_dir_all(root.path().join(".git")).unwrap();
        std::fs::write(root.path().join("src/a.luau"), "x").unwrap();
        let top = call(&root, "list_dir", json!({}));
        let names: Vec<&str> = top["output"]["entries"]
            .as_array()
            .unwrap()
            .iter()
            .map(|e| e["name"].as_str().unwrap())
            .collect();
        assert!(
            names.contains(&"src") && !names.contains(&".git"),
            "{names:?}"
        );
        let src = call(&root, "list_dir", json!({ "path": "src" }));
        let entries = src["output"]["entries"].as_array().unwrap();
        assert_eq!(
            (entries[0]["name"].as_str(), entries[0]["kind"].as_str()),
            (Some("server"), Some("dir")),
            "folders first"
        );
        assert_eq!(
            (entries[1]["name"].as_str(), entries[1]["size"].as_u64()),
            (Some("a.luau"), Some(1))
        );
        assert_eq!(
            call(&root, "list_dir", json!({ "path": "../" }))["error"]["code"],
            "invalid_path"
        );
        assert_eq!(
            call(&root, "list_dir", json!({ "path": "src/a.luau" }))["error"]["code"],
            "not_found"
        );
    }

    #[test]
    fn searches_text_skipping_build_and_hidden_folders() {
        let (_dir, root) = project();
        for (path, text) in [
            ("src/a.luau", "local addPoints = 1\nreturn addPoints\n"),
            ("build/x.luau", "addPoints"),
            (".hidden/y.luau", "addPoints"),
            ("src/b.luau", "nothing"),
        ] {
            let full = root.path().join(path);
            std::fs::create_dir_all(full.parent().unwrap()).unwrap();
            std::fs::write(full, text).unwrap();
        }
        let found = call(&root, "search_text", json!({ "query": "addPoints" }));
        let results = found["output"]["results"].as_array().unwrap();
        assert_eq!(results.len(), 2, "{results:?}");
        assert_eq!(
            (results[0]["path"].as_str(), results[0]["line"].as_u64()),
            (Some("src/a.luau"), Some(1))
        );
        let capped = call(
            &root,
            "search_text",
            json!({ "query": "addPoints", "max_results": 1 }),
        );
        assert_eq!(capped["output"]["truncated"], true);
        assert_eq!(
            call(&root, "search_text", json!({ "query": "" }))["error"]["code"],
            "bad_request"
        );
    }

    #[test]
    fn writes_new_and_existing_files_inside_only() {
        let (_dir, root) = project();
        let made = call(
            &root,
            "write_file",
            json!({ "path": "src/new/Deep.luau", "content": "return 1\n" }),
        );
        assert_eq!(made["output"]["created"], true);
        assert_eq!(
            std::fs::read_to_string(root.path().join("src/new/Deep.luau")).unwrap(),
            "return 1\n"
        );
        let again = call(
            &root,
            "write_file",
            json!({ "path": "src/new/Deep.luau", "content": "return 2\n" }),
        );
        assert_eq!(again["output"]["created"], false);
        for bad in ["../escape.luau", ".git/config", "C:/x.luau", "/abs.luau"] {
            let refused = call(&root, "write_file", json!({ "path": bad, "content": "x" }));
            assert_eq!(refused["ok"], false, "{bad}");
        }
        assert_eq!(
            call(
                &root,
                "write_file",
                json!({ "path": "src", "content": "x" })
            )["error"]["code"],
            "bad_request"
        );
        let huge = "x".repeat(MAX_FILE_BYTES as usize + 1);
        assert_eq!(
            call(
                &root,
                "write_file",
                json!({ "path": "big.txt", "content": huge })
            )["error"]["code"],
            "too_large"
        );
    }

    #[test]
    fn deletes_files_but_not_folders() {
        let (_dir, root) = project();
        std::fs::create_dir_all(root.path().join("src")).unwrap();
        std::fs::write(root.path().join("src/old.luau"), "x").unwrap();
        assert_eq!(
            call(&root, "delete_file", json!({ "path": "src/old.luau" }))["output"]["deleted"],
            true
        );
        assert!(!root.path().join("src/old.luau").exists());
        assert_eq!(
            call(&root, "delete_file", json!({ "path": "src" }))["error"]["code"],
            "bad_request"
        );
        assert_eq!(
            call(&root, "delete_file", json!({ "path": "src/old.luau" }))["error"]["code"],
            "not_found"
        );
        assert_eq!(
            call(&root, "delete_file", json!({ "path": "../x" }))["ok"],
            false
        );
    }

    #[cfg(unix)]
    #[test]
    fn writing_through_a_link_that_leaves_is_refused() {
        let (_dir, root) = project();
        let outside = tempfile::TempDir::new().unwrap();
        std::os::unix::fs::symlink(outside.path(), root.path().join("out")).unwrap();
        let refused = call(
            &root,
            "write_file",
            json!({ "path": "out/evil.txt", "content": "x" }),
        );
        assert_eq!(refused["error"]["code"], "outside_project");
        assert!(!outside.path().join("evil.txt").exists());
    }
}
