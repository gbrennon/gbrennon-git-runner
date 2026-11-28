#!/usr/bin/env bash

fjr_github_json_field() {
  local json="$1"
  local field="$2"
  jq -r --arg field "$field" '.[$field] // empty' <<< "$json"
}

fjr_github_current_user() {
  local token="$1"
  fjr_github_api_get "$token" "$(fjr_github_endpoint user)"
}

fjr_github_owned_repositories() {
  local token="$1"
  local page=1 response count
  while :; do
    response="$(fjr_github_api_get "$token" "$(fjr_github_endpoint repos "$page")")" || return 1
    count="$(jq 'length' <<< "$response")" || return 1
    jq -c '.[] | {owner: .owner.login, name: .name}' <<< "$response"
    [ "$count" -lt 100 ] && break
    page=$((page + 1))
  done
}

fjr_github_request_registration_token() {
  local token="$1"
  local owner="$2"
  local repo="$3"
  local response
  response="$(fjr_github_api_post "$token" "$(fjr_github_endpoint registration-token "$owner" "$repo")")" || return 1
  fjr_github_json_field "$response" token
}

fjr_github_target_name() {
  local group="$1"
  local repo="$2"
  printf '%s--%s' "$group" "$repo"
}

fjr_github_build_target_config() {
  local target="$1" owner="$2" repo="$3" runner_name="$4"
  local registration_token="$5" access_token="$6" labels="$7"
  cat <<EOF
name: $target
provider: github
instance: https://github.com
scope: repo
owner: $owner
repo: $repo
runner_name: $runner_name
registration_token: $registration_token
access_token: $access_token
labels: $labels
EOF
}

fjr_github_register_all_repos() {
  local group="$1"
  local runner_name="$2"
  local access_token="$3"
  local labels="${4:-${FJR_GITHUB_LABELS:-self-hosted,linux}}"
  local user_json owner repositories repo_json repo target registration_token failures=0 registered=0

  user_json="$(fjr_github_current_user "$access_token")" || {
    echo "fjr: GitHub current-user request failed" >&2
    return 1
  }
  owner="$(fjr_github_json_field "$user_json" login)"
  if [ -z "$owner" ]; then
    echo "fjr: GitHub current-user response missing login" >&2
    return 1
  fi

  repositories="$(fjr_github_owned_repositories "$access_token")" || {
    echo "fjr: GitHub repository listing failed" >&2
    return 1
  }
  while IFS= read -r repo_json; do
    [ -n "$repo_json" ] || continue
    repo="$(fjr_github_json_field "$repo_json" name)"
    target="$(fjr_github_target_name "$group" "$repo")"
    if ! registration_token="$(fjr_github_request_registration_token "$access_token" "$owner" "$repo")" || [ -z "$registration_token" ]; then
      echo "fjr: GitHub runner registration failed for $owner/$repo" >&2
      failures=$((failures + 1))
      continue
    fi
    fjr_write_target "$target" "$(fjr_github_build_target_config "$target" "$owner" "$repo" "$runner_name" "$registration_token" "$access_token" "$labels")"
    echo "fjr: registered GitHub target '$target'"
    registered=$((registered + 1))
  done <<< "$repositories"

  echo "fjr: registered $registered GitHub repository runner(s)" >&2
  [ "$failures" -eq 0 ]
}
