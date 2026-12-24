use crate::hypr::{HyprClient, HyprMonitor};
use crate::theme::ThemeColors;
use serde::Serialize;
use std::collections::HashMap;

const MAX_MRU_HISTORY: usize = 256;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Direction {
    Next,
    Prev,
}

#[derive(Debug, Clone, Serialize, PartialEq, Eq)]
pub struct UiWindow {
    pub address: String,
    #[serde(rename = "className")]
    pub class_name: String,
    pub title: String,
    #[serde(rename = "isFloating")]
    pub is_floating: bool,
}

#[derive(Debug, Clone, Serialize, PartialEq)]
pub struct UiSnapshot {
    pub visible: bool,
    #[serde(rename = "selectedIndex")]
    pub selected_index: usize,
    #[serde(rename = "isSpecial")]
    pub is_special: bool,
    pub monitor: String,
    pub windows: Vec<UiWindow>,
    pub theme: ThemeColors,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum ActionEffect {
    Emit,
    FocusAndEmit { address: String, is_floating: bool },
    ResetSubmapAndEmit,
    ResetSubmapOnly,
}

pub struct WindowListResult {
    pub monitor: String,
    pub is_special: bool,
    pub windows: Vec<UiWindow>,
}

pub fn normalize_addr(raw: &str) -> String {
    let trimmed = raw.trim();
    let stripped = trimmed
        .strip_prefix("0x")
        .or_else(|| trimmed.strip_prefix("0X"))
        .unwrap_or(trimmed)
        .to_ascii_lowercase();
    if stripped.is_empty() {
        String::new()
    } else {
        format!("0x{stripped}")
    }
}

pub fn build_window_list(
    monitors: &[HyprMonitor],
    clients: &[HyprClient],
    active_addr: Option<&str>,
    mru_history: &[String],
    special_by_monitor: &HashMap<String, (i64, String)>,
) -> WindowListResult {
    let focused_mon = monitors
        .iter()
        .filter(|m| m.is_usable())
        .find(|m| m.focused)
        .or_else(|| monitors.iter().find(|m| m.is_usable()))
        .or_else(|| monitors.iter().find(|m| !m.disabled))
        .or_else(|| monitors.first());

    let Some(mon) = focused_mon else {
        return WindowListResult {
            monitor: String::new(),
            is_special: false,
            windows: Vec::new(),
        };
    };

    let mut is_special = false;
    let mut active_special_id: i64 = 0;
    let mut active_special_name = String::new();

    if mon.special_workspace.is_present() {
        is_special = true;
        active_special_id = mon.special_workspace.id;
        active_special_name = mon.special_workspace.effective_name().to_string();
    } else if let Some((id, name)) = special_by_monitor.get(&mon.name) {
        if *id != 0 || !name.is_empty() {
            is_special = true;
            active_special_id = *id;
            active_special_name = name.clone();
        }
    }

    let target_ws_id = mon.active_workspace.id;
    let target_ws_name = mon.active_workspace.effective_name();
    let norm_active = active_addr.map(normalize_addr).unwrap_or_default();

    let mut ranked: Vec<((usize, String), UiWindow)> = Vec::new();
    for client in clients {
        if !client.mapped || client.hidden {
            continue;
        }

        if is_special {
            let client_ws_name = client.workspace.effective_name();
            if !active_special_name.is_empty() {
                if client_ws_name != active_special_name {
                    continue;
                }
            } else if active_special_id == 0 || client.workspace.id != active_special_id {
                continue;
            }
        } else {
            if client.workspace.is_special() {
                continue;
            }
            let id_match = target_ws_id != 0 && client.workspace.id == target_ws_id;
            let name_match =
                !target_ws_name.is_empty() && client.workspace.effective_name() == target_ws_name;
            if !id_match && !name_match {
                continue;
            }
        }

        let addr = normalize_addr(&client.address);
        if addr.is_empty() {
            continue;
        }

        let class_name = if !client.class.trim().is_empty() {
            client.class.clone()
        } else if !client.initial_class.trim().is_empty() {
            client.initial_class.clone()
        } else {
            "Window".to_string()
        };

        let title = if !client.title.trim().is_empty() {
            client.title.clone()
        } else {
            class_name.clone()
        };

        let rank = if !norm_active.is_empty() && addr == norm_active {
            0
        } else if let Some(pos) = mru_history.iter().position(|a| a == &addr) {
            1 + pos
        } else {
            100 + client.focus_history_id.max(0) as usize
        };

        ranked.push((
            (rank, addr.clone()),
            UiWindow {
                address: addr,
                class_name,
                title,
                is_floating: client.floating,
            },
        ));
    }

    ranked.sort_by(|a, b| a.0.cmp(&b.0));

    WindowListResult {
        monitor: mon.name.clone(),
        is_special,
        windows: ranked.into_iter().map(|(_, w)| w).collect(),
    }
}

#[derive(Default)]
pub struct SwitcherState {
    pub visible: bool,
    pub selected_index: usize,
    pub is_special: bool,
    pub monitor: String,
    pub windows: Vec<UiWindow>,
    pub mru_history: Vec<String>,
    pub special_by_monitor: HashMap<String, (i64, String)>,
    pub theme: ThemeColors,
}

impl SwitcherState {
    pub fn seed_from_hypr(
        &mut self,
        monitors: &[HyprMonitor],
        clients: &[HyprClient],
        active_addr: Option<&str>,
    ) {
        self.special_by_monitor.clear();
        for mon in monitors {
            if mon.special_workspace.is_present() {
                self.special_by_monitor.insert(
                    mon.name.clone(),
                    (
                        mon.special_workspace.id,
                        mon.special_workspace.effective_name().to_string(),
                    ),
                );
            }
        }

        let mut sorted_clients: Vec<&HyprClient> = clients
            .iter()
            .filter(|c| c.mapped && !c.hidden && !c.address.is_empty())
            .collect();
        sorted_clients.sort_by_key(|c| c.focus_history_id.max(0));

        self.mru_history.clear();
        if let Some(active) = active_addr {
            self.record_active(active);
        }
        for client in sorted_clients {
            let norm = normalize_addr(&client.address);
            if !norm.is_empty() && !self.mru_history.contains(&norm) {
                self.mru_history.push(norm);
                if self.mru_history.len() >= MAX_MRU_HISTORY {
                    break;
                }
            }
        }
    }

    pub fn snapshot(&self) -> UiSnapshot {
        UiSnapshot {
            visible: self.visible,
            selected_index: self.selected_index,
            is_special: self.is_special,
            monitor: self.monitor.clone(),
            windows: self.windows.clone(),
            theme: self.theme.clone(),
        }
    }

    pub fn record_active(&mut self, raw_addr: &str) {
        let addr = normalize_addr(raw_addr);
        if addr.is_empty() {
            return;
        }
        self.mru_history.retain(|a| a != &addr);
        self.mru_history.insert(0, addr);
        self.mru_history.truncate(MAX_MRU_HISTORY);
    }

    pub fn on_active_special_v1(&mut self, data: &str) {
        let mut parts = data.split(',');
        let name = parts.next().unwrap_or("").trim();
        let mon = parts.next().unwrap_or("").trim();
        if mon.is_empty() {
            return;
        }
        if name.is_empty() {
            self.special_by_monitor.remove(mon);
        } else {
            self.special_by_monitor
                .insert(mon.to_string(), (0, name.to_string()));
        }
    }

    pub fn on_active_special_v2(&mut self, data: &str) {
        let mut parts = data.split(',');
        let id_str = parts.next().unwrap_or("").trim();
        let name = parts.next().unwrap_or("").trim();
        let mon = parts.next().unwrap_or("").trim();
        if mon.is_empty() {
            return;
        }
        let id = id_str.parse::<i64>().unwrap_or(0);
        if id == 0 && name.is_empty() {
            self.special_by_monitor.remove(mon);
        } else {
            self.special_by_monitor
                .insert(mon.to_string(), (id, name.to_string()));
        }
    }

    pub fn on_monitor_removed(&mut self, data: &str) -> Option<ActionEffect> {
        let mon_name = data.trim();
        if mon_name.is_empty() {
            return None;
        }
        self.special_by_monitor.remove(mon_name);
        if self.visible && self.monitor == mon_name {
            self.visible = false;
            return Some(ActionEffect::ResetSubmapAndEmit);
        }
        None
    }

    pub fn open_with_list(&mut self, result: WindowListResult, dir: Direction) -> ActionEffect {
        self.monitor = result.monitor;
        self.is_special = result.is_special;
        self.windows = result.windows;
        self.visible = true;
        let len = self.windows.len();
        self.selected_index = if len <= 1 {
            0
        } else {
            match dir {
                Direction::Next => 1,
                Direction::Prev => len - 1,
            }
        };
        ActionEffect::Emit
    }

    pub fn cycle(&mut self, dir: Direction) -> ActionEffect {
        let len = self.windows.len();
        if len > 0 {
            self.selected_index = match dir {
                Direction::Next => (self.selected_index + 1) % len,
                Direction::Prev => (self.selected_index + len - 1) % len,
            };
        }
        ActionEffect::Emit
    }

    pub fn commit(&mut self) -> Option<ActionEffect> {
        if !self.visible {
            return None;
        }
        self.visible = false;
        if let Some(target) = self.windows.get(self.selected_index).cloned() {
            self.record_active(&target.address);
            Some(ActionEffect::FocusAndEmit {
                address: target.address,
                is_floating: target.is_floating,
            })
        } else {
            Some(ActionEffect::ResetSubmapAndEmit)
        }
    }

    pub fn select_and_commit(&mut self, idx: usize) -> Option<ActionEffect> {
        if !self.visible {
            return None;
        }
        if idx < self.windows.len() {
            self.selected_index = idx;
            self.commit()
        } else {
            self.cancel()
        }
    }

    pub fn cancel(&mut self) -> Option<ActionEffect> {
        if !self.visible {
            return Some(ActionEffect::ResetSubmapOnly);
        }
        self.visible = false;
        Some(ActionEffect::ResetSubmapAndEmit)
    }

    pub fn on_submap_changed(&mut self, name: &str) -> Option<ActionEffect> {
        if name.trim().is_empty() && self.visible {
            self.visible = false;
            return Some(ActionEffect::Emit);
        }
        None
    }

    pub fn on_window_closed(&mut self, raw_addr: &str) -> Option<ActionEffect> {
        let addr = normalize_addr(raw_addr);
        if !addr.is_empty() {
            self.mru_history.retain(|a| a != &addr);
        }
        if self.visible {
            let before = self.windows.len();
            self.windows.retain(|w| w.address != addr);
            if self.windows.len() != before {
                if self.windows.is_empty() {
                    self.selected_index = 0;
                } else if self.selected_index >= self.windows.len() {
                    self.selected_index = self.windows.len() - 1;
                }
                return Some(ActionEffect::Emit);
            }
        }
        None
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::hypr::HyprWorkspaceRef;

    fn mon(name: &str, focused: bool, ws_id: i64, sp_id: i64, sp_name: &str) -> HyprMonitor {
        HyprMonitor {
            id: 0,
            name: name.to_string(),
            focused,
            disabled: false,
            mirror_of: "none".to_string(),
            active_workspace: HyprWorkspaceRef {
                id: ws_id,
                name: ws_id.to_string(),
                address: ws_id.to_string(),
                ws_type: "normal".to_string(),
            },
            special_workspace: HyprWorkspaceRef {
                id: sp_id,
                name: sp_name.to_string(),
                address: sp_name.to_string(),
                ws_type: if sp_id != 0 || !sp_name.is_empty() {
                    "special".to_string()
                } else {
                    String::new()
                },
            },
        }
    }

    fn client(addr: &str, ws_id: i64, ws_name: &str, class: &str, fhid: i64) -> HyprClient {
        let is_sp = ws_id < 0 || ws_name.starts_with("special:");
        HyprClient {
            address: addr.to_string(),
            mapped: true,
            hidden: false,
            floating: false,
            workspace: HyprWorkspaceRef {
                id: ws_id,
                name: ws_name.to_string(),
                address: ws_name.to_string(),
                ws_type: if is_sp { "special" } else { "normal" }.to_string(),
            },
            class: class.to_string(),
            initial_class: class.to_string(),
            title: format!("{class} title"),
            focus_history_id: fhid,
        }
    }

    #[test]
    fn normal_workspace_filters_out_other_and_special_and_orders_by_mru() {
        let monitors = vec![mon("DP-1", true, 1, 0, "")];
        let clients = vec![
            client("0xaaa", 1, "1", "kitty", 0),
            client("0xbbb", 1, "1", "firefox", 2),
            client("0xccc", 1, "1", "code", 1),
            client("0xddd", 2, "2", "other", 0),
            client("0xeee", -99, "special:magic", "spotify", 0),
        ];
        let mru = vec!["0xbbb".to_string(), "0xccc".to_string()];
        let res = build_window_list(&monitors, &clients, Some("0xaaa"), &mru, &HashMap::new());
        assert!(!res.is_special);
        let addrs: Vec<&str> = res.windows.iter().map(|w| w.address.as_str()).collect();
        assert_eq!(addrs, vec!["0xaaa", "0xbbb", "0xccc"]);
    }

    #[test]
    fn special_workspace_only_includes_matching_special_windows() {
        let monitors = vec![mon("DP-1", true, 1, 0, "special:spotify_discord")];
        let clients = vec![
            client("0xaaa", 1, "1", "kitty", 0),
            // Hyprland 0.55 omits numeric id on special workspaces (id == 0, type == "special")
            client("0xbbb", 0, "special:spotify_discord", "discord", 1),
            client("0xccc", 0, "special:spotify_discord", "spotify", 0),
            client("0xddd", 0, "special:other", "notes", 0),
        ];
        let res = build_window_list(&monitors, &clients, Some("0xccc"), &[], &HashMap::new());
        assert!(res.is_special);
        let addrs: Vec<&str> = res.windows.iter().map(|w| w.address.as_str()).collect();
        assert_eq!(addrs, vec!["0xccc", "0xbbb"]);
    }

    #[test]
    fn multi_monitor_ignores_disabled_and_mirror_and_scopes_to_focused() {
        let mut disabled_edp = mon("eDP-1", true, 5, 0, "");
        disabled_edp.disabled = true;

        let mut mirror_mon = mon("HDMI-A-2", true, 6, 0, "");
        mirror_mon.mirror_of = "DP-1".to_string();

        let dp1 = mon("DP-1", false, 1, 0, "");
        let hdmi1 = mon("HDMI-A-1", true, 2, 0, "");

        let clients = vec![
            client("0x111", 1, "1", "kitty", 0),
            client("0x222", 2, "2", "zen", 0),
            client("0x333", 2, "2", "code", 1),
            client("0x444", 5, "5", "ghost", 0),
        ];

        let res = build_window_list(
            &[disabled_edp, mirror_mon, dp1, hdmi1],
            &clients,
            Some("0x222"),
            &[],
            &HashMap::new(),
        );
        assert_eq!(res.monitor, "HDMI-A-1");
        assert!(!res.is_special);
        let addrs: Vec<&str> = res.windows.iter().map(|w| w.address.as_str()).collect();
        assert_eq!(addrs, vec!["0x222", "0x333"]);
    }

    #[test]
    fn multi_monitor_special_workspace_isolation() {
        let dp1 = mon("DP-1", true, 1, 0, "");
        let hdmi1 = mon("HDMI-A-1", false, 2, 0, "special:monitoring");
        let mut special_map = HashMap::new();
        special_map.insert(
            "HDMI-A-1".to_string(),
            (0, "special:monitoring".to_string()),
        );

        let clients = vec![
            client("0x111", 1, "1", "kitty", 0),
            client("0x222", 0, "special:monitoring", "btop", 0),
        ];

        let res = build_window_list(&[dp1, hdmi1], &clients, None, &[], &special_map);
        assert_eq!(res.monitor, "DP-1");
        assert!(!res.is_special);
        assert_eq!(res.windows.len(), 1);
        assert_eq!(res.windows[0].address, "0x111");
    }

    #[test]
    fn monitor_removed_cancels_only_when_active_monitor_unplugged() {
        let mut st = SwitcherState::default();
        st.special_by_monitor
            .insert("HDMI-A-1".to_string(), (0, "special:a".to_string()));
        st.special_by_monitor
            .insert("DP-1".to_string(), (0, "special:b".to_string()));
        st.open_with_list(
            WindowListResult {
                monitor: "HDMI-A-1".into(),
                is_special: false,
                windows: vec![],
            },
            Direction::Next,
        );

        assert_eq!(st.on_monitor_removed("DP-1"), None);
        assert!(st.visible);
        assert!(!st.special_by_monitor.contains_key("DP-1"));

        assert_eq!(
            st.on_monitor_removed("HDMI-A-1"),
            Some(ActionEffect::ResetSubmapAndEmit)
        );
        assert!(!st.visible);
        assert!(!st.special_by_monitor.contains_key("HDMI-A-1"));
    }

    #[test]
    fn open_cycle_wrap_and_commit_promote_mru() {
        let mut st = SwitcherState::default();
        let list = WindowListResult {
            monitor: "DP-1".into(),
            is_special: false,
            windows: vec![
                UiWindow {
                    address: "0x1".into(),
                    class_name: "a".into(),
                    title: "a".into(),
                    is_floating: false,
                },
                UiWindow {
                    address: "0x2".into(),
                    class_name: "b".into(),
                    title: "b".into(),
                    is_floating: true,
                },
                UiWindow {
                    address: "0x3".into(),
                    class_name: "c".into(),
                    title: "c".into(),
                    is_floating: false,
                },
            ],
        };

        st.open_with_list(list, Direction::Next);
        assert!(st.visible);
        assert_eq!(st.selected_index, 1);

        st.cycle(Direction::Next);
        assert_eq!(st.selected_index, 2);
        st.cycle(Direction::Next);
        assert_eq!(st.selected_index, 0);
        st.cycle(Direction::Prev);
        assert_eq!(st.selected_index, 2);
        st.cycle(Direction::Prev);
        assert_eq!(st.selected_index, 1);

        let eff = st.commit();
        assert_eq!(
            eff,
            Some(ActionEffect::FocusAndEmit {
                address: "0x2".into(),
                is_floating: true
            })
        );
        assert!(!st.visible);
        assert_eq!(st.mru_history.first().map(String::as_str), Some("0x2"));
    }

    #[test]
    fn close_window_and_submap_reset_behave_safely() {
        let mut st = SwitcherState {
            mru_history: vec!["0x1".into(), "0x2".into()],
            ..Default::default()
        };
        let list = WindowListResult {
            monitor: "DP-1".into(),
            is_special: false,
            windows: vec![
                UiWindow {
                    address: "0x1".into(),
                    class_name: "a".into(),
                    title: "a".into(),
                    is_floating: false,
                },
                UiWindow {
                    address: "0x2".into(),
                    class_name: "b".into(),
                    title: "b".into(),
                    is_floating: false,
                },
            ],
        };
        st.open_with_list(list, Direction::Prev);
        assert_eq!(st.selected_index, 1);

        assert_eq!(st.on_window_closed("2"), Some(ActionEffect::Emit));
        assert_eq!(st.windows.len(), 1);
        assert_eq!(st.selected_index, 0);
        assert_eq!(st.mru_history, vec!["0x1"]);

        assert_eq!(st.on_submap_changed(""), Some(ActionEffect::Emit));
        assert!(!st.visible);
        assert_eq!(st.on_submap_changed(""), None);
    }
}
