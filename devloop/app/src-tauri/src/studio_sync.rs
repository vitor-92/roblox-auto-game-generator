//! Copies the project's scripts into the game open in Roblox Studio before a
//! play test, so Play runs the code on disk and not the last version sent to
//! Roblox. It follows Rojo's file rules for the folders `default.project.json`
//! maps (`$path`): `x.server.luau` is a Script, `x.client.luau` a LocalScript,
//! `x.luau` a ModuleScript, a folder with `init.server.luau`, `init.client.luau`
//! or `init.luau` becomes that script with the other files inside, and any other
//! folder a Folder. Only scripts and folders are touched; the map, parts and
//! everything else in the place stay as they are.

use std::path::Path;

use serde::Serialize;
use serde_json::Value;

/// One script or folder to put in the place.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct Node {
    pub name: String,
    pub class: &'static str,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub source: Option<String>,
    pub children: Vec<Node>,
}

/// A mapped folder and where it goes: services and containers from the root of the place.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct Mount {
    pub path: Vec<String>,
    pub node: Node,
}

/// Script files the project has, at most this many bytes in all (Studio's MCP call has a size limit).
const MAX_TOTAL: usize = 4_000_000;

fn script_kind(file: &str) -> Option<(&str, &'static str)> {
    for ext in [".luau", ".lua"] {
        let Some(stem) = file.strip_suffix(ext) else {
            continue;
        };
        return Some(if let Some(name) = stem.strip_suffix(".server") {
            (name, "Script")
        } else if let Some(name) = stem.strip_suffix(".client") {
            (name, "LocalScript")
        } else {
            (stem, "ModuleScript")
        });
    }
    None
}

fn read_dir_node(name: &str, dir: &Path, total: &mut usize) -> Result<Node, String> {
    let mut entries: Vec<_> = std::fs::read_dir(dir)
        .map_err(|e| format!("{}: {e}", dir.display()))?
        .filter_map(Result::ok)
        .collect();
    entries.sort_by_key(|e| e.file_name());
    let mut node = Node {
        name: name.to_owned(),
        class: "Folder",
        source: None,
        children: Vec::new(),
    };
    for entry in entries {
        let file_name = entry.file_name().to_string_lossy().into_owned();
        let path = entry.path();
        if path.is_dir() {
            node.children.push(read_dir_node(&file_name, &path, total)?);
            continue;
        }
        let Some((stem, class)) = script_kind(&file_name) else {
            continue;
        };
        let source =
            std::fs::read_to_string(&path).map_err(|e| format!("{}: {e}", path.display()))?;
        *total += source.len();
        if *total > MAX_TOTAL {
            return Err("the project's scripts are too big to copy into Studio".to_owned());
        }
        if stem == "init" {
            node.class = class;
            node.source = Some(source);
        } else {
            node.children.push(Node {
                name: stem.to_owned(),
                class,
                source: Some(source),
                children: Vec::new(),
            });
        }
    }
    Ok(node)
}

fn walk(
    tree: &Value,
    at: &mut Vec<String>,
    root: &Path,
    total: &mut usize,
    out: &mut Vec<Mount>,
) -> Result<(), String> {
    let Some(map) = tree.as_object() else {
        return Ok(());
    };
    if let Some(rel) = map.get("$path").and_then(Value::as_str) {
        let Some((name, parents)) = at.split_last() else {
            return Err("the project maps a folder onto the whole place".to_owned());
        };
        let dir = root.join(rel);
        // Only folders inside the project; a mapped single file or a missing folder is left alone.
        if dir.is_dir()
            && dir
                .canonicalize()
                .ok()
                .is_some_and(|d| root.canonicalize().is_ok_and(|r| d.starts_with(r)))
        {
            out.push(Mount {
                path: parents.to_vec(),
                node: read_dir_node(name, &dir, total)?,
            });
        }
    }
    for (key, child) in map {
        if key.starts_with('$') {
            continue;
        }
        at.push(key.clone());
        walk(child, at, root, total, out)?;
        at.pop();
    }
    Ok(())
}

/// The scripts of the project at `root`, by where they go in the place.
pub fn collect(root: &Path) -> Result<Vec<Mount>, String> {
    let text = std::fs::read_to_string(root.join("default.project.json"))
        .map_err(|e| format!("default.project.json: {e}"))?;
    let project: Value =
        serde_json::from_str(&text).map_err(|e| format!("default.project.json: {e}"))?;
    let mut out = Vec::new();
    let mut total = 0;
    walk(
        project.get("tree").unwrap_or(&Value::Null),
        &mut Vec::new(),
        root,
        &mut total,
        &mut out,
    )?;
    Ok(out)
}

/// A Luau long string that holds `text` as is.
fn long_string(text: &str) -> String {
    // The closing bracket counts too: text ending in "]" would close "]]" one character early.
    let probe = format!("{text}]");
    let mut level = 0;
    while probe.contains(&format!("]{}]", "=".repeat(level))) {
        level += 1;
    }
    let eq = "=".repeat(level);
    format!("[{eq}[{text}]{eq}]")
}

const APPLY: &str = r#"
local HttpService = game:GetService("HttpService")
local ScriptEditorService = game:GetService("ScriptEditorService")
local CODE = { Script = true, LocalScript = true, ModuleScript = true, Folder = true }
local written = 0
local function setSource(inst, source)
	if not pcall(function() inst.Source = source end) then
		ScriptEditorService:UpdateSourceAsync(inst, function() return source end)
	end
	written += 1
end
local function apply(parent, node)
	local inst = parent:FindFirstChild(node.name)
	if inst and inst.ClassName ~= node.class then
		inst:Destroy()
		inst = nil
	end
	local fresh = inst == nil
	if fresh then
		inst = Instance.new(node.class)
		inst.Name = node.name
	end
	if node.source then setSource(inst, node.source) end
	local keep = {}
	for _, child in ipairs(node.children) do
		keep[child.name] = true
		apply(inst, child)
	end
	for _, old in ipairs(inst:GetChildren()) do
		if CODE[old.ClassName] and not keep[old.Name] then old:Destroy() end
	end
	if fresh then inst.Parent = parent end
end
for _, mount in ipairs(HttpService:JSONDecode(SPEC)) do
	local parent = game
	for i, name in ipairs(mount.path) do
		local found = if i == 1 then game:GetService(name) else parent:FindFirstChild(name)
		if not found then
			found = Instance.new("Folder")
			found.Name = name
			found.Parent = parent
		end
		parent = found
	end
	apply(parent, mount.node)
end
return "synced " .. written .. " scripts"
"#;

/// The Luau that puts these scripts in the place open in Studio (run in the Edit data model).
pub fn apply_code(mounts: &[Mount]) -> String {
    let spec = serde_json::to_string(mounts).unwrap_or_else(|_| "[]".to_owned());
    format!("local SPEC = {}\n{APPLY}", long_string(&spec))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn follows_rojo_file_rules() {
        let dir = tempfile::TempDir::new().unwrap();
        let root = dir.path();
        std::fs::write(
            root.join("default.project.json"),
            r#"{"name":"g","tree":{"$className":"DataModel","ServerScriptService":{"Server":{"$path":"src/server"}},"ReplicatedStorage":{"Shared":{"$path":"src/shared"}},"Workspace":{"Missing":{"$path":"src/none"}}}}"#,
        )
        .unwrap();
        std::fs::create_dir_all(root.join("src/server")).unwrap();
        std::fs::create_dir_all(root.join("src/shared/Rules")).unwrap();
        std::fs::write(root.join("src/server/init.server.luau"), "print('main')").unwrap();
        std::fs::write(root.join("src/server/Shop.luau"), "return {}").unwrap();
        std::fs::write(root.join("src/server/notes.md"), "skip").unwrap();
        std::fs::write(root.join("src/shared/Rules/Catch.luau"), "return 1").unwrap();
        std::fs::write(root.join("src/shared/Hud.client.lua"), "--").unwrap();
        let mounts = collect(root).unwrap();
        assert_eq!(mounts.len(), 2);
        let server = mounts.iter().find(|m| m.node.name == "Server").unwrap();
        assert_eq!(server.path, ["ServerScriptService"]);
        assert_eq!(server.node.class, "Script");
        assert_eq!(server.node.source.as_deref(), Some("print('main')"));
        assert_eq!(server.node.children.len(), 1);
        assert_eq!(server.node.children[0].class, "ModuleScript");
        let shared = mounts.iter().find(|m| m.node.name == "Shared").unwrap();
        assert_eq!(shared.node.class, "Folder");
        let kinds: Vec<_> = shared
            .node
            .children
            .iter()
            .map(|c| (c.name.as_str(), c.class))
            .collect();
        assert_eq!(kinds, [("Hud", "LocalScript"), ("Rules", "Folder")]);
    }

    #[test]
    fn the_long_string_never_closes_early() {
        assert_eq!(long_string("a"), "[[a]]");
        assert_eq!(long_string("x]]y"), "[=[x]]y]=]");
        assert_eq!(long_string("x]]y]=]"), "[==[x]]y]=]]==]");
        let code = apply_code(&[]);
        assert!(code.starts_with("local SPEC = [=[[]]=]"));
        assert_eq!(long_string("a]"), "[=[a]]=]");
        assert!(code.contains("UpdateSourceAsync"));
    }
}
