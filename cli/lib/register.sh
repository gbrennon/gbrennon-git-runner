#!/usr/bin/env bash

gbre_json_field() {
  local json="$1"
  local field="$2"
  printf '%s' "$json" \
    | sed -n "s/.*\"$field\"[[:space:]]*:[[:space:]]*\"\([^\"]*\)\".*/\1/p"
}

gbre_default_labels() {
  printf '%s' "${GBRE_LABELS:-codeberg-tiny:docker://ghcr.io/catthehacker/ubuntu:act-latest}"
}

gbre_build_target_config() {
  printf 'name: %s\n' "$1"
  printf 'instance: %s\n' "$2"
  printf 'scope: %s\n' "$3"
  printf 'owner: %s\n' "$4"
  printf 'repo: %s\n' "$5"
  printf 'runner_name: %s\n' "$6"
  printf 'description: %s\n' "$7"
  printf 'uuid: %s\n' "$8"
  printf 'token: %s\n' "$9"
  printf 'labels: %s\n' "${10}"
}

gbre_require_register_args() {
  local specs=(
    "$1|missing target name"
    "$2|--instance required"
    "$3|--scope required"
    "$4|--name required"
    "$5|--token required (Forgejo PAT with write:actions scope)"
  )
  local spec
  for spec in "${specs[@]}"; do
    if [ -z "${spec%%|*}" ]; then
      echo "gbre register: ${spec#*|}" >&2
      return 1
    fi
  done
}

gbre_require_register_scope() {
  local scope="$1"
  local owner="$2"
  local repo="$3"
  case "$scope" in
    user | admin) return 0 ;;
    org)
      [ -n "$owner" ] && return 0
      echo "gbre register: --owner required for org scope" >&2
      return 1
      ;;
    repo)
      [ -n "$owner" ] && [ -n "$repo" ] && return 0
      echo "gbre register: --owner and --repo required for repo scope" >&2
      return 1
      ;;
    *)
      echo "gbre register: --scope must be user, org, repo, or admin" >&2
      return 1
      ;;
  esac
}

gbre_validate_register() {
  gbre_require_register_args "$1" "$2" "$3" "$6" "$8" || return 1
  gbre_require_register_scope "$3" "$4" "$5" || return 1
}
gbre_validate_register_all_repos() {
  local target="$1"
  local instance="$2"
  local runner_name="$3"
  local token="$4"
  local specs=(
    "$target|missing target name"
    "$instance|--instance required"
    "$runner_name|--name required"
    "$token|--token required (Forgejo PAT with write:actions scope)"
  )
  local spec
  for spec in "${specs[@]}"; do
    if [ -z "${spec%%|*}" ]; then
      echo "gbre register-all-repos: ${spec#*|}" >&2
      return 1
    fi
  done
}

gbre_perform_registration() {
  local name="$1" instance="$2" scope="$3" owner="$4" repo="$5"
  local runner_name="$6" description="$7" pat="$8"

  local response
  response="$(gbre_register_runner \
    "$instance" "$scope" "$pat" "$runner_name" "$description" "$owner" "$repo")" || {
    echo "gbre: runner registration request failed" >&2
    return 1
  }

  local uuid token
  uuid="$(gbre_json_field "$response" "uuid")"
  token="$(gbre_json_field "$response" "token")"
  if [ -z "$uuid" ] || [ -z "$token" ]; then
    gbre_report_registration_failure "$response"
    return 1
  fi

  local config
  config="$(gbre_build_target_config \
    "$name" "$instance" "$scope" "$owner" "$repo" \
    "$runner_name" "$description" "$uuid" "$token" "$(gbre_default_labels)")"
  gbre_write_target "$name" "$config"
  echo "gbre: registered target '$name' (uuid: $uuid)"
}

gbre_report_registration_failure() {
  local response="$1"
  local api_message
  api_message="$(gbre_json_field "$response" "message" | sed 's/\\n/; /g')"
  if [ -n "$api_message" ]; then
    echo "gbre: Forgejo API rejected the registration: $api_message" >&2
  else
    echo "gbre: registration response missing uuid or token" >&2
  fi
  echo "gbre: --token must be a Forgejo personal access token with the" >&2
  echo "     write:actions scope, not the runner token shown in the UI." >&2
}

gbre_register() {
  declare -A opts=()
  while [ $# -gt 0 ]; do
    case "$1" in
      --*) opts["${1#--}"]="${2:-}"; shift 2 ;;
      *) opts[target]="$1"; shift ;;
    esac
  done

  gbre_validate_register \
    "${opts[target]:-}" "${opts[instance]:-}" "${opts[scope]:-}" \
    "${opts[owner]:-}" "${opts[repo]:-}" "${opts[name]:-}" \
    "${opts[description]:-}" "${opts[token]:-}" || return 1

  gbre_perform_registration \
    "${opts[target]:-}" "${opts[instance]:-}" "${opts[scope]:-}" \
    "${opts[owner]:-}" "${opts[repo]:-}" "${opts[name]:-}" \
    "${opts[description]:-}" "${opts[token]:-}"
}

gbre_register_all_repos_cmd() {
  if [ "${1:-}" = "github" ]; then
    shift
    local group="${1:-}"
    [ -n "$group" ] || { echo "gbre register-all-repos github: missing target name" >&2; return 1; }
    shift
    declare -A github_opts=()
    while [ $# -gt 0 ]; do
      case "$1" in
        --token|--name|--labels)
          github_opts["${1#--}"]="${2:-}"; shift 2 ;;
        --token=*) github_opts[token]="${1#--token=}"; shift ;;
        --name=*) github_opts[name]="${1#--name=}"; shift ;;
        --labels=*) github_opts[labels]="${1#--labels=}"; shift ;;
        *) echo "gbre register-all-repos github: unknown option: $1" >&2; return 1 ;;
      esac
    done
    local github_token
    github_token="$(gbre_github_token "${github_opts[token]:-}")" || return 1
    gbre_github_register_all_repos "$group" "${github_opts[name]:-$group}" \
      "$github_token" "${github_opts[labels]:-}"
    return $?
  fi

  declare -A opts=()
  while [ $# -gt 0 ]; do
    case "$1" in
      --scope | --owner | --repo)
        echo "gbre register-all-repos: $1 is unsupported;" \
          "account-wide scope is always user" >&2
        return 1
        ;;
      --*) opts["${1#--}"]="${2:-}"; shift 2 ;;
      *) opts[target]="$1"; shift ;;
    esac
  done

  gbre_validate_register_all_repos \
    "${opts[target]:-}" "${opts[instance]:-}" "${opts[name]:-}" \
    "${opts[token]:-}" || return 1

  gbre_perform_registration \
    "${opts[target]:-}" "${opts[instance]:-}" "user" "" "" \
    "${opts[name]:-}" "${opts[description]:-}" "${opts[token]:-}"
}