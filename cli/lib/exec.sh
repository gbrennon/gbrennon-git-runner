gbre_list() {
  gbre_require_forgejo_runner
  gbre_require_workflows_dir
  DOCKER_HOST="$(gbre_podman_socket)" forgejo-runner exec \
    --workflows "$(gbre_workflows)" --list "$@"
}

gbre_run() {
  gbre_require_forgejo_runner
  gbre_require_workflows_dir
  DOCKER_HOST="$(gbre_podman_socket)" forgejo-runner exec \
    --workflows "$(gbre_workflows)" --image "$(gbre_image)" \
    --container-daemon-socket - "$@"
}

gbre_job() {
  if [ "$#" -lt 1 ]; then
    gbre_usage_error "job requires a job id"
  fi
  local job_id="$1"
  shift
  gbre_require_forgejo_runner
  gbre_require_workflows_dir
  DOCKER_HOST="$(gbre_podman_socket)" forgejo-runner exec \
    --workflows "$(gbre_workflows)" --image "$(gbre_image)" \
    --container-daemon-socket - --job "$job_id" "$@"
}
