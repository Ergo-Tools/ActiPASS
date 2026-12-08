//! Whether files exist: the diary and calibration file chosen for a batch may come from the
//! project's "last used" settings, written on another PC or before the file was moved.
//!
//! SPDX-License-Identifier: GPL-3.0-or-later

use std::path::Path;

/// For each path: true if it is an existing file (false for folders, empty or missing paths).
#[tauri::command]
pub fn files_exist(paths: Vec<String>) -> Vec<bool> {
    paths.iter().map(|p| !p.is_empty() && Path::new(p).is_file()).collect()
}
