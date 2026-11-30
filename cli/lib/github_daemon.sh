#!/usr/bin/env bash

gbre_github_sync_interval() {
  printf '%s' "${GBRE_GITHUB_SYNC_INTERVAL:-1h}"
}

gbre_github_sync_group() {
  local group="$1" runner_name="$2" access_token="$3"
  local labels="${4:-${GBRE_GITHUB_LABELS:-self-hosted,linux}}"
  local owner="${5:-}" repositories repo_json repo target registration_token content
  if [ -z "$owner" ]; then
    local existing
    while IFS= read -r existing; do
      case "$existing" in
        "$group"--*)
          content="$(gbre_read_target "$existing")"
          owner="$(gbre_target_field "$content" owner)"
          [ -n "$owner" ] && break
          ;;
      esac
    done < <(gbre_github_target_names)
  fi

  repositories="$(gbre_github_owned_repositories "$access_token")" || return 1
  while IFS= read -r repo_json; do
    [ -n "$repo_json" ] || continue
    repo="$(gbre_github_json_field "$repo_json" name)"
    target="$(gbre_github_target_name "$group" "$repo")"
    if [ -f "$(gbre_target_file "$target")" ]; then
      continue
    fi
    registration_token="$(gbre_github_request_registration_token "$access_token" "$owner" "$repo")" || {
      echo "gbre: GitHub runner registration failed for $group/$repo" >&2
      continue
    }
    [ -n "$registration_token" ] || continue
    gbre_write_target "$target" "$(gbre_github_build_target_config "$target" "$owner" "$repo" "$runner_name" "$registration_token" "$access_token" "$labels")"
    echo "gbre: registered new GitHub target '$target'" >&2
  done <<< "$repositories"
}

gbre_github_target_names() {
  local name content
  while IFS= read -r name; do
    [ -n "$name" ] || continue
    content="$(gbre_read_target "$name")"
    [ "$(gbre_target_field "$content" provider)" = "github" ] && printf '%s\n' "$name"
  done < <(gbre_list_targets)
  return 0
}

gbre_github_runner_dir() {
  printf '%s/github-runners/%s' "$(gbre_home)" "$1"
}

gbre_github_runner_arch() {
  case "$(uname -m)" in
    x86_64) printf 'x64' ;;
    aarch64|arm64) printf 'arm64' ;;
    armv7l) printf 'arm' ;;
    *) echo "gbre: unsupported GitHub runner architecture '$(uname -m)'" >&2; return 1 ;;
  esac
}

gbre_github_runner_asset_url() {
  local arch="$1"
  local release_json="$2"
  jq -r --arg arch "$arch" \
    '.assets[] | select(.name | test("^actions-runner-linux-" + $arch + ".*\\.tar\\.gz$")) | .browser_download_url' \
    <<< "$release_json" | head -n1
}

gbre_github_install_runner() {
  local target="$1"
  local runner_dir release_json download_url
  runner_dir="$(gbre_github_runner_dir "$target")"
  mkdir -p "$runner_dir"
  release_json="$(curl -fsSL -H 'Accept: application/vnd.github+json' \
    https://api.github.com/repos/actions/runner/releases/latest)" || return 1
  download_url="$(gbre_github_runner_asset_url "$(gbre_github_runner_arch)" "$release_json")"
  [ -n "$download_url" ] || { echo "gbre: no GitHub runner release for this architecture" >&2; return 1; }
  local archive
  archive="$(mktemp)"
  curl -fsSL "$download_url" -o "$archive" || { rm -f "$archive"; return 1; }
  tar -xzf "$archive" -C "$runner_dir"
  rm -f "$archive"
}

gbre_github_prepare_runner() {
  local target="$1"
  local content runner_dir owner repo runner_name registration_token labels
  content="$(gbre_read_target "$target")"
  runner_dir="$(gbre_github_runner_dir "$target")"
  owner="$(gbre_target_field "$content" owner)"
  repo="$(gbre_target_field "$content" repo)"
  runner_name="$(gbre_target_field "$content" runner_name)"
  registration_token="$(gbre_target_field "$content" registration_token)"
  labels="$(gbre_target_field "$content" labels)"

  [ -x "$runner_dir/run.sh" ] || gbre_github_install_runner "$target" || return 1
  if [ ! -f "$runner_dir/.runner" ]; then
    (cd "$runner_dir" && ./config.sh --unattended \
      --url "https://github.com/$owner/$repo" \
      --token "$registration_token" \
      --name "$runner_name" \
      --labels "$labels" \
      --work _work)
  fi
}

gbre_github_runner_process() {
  local target="$1"
  (cd "$(gbre_github_runner_dir "$target")" && GIT_CONFIG_GLOBAL=/dev/null ./run.sh)
}

gbre_github_start_runner() {
  local target="$1"
  gbre_github_prepare_runner "$target" || return 1
  gbre_github_runner_process "$target"
}

gbre_github_groups() {
  local name group seen=""
  while IFS= read -r name; do
    [ -n "$name" ] || continue
    group="${name%%--*}"
    case " $seen " in
      *" $group "*) continue ;;
    esac
    printf '%s\n' "$group"
    seen="$seen $group"
  done < <(gbre_github_target_names)
}

gbre_github_daemon() {
  local names="$(gbre_github_target_names)"
  [ -n "$names" ] || return 0
  local pids=() name pid sync_interval
  sync_interval="$(gbre_github_sync_interval)"
  trap 'for pid in "${pids[@]}"; do kill "$pid" 2>/dev/null || true; done' RETURN
  while IFS= read -r name; do
    [ -n "$name" ] || continue
    gbre_github_start_runner "$name" &
    pids+=("$!")
  done <<< "$names"

  case "$sync_interval" in
    ""|0|off|OFF|no|NO|never|NEVER|false|FALSE|disabled|DISABLED)
      wait "${pids[@]}"
      return
      ;;
  esac

  while sleep "$sync_interval"; do
    local group first_target content owner runner_name access_token labels
    while IFS= read -r group; do
      [ -n "$group" ] || continue
      first_target="$(gbre_github_target_names | awk -v prefix="$group--" 'index($0, prefix) == 1 { print; exit }')"
      [ -n "$first_target" ] || continue
      content="$(gbre_read_target "$first_target")"
      owner="$(gbre_target_field "$content" owner)"
      runner_name="$(gbre_target_field "$content" runner_name)"
      access_token="$(gbre_target_field "$content" access_token)"
      labels="$(gbre_target_field "$content" labels)"
      gbre_github_sync_group "$group" "$runner_name" "$access_token" "$labels" "$owner" || true
    done < <(gbre_github_groups)

    local current_names="$(gbre_github_target_names)"
    while IFS= read -r name; do
      [ -n "$name" ] || continue
      case " $names " in
        *" $name "*) ;;
        *)
          gbre_github_start_runner "$name" &
          pids+=("$!")
          names="$names $name"
          ;;
      esac
    done <<< "$current_names"
  done
}
