use serde::Deserialize;
use std::env;
use std::fs;
use std::io::{self, Read, Write};
use std::net::Shutdown;
use std::os::unix::net::UnixStream;
use std::path::{Path, PathBuf};
use std::time::{Duration, SystemTime};

#[derive(Debug, Clone, Deserialize, Default)]
pub struct HyprWorkspaceRef {
    #[serde(default)]
    pub id: i64,
    #[serde(default)]
    pub name: String,
    #[serde(default)]
    pub address: String,
    #[serde(rename = "type", default)]
    pub ws_type: String,
}

impl HyprWorkspaceRef {
    pub fn effective_name(&self) -> &str {
        if !self.name.is_empty() {
            &self.name
        } else {
            &self.address
        }
    }

    pub fn is_special(&self) -> bool {
        self.ws_type == "special" || self.effective_name().starts_with("special:") || self.id < 0
    }

    pub fn is_present(&self) -> bool {
        self.id != 0 || !self.effective_name().is_empty()
    }
}

#[derive(Debug, Clone, Deserialize, Default)]
pub struct HyprMonitor {
    #[serde(default)]
    #[allow(dead_code)]
    pub id: i64,
    #[serde(default)]
    pub name: String,
    #[serde(default)]
    pub focused: bool,
    #[serde(default)]
    pub disabled: bool,
    #[serde(rename = "mirrorOf", default)]
    pub mirror_of: String,
    #[serde(rename = "activeWorkspace", default)]
    pub active_workspace: HyprWorkspaceRef,
    #[serde(rename = "specialWorkspace", default)]
    pub special_workspace: HyprWorkspaceRef,
}

impl HyprMonitor {
    pub fn is_usable(&self) -> bool {
        !self.disabled && (self.mirror_of.is_empty() || self.mirror_of == "none")
    }
}

#[derive(Debug, Clone, Deserialize)]
pub struct HyprClient {
    #[serde(default)]
    pub address: String,
    #[serde(default)]
    pub mapped: bool,
    #[serde(default)]
    pub hidden: bool,
    #[serde(default)]
    pub floating: bool,
    #[serde(default)]
    pub workspace: HyprWorkspaceRef,
    #[serde(default)]
    pub class: String,
    #[serde(rename = "initialClass", default)]
    pub initial_class: String,
    #[serde(default)]
    pub title: String,
    #[serde(rename = "focusHistoryID", default)]
    pub focus_history_id: i64,
}

#[derive(Debug, Clone, Deserialize, Default)]
struct HyprActiveWindow {
    #[serde(default)]
    address: String,
}

fn find_latest_hypr_instance(root: &Path) -> Option<PathBuf> {
    let entries = fs::read_dir(root).ok()?;
    let mut best: Option<(SystemTime, PathBuf)> = None;
    for entry in entries.flatten() {
        let path = entry.path();
        if !path.is_dir() {
            continue;
        }
        let sock = path.join(".socket.sock");
        if !sock.exists() {
            continue;
        }
        let modified = fs::metadata(&sock)
            .and_then(|m| m.modified())
            .unwrap_or(SystemTime::UNIX_EPOCH);
        if best.as_ref().is_none_or(|(t, _)| modified > *t) {
            best = Some((modified, path));
        }
    }
    best.map(|(_, p)| p)
}

pub fn find_hypr_dir() -> io::Result<PathBuf> {
    let sig = env::var("HYPRLAND_INSTANCE_SIGNATURE").unwrap_or_default();
    let xdg = env::var("XDG_RUNTIME_DIR").unwrap_or_default();

    let mut roots = Vec::with_capacity(2);
    if !xdg.is_empty() {
        roots.push(PathBuf::from(&xdg).join("hypr"));
    }
    roots.push(PathBuf::from("/tmp/hypr"));

    if !sig.is_empty() {
        for root in &roots {
            let candidate = root.join(&sig);
            if candidate.join(".socket.sock").exists() {
                return Ok(candidate);
            }
        }
    }

    for root in &roots {
        if let Some(found) = find_latest_hypr_instance(root) {
            return Ok(found);
        }
    }

    Err(io::Error::new(
        io::ErrorKind::NotFound,
        "Could not locate Hyprland IPC socket directory",
    ))
}

pub fn socket2_path() -> io::Result<PathBuf> {
    Ok(find_hypr_dir()?.join(".socket2.sock"))
}

pub fn request(cmd: &str) -> io::Result<String> {
    let sock = find_hypr_dir()?.join(".socket.sock");
    let mut stream = UnixStream::connect(sock)?;
    let timeout = Some(Duration::from_millis(500));
    stream.set_read_timeout(timeout)?;
    stream.set_write_timeout(timeout)?;
    stream.write_all(cmd.as_bytes())?;
    stream.shutdown(Shutdown::Write)?;
    let mut resp = String::new();
    stream.read_to_string(&mut resp)?;
    Ok(resp)
}

pub fn get_monitors() -> io::Result<Vec<HyprMonitor>> {
    let raw = request("j/monitors")?;
    serde_json::from_str(&raw).map_err(|e| io::Error::new(io::ErrorKind::InvalidData, e))
}

pub fn get_clients() -> io::Result<Vec<HyprClient>> {
    let raw = request("j/clients")?;
    serde_json::from_str(&raw).map_err(|e| io::Error::new(io::ErrorKind::InvalidData, e))
}

pub fn get_active_window() -> io::Result<Option<String>> {
    let raw = request("j/activewindow")?;
    let trimmed = raw.trim();
    if trimmed.is_empty() || trimmed == "{}" {
        return Ok(None);
    }
    let parsed: HyprActiveWindow =
        serde_json::from_str(trimmed).map_err(|e| io::Error::new(io::ErrorKind::InvalidData, e))?;
    if parsed.address.is_empty() {
        Ok(None)
    } else {
        Ok(Some(parsed.address))
    }
}

pub fn is_valid_hex_address(addr: &str) -> bool {
    match addr.strip_prefix("0x") {
        Some(hex) if !hex.is_empty() => hex.bytes().all(|b| b.is_ascii_hexdigit()),
        _ => false,
    }
}

pub fn commit_focus(address: &str, is_floating: bool) -> io::Result<()> {
    if !is_valid_hex_address(address) {
        return Err(io::Error::new(
            io::ErrorKind::InvalidInput,
            "Invalid window address",
        ));
    }

    let focus_cmd = format!("dispatch hl.dsp.focus({{ window = 'address:{address}' }})");
    request(&focus_cmd)?;

    if is_floating {
        let _ = request("dispatch hl.dsp.window.alter_zorder({ mode = 'top' })");
    }

    let _ = reset_submap();
    Ok(())
}

pub fn reset_submap() -> io::Result<()> {
    request("dispatch hl.dsp.submap(\"reset\")")?;
    Ok(())
}
