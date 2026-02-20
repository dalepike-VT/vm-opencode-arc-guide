#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

SERVICES=(opencode opencode-harness opencode-superpowers)
SKIP_BUILD=0
SKIP_DOCKER=0
SKIP_SHELLCHECK=0

for arg in "$@"; do
  case "$arg" in
    --skip-build) SKIP_BUILD=1 ;;
    --skip-docker) SKIP_DOCKER=1 ;;
    --skip-shellcheck) SKIP_SHELLCHECK=1 ;;
    *)
      echo "Unknown option: $arg" >&2
      echo "Usage: $0 [--skip-build] [--skip-docker] [--skip-shellcheck]" >&2
      exit 2
      ;;
  esac
done

log() {
  printf '[smoke] %s\n' "$*"
}

require_cmd() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "Missing required command: $1" >&2
    exit 1
  fi
}

assert_contains() {
  local haystack="$1"
  local needle="$2"
  if [[ "$haystack" != *"$needle"* ]]; then
    echo "Expected output to contain: $needle" >&2
    echo "Actual output:" >&2
    echo "$haystack" >&2
    exit 1
  fi
}

run_non_tty_key_test() {
  local service="$1"
  local key_value="$2"
  local output
  local rc

  set +e
  output="$(VT_ARC_API_KEY="$key_value" docker compose run --rm -T "$service" 2>&1)"
  rc=$?
  set -e

  if [ "$rc" -eq 0 ]; then
    echo "Expected non-zero exit for non-interactive missing/placeholder key on service: $service" >&2
    exit 1
  fi

  assert_contains "$output" "No interactive TTY detected."
}

log "Running shell syntax checks..."
bash -n scripts/entrypoint.sh scripts/entrypoint-harness.sh scripts/entrypoint-superpowers.sh

if [ "$SKIP_SHELLCHECK" -eq 0 ]; then
  if command -v shellcheck >/dev/null 2>&1; then
    log "Running shellcheck..."
    shellcheck scripts/entrypoint.sh scripts/entrypoint-harness.sh scripts/entrypoint-superpowers.sh
  else
    log "shellcheck not found; skipping."
  fi
fi

log "Validating Compose configuration..."
require_cmd docker
docker compose config >/dev/null

if [ "$SKIP_DOCKER" -eq 1 ]; then
  log "Skipping Docker runtime checks (--skip-docker)."
  exit 0
fi

if [ "$SKIP_BUILD" -eq 0 ]; then
  log "Building all images..."
  docker compose build opencode opencode-harness opencode-superpowers
else
  log "Skipping image builds (--skip-build)."
fi

log "Checking opencode binary is callable in each service..."
for service in "${SERVICES[@]}"; do
  docker compose run --rm "$service" --version >/dev/null
done

log "Checking non-interactive key handling..."
for service in "${SERVICES[@]}"; do
  run_non_tty_key_test "$service" ""
  run_non_tty_key_test "$service" "sk-your-key-here"
done

log "Checking image internals (non-root user, config path, binary path)..."
for service in "${SERVICES[@]}"; do
  docker compose run --rm --entrypoint bash "$service" -lc \
    'set -e; id -un | grep -x opencode >/dev/null; test -f /home/opencode/.config/opencode/opencode.json; command -v opencode >/dev/null'
done

log "Checking harness assets..."
docker compose run --rm --entrypoint bash opencode-harness -lc 'set -e; test -f /opt/harness/AGENTS.md'
docker compose run --rm --entrypoint bash opencode-superpowers -lc 'set -e; test -f /opt/harness/AGENTS.md'

log "Smoke tests passed."
