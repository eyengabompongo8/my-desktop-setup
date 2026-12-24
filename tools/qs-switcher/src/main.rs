mod hypr;
mod state;
mod theme;

use state::{build_window_list, ActionEffect, Direction, SwitcherState};
use std::env;
use std::fs;
use std::io::{self, BufRead, BufReader, Write};
use std::os::unix::fs::MetadataExt;
use std::os::unix::net::{UnixListener, UnixStream};
use std::path::{Path, PathBuf};
use std::process;
use std::sync::mpsc::{self, Sender};
use std::thread;
use std::time::Duration;
use theme::ThemeCache;

enum Msg {
    Next,
    Prev,
    Commit,
    Cancel,
    Select(usize),
    ActiveWindow(String),
    ActiveSpecialV1(String),
    ActiveSpecialV2(String),
    WindowClosed(String),
    MonitorRemoved(String),
    Submap(String),
    Quit,
}

fn control_socket_path() -> PathBuf {
    if let Ok(xdg) = env::var("XDG_RUNTIME_DIR") {
        if !xdg.is_empty() {
            return PathBuf::from(xdg).join("qs-switcher.sock");
        }
    }
    let user = env::var("USER").unwrap_or_else(|_| "user".to_string());
    PathBuf::from(format!("/tmp/qs-switcher-{user}.sock"))
}

fn parse_command_line(line: &str) -> Option<Msg> {
    let trimmed = line.trim();
    if trimmed.is_empty() {
        return None;
    }
    let mut parts = trimmed.split_whitespace();
    let cmd = parts.next()?;
    match cmd {
        "next" => Some(Msg::Next),
        "prev" => Some(Msg::Prev),
        "commit" => Some(Msg::Commit),
        "cancel" => Some(Msg::Cancel),
        "quit" => Some(Msg::Quit),
        "select" => parts.next()?.parse::<usize>().ok().map(Msg::Select),
        _ => None,
    }
}

fn run_client(args: &[String]) -> i32 {
    let cmd = args.join(" ");
    if parse_command_line(&cmd).is_none() {
        eprintln!("Usage: qs-switcher [daemon|next|prev|commit|cancel|select <N>|quit]");
        return 2;
    }
    let path = control_socket_path();
    let Ok(mut stream) = UnixStream::connect(&path) else {
        eprintln!(
            "qs-switcher daemon socket not available at {}",
            path.display()
        );
        return 1;
    };
    let timeout = Some(Duration::from_millis(100));
    let _ = stream.set_read_timeout(timeout);
    let _ = stream.set_write_timeout(timeout);
    if writeln!(stream, "{cmd}").is_err() || stream.flush().is_err() {
        return 1;
    }
    0
}

fn cleanup_socket_if_owned(path: &Path, bound_ino: Option<u64>) {
    let Some(expected_ino) = bound_ino else {
        return;
    };
    if let Ok(meta) = fs::metadata(path) {
        if meta.ino() == expected_ino {
            let _ = fs::remove_file(path);
        }
    }
}

fn emit_snapshot(stdout: &mut io::StdoutLock<'_>, state: &SwitcherState) -> io::Result<()> {
    let line = serde_json::to_string(&state.snapshot())
        .map_err(|e| io::Error::new(io::ErrorKind::InvalidData, e))?;
    writeln!(stdout, "{line}")?;
    stdout.flush()
}

fn spawn_hypr_event_thread(tx: Sender<Msg>) {
    thread::spawn(move || loop {
        let Ok(sock2) = hypr::socket2_path() else {
            thread::sleep(Duration::from_millis(250));
            continue;
        };
        let Ok(stream) = UnixStream::connect(&sock2) else {
            thread::sleep(Duration::from_millis(250));
            continue;
        };
        let reader = BufReader::new(stream);
        for line in reader.lines() {
            let Ok(line) = line else {
                break;
            };
            let Some((event, data)) = line.split_once(">>") else {
                continue;
            };
            let msg = match event {
                "activewindowv2" => Some(Msg::ActiveWindow(data.to_string())),
                "activespecial" => Some(Msg::ActiveSpecialV1(data.to_string())),
                "activespecialv2" => Some(Msg::ActiveSpecialV2(data.to_string())),
                "closewindow" => Some(Msg::WindowClosed(data.to_string())),
                "monitorremoved" => Some(Msg::MonitorRemoved(data.to_string())),
                "submap" => Some(Msg::Submap(data.to_string())),
                "custom" => match data.trim() {
                    "switcher:next" => Some(Msg::Next),
                    "switcher:prev" => Some(Msg::Prev),
                    "switcher:commit" => Some(Msg::Commit),
                    "switcher:cancel" => Some(Msg::Cancel),
                    _ => None,
                },
                _ => None,
            };
            if let Some(m) = msg {
                if tx.send(m).is_err() {
                    return;
                }
            }
        }
        thread::sleep(Duration::from_millis(250));
    });
}

fn spawn_stdin_thread(tx: Sender<Msg>) {
    thread::spawn(move || {
        let stdin = io::stdin();
        for line in stdin.lock().lines() {
            let Ok(line) = line else {
                break;
            };
            if let Some(msg) = parse_command_line(&line) {
                if tx.send(msg).is_err() {
                    return;
                }
            }
        }
        let _ = tx.send(Msg::Quit);
    });
}

fn bind_control_socket(path: &Path) -> io::Result<(UnixListener, u64)> {
    if path.exists() {
        if let Ok(mut old) = UnixStream::connect(path) {
            let _ = old.set_write_timeout(Some(Duration::from_millis(50)));
            let _ = writeln!(old, "quit");
            let _ = old.flush();
            drop(old);
            thread::sleep(Duration::from_millis(25));
        }
        let _ = fs::remove_file(path);
    }
    let listener = UnixListener::bind(path)?;
    let ino = fs::metadata(path)?.ino();
    Ok((listener, ino))
}

fn spawn_control_listener(listener: UnixListener, tx: Sender<Msg>) {
    thread::spawn(move || {
        for stream in listener.incoming() {
            let Ok(stream) = stream else {
                continue;
            };
            let _ = stream.set_read_timeout(Some(Duration::from_millis(100)));
            let reader = BufReader::new(stream);
            for line in reader.lines() {
                let Ok(line) = line else {
                    break;
                };
                if let Some(msg) = parse_command_line(&line) {
                    if tx.send(msg).is_err() {
                        return;
                    }
                }
            }
        }
    });
}

fn open_or_cycle(
    state: &mut SwitcherState,
    theme_cache: &mut ThemeCache,
    dir: Direction,
) -> ActionEffect {
    if !state.visible {
        state.theme = theme_cache.get();
        let monitors = hypr::get_monitors().unwrap_or_default();
        let clients = hypr::get_clients().unwrap_or_default();
        let active = hypr::get_active_window().ok().flatten();
        let list = build_window_list(
            &monitors,
            &clients,
            active.as_deref(),
            &state.mru_history,
            &state.special_by_monitor,
        );
        state.open_with_list(list, dir)
    } else {
        state.cycle(dir)
    }
}

fn apply_effect(
    effect: Option<ActionEffect>,
    state: &SwitcherState,
    stdout: &mut io::StdoutLock<'_>,
) -> io::Result<()> {
    let Some(eff) = effect else {
        return Ok(());
    };
    match eff {
        ActionEffect::Emit => emit_snapshot(stdout, state),
        ActionEffect::FocusAndEmit {
            address,
            is_floating,
        } => {
            let _ = hypr::commit_focus(&address, is_floating);
            emit_snapshot(stdout, state)
        }
        ActionEffect::ResetSubmapAndEmit => {
            let _ = hypr::reset_submap();
            emit_snapshot(stdout, state)
        }
        ActionEffect::ResetSubmapOnly => {
            let _ = hypr::reset_submap();
            Ok(())
        }
    }
}

fn run_daemon() -> i32 {
    let sock_path = control_socket_path();
    let (listener, bound_ino) = match bind_control_socket(&sock_path) {
        Ok((l, ino)) => (Some(l), Some(ino)),
        Err(e) => {
            eprintln!("Warning: could not bind control socket: {e}");
            (None, None)
        }
    };

    let (tx, rx) = mpsc::channel::<Msg>();
    if let Some(l) = listener {
        spawn_control_listener(l, tx.clone());
    }
    spawn_hypr_event_thread(tx.clone());
    spawn_stdin_thread(tx);

    let mut theme_cache = ThemeCache::default();
    let mut state = SwitcherState {
        theme: theme_cache.get(),
        ..SwitcherState::default()
    };
    if let (Ok(monitors), Ok(clients)) = (hypr::get_monitors(), hypr::get_clients()) {
        let active = hypr::get_active_window().ok().flatten();
        state.seed_from_hypr(&monitors, &clients, active.as_deref());
    }

    let stdout_handle = io::stdout();
    let mut stdout = stdout_handle.lock();
    if emit_snapshot(&mut stdout, &state).is_err() {
        cleanup_socket_if_owned(&sock_path, bound_ino);
        return 0;
    }

    for msg in rx {
        let effect = match msg {
            Msg::Next => Some(open_or_cycle(&mut state, &mut theme_cache, Direction::Next)),
            Msg::Prev => Some(open_or_cycle(&mut state, &mut theme_cache, Direction::Prev)),
            Msg::Commit => state.commit(),
            Msg::Cancel => state.cancel(),
            Msg::Select(idx) => state.select_and_commit(idx),
            Msg::ActiveWindow(addr) => {
                state.record_active(&addr);
                None
            }
            Msg::ActiveSpecialV1(data) => {
                state.on_active_special_v1(&data);
                None
            }
            Msg::ActiveSpecialV2(data) => {
                state.on_active_special_v2(&data);
                None
            }
            Msg::WindowClosed(addr) => state.on_window_closed(&addr),
            Msg::MonitorRemoved(name) => state.on_monitor_removed(&name),
            Msg::Submap(name) => state.on_submap_changed(&name),
            Msg::Quit => break,
        };

        if apply_effect(effect, &state, &mut stdout).is_err() {
            break;
        }
    }

    cleanup_socket_if_owned(&sock_path, bound_ino);
    0
}

fn main() {
    let args: Vec<String> = env::args().skip(1).collect();
    let code = if args.is_empty() || args[0] == "daemon" {
        run_daemon()
    } else {
        run_client(&args)
    };
    process::exit(code);
}
