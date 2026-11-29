#!/usr/bin/env bash

gbr_github_json_field() {
  local json="$1"
  local field="$2"
  jq -r --arg field "$field" '.[$field] // empty' <<< "$json"
}

gbr_github_current_user() {
  local token="$1"
  gbr_github_api_get "$token" "$(gbr_github_endpoint user)"
}

gbr_github_owned_repositories() {
  local token="$1"
  local page=1 response count
  while :; do
    response="$(gbr_github_api_get "$token" "$(gbr_github_endpoint repos "$page")")" || return 1
    count="$(jq 'length' <<< "$response")" || return 1
    jq -c '.[] | {owner: .owner.login, name: .name}' <<< "$response"
    [ "$count" -lt 100 ] && break
    page=$((page + 1))
  done
}

gbr_github_request_registration_token() {
  local token="$1"
  local owner="$2"
  local repo="$3"
  local response
  response="$(gbr_github_api_post "$token" "$(gbr_github_endpoint registration-token "$owner" "$repo")")" || return 1
  gbr_github_json_field "$response" token
}

gbr_github_target_name() {
  local group="$1"
  local repo="$2"
  printf '%s--%s' "$group" "$repo"
}

gbr_github_build_target_config() {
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

gbr_github_register_all_repos() {
  local group="$1"
  local runner_name="$2"
  local access_token="$3"
  local labels="${4:-${GBR_GITHUB_LABELS:-self-hosted,linux}}"
  local user_json owner repositories repo_json repo target registration_token failures=0 registered=0

  user_json="$(gbr_github_current_user "$access_token")" || {
    echo "gbr: GitHub current-user request failed" >&2
    return 1
  }
  owner="$(gbr_github_json_field "$user_json" login)"
  if [ -z "$owner" ]; then
    echo "gbr: GitHub current-user response missing login" >&2
    return 1
  fi

  repositories="$(gbr_github_owned_repositories "$access_token")" || {
    echo "gbr: GitHub repository listing failed" >&2
    return 1
  }
  while IFS= read -r repo_json; do
    [ -n "$repo_json" ] || continue
    repo="$(gbr_github_json_field "$repo_json" name)"
    target="$(gbr_github_target_name "$group" "$repo")"
    if ! registration_token="$(gbr_github_request_registration_token "$access_token" "$owner" "$repo")" || [ -z "$registration_token" ]; then
      echo "gbr: GitHub runner registration failed for $owner/$repo" >&2
      failures=$((failures + 1))
      continue
    fi
    gbr_write_target "$target" "$(gbr_github_build_target_config "$target" "$owner" "$repo" "$runner_name" "$registration_token" "$access_token" "$labels")"
    echo "gbr: registered GitHub target '$target'"
    registered=$((registered + 1))
  done <<< "$repositories"

  echo "gbr: registered $registered GitHub repository runner(s)" >&2
  [ "$failures" -eq 0 ]
}
