//! The game's launch screen (F5.5): one place that gathers what the core
//! already does — developer products (F1.5), icon and thumbnails (F1.6) and
//! the copy-and-paste kit for what has no API (F1.7) — read from the
//! project's own files (`page.json`, `products.json`, `questionnaire.*.json`,
//! `pilotblox.json`). Everything sent to Roblox goes through a confirmation of
//! exactly what was shown.

use std::path::PathBuf;

use pilotblox_core::project::ProjectRoot;
use pilotblox_projects::ProjectSettings;
use pilotblox_roblox::{
    CreatorHub, KitItem, PageText, ProductSpec, build_kit, questionnaire_from_files,
};
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};

/// Largest image shown as a preview.
const PREVIEW_LIMIT: u64 = 8 * 1024 * 1024;

/// `page.json` as projects keep it: the page text plus the image files.
#[derive(Debug, Clone, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct PageFile {
    #[serde(flatten)]
    pub text: PageText,
    #[serde(default)]
    pub icon: Option<String>,
    #[serde(default)]
    pub thumbnails: Vec<ThumbnailFile>,
    /// Players per server, if the project sets it.
    #[serde(default)]
    pub server_size: Option<u32>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
pub struct ThumbnailFile {
    pub file: String,
    #[serde(default)]
    pub alt_text: String,
}

#[derive(Debug, Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct PageView {
    pub name: String,
    pub description: String,
    pub languages: Vec<String>,
    pub icon: Option<String>,
    pub thumbnails: Vec<ThumbnailFile>,
}

#[derive(Debug, Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct LaunchOverview {
    pub universe_id: Option<u64>,
    pub place_id: Option<u64>,
    pub products: Option<Vec<ProductSpec>>,
    /// Why the products are not shown: `missing` or `invalid`.
    pub products_problem: Option<String>,
    /// Game passes from `passes.json` (bought once, kept for good).
    pub passes: Option<Vec<pilotblox_roblox::PassSpec>>,
    pub passes_problem: Option<String>,
    pub page: Option<PageView>,
    pub page_problem: Option<String>,
    pub questionnaire_answers: usize,
    /// The copy-and-paste kit, once the ids and the page text exist.
    pub kit: Vec<KitItem>,
}

fn read_json(root: &ProjectRoot, name: &str) -> Result<Option<serde_json::Value>, String> {
    let Ok(path) = root.resolve_existing(name) else {
        return Ok(None);
    };
    let text = std::fs::read_to_string(path).map_err(|e| e.to_string())?;
    serde_json::from_str(text.trim_start_matches('\u{feff}'))
        .map(Some)
        .map_err(|e| e.to_string())
}

/// Reads the project's launch files; a missing or broken file is reported, not an error.
pub fn overview(root: &ProjectRoot) -> LaunchOverview {
    let settings = ProjectSettings::load(root.path()).unwrap_or_default();

    let (products, products_problem) = match read_json(root, "products.json") {
        Ok(None) => (None, Some("missing".to_owned())),
        Err(_) => (None, Some("invalid".to_owned())),
        Ok(Some(value)) => match serde_json::from_value::<Vec<ProductSpec>>(value) {
            Ok(list) if pilotblox_roblox::validate_catalog(&list).is_ok() => (Some(list), None),
            _ => (None, Some("invalid".to_owned())),
        },
    };

    let (passes, passes_problem) = match read_json(root, "passes.json") {
        Ok(None) => (None, Some("missing".to_owned())),
        Err(_) => (None, Some("invalid".to_owned())),
        Ok(Some(value)) => match serde_json::from_value::<Vec<pilotblox_roblox::PassSpec>>(value) {
            Ok(list) if pilotblox_roblox::validate_passes(&list).is_ok() => (Some(list), None),
            _ => (None, Some("invalid".to_owned())),
        },
    };

    let page_file = match read_json(root, "page.json") {
        Ok(None) => Err("missing"),
        Err(_) => Err("invalid"),
        Ok(Some(value)) => serde_json::from_value::<PageFile>(value).map_err(|_| "invalid"),
    };

    let questionnaire = match (
        read_json(root, "questionnaire.questions.json"),
        read_json(root, "questionnaire.answers.json"),
    ) {
        (Ok(Some(questions)), Ok(Some(answers))) => questionnaire_from_files(&questions, &answers),
        _ => Vec::new(),
    };

    let kit = match (&page_file, settings.universe_id, settings.place_id) {
        (Ok(page), Some(universe_id), Some(place_id)) => build_kit(
            &CreatorHub {
                universe_id,
                place_id,
            },
            &page.text,
            &questionnaire,
            page.server_size,
        ),
        _ => Vec::new(),
    };

    let (page, page_problem) = match page_file {
        Ok(page) => (
            Some(PageView {
                name: page.text.name,
                description: page.text.description,
                languages: page
                    .text
                    .translations
                    .iter()
                    .map(|t| t.language_code.clone())
                    .collect(),
                icon: page.icon,
                thumbnails: page.thumbnails,
            }),
            None,
        ),
        Err(problem) => (None, Some(problem.to_owned())),
    };

    LaunchOverview {
        universe_id: settings.universe_id,
        place_id: settings.place_id,
        products,
        products_problem,
        passes,
        passes_problem,
        page,
        page_problem,
        questionnaire_answers: questionnaire.len(),
        kit,
    }
}

/// The page text of `page.json` (name, description, translations).
/// The players per server `page.json` asks for, if any.
pub fn page_server_size(root: &ProjectRoot) -> Result<Option<u32>, String> {
    let value =
        read_json(root, "page.json")?.ok_or_else(|| "the project has no page.json".to_owned())?;
    let page: PageFile = serde_json::from_value(value).map_err(|e| format!("page.json: {e}"))?;
    Ok(page.server_size)
}

pub fn page_text(root: &ProjectRoot) -> Result<PageText, String> {
    let value =
        read_json(root, "page.json")?.ok_or_else(|| "the project has no page.json".to_owned())?;
    let page: PageFile = serde_json::from_value(value).map_err(|e| format!("page.json: {e}"))?;
    Ok(page.text)
}

/// The icon (if any) and the thumbnails with their alt text, as files inside the project.
pub type PageImageFiles = (Option<PathBuf>, Vec<(PathBuf, String)>);

/// The page's icon and thumbnails as files inside the project.
pub fn page_images(root: &ProjectRoot) -> Result<PageImageFiles, String> {
    let value =
        read_json(root, "page.json")?.ok_or_else(|| "the project has no page.json".to_owned())?;
    let page: PageFile = serde_json::from_value(value).map_err(|e| format!("page.json: {e}"))?;
    let inside = |file: &str| {
        root.resolve_existing(file)
            .map_err(|_| format!("{file} is not a file inside the project"))
    };
    let icon = page.icon.as_deref().map(inside).transpose()?;
    let thumbnails = page
        .thumbnails
        .iter()
        .map(|t| inside(&t.file).map(|path| (path, t.alt_text.clone())))
        .collect::<Result<Vec<_>, _>>()?;
    Ok((icon, thumbnails))
}

/// An image of the project as a `data:` URL for the preview (PNG or JPEG only).
pub fn image_data_url(root: &ProjectRoot, file: &str) -> Result<String, &'static str> {
    let path = root.resolve_existing(file).map_err(|_| "not_found")?;
    let size = std::fs::metadata(&path).map_err(|_| "not_found")?.len();
    if size > PREVIEW_LIMIT {
        return Err("too_large");
    }
    let bytes = std::fs::read(&path).map_err(|_| "not_found")?;
    let mime = if bytes.starts_with(&[0x89, b'P', b'N', b'G']) {
        "image/png"
    } else if bytes.starts_with(&[0xff, 0xd8, 0xff]) {
        "image/jpeg"
    } else {
        return Err("not_image");
    };
    Ok(format!("data:{mime};base64,{}", base64(&bytes)))
}

fn base64(bytes: &[u8]) -> String {
    const ALPHABET: &[u8; 64] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    let mut out = String::with_capacity(bytes.len().div_ceil(3) * 4);
    for chunk in bytes.chunks(3) {
        let n = chunk
            .iter()
            .enumerate()
            .fold(0u32, |acc, (i, b)| acc | (u32::from(*b) << (16 - 8 * i)));
        for i in 0..4 {
            if i <= chunk.len() {
                out.push(char::from(ALPHABET[((n >> (18 - 6 * i)) & 63) as usize]));
            } else {
                out.push('=');
            }
        }
    }
    out
}

/// What the creator saw for the products to create: names and prices, hashed.
/// The apply step re-plans and refuses if this changed in between.
/// The confirmation's token for creating exactly these passes on this experience.
pub fn passes_token(universe_id: u64, create: &[pilotblox_roblox::PassSpec]) -> String {
    let mut hash = Sha256::new();
    hash.update(format!("passes:{universe_id}"));
    for p in create {
        hash.update(format!("\n{}={}@{}", p.key, p.name, p.price));
    }
    hash.finalize().iter().map(|b| format!("{b:02x}")).collect()
}

pub fn plan_token(universe_id: u64, create: &[ProductSpec]) -> String {
    let mut hash = Sha256::new();
    hash.update(universe_id.to_string());
    for p in create {
        hash.update(format!("\n{}={}@{}", p.key, p.name, p.price));
    }
    hash.finalize().iter().map(|b| format!("{b:02x}")).collect()
}

/// Creator Hub pages the launch kit links to: https, Roblox's Creator Hub, one experience.
/// Creator Hub and Roblox pages the setup guides open, besides an experience's own pages.
const GUIDE_PAGES: [&str; 4] = [
    "https://create.roblox.com/dashboard/creations",
    "https://create.roblox.com/dashboard/credentials",
    "https://create.roblox.com/docs/studio/setup",
    "https://www.roblox.com/create",
];

pub fn creator_hub_url_ok(url: &str) -> bool {
    if GUIDE_PAGES.contains(&url) {
        return true;
    }
    let Some(rest) = url.strip_prefix("https://create.roblox.com/dashboard/creations/experiences/")
    else {
        return false;
    };
    let id_end = rest.find('/').unwrap_or(rest.len());
    let (id, tail) = rest.split_at(id_end);
    !id.is_empty()
        && id.bytes().all(|b| b.is_ascii_digit())
        && tail
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || b == b'/' || b == b'-' || b == b'_')
}

/// One picture of the game's gallery: an image straight in `assets/`.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct GalleryImage {
    pub file: String,
    pub width: Option<u32>,
    pub height: Option<u32>,
    /// `icon` for a square picture, `thumbnail` for a wide one.
    pub kind: &'static str,
    /// Seconds since 1970, to show the newest first.
    pub modified: u64,
}

fn image_file(name: &str) -> bool {
    let lower = name.to_ascii_lowercase();
    lower.ends_with(".png") || lower.ends_with(".jpg") || lower.ends_with(".jpeg")
}

/// Width and height from a PNG's header.
fn png_size(head: &[u8]) -> Option<(u32, u32)> {
    if head.len() < 24 || !head.starts_with(b"\x89PNG\r\n\x1a\n") {
        return None;
    }
    let width = u32::from_be_bytes(head[16..20].try_into().ok()?);
    let height = u32::from_be_bytes(head[20..24].try_into().ok()?);
    Some((width, height))
}

/// The images in `assets/` (not in subfolders), newest first.
pub fn gallery(root: &ProjectRoot) -> Vec<GalleryImage> {
    use std::io::Read as _;
    let Ok(entries) = std::fs::read_dir(root.path().join("assets")) else {
        return Vec::new();
    };
    let mut images: Vec<GalleryImage> = entries
        .flatten()
        .filter_map(|entry| {
            let name = entry.file_name().to_string_lossy().into_owned();
            let meta = entry.metadata().ok()?;
            if !meta.is_file() || !image_file(&name) {
                return None;
            }
            let mut head = [0u8; 24];
            let read = std::fs::File::open(entry.path())
                .and_then(|mut f| f.read(&mut head))
                .unwrap_or(0);
            let size = png_size(&head[..read]);
            let square = match size {
                Some((w, h)) => w.abs_diff(h) <= w.max(h) / 20,
                None => name.to_ascii_lowercase().starts_with("icon"),
            };
            let modified = meta
                .modified()
                .ok()
                .and_then(|t| t.duration_since(std::time::UNIX_EPOCH).ok())
                .map(|d| d.as_secs())
                .unwrap_or(0);
            Some(GalleryImage {
                file: format!("assets/{name}"),
                width: size.map(|s| s.0),
                height: size.map(|s| s.1),
                kind: if square { "icon" } else { "thumbnail" },
                modified,
            })
        })
        .collect();
    images.sort_by(|a, b| b.modified.cmp(&a.modified).then(a.file.cmp(&b.file)));
    images
}

/// Deletes one gallery image (straight in `assets/`, an image file). The
/// interface takes it out of `page.json` first.
pub fn delete_image(root: &ProjectRoot, file: &str) -> Result<(), &'static str> {
    let Some(name) = file.strip_prefix("assets/") else {
        return Err("invalid_path");
    };
    if name.is_empty() || name.contains(['/', '\\']) || !image_file(name) {
        return Err("invalid_path");
    }
    let path = root.resolve_existing(file).map_err(|_| "not_found")?;
    std::fs::remove_file(path).map_err(|_| "delete_failed")
}

#[cfg(test)]
mod tests {
    use super::*;

    fn project(files: &[(&str, &str)]) -> (tempfile::TempDir, ProjectRoot) {
        let dir = tempfile::TempDir::new().unwrap();
        for (name, body) in files {
            let path = dir.path().join(name);
            std::fs::create_dir_all(path.parent().unwrap()).unwrap();
            std::fs::write(path, body).unwrap();
        }
        let root = ProjectRoot::new(dir.path()).unwrap();
        (dir, root)
    }

    const PAGE: &str = r#"{ "name": "Fish Quest", "description": "Catch fish.", "translations": [{ "languageCode": "pt", "name": "Pesca", "description": "Pesque." }], "icon": "assets/icon.png", "thumbnails": [{ "file": "assets/t1.png", "altText": "A fish" }] }"#;

    fn png(width: u32, height: u32) -> Vec<u8> {
        let mut bytes = b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR".to_vec();
        bytes.extend_from_slice(&width.to_be_bytes());
        bytes.extend_from_slice(&height.to_be_bytes());
        bytes.extend_from_slice(&[8, 6, 0, 0, 0]);
        bytes
    }

    #[test]
    fn gallery_lists_assets_images_by_shape_and_deletes_only_them() {
        let (dir, root) = project(&[
            ("assets/notes.txt", "x"),
            ("assets/sub/deep.png", "x"),
            ("page.json", PAGE),
        ]);
        std::fs::write(dir.path().join("assets/icon-2.png"), png(512, 512)).unwrap();
        std::fs::write(dir.path().join("assets/thumbnail-1.png"), png(1536, 864)).unwrap();
        let mut files: Vec<(String, &str)> = gallery(&root)
            .into_iter()
            .map(|g| (g.file, g.kind))
            .collect();
        files.sort();
        assert_eq!(
            files,
            vec![
                ("assets/icon-2.png".to_owned(), "icon"),
                ("assets/thumbnail-1.png".to_owned(), "thumbnail")
            ]
        );

        for bad in [
            "page.json",
            "assets/notes.txt",
            "assets/sub/deep.png",
            "assets/../page.json",
            "src/x.png",
        ] {
            assert!(delete_image(&root, bad).is_err(), "{bad}");
        }
        delete_image(&root, "assets/icon-2.png").unwrap();
        assert!(!dir.path().join("assets/icon-2.png").exists());
        assert_eq!(delete_image(&root, "assets/icon-2.png"), Err("not_found"));
    }

    #[test]
    fn overview_reads_the_project_files_and_builds_the_kit() {
        let (_dir, root) = project(&[
            ("pilotblox.json", r#"{ "universeId": 111, "placeId": 222 }"#),
            ("page.json", PAGE),
            (
                "products.json",
                r#"[{ "key": "Pearls100", "name": "100 Pearls", "price": 49 }]"#,
            ),
            ("questionnaire.questions.json", "[]"),
            ("questionnaire.answers.json", "{}"),
        ]);
        let view = overview(&root);
        assert_eq!((view.universe_id, view.place_id), (Some(111), Some(222)));
        assert_eq!(view.products.as_ref().map(Vec::len), Some(1));
        let page = view.page.unwrap();
        assert_eq!(page.languages, vec!["pt"]);
        assert_eq!(page.thumbnails[0].alt_text, "A fish");
        let ids: Vec<&str> = view.kit.iter().map(|k| k.id.as_str()).collect();
        assert_eq!(
            ids,
            vec!["name", "description", "translation:pt", "go_public"]
        );
        assert!(view.kit[0].link.contains("/experiences/111/"));
    }

    #[test]
    fn missing_and_broken_files_are_reported() {
        let (_dir, root) = project(&[
            ("page.json", "{ not json"),
            (
                "products.json",
                r#"[{ "key": "", "name": "x", "price": 0 }]"#,
            ),
        ]);
        let view = overview(&root);
        assert_eq!(view.page_problem.as_deref(), Some("invalid"));
        assert_eq!(view.products_problem.as_deref(), Some("invalid"));
        assert!(view.kit.is_empty());
        let (_dir, empty) = project(&[]);
        let view = overview(&empty);
        assert_eq!(view.page_problem.as_deref(), Some("missing"));
        assert_eq!(view.products_problem.as_deref(), Some("missing"));
    }

    #[test]
    fn images_stay_inside_the_project_and_previews_are_images_only() {
        let png = "\u{89}PNG";
        let (_dir, root) = project(&[
            ("page.json", PAGE),
            ("assets/icon.png", png),
            ("assets/t1.png", png),
            ("notes.txt", "hello"),
        ]);
        let (icon, thumbs) = page_images(&root).unwrap();
        assert!(icon.unwrap().ends_with("icon.png"));
        assert_eq!(thumbs.len(), 1);
        let (_dir2, escape) = project(&[(
            "page.json",
            r#"{ "name": "a", "description": "b", "icon": "../outside.png" }"#,
        )]);
        assert!(page_images(&escape).is_err());

        let (_dir3, real) = project(&[("notes.txt", "hello")]);
        std::fs::write(real.path().join("a.png"), [0x89, b'P', b'N', b'G', 1, 2]).unwrap();
        assert_eq!(
            image_data_url(&real, "a.png").unwrap(),
            "data:image/png;base64,iVBORwEC"
        );
        assert_eq!(image_data_url(&real, "notes.txt"), Err("not_image"));
        assert_eq!(image_data_url(&real, "../x.png"), Err("not_found"));
    }

    #[test]
    fn plan_tokens_change_with_what_is_created() {
        let a = vec![ProductSpec {
            key: "P".into(),
            name: "Pearls".into(),
            price: 49,
            description: String::new(),
        }];
        let mut b = a.clone();
        b[0].price = 99;
        assert_eq!(plan_token(1, &a), plan_token(1, &a));
        assert_ne!(plan_token(1, &a), plan_token(1, &b));
        assert_ne!(plan_token(1, &a), plan_token(2, &a));
    }

    #[test]
    fn creator_hub_links() {
        assert!(creator_hub_url_ok(
            "https://create.roblox.com/dashboard/creations/experiences/111/configure"
        ));
        assert!(creator_hub_url_ok(
            "https://create.roblox.com/dashboard/creations/experiences/111/places/222/configure"
        ));
        assert!(!creator_hub_url_ok(
            "https://create.roblox.com/dashboard/creations/experiences/abc/configure"
        ));
        assert!(!creator_hub_url_ok(
            "https://evil.test/dashboard/creations/experiences/111/configure"
        ));
        assert!(!creator_hub_url_ok(
            "https://create.roblox.com/dashboard/creations/experiences/111/x?y=\"&calc"
        ));
        assert_eq!(base64(b"hi!"), "aGkh");
        assert_eq!(base64(b"h"), "aA==");
    }
}
