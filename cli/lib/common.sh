gbr_home() {
  printf '%s' "${GBR_HOME:-$HOME/.config/gbr}"
}


gbr_podman_socket() {
  printf '%s' "${GBR_PODMAN_SOCKET:-unix:///run/user/$(id -u)/podman/podman.sock}"
}

gbr_image() {
  printf '%s' "${GBR_IMAGE:-ghcr.io/catthehacker/ubuntu:act-latest}"
}

gbr_podman_bin() {
  printf '%s' "${GBR_PODMAN_BIN:-podman}"
}

gbr_require_podman() {
  if ! command -v "$(gbr_podman_bin)" >/dev/null; then
    echo "gbr: podman ('$(gbr_podman_bin)') is not on PATH; install it first" >&2
    return 1
  fi
}

gbr_workflows() {
  printf '%s' "${GBR_WORKFLOWS:-.forgejo/workflows}"
}

gbr_github_workflows() {
  printf '%s' "${GBR_GITHUB_WORKFLOWS:-.github/workflows}"
}

gbr_require_act() {
  if ! command -v act >/dev/null; then
    echo "gbr: act is not on PATH; install it first" >&2
    return 1
  fi
}

gbr_require_forgejo_runner() {
  if ! command -v forgejo-runner >/dev/null; then
    echo "gbr: forgejo-runner is not on PATH; install it first" >&2
    exit 1
  fi
}

gbr_require_workflows_dir() {
  local workflows_dir="${1:-}"
  if [ -z "$workflows_dir" ]; then
    workflows_dir="$(gbr_workflows)"
  fi
  if [ ! -d "$workflows_dir" ]; then
    echo "gbr: workflows dir '$workflows_dir' not found in $(pwd)" >&2
    exit 1
  fi
}

gbr_usage() {
  cat <<'USAGE'
gbr — run Forgejo Actions workflows locally and manage remote runners

Usage:
  gbr list                     List the jobs Forgejo would run
  gbr run [runner-args]        Run every workflow in the current repository
  gbr job JOB [args...]        Run a single job by id
  gbr github list              List GitHub workflow jobs
  gbr github run [runner-args] Run GitHub workflows locally
  gbr github job JOB [args...] Run one GitHub job by id
  gbr register NAME [options]  Register a runner on Forgejo via the API
  gbr register-all-repos NAME [options]  Register one runner for all user repos
  gbr list-targets             List registered runner targets
  gbr remove-target NAME       Remove a registered runner target
  gbr daemon                   Run one daemon for all registered targets
  gbr prune [--all] [--volumes]  Reclaim podman disk space (dangling by default)
  gbr gc [options]             Periodic garbage collection: prune stale podman
                             resources and the runner action cache

Register options:
  --instance URL   --scope user|org|repo|admin
  --owner OWNER    --repo REPO    --name RUNNER_NAME
  --description D  --token FORGEJO_PAT

Register-all-repos options:
  --instance URL   --name RUNNER_NAME   --description D   --token FORGEJO_PAT
  Uses the authenticated user's account-wide scope for repositories they own.

Environment overrides:
  GBR_HOME  GBR_PODMAN_SOCKET  GBR_WORKFLOWS  GBR_IMAGE  GBR_LABELS
  GBR_GC_KEEP  GBR_GC_ACT_TTL_DAYS  GBR_ACT_CACHE_DIR  GBR_GC_PRUNE_IMAGES
  GBR_GC_INTERVAL  GBR_GC_LOG  GBR_GITHUB_SYNC_INTERVAL
USAGE
}

gbr_usage_error() {
  echo "gbr: $1" >&2
  gbr_usage >&2
  exit 1
}
