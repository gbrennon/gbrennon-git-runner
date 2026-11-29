#!/usr/bin/env bash

gbre_github_json_field() {
  local json="$1"
  local field="$2"
  jq -r --arg field "$field" '.[$field] // empty' <<< "$json"
}

gbre_github_current_user() {
  local token="$1"
  gbre_github_api_get "$token" "$(gbre_github_endpoint user)"
}

gbre_github_repo_max_age_years() {
  printf '%s' "${GBRE_GITHUB_REPO_MAX_AGE_YEARS:-2}"
}

gbre_github_repo_cutoff_date() {
  if [ -n "${GBRE_GITHUB_REPO_CUTOFF_DATE:-}" ]; then
    printf '%s' "$GBRE_GITHUB_REPO_CUTOFF_DATE"
    return
  fi
  date -u -d "$(gbre_github_repo_max_age_years) years ago" +%Y-%m-%d
}

gbre_github_repo_is_recent() {
  local created_at="${1:-}"
  local cutoff
  [ "$(gbre_github_repo_max_age_years)" = "0" ] && return 0
  [ -n "$created_at" ] || return 0
  cutoff="$(gbre_github_repo_cutoff_date)"
  [[ "${created_at%%T*}" > "$cutoff" || "${created_at%%T*}" == "$cutoff" ]]
}

gbre_github_owned_repositories() {
  local token="$1"
  local page=1 response count repo_json created_at
  while :; do
    response="$(gbre_github_api_get "$token" "$(gbre_github_endpoint repos "$page")")" || return 1
    count="$(jq 'length' <<< "$response")" || return 1
    while IFS= read -r repo_json; do
      [ -n "$repo_json" ] || continue
      created_at="$(gbre_github_json_field "$repo_json" created_at)"
      gbre_github_repo_is_recent "$created_at" || continue
      printf '%s\n' "$repo_json"
    done < <(jq -c '.[] | {owner: .owner.login, name: .name, created_at: .created_at}' <<< "$response")
    [ "$count" -lt 100 ] && break
    page=$((page + 1))
  done
}

gbre_github_request_registration_token() {
  local token="$1"
  local owner="$2"
  local repo="$3"
  local response
  response="$(gbre_github_api_post "$token" "$(gbre_github_endpoint registration-token "$owner" "$repo")")" || return 1
  gbre_github_json_field "$response" token
}

gbre_github_target_name() {
  local group="$1"
  local repo="$2"
  printf '%s--%s' "$group" "$repo"
}

gbre_github_build_target_config() {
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

gbre_github_register_all_repos() {
  local group="$1"
  local runner_name="$2"
  local access_token="$3"
  local labels="${4:-${GBRE_GITHUB_LABELS:-self-hosted,linux}}"
  local user_json owner repositories repo_json repo target registration_token failures=0 registered=0

  user_json="$(gbre_github_current_user "$access_token")" || {
    echo "gbre: GitHub current-user request failed" >&2
    return 1
  }
  owner="$(gbre_github_json_field "$user_json" login)"
  if [ -z "$owner" ]; then
    echo "gbre: GitHub current-user response missing login" >&2
    return 1
  fi

  repositories="$(gbre_github_owned_repositories "$access_token")" || {
    echo "gbre: GitHub repository listing failed" >&2
    return 1
  }
  while IFS= read -r repo_json; do
    [ -n "$repo_json" ] || continue
    repo="$(gbre_github_json_field "$repo_json" name)"
    target="$(gbre_github_target_name "$group" "$repo")"
    if ! registration_token="$(gbre_github_request_registration_token "$access_token" "$owner" "$repo")" || [ -z "$registration_token" ]; then
      echo "gbre: GitHub runner registration failed for $owner/$repo" >&2
      failures=$((failures + 1))
      continue
    fi
    gbre_write_target "$target" "$(gbre_github_build_target_config "$target" "$owner" "$repo" "$runner_name" "$registration_token" "$access_token" "$labels")"
    echo "gbre: registered GitHub target '$target'"
    registered=$((registered + 1))
  done <<< "$repositories"

  echo "gbre: registered $registered GitHub repository runner(s)" >&2
  [ "$failures" -eq 0 ]
}
