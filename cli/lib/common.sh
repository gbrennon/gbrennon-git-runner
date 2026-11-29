fjr_home() {
  printf '%s' "${FJR_HOME:-$HOME/.config/fjr}"
}


fjr_podman_socket() {
  printf '%s' "${FJR_PODMAN_SOCKET:-unix:///run/user/$(id -u)/podman/podman.sock}"
}

fjr_image() {
  printf '%s' "${FJR_IMAGE:-ghcr.io/catthehacker/ubuntu:act-latest}"
}

fjr_podman_bin() {
  printf '%s' "${FJR_PODMAN_BIN:-podman}"
}

fjr_require_podman() {
  if ! command -v "$(fjr_podman_bin)" >/dev/null; then
    echo "fjr: podman ('$(fjr_podman_bin)') is not on PATH; install it first" >&2
    return 1
  fi
}

fjr_workflows() {
  printf '%s' "${FJR_WORKFLOWS:-.forgejo/workflows}"
}

fjr_github_workflows() {
  printf '%s' "${FJR_GITHUB_WORKFLOWS:-.github/workflows}"
}

fjr_require_act() {
  if ! command -v act >/dev/null; then
    echo "fjr: act is not on PATH; install it first" >&2
    return 1
  fi
}

fjr_require_forgejo_runner() {
  if ! command -v forgejo-runner >/dev/null; then
    echo "fjr: forgejo-runner is not on PATH; install it first" >&2
    exit 1
  fi
}

fjr_require_workflows_dir() {
  local workflows_dir="${1:-}"
  if [ -z "$workflows_dir" ]; then
    workflows_dir="$(fjr_workflows)"
  fi
  if [ ! -d "$workflows_dir" ]; then
    echo "fjr: workflows dir '$workflows_dir' not found in $(pwd)" >&2
    exit 1
  fi
}

fjr_usage() {
  cat <<'USAGE'
fjr — run Forgejo Actions workflows locally and manage remote runners

Usage:
  fjr list                     List the jobs Forgejo would run
  fjr run [runner-args]        Run every workflow in the current repository
  fjr job JOB [args...]        Run a single job by id
  fjr github list              List GitHub workflow jobs
  fjr github run [runner-args] Run GitHub workflows locally
  fjr github job JOB [args...] Run one GitHub job by id
  fjr register NAME [options]  Register a runner on Forgejo via the API
  fjr register-all-repos NAME [options]  Register one runner for all user repos
  fjr list-targets             List registered runner targets
  fjr remove-target NAME       Remove a registered runner target
  fjr daemon                   Run one daemon for all registered targets
  fjr prune [--all] [--volumes]  Reclaim podman disk space (dangling by default)
  fjr gc [options]             Periodic garbage collection: prune stale podman
                             resources and the runner action cache

Register options:
  --instance URL   --scope user|org|repo|admin
  --owner OWNER    --repo REPO    --name RUNNER_NAME
  --description D  --token FORGEJO_PAT

Register-all-repos options:
  --instance URL   --name RUNNER_NAME   --description D   --token FORGEJO_PAT
  Uses the authenticated user's account-wide scope for repositories they own.

Environment overrides:
  FJR_HOME  FJR_PODMAN_SOCKET  FJR_WORKFLOWS  FJR_IMAGE  FJR_LABELS
  FJR_GC_KEEP  FJR_GC_ACT_TTL_DAYS  FJR_ACT_CACHE_DIR  FJR_GC_PRUNE_IMAGES
  FJR_GC_INTERVAL  FJR_GC_LOG  FJR_GITHUB_SYNC_INTERVAL
USAGE
}

fjr_usage_error() {
  echo "fjr: $1" >&2
  fjr_usage >&2
  exit 1
}
