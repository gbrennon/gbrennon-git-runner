#!/usr/bin/env bash
set -euo pipefail

gbr_resolve_repo_root() {
  cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/.."
  pwd
}

gbr_choose_share_dir() {
  printf '%s' "${GBR_HOME:-$HOME/.local/share/gbr}"
}

gbr_choose_bin_dir() {
  printf '%s' "${GBR_BIN_DIR:-$HOME/.local/bin}"
}

gbr_is_own_symlink() {
  local bin_dir="$1" share_dir="$2"
  [ -L "$bin_dir/gbr" ] && [ "$(readlink "$bin_dir/gbr")" = "$share_dir/gbr" ]
}

gbr_backup_foreign_cli() {
  local bin_dir="$1" share_dir="$2"
  if gbr_is_own_symlink "$bin_dir" "$share_dir"; then
    return
  fi
  if [ -e "$bin_dir/gbr" ] || [ -L "$bin_dir/gbr" ]; then
    mv "$bin_dir/gbr" "$bin_dir/gbr.bak"
  fi
}

gbr_copy_cli_into_share_dir() {
  local repo_root="$1" share_dir="$2"
  mkdir -p "$share_dir/lib"
  install -m 755 "$repo_root/cli/gbr" "$share_dir/gbr"
  cp "$repo_root/cli/lib/"*.sh "$share_dir/lib/"
}

gbr_link_cli_in_bin_dir() {
  local share_dir="$1" bin_dir="$2"
  mkdir -p "$bin_dir"
  ln -sfn "$share_dir/gbr" "$bin_dir/gbr"
}

gbr_verify_installed_cli() {
  local bin_dir="$1"
  local resolved
  resolved="$(PATH="$bin_dir:$PATH" command -v gbr || true)"
  if [ -z "$resolved" ]; then
    echo "gbr: install failed; 'gbr' is not resolvable with $bin_dir on PATH" >&2
    exit 1
  fi
  PATH="$bin_dir:$PATH" gbr --help >/dev/null
}

gbr_print_path_notice() {
  local bin_dir="$1"
  case ":$PATH:" in
    *":$bin_dir:"*) ;;
    *) echo "gbr: $bin_dir is not on PATH; add it with: export PATH=\"$bin_dir:\$PATH\"" ;;
  esac
}

gbr_install_main() {
  local repo_root share_dir bin_dir
  repo_root="$(gbr_resolve_repo_root)"
  share_dir="$(gbr_choose_share_dir)"
  bin_dir="$(gbr_choose_bin_dir)"
  gbr_backup_foreign_cli "$bin_dir" "$share_dir"
  gbr_copy_cli_into_share_dir "$repo_root" "$share_dir"
  gbr_link_cli_in_bin_dir "$share_dir" "$bin_dir"
  gbr_verify_installed_cli "$bin_dir"
  gbr_print_path_notice "$bin_dir"
  echo "gbr: installed $(readlink -f "$bin_dir/gbr")"
}

gbr_install_main
