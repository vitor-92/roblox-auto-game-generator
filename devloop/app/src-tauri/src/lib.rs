use devloop_core::CoreInfo;

/// Name and version of the Rust core, for the app's About line.
#[tauri::command]
fn core_info() -> CoreInfo {
    devloop_core::info()
}

#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    tauri::Builder::default()
        .invoke_handler(tauri::generate_handler![core_info])
        .run(tauri::generate_context!())
        .expect("error while running the DevLoop app");
}
