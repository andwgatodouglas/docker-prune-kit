#!/usr/bin/env bash
# shellcheck shell=bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=../lib/prune.sh
. "$ROOT_DIR/lib/prune.sh"

PASS=0
FAIL=0

check() {
  local label="$1"
  local expected="$2"
  local actual="$3"
  if [ "$expected" = "$actual" ]; then
    PASS=$((PASS + 1))
  else
    FAIL=$((FAIL + 1))
    printf 'FAIL %s: expected [%s] got [%s]\n' "$label" "$expected" "$actual" >&2
  fi
}

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

check "default images" "true" "$PRUNE_IMAGES"
check "default volumes" "false" "$PRUNE_VOLUMES"

cat > "$TMP_DIR/override.toml" <<'CONF'
[prune]
dangling_images = false
keep_volumes = true
log_level = "debug"
CONF

parse_config "$TMP_DIR/override.toml"
check "override images" "false" "$PRUNE_IMAGES"
check "override volumes" "true" "$PRUNE_VOLUMES"
check "override log level" "debug" "$PRUNE_LOG_LEVEL"

cat > "$TMP_DIR/unknown.toml" <<'CONF'
[prune]
confirm = true
mystery_key = "x"
stopped_containers = false
CONF

parse_config "$TMP_DIR/unknown.toml" 2>/dev/null
check "unknown key skipped" "false" "$PRUNE_CONTAINERS"

if parse_config "$TMP_DIR/missing.toml" 2>/dev/null; then
  FAIL=$((FAIL + 1))
  printf 'FAIL missing config should return non-zero\n' >&2
else
  PASS=$((PASS + 1))
fi

check "count empty" "0" "$(count_lines "")"
check "count three" "3" "$(count_lines "$(printf 'a\nb\nc\n')")"

mkdir -p "$TMP_DIR/bin"
cat > "$TMP_DIR/bin/docker" <<'STUB'
#!/usr/bin/env bash
case "$1" in
  images) printf 'sha256:aaa\nsha256:bbb\n' ;;
  ps) printf 'container-one\n' ;;
  *) exit 0 ;;
esac
STUB
chmod +x "$TMP_DIR/bin/docker"

out="$(PATH="$TMP_DIR/bin:$PATH" "$ROOT_DIR/bin/docker-prune" --dry-run --config "$ROOT_DIR/config/prune.toml")"
check "dry run plan" "plan: 2 dangling image(s), 1 stopped container(s)" "$(printf '%s\n' "$out" | head -n 1)"
check "dry run note" "dry-run: no changes made" "$(printf '%s\n' "$out" | tail -n 1)"

printf '%s passed, %s failed\n' "$PASS" "$FAIL"
if [ "$FAIL" -ne 0 ]; then
  exit 1
fi
