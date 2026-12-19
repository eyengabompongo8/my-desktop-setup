---
name: upstream-review
description: >-
  Use this skill when the user asks to check, fetch, pull, or review upstream
  reference dotfiles repositories (such as serpantinum or other watched repos),
  compare their features against this dotfiles repo, add a new reference repo to
  track, or record adopted, rejected, or deferred feature decisions.
---

# Upstream Reference Repository Review

Review external inspiration/reference repositories cloned locally under `.agents/references/<repo>/` (untracked by Git), compare their features against this `dotfiles` repository, and maintain per-repo decision memory under `.agents/skills/upstream-review/decisions/`.

- **Registry:** [repos.md](./repos.md)
- **Decision memory:** `./decisions/<repo>.md`
- **Local clones (untracked):** `.agents/references/<repo>/` (ignored via `.gitignore` and skipped by `scripts/check.sh`)

---

## Workflow 1: Review a Watched Repository (or All)

1. **Resolve target repo(s):**
   - Read [repos.md](./repos.md) to get the repo's local path, remotes, default branch, focus areas, and decisions file.
   - If the user did not name a specific repo, review all repos listed in [repos.md](./repos.md) (or ask which one if there are many).

2. **Sync the local clone:**
   - If `.agents/references/<repo>/.git` does not exist (e.g., on a fresh clone of `dotfiles`), create `.agents/references` and clone using the SSH remote (falling back to HTTPS if SSH fails):
     ```bash
     mkdir -p .agents/references
     git clone <ssh_url> .agents/references/<repo> || git clone <https_url> .agents/references/<repo>
     ```
   - Otherwise fetch and fast-forward pull:
     ```bash
     git -C .agents/references/<repo> fetch origin
     git -C .agents/references/<repo> pull --ff-only
     ```
   - Never modify files inside `.agents/references/<repo>/`.

3. **Load decision memory:**
   - Read `./decisions/<repo>.md` before inspecting changes.
   - Note `Last Reviewed Commit`, plus every entry under **Rejected / Excluded**, **Adopted / Ported**, and **Deferred**.

4. **Inspect upstream features or changes:**
   - **Baseline / full audit** (when `Last Reviewed Commit` is unset, or the user asks for a full comparison):
     - Explore the reference repo's top-level layout, docs/README, and focus areas (e.g., Hyprland configs, QuickShell/UI modules, services, scripts, theming).
     - Compare them against this `dotfiles` repo (`.config/`, `.local/`, `scripts/`, `terminal/`).
   - **Incremental review** (when `Last Reviewed Commit` is set):
     - Check new commits since the last review:
       ```bash
       git -C .agents/references/<repo> log <last_sha>..HEAD --oneline
       ```
     - Also inspect any `CHANGELOG.md`, `version.txt`, or release notes if present, and read the diffs/files for meaningful `feat` / `fix` / config commits.
     - If `<last_sha>..HEAD` is empty, report that the repo is already up to date at `<last_sha>` and stop.

5. **Filter using `./decisions/<repo>.md`:**
   - **Skip** anything listed under **Rejected / Excluded** (including minor bugfixes or refactors solely affecting rejected features) unless the user explicitly asks to reconsider it.
   - For **Adopted / Ported** features, do not re-pitch them as new; only surface notable upstream bugfixes or meaningful upgrades.
   - Keep **Deferred** items out of the main pitch unless a new upstream change satisfies their revisit condition (mention briefly if so).

6. **Present the review clearly:**
   - Group candidate items by area (e.g., Hyprland, QuickShell / UI, Services & Scripts, Theming / Wallpapers).
   - For each item, explain:
     - **What it does** in the upstream repo.
     - **How it compares** to the user's current `dotfiles` setup (missing, different approach, or upgrade to an existing feature).
     - **Relevant files** in `.agents/references/<repo>/` (clickable links).
   - End by asking the user which items they want to **Adopt**, **Reject** (and why), or **Defer**.

7. **Record decisions & advance state:**
   - Once the user responds, update `./decisions/<repo>.md`:
     - Add declined items to **Rejected / Excluded** with a brief reason and today's date.
     - Add chosen items to **Adopted / Ported** (or add after porting is complete).
     - Add postponed items to **Deferred / Revisit Later** with conditions/notes.
     - Update `Last Reviewed Commit` (short SHA of `HEAD`), `Last Reviewed Version` (from `version.txt` or latest tag if available, else `N/A`), and `Last Reviewed Date` (`YYYY-MM-DD`).

8. **Porting adopted features:**
   - For any feature the user chooses to adopt, follow the **Live-First** workflow in `AGENTS.md` (implement in `~/.config` / `~/.local`, verify live with the user, then sync back to `dotfiles` and run `./scripts/check.sh`).

---

## Workflow 2: Add a New Reference Repository

When the user asks to track a new external repo:

1. Choose a short, lowercase slug `<name>` (e.g., `caelestia`, `end4-dots`).
2. Clone (or move an existing clone) into `.agents/references/<name>/`. Because `.agents/references/` is already in `.gitignore` and excluded by `scripts/check.sh`, no ignore or linter edits are needed.
3. Append a row to [repos.md](./repos.md) with the repo slug, local path, SSH/HTTPS remotes, default branch, focus areas, and link to `./decisions/<name>.md`.
4. Create `./decisions/<name>.md` using the same structure as [decisions/serpantinum.md](./decisions/serpantinum.md), leaving `Last Reviewed Commit`, `Last Reviewed Version`, and `Last Reviewed Date` unset so the first review performs a baseline comparison.

---

## Workflow 3: Update Decisions Directly

If the user asks to record or change a decision without running a full review (e.g., *"mark feature X as rejected in serpantinum"*), update `./decisions/<repo>.md` directly without advancing `Last Reviewed Commit`.
