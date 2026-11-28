#!/usr/bin/env bash

fjr_github_api_base() {
  printf '%s' "${FJR_GITHUB_API:-https://api.github.com}"
}

fjr_github_endpoint() {
  local resource="$1"
  local owner="${2:-}"
  local repo="${3:-}"
  local page="${2:-1}"
  local base
  base="$(fjr_github_api_base)"

  case "$resource" in
    user)
      printf '%s/user' "$base"
      ;;
    repos)
      printf '%s/user/repos?affiliation=owner&per_page=100&page=%s' "$base" "$page"
      ;;
    registration-token)
      printf '%s/repos/%s/%s/actions/runners/registration-token' "$base" "$owner" "$repo"
      ;;
    remove-token)
      printf '%s/repos/%s/%s/actions/runners/remove-token' "$base" "$owner" "$repo"
      ;;
    *)
      echo "fjr: unknown GitHub API resource '$resource'" >&2
      return 1
      ;;
  esac
}

fjr_github_api_get() {
  local token="$1"
  local endpoint="$2"
  curl -sS \
    -H "Accept: application/vnd.github+json" \
    -H "X-GitHub-Api-Version: 2022-11-28" \
    -H "$(fjr_github_auth_header "$token")" \
    "$endpoint"
}

fjr_github_api_post() {
  local token="$1"
  local endpoint="$2"
  curl -sS -X POST \
    -H "Accept: application/vnd.github+json" \
    -H "X-GitHub-Api-Version: 2022-11-28" \
    -H "$(fjr_github_auth_header "$token")" \
    "$endpoint"
}
