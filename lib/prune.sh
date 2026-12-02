#!/usr/bin/env bash
# shellcheck shell=bash
#
# Shared helpers for docker-prune. Sourced by bin/docker-prune and tests.

PRUNE_CONFIRM="true"
PRUNE_IMAGES="true"
PRUNE_CONTAINERS="true"
PRUNE_VOLUMES="false"
PRUNE_LOG_LEVEL="info"

reset_defaults() {
  PRUNE_CONFIRM="true"
  PRUNE_IMAGES="true"
  PRUNE_CONTAINERS="true"
  PRUNE_VOLUMES="false"
  PRUNE_LOG_LEVEL="info"
}

log() {
  local level="$1"
  shift
  if [ "$level" = "debug" ] && [ "$PRUNE_LOG_LEVEL" != "debug" ]; then
    return 0
  fi
  printf '%s: %s\n' "$level" "$*" >&2
}

die() {
  log error "$*"
  exit 2
}

trim() {
  local value="$1"
  value="${value#"${value%%[![:space:]]*}"}"
  value="${value%"${value##*[![:space:]]}"}"
  printf '%s' "$value"
}

strip_comment() {
  printf '%s' "${1%%#*}"
}

count_lines() {
  local text="$1"
  if [ -z "$text" ]; then
    printf '0'
    return 0
  fi
  printf '%s\n' "$text" | grep -c '.'
}

docker_cmd() {
  docker "$@"
}

list_dangling_images() {
  docker_cmd images --filter dangling=true --quiet
}

list_stopped_containers() {
  docker_cmd ps --filter status=exited --quiet
}

validate_setting() {
  local key="$1"
  local value="$2"
  case "$key" in
    log_level)
      case "$value" in
        debug|info|warn) return 0 ;;
        *) return 1 ;;
      esac
      ;;
    *)
      case "$value" in
        true|false) return 0 ;;
        *) return 1 ;;
      esac
      ;;
  esac
}

apply_setting() {
  local section="$1"
  local key="$2"
  local value="$3"
  if [ -n "$section" ] && [ "$section" != "prune" ]; then
    return 0
  fi
  case "$key" in
    confirm) PRUNE_CONFIRM="$value" ;;
    dangling_images) PRUNE_IMAGES="$value" ;;
    stopped_containers) PRUNE_CONTAINERS="$value" ;;
    keep_volumes) PRUNE_VOLUMES="$value" ;;
    log_level) PRUNE_LOG_LEVEL="$value" ;;
    *)
      log warn "ignoring unknown key: $key"
      return 0
      ;;
  esac
  validate_setting "$key" "$value"
}

parse_config() {
  local file="$1"
  if [ ! -f "$file" ]; then
    return 1
  fi
  reset_defaults
  local raw line key value section
  section=""
  while IFS= read -r raw || [ -n "$raw" ]; do
    line="$(strip_comment "$raw")"
    line="$(trim "$line")"
    if [ -z "$line" ]; then
      continue
    fi
    if [ "${line:0:1}" = "[" ] && [ "${line: -1}" = "]" ]; then
      section="${line:1:${#line}-2}"
      section="$(trim "$section")"
      continue
    fi
    case "$line" in
      *=*) ;;
      *) return 1 ;;
    esac
    key="$(trim "${line%%=*}")"
    value="$(trim "${line#*=}")"
    value="$(printf '%s' "$value" | tr -d '"')"
    apply_setting "$section" "$key" "$value" || return 1
  done < "$file"
  return 0
}

confirm_run() {
  if [ ! -t 0 ]; then
    log warn "no terminal attached; pass --yes to confirm"
    return 1
  fi
  local reply
  printf 'prune these resources? [y/N] ' >&2
  read -r reply || return 1
  case "$reply" in
    y|Y|yes|YES) return 0 ;;
    *) return 1 ;;
  esac
}
