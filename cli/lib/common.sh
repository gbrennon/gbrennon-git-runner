gbre_home() {
  printf '%s' "${GBRE_HOME:-$HOME/.config/gbre}"
}


gbre_podman_socket() {
  printf '%s' "${GBRE_PODMAN_SOCKET:-unix:///run/user/$(id -u)/podman/podman.sock}"
}

gbre_image() {
  printf '%s' "${GBRE_IMAGE:-ghcr.io/catthehacker/ubuntu:act-latest}"
}

gbre_podman_bin() {
  printf '%s' "${GBRE_PODMAN_BIN:-podman}"
}

gbre_require_podman() {
  if ! command -v "$(gbre_podman_bin)" >/dev/null; then
    echo "gbre: podman ('$(gbre_podman_bin)') is not on PATH; install it first" >&2
    return 1
  fi
}

gbre_workflows() {
  printf '%s' "${GBRE_WORKFLOWS:-.forgejo/workflows}"
}

gbre_github_workflows() {
  printf '%s' "${GBRE_GITHUB_WORKFLOWS:-.github/workflows}"
}

gbre_require_act() {
  if ! command -v act >/dev/null; then
    echo "gbre: act is not on PATH; install it first" >&2
    return 1
  fi
}

gbre_require_forgejo_runner() {
  if ! command -v forgejo-runner >/dev/null; then
    echo "gbre: forgejo-runner is not on PATH; install it first" >&2
    exit 1
  fi
}

gbre_require_workflows_dir() {
  local workflows_dir="${1:-}"
  if [ -z "$workflows_dir" ]; then
    workflows_dir="$(gbre_workflows)"
  fi
  if [ ! -d "$workflows_dir" ]; then
    echo "gbre: workflows dir '$workflows_dir' not found in $(pwd)" >&2
    exit 1
  fi
}

gbre_usage() {
  cat <<'USAGE'
gbre — run Forgejo Actions workflows locally and manage remote runners

Usage:
  gbre list                     List the jobs Forgejo would run
  gbre run [runner-args]        Run every workflow in the current repository
  gbre job JOB [args...]        Run a single job by id
  gbre github list              List GitHub workflow jobs
  gbre github run [runner-args] Run GitHub workflows locally
  gbre github job JOB [args...] Run one GitHub job by id
  gbre register NAME [options]  Register a runner on Forgejo via the API
  gbre register-all-repos NAME [options]  Register one runner for all user repos
  gbre list-targets             List registered runner targets
  gbre remove-target NAME       Remove a registered runner target
  gbre daemon                   Run one daemon for all registered targets
  gbre prune [--all] [--volumes]  Reclaim podman disk space (dangling by default)
  gbre gc [options]             Periodic garbage collection: prune stale podman
                             resources and the runner action cache

Register options:
  --instance URL   --scope user|org|repo|admin
  --owner OWNER    --repo REPO    --name RUNNER_NAME
  --description D  --token FORGEJO_PAT

Register-all-repos options:
  --instance URL   --name RUNNER_NAME   --description D   --token FORGEJO_PAT
  Uses the authenticated user's account-wide scope for repositories they own.

Environment overrides:
  GBRE_HOME  GBRE_PODMAN_SOCKET  GBRE_WORKFLOWS  GBRE_IMAGE  GBRE_LABELS
  GBRE_GC_KEEP  GBRE_GC_ACT_TTL_DAYS  GBRE_ACT_CACHE_DIR  GBRE_GC_PRUNE_IMAGES
  GBRE_GC_INTERVAL  GBRE_GC_LOG  GBRE_GITHUB_SYNC_INTERVAL
USAGE
}

gbre_usage_error() {
  echo "gbre: $1" >&2
  gbre_usage >&2
  exit 1
}
