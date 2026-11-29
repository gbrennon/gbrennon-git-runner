#!/usr/bin/env bash
set -euo pipefail

gbre_resolve_repo_root() {
  cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/.."
  pwd
}

gbre_choose_share_dir() {
  printf '%s' "${GBRE_HOME:-$HOME/.local/share/gbre}"
}

gbre_choose_bin_dir() {
  printf '%s' "${GBRE_BIN_DIR:-$HOME/.local/bin}"
}

gbre_is_own_symlink() {
  local bin_dir="$1" share_dir="$2"
  [ -L "$bin_dir/gbre" ] && [ "$(readlink "$bin_dir/gbre")" = "$share_dir/gbre" ]
}

gbre_backup_foreign_cli() {
  local bin_dir="$1" share_dir="$2"
  if gbre_is_own_symlink "$bin_dir" "$share_dir"; then
    return
  fi
  if [ -e "$bin_dir/gbre" ] || [ -L "$bin_dir/gbre" ]; then
    mv "$bin_dir/gbre" "$bin_dir/gbre.bak"
  fi
}

gbre_copy_cli_into_share_dir() {
  local repo_root="$1" share_dir="$2"
  mkdir -p "$share_dir/lib"
  install -m 755 "$repo_root/cli/gbre" "$share_dir/gbre"
  cp "$repo_root/cli/lib/"*.sh "$share_dir/lib/"
}

gbre_link_cli_in_bin_dir() {
  local share_dir="$1" bin_dir="$2"
  mkdir -p "$bin_dir"
  ln -sfn "$share_dir/gbre" "$bin_dir/gbre"
}

gbre_verify_installed_cli() {
  local bin_dir="$1"
  local resolved
  resolved="$(PATH="$bin_dir:$PATH" command -v gbre || true)"
  if [ -z "$resolved" ]; then
    echo "gbre: install failed; 'gbre' is not resolvable with $bin_dir on PATH" >&2
    exit 1
  fi
  PATH="$bin_dir:$PATH" gbre --help >/dev/null
}

gbre_print_path_notice() {
  local bin_dir="$1"
  case ":$PATH:" in
    *":$bin_dir:"*) ;;
    *) echo "gbre: $bin_dir is not on PATH; add it with: export PATH=\"$bin_dir:\$PATH\"" ;;
  esac
}

gbre_install_main() {
  local repo_root share_dir bin_dir
  repo_root="$(gbre_resolve_repo_root)"
  share_dir="$(gbre_choose_share_dir)"
  bin_dir="$(gbre_choose_bin_dir)"
  gbre_backup_foreign_cli "$bin_dir" "$share_dir"
  gbre_copy_cli_into_share_dir "$repo_root" "$share_dir"
  gbre_link_cli_in_bin_dir "$share_dir" "$bin_dir"
  gbre_verify_installed_cli "$bin_dir"
  gbre_print_path_notice "$bin_dir"
  echo "gbre: installed $(readlink -f "$bin_dir/gbre")"
}

gbre_install_main
