#!/usr/bin/env bash

gbre_github_token() {
  local explicit="${1:-}"
  if [ -n "$explicit" ]; then
    printf '%s' "$explicit"
    return 0
  fi
  if [ -n "${GITHUB_TOKEN:-}" ]; then
    printf '%s' "$GITHUB_TOKEN"
    return 0
  fi
  if command -v gh >/dev/null 2>&1; then
    gh auth token 2>/dev/null
    return $?
  fi
  echo "gbre: GitHub authentication required; pass --token, set GITHUB_TOKEN, or run 'gh auth login'" >&2
  return 1
}

gbre_github_auth_header() {
  printf 'Authorization: Bearer %s' "$1"
}
