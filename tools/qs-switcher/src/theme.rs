use serde::{Deserialize, Serialize};
use std::env;
use std::fs;
use std::path::{Path, PathBuf};
use std::time::SystemTime;

#[derive(Debug, Clone, Serialize, PartialEq)]
pub struct ThemeColors {
    #[serde(rename = "glassAlpha")]
    pub glass_alpha: f64,
    pub base: String,
    pub text: String,
    pub subtext0: String,
    pub subtext1: String,
    pub surface1: String,
    pub blue: String,
}

impl Default for ThemeColors {
    fn default() -> Self {
        Self {
            glass_alpha: 0.70,
            base: "#1e1e2e".to_string(),
            text: "#cdd6f4".to_string(),
            subtext0: "#a6adc8".to_string(),
            subtext1: "#bac2de".to_string(),
            surface1: "#45475a".to_string(),
            blue: "#89b4fa".to_string(),
        }
    }
}

#[derive(Debug, Default, Deserialize)]
struct PartialThemeColors {
    #[serde(rename = "glassAlpha")]
    glass_alpha: Option<f64>,
    base: Option<String>,
    text: Option<String>,
    subtext0: Option<String>,
    subtext1: Option<String>,
    surface1: Option<String>,
    blue: Option<String>,
}

fn file_mtime(path: &Path) -> Option<SystemTime> {
    fs::metadata(path).and_then(|m| m.modified()).ok()
}

fn merge_theme(partial: PartialThemeColors) -> ThemeColors {
    let mut colors = ThemeColors::default();
    if let Some(a) = partial.glass_alpha {
        colors.glass_alpha = a;
    }
    if let Some(v) = partial.base.filter(|s| !s.is_empty()) {
        colors.base = v;
    }
    if let Some(v) = partial.text.filter(|s| !s.is_empty()) {
        colors.text = v;
    }
    if let Some(v) = partial.subtext0.filter(|s| !s.is_empty()) {
        colors.subtext0 = v;
    }
    if let Some(v) = partial.subtext1.filter(|s| !s.is_empty()) {
        colors.subtext1 = v;
    }
    if let Some(v) = partial.surface1.filter(|s| !s.is_empty()) {
        colors.surface1 = v;
    }
    if let Some(v) = partial.blue.filter(|s| !s.is_empty()) {
        colors.blue = v;
    }
    colors
}

pub struct ThemeCache {
    home: PathBuf,
    last_mode_mtime: Option<SystemTime>,
    last_file_mtime: Option<SystemTime>,
    last_mode: String,
    colors: ThemeColors,
}

impl Default for ThemeCache {
    fn default() -> Self {
        let home = env::var_os("HOME")
            .map(PathBuf::from)
            .unwrap_or_else(|| PathBuf::from("."));
        Self {
            home,
            last_mode_mtime: None,
            last_file_mtime: None,
            last_mode: String::new(),
            colors: ThemeColors::default(),
        }
    }
}

impl ThemeCache {
    fn mode_path(&self) -> PathBuf {
        self.home.join(".local/state/quickshell/theme_mode")
    }

    fn colors_path(&self, mode: &str) -> PathBuf {
        let qs_dir = self.home.join(".config/hypr/scripts/quickshell");
        match mode {
            "dark" => qs_dir.join("themes/dark.json"),
            "light" => qs_dir.join("themes/light.json"),
            _ => qs_dir.join("qs_colors.json"),
        }
    }

    pub fn get(&mut self) -> ThemeColors {
        let mode_path = self.mode_path();
        let mode_mtime = file_mtime(&mode_path);
        let mode = if mode_mtime != self.last_mode_mtime || self.last_mode.is_empty() {
            let raw = fs::read_to_string(&mode_path).unwrap_or_default();
            match raw.trim() {
                "dark" => "dark".to_string(),
                "light" => "light".to_string(),
                _ => "wallpaper".to_string(),
            }
        } else {
            self.last_mode.clone()
        };

        let colors_path = self.colors_path(&mode);
        let colors_mtime = file_mtime(&colors_path);

        if mode == self.last_mode
            && mode_mtime == self.last_mode_mtime
            && colors_mtime == self.last_file_mtime
            && self.last_file_mtime.is_some()
        {
            return self.colors.clone();
        }

        if let Ok(raw_json) = fs::read_to_string(&colors_path) {
            if let Ok(partial) = serde_json::from_str::<PartialThemeColors>(&raw_json) {
                self.colors = merge_theme(partial);
            }
        }

        self.last_mode = mode;
        self.last_mode_mtime = mode_mtime;
        self.last_file_mtime = colors_mtime;
        self.colors.clone()
    }
}
