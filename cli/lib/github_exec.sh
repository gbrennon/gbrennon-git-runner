#!/usr/bin/env bash

gbre_github_act_args() {
  printf '%s\n' \
    --workflows "$(gbre_github_workflows)" \
    --container-daemon-socket - \
    -P "ubuntu-latest=$(gbre_image)" \
    -P "self-hosted=$(gbre_image)" \
    -P "linux=$(gbre_image)"
}

gbre_github_list() {
  gbre_require_act || return 1
  gbre_require_workflows_dir "$(gbre_github_workflows)"
  local args=(--workflows "$(gbre_github_workflows)" --container-daemon-socket -
    -P "ubuntu-latest=$(gbre_image)" -P "self-hosted=$(gbre_image)"
    -P "linux=$(gbre_image)" --list)
  DOCKER_HOST="$(gbre_podman_socket)" act "${args[@]}" "$@"
}

gbre_github_run() {
  gbre_require_act || return 1
  gbre_require_workflows_dir "$(gbre_github_workflows)"
  local args=(--workflows "$(gbre_github_workflows)" --container-daemon-socket -
    -P "ubuntu-latest=$(gbre_image)" -P "self-hosted=$(gbre_image)"
    -P "linux=$(gbre_image)")
  DOCKER_HOST="$(gbre_podman_socket)" act "${args[@]}" "$@"
}

gbre_github_job() {
  if [ "$#" -lt 1 ]; then
    echo "gbre github job: job requires a job id" >&2
    return 1
  fi
  local job_id="$1"
  shift
  gbre_require_act || return 1
  gbre_require_workflows_dir "$(gbre_github_workflows)"
  local args=(--workflows "$(gbre_github_workflows)" --container-daemon-socket -
    -P "ubuntu-latest=$(gbre_image)" -P "self-hosted=$(gbre_image)"
    -P "linux=$(gbre_image)" --job "$job_id")
  DOCKER_HOST="$(gbre_podman_socket)" act "${args[@]}" "$@"
}
