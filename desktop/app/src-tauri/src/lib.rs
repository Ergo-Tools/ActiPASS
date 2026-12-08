// SPDX-License-Identifier: GPL-3.0-or-later

mod engine;
mod files;
mod mail;
mod qc;

use engine::Engine;
use tauri::{Manager, RunEvent};

#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    let app = tauri::Builder::default()
        .plugin(tauri_plugin_dialog::init())
        .plugin(tauri_plugin_opener::init())
        .manage(Engine::default())
        .invoke_handler(tauri::generate_handler![
            engine::engine_start,
            engine::engine_stop,
            engine::engine_status,
            engine::engine_request,
            engine::engine_info,
            qc::qc_images,
            files::files_exist,
            mail::mail_with_attachment,
        ])
        .setup(|app| {
            // title bar as in the classic app: "Actipass 2026.12.7 Beta" (app version 2026.12.7-beta)
            if let Some(w) = app.get_webview_window("main") {
                let dev = if cfg!(debug_assertions) { " (development build)" } else { "" };
                let version = title_version(&app.package_info().version.to_string());
                let _ = w.set_title(&format!("Actipass {version}{dev}"));
            }
            Ok(())
        })
        .build(tauri::generate_context!())
        .expect("error while building tauri application");

    app.run(|handle, event| {
        if let RunEvent::Exit = event {
            // ask the engine to stop and end a MATLAB started by the app
            let engine = handle.state::<Engine>().inner().clone();
            let handle = handle.clone();
            tauri::async_runtime::block_on(async move { engine.stop(&handle).await });
        }
    });
}

/// The app version for the title bar: the pre-release suffix as a capitalised word
/// ("2026.12.7-beta" -> "2026.12.7 Beta"); a version without a suffix is unchanged.
fn title_version(version: &str) -> String {
    match version.split_once('-') {
        Some((v, pre)) if !pre.is_empty() => {
            let mut c = pre.chars();
            let first = c.next().map(|f| f.to_uppercase().collect::<String>()).unwrap_or_default();
            format!("{v} {first}{}", c.as_str())
        }
        _ => version.to_string(),
    }
}

#[cfg(test)]
mod tests {
    use super::title_version;

    #[test]
    fn title_version_capitalises_the_suffix() {
        assert_eq!(title_version("2026.12.7-beta"), "2026.12.7 Beta");
        assert_eq!(title_version("2026.12.7-alpha"), "2026.12.7 Alpha");
        assert_eq!(title_version("2026.12.7"), "2026.12.7");
    }
}
