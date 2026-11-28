#!/usr/bin/env bash

fjr_github_target_names() {
  local name content
  while IFS= read -r name; do
    [ -n "$name" ] || continue
    content="$(fjr_read_target "$name")"
    [ "$(fjr_target_field "$content" provider)" = "github" ] && printf '%s\n' "$name"
  done < <(fjr_list_targets)
}

fjr_github_runner_dir() {
  printf '%s/github-runners/%s' "$(fjr_home)" "$1"
}

fjr_github_runner_arch() {
  case "$(uname -m)" in
    x86_64) printf 'x64' ;;
    aarch64|arm64) printf 'arm64' ;;
    armv7l) printf 'arm' ;;
    *) echo "fjr: unsupported GitHub runner architecture '$(uname -m)'" >&2; return 1 ;;
  esac
}

fjr_github_install_runner() {
  local target="$1"
  local runner_dir release_json download_url
  runner_dir="$(fjr_github_runner_dir "$target")"
  mkdir -p "$runner_dir"
  release_json="$(curl -fsSL -H 'Accept: application/vnd.github+json' \
    https://api.github.com/repos/actions/runner/releases/latest)" || return 1
  download_url="$(jq -r --arg arch "$(fjr_github_runner_arch)" \
    '.assets[] | select(.name | test("actions-runner-linux-" + $arch + "\\.tar\\.gz$")) | .browser_download_url' \
    <<< "$release_json" | head -n1)"
  [ -n "$download_url" ] || { echo "fjr: no GitHub runner release for this architecture" >&2; return 1; }
  local archive
  archive="$(mktemp)"
  curl -fsSL "$download_url" -o "$archive" || { rm -f "$archive"; return 1; }
  tar -xzf "$archive" -C "$runner_dir"
  rm -f "$archive"
}

fjr_github_prepare_runner() {
  local target="$1"
  local content runner_dir owner repo runner_name registration_token labels
  content="$(fjr_read_target "$target")"
  runner_dir="$(fjr_github_runner_dir "$target")"
  owner="$(fjr_target_field "$content" owner)"
  repo="$(fjr_target_field "$content" repo)"
  runner_name="$(fjr_target_field "$content" runner_name)"
  registration_token="$(fjr_target_field "$content" registration_token)"
  labels="$(fjr_target_field "$content" labels)"

  [ -x "$runner_dir/run.sh" ] || fjr_github_install_runner "$target" || return 1
  if [ ! -f "$runner_dir/.runner" ]; then
    (cd "$runner_dir" && ./config.sh --unattended \
      --url "https://github.com/$owner/$repo" \
      --token "$registration_token" \
      --name "$runner_name" \
      --labels "$labels" \
      --work _work)
  fi
}

fjr_github_runner_process() {
  local target="$1"
  (cd "$(fjr_github_runner_dir "$target")" && ./run.sh)
}

fjr_github_start_runner() {
  local target="$1"
  fjr_github_prepare_runner "$target" || return 1
  fjr_github_runner_process "$target"
}

fjr_github_daemon() {
  local names="$(fjr_github_target_names)"
  [ -n "$names" ] || return 0
  local pids=() name pid
  trap 'for pid in "${pids[@]}"; do kill "$pid" 2>/dev/null || true; done' RETURN
  while IFS= read -r name; do
    [ -n "$name" ] || continue
    fjr_github_start_runner "$name" &
    pids+=("$!")
  done <<< "$names"
  wait "${pids[@]}"
}
