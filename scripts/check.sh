#!/usr/bin/env bash
# ==============================================================================
# scripts/check.sh — Unified linter, validator and test runner for imperative-dots
# ==============================================================================
set -eo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_DIR"

RESET="\e[0m"
BOLD="\e[1m"
C_BLUE="\e[34m"
C_CYAN="\e[36m"
C_GREEN="\e[32m"
C_YELLOW="\e[33m"
C_RED="\e[31m"

TOTAL_CHECKS=0
FAILED_CHECKS=0
SKIPPED_CHECKS=0

log_header() {
  printf "\n${C_BLUE}::${RESET} ${BOLD}%s${RESET}\n" "$1"
}

log_pass() {
  printf "  ${C_GREEN}✓${RESET} %-50s ${C_GREEN}[ PASS ]${RESET}\n" "$1"
}

log_warn() {
  printf "  ${C_YELLOW}!${RESET} %-50s ${C_YELLOW}[ SKIP / WARN ]${RESET}\n" "$1"
}

log_fail() {
  printf "  ${C_RED}✗${RESET} %-50s ${C_RED}[ FAIL ]${RESET}\n" "$1"
  ((FAILED_CHECKS++)) || true
}

run_check() {
  local desc="$1"
  shift
  ((TOTAL_CHECKS++)) || true
  CHECK_SKIPPED=0
  if "$@"; then
    if [ "$CHECK_SKIPPED" -eq 1 ]; then
      ((SKIPPED_CHECKS++)) || true
      log_warn "$desc"
    else
      log_pass "$desc"
    fi
  else
    log_fail "$desc"
  fi
}

# ------------------------------------------------------------------------------
# 1. Shell Scripts Validation
# ------------------------------------------------------------------------------
log_header "1. Validating Shell Scripts"

check_bash_syntax() {
  local files
  mapfile -t files < <(find . -type f -name "*.sh" -not -path "./.agents/*" -not -path "./.git/*" -not -path "./tools/*/target/*")
  if [ ${#files[@]} -eq 0 ]; then
    return 0
  fi
  for f in "${files[@]}"; do
    if ! bash -n "$f"; then
      return 1
    fi
  done
  return 0
}
run_check "Bash syntax verification (bash -n)" check_bash_syntax

check_shellcheck() {
  if ! command -v shellcheck &>/dev/null; then
    echo "    ShellCheck not installed"
    CHECK_SKIPPED=1
    return 0
  fi
  local files
  mapfile -t files < <(find . -type f -name "*.sh" -not -path "./.agents/*" -not -path "./.git/*" -not -path "./tools/*/target/*")
  shellcheck -x -P "$REPO_DIR" --severity=error "${files[@]}"
}
run_check "Shell static analysis (shellcheck)" check_shellcheck

# ------------------------------------------------------------------------------
# 2. QML Files Validation
# ------------------------------------------------------------------------------
log_header "2. Validating QML Files"

check_qml() {
  local qmllint_bin=""
  if [ -x /usr/lib/qt6/bin/qmllint ]; then
    qmllint_bin="/usr/lib/qt6/bin/qmllint"
  elif command -v qmllint6 &>/dev/null; then
    qmllint_bin="qmllint6"
  elif command -v qmllint &>/dev/null; then
    qmllint_bin="qmllint"
  else
    echo "    qmllint not installed"
    CHECK_SKIPPED=1
    return 0
  fi
  local files
  mapfile -t files < <(find . -type f -name "*.qml" -not -path "./.agents/*" -not -path "./.git/*" -not -path "./tools/*/target/*")
  if [ ${#files[@]} -eq 0 ]; then
    return 0
  fi
  "$qmllint_bin" "${files[@]}"
}
run_check "QML syntax and token verification (qmllint)" check_qml

# ------------------------------------------------------------------------------
# 3. Python Scripts Validation
# ------------------------------------------------------------------------------
log_header "3. Validating Python Scripts"

check_python_ast() {
  local files
  mapfile -t files < <(find . -type f -name "*.py" -not -path "./.agents/*" -not -path "./.git/*" -not -path "./tools/*/target/*")
  if [ ${#files[@]} -eq 0 ]; then
    return 0
  fi
  python3 -c "import ast, sys
for f in sys.argv[1:]:
    with open(f, encoding='utf-8') as fp:
        ast.parse(fp.read(), filename=f)
" "${files[@]}"
}
run_check "Python AST syntax verification (ast.parse)" check_python_ast

check_python_ruff() {
  if ! command -v ruff &>/dev/null; then
    echo "    ruff not installed"
    CHECK_SKIPPED=1
    return 0
  fi
  ruff check --no-cache --config pyproject.toml .config
}
run_check "Python linting & code style (ruff check)" check_python_ruff

# ------------------------------------------------------------------------------
# 4. Lua Configuration Validation
# ------------------------------------------------------------------------------
log_header "4. Validating Lua Files"

check_lua_syntax() {
  if ! command -v luac &>/dev/null; then
    echo "    luac not installed"
    CHECK_SKIPPED=1
    return 0
  fi
  local files
  mapfile -t files < <(find . -type f -name "*.lua" -not -path "./.agents/*" -not -path "./.git/*" -not -path "./tools/*/target/*")
  if [ ${#files[@]} -eq 0 ]; then
    return 0
  fi
  for f in "${files[@]}"; do
    if ! luac -p "$f"; then
      return 1
    fi
  done
  return 0
}
run_check "Lua syntax verification (luac -p)" check_lua_syntax

# ------------------------------------------------------------------------------
# 5. Structured Data Formats (JSON / YAML / TOML)
# ------------------------------------------------------------------------------
log_header "5. Validating JSON, YAML & TOML Data"

check_json() {
  local files
  mapfile -t files < <(find . -type f -name "*.json" -not -path "./.agents/*" -not -path "./.git/*" -not -path "./tools/*/target/*")
  for f in "${files[@]}"; do
    if command -v jq &>/dev/null; then
      jq . "$f" >/dev/null || return 1
    else
      python3 -c "import json, sys; json.load(open(sys.argv[1]))" "$f" || return 1
    fi
  done
  return 0
}
run_check "JSON data validation" check_json

check_yaml() {
  local files
  mapfile -t files < <(find . -type f \( -name "*.yaml" -o -name "*.yml" \) -not -path "./.agents/*" -not -path "./.git/*" -not -path "./tools/*/target/*")
  if [ ${#files[@]} -eq 0 ]; then
    return 0
  fi
  python3 -c "import sys, yaml
for f in sys.argv[1:]:
    with open(f, encoding='utf-8') as fp:
        yaml.safe_load(fp)
" "${files[@]}"
}
run_check "YAML data validation (PyYAML)" check_yaml

check_toml() {
  local files
  mapfile -t files < <(find . -type f -name "*.toml" -not -path "./.agents/*" -not -path "./.git/*" -not -path "./tools/*/target/*")
  if [ ${#files[@]} -eq 0 ]; then
    return 0
  fi
  python3 -c "import sys, tomllib
for f in sys.argv[1:]:
    with open(f, 'rb') as fp:
        tomllib.load(fp)
" "${files[@]}"
}
run_check "TOML data validation (tomllib)" check_toml

# ------------------------------------------------------------------------------
# 6. Package Manifest Validation (packages.txt)
# ------------------------------------------------------------------------------
log_header "6. Validating Package Manifest"

check_packages_manifest() {
  local manifest="$REPO_DIR/packages.txt"
  if [ ! -f "$manifest" ]; then
    echo "packages.txt is missing!"
    return 1
  fi

  local duplicates
  duplicates=$(grep -v '^[[:space:]]*#' "$manifest" | grep -v '^[[:space:]]*$' | sort | uniq -d)
  if [ -n "$duplicates" ]; then
    echo "Duplicate packages found in packages.txt:"
    echo "$duplicates"
    return 1
  fi

  # Verify no spaces in package names
  local invalid_names
  invalid_names=$(grep -v '^[[:space:]]*#' "$manifest" | grep -v '^[[:space:]]*$' | grep '[[:space:]]' || true)
  if [ -n "$invalid_names" ]; then
    echo "Invalid package entries with internal spaces found in packages.txt:"
    echo "$invalid_names"
    return 1
  fi
  return 0
}
run_check "Package manifest integrity (packages.txt)" check_packages_manifest

# ------------------------------------------------------------------------------
# 7. Hyprland Template Compilation Smoke Test
# ------------------------------------------------------------------------------
log_header "7. Hyprland Template Compilation Smoke Test"

check_template_compilation() {
  local watcher="$REPO_DIR/.config/hypr/scripts/settings_watcher.sh"
  if [ ! -f "$watcher" ]; then
    return 0
  fi

  local test_dir
  test_dir=$(mktemp -d /tmp/dots-test-XXXXXX)
  mkdir -p "$test_dir/config" "$test_dir/templates"

  cp "$REPO_DIR/.config/hypr/default_settings.json" "$test_dir/settings.json"
  cp "$REPO_DIR/.config/hypr/templates/"* "$test_dir/templates/"

  # Run watcher compile against sandbox environment
  CONFIG_DIR="$test_dir" bash "$watcher" --compile >/dev/null 2>&1 || true

  # Check that compiled lua files are syntactically valid
  if command -v luac &>/dev/null; then
    for f in "$test_dir/config/"*.lua; do
      if [ -f "$f" ]; then
        if ! luac -p "$f"; then
          rm -rf "$test_dir"
          return 1
        fi
      fi
    done
  fi

  rm -rf "$test_dir"
  return 0
}
run_check "Template compilation pipeline smoke test" check_template_compilation

# ------------------------------------------------------------------------------
# 8. Installer Dry-Run Smoke Test
# ------------------------------------------------------------------------------
log_header "8. Installer Dry-Run Smoke Test"

check_installer_dryrun() {
  ./install.sh --dry-run >/dev/null
}
run_check "Installer execution (install.sh --dry-run)" check_installer_dryrun

# ------------------------------------------------------------------------------
# 9. Validating Rust Tools
# ------------------------------------------------------------------------------
log_header "9. Validating Rust Tools"

check_rust_fmt() {
  local manifest="$REPO_DIR/tools/qs-switcher/Cargo.toml"
  if [ ! -f "$manifest" ]; then
    return 0
  fi
  if ! command -v cargo &>/dev/null || ! cargo fmt --version &>/dev/null; then
    echo "    cargo fmt not installed"
    CHECK_SKIPPED=1
    return 0
  fi
  cargo fmt --manifest-path "$manifest" --check
}
run_check "Rust formatting check (rustfmt)" check_rust_fmt

check_rust_tests() {
  local manifest="$REPO_DIR/tools/qs-switcher/Cargo.toml"
  if [ ! -f "$manifest" ]; then
    return 0
  fi
  if ! command -v cargo &>/dev/null; then
    echo "    cargo not installed"
    CHECK_SKIPPED=1
    return 0
  fi
  cargo test --manifest-path "$manifest" --quiet
}
run_check "Rust unit tests (qs-switcher)" check_rust_tests

check_rust_clippy() {
  local manifest="$REPO_DIR/tools/qs-switcher/Cargo.toml"
  if [ ! -f "$manifest" ]; then
    return 0
  fi
  if ! command -v cargo &>/dev/null || ! cargo clippy --version &>/dev/null; then
    echo "    cargo clippy not installed"
    CHECK_SKIPPED=1
    return 0
  fi
  cargo clippy --manifest-path "$manifest" --all-targets -- -D warnings
}
run_check "Rust static analysis (clippy)" check_rust_clippy

# ------------------------------------------------------------------------------
# Summary
# ------------------------------------------------------------------------------
printf "\n${C_BLUE}=================================================================${RESET}\n"
if [ "$FAILED_CHECKS" -eq 0 ] && [ "$SKIPPED_CHECKS" -eq 0 ]; then
  printf " ${BOLD}${C_GREEN}ALL %d CHECKS PASSED SUCCESSFULLY!${RESET}\n" "$TOTAL_CHECKS"
  printf "${C_BLUE}=================================================================${RESET}\n\n"
  exit 0
elif [ "$FAILED_CHECKS" -eq 0 ]; then
  printf " ${BOLD}${C_YELLOW}%d OF %d CHECKS PASSED (%d SKIPPED)!${RESET}\n" "$((TOTAL_CHECKS - SKIPPED_CHECKS))" "$TOTAL_CHECKS" "$SKIPPED_CHECKS"
  printf "${C_BLUE}=================================================================${RESET}\n\n"
  exit 0
else
  printf " ${BOLD}${C_RED}%d OF %d CHECKS FAILED!${RESET}\n" "$FAILED_CHECKS" "$TOTAL_CHECKS"
  printf "${C_BLUE}=================================================================${RESET}\n\n"
  exit 1
fi
