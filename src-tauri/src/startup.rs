use crate::{storage, HotkeyRegistrationError};
use anyhow::Context;
use std::sync::{Arc, Mutex};
use tauri::Manager;

pub(crate) fn build(
    builder: tauri::Builder<tauri::Wry>,
    context: tauri::Context,
) -> anyhow::Result<tauri::App> {
    let app = builder.build(context)?;
    // Tauri creates configured WebViews before calling the user setup hook.
    // Prepare every state read by the first renderer here, before App::run.
    let directory = data_dir(app.handle())?;
    if voice_home().is_some() {
        let settings = directory.join("settings.json");
        if !settings.exists() {
            let saved = std::fs::read(directory.join("settings.last-good"))?;
            anyhow::ensure!(serde_json::from_slice::<serde_json::Value>(&saved)?["app_config"].is_object(), "Missing voice settings");
            std::fs::write(&settings, saved)?;
        }
    }
    std::fs::create_dir_all(&directory)?;
    let database = directory.join("opentypeless.db");
    let config = storage::ConfigManager::new(app.handle().clone());
    tauri::async_runtime::block_on(config.load())
        .context("Failed to initialize startup settings")?;
    let history = storage::HistoryStore::new(database.clone())
        .context("Failed to initialize startup history")?;
    let dictionary = storage::DictionaryStore::new(database)
        .context("Failed to initialize startup dictionary")?;

    app.manage(config);
    app.manage(history);
    app.manage(dictionary);
    app.manage(HotkeyRegistrationError(Arc::new(Mutex::new(None))));
    Ok(app)
}

// The managed distribution lives outside Windows package-specific AppData redirects.
pub(crate) fn voice_home() -> Option<std::path::PathBuf> {
    static HOME: std::sync::OnceLock<Option<std::path::PathBuf>> = std::sync::OnceLock::new();
    HOME.get_or_init(|| {
        let exe = std::env::current_exe().ok()?;
        let client = exe.parent()?;
        if !cfg!(windows) || client.file_name()? != "client" || client.parent()?.file_name()? != "OpenTypeless" { return None; }
        Some(client.parent()?.to_owned())
    }).clone()
}
pub(crate) fn data_dir<R: tauri::Runtime>(app: &tauri::AppHandle<R>) -> tauri::Result<std::path::PathBuf> {
    match voice_home() { Some(p) => Ok(p.join("data")), None => app.path().app_data_dir() }
}
pub(crate) fn settings() -> std::path::PathBuf {
    voice_home().map(|p| p.join("data/settings.json")).unwrap_or_else(|| "settings.json".into())
}
#[cfg(windows)]
pub(crate) fn start_voice() {
    use std::os::windows::process::CommandExt;
    let Some(home) = voice_home() else {return};
    std::thread::spawn(move || loop {
        let child = std::process::Command::new(home.join("runtime/pythonw.exe"))
            .args(["-I", "launcher.pyw", "watch"]).arg(std::process::id().to_string())
            .current_dir(&home).creation_flags(0x08000000).status();
        if matches!(child, Ok(status) if status.success()) {break;}
        let _ = std::fs::write(home.join("voice.status"), "error");
        std::thread::sleep(std::time::Duration::from_secs(5));
    });
}
