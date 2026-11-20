//! Files of a new, empty game project. Code only: the agent fills it in.
//! The project file's `name` is filled from the project's display name.

/// `(relative path, contents)`. `{{name}}` is replaced by the project name
/// as a JSON string body (already escaped).
pub const TEMPLATE_FILES: &[(&str, &str)] = &[
    (
        "default.project.json",
        r#"{
  "name": "{{name}}",
  "tree": {
    "$className": "DataModel",
    "ServerScriptService": {
      "Server": { "$path": "src/server" }
    },
    "ReplicatedStorage": {
      "Shared": { "$path": "src/shared" }
    },
    "StarterPlayer": {
      "StarterPlayerScripts": {
        "Client": { "$path": "src/client" }
      }
    }
  }
}
"#,
    ),
    (
        "src/server/init.server.luau",
        "-- Server entry point.\nprint(\"Server started\")\n",
    ),
    (
        "src/client/init.client.luau",
        "-- Client entry point.\nprint(\"Client started\")\n",
    ),
    (
        "src/shared/Config.luau",
        "-- Settings shared by the server and the client.\nlocal Config = {}\n\nreturn Config\n",
    ),
    (
        ".gitignore",
        "# Built places\n*.rbxl\n*.rbxlx\nbuild/\n\n# Secrets never go in the repository\n.env\n.env.*\n",
    ),
];

/// The template file contents with the project name filled in.
pub fn render(contents: &str, name: &str) -> String {
    let escaped = serde_json::to_string(name).unwrap_or_default();
    // Drop the surrounding quotes: the template already has them.
    let body = escaped
        .strip_prefix('"')
        .and_then(|s| s.strip_suffix('"'))
        .unwrap_or_default();
    contents.replace("{{name}}", body)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn project_file_is_valid_json_with_the_name() {
        let (_, contents) = TEMPLATE_FILES[0];
        let rendered = render(contents, r#"Fish "Quest" \ 2"#);
        let value: serde_json::Value = serde_json::from_str(&rendered).unwrap();
        assert_eq!(value["name"], r#"Fish "Quest" \ 2"#);
        assert_eq!(value["tree"]["$className"], "DataModel");
    }
}
