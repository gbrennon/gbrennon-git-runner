gbr_list() {
  gbr_require_forgejo_runner
  gbr_require_workflows_dir
  DOCKER_HOST="$(gbr_podman_socket)" forgejo-runner exec \
    --workflows "$(gbr_workflows)" --list "$@"
}

gbr_run() {
  gbr_require_forgejo_runner
  gbr_require_workflows_dir
  DOCKER_HOST="$(gbr_podman_socket)" forgejo-runner exec \
    --workflows "$(gbr_workflows)" --image "$(gbr_image)" \
    --container-daemon-socket - "$@"
}

gbr_job() {
  if [ "$#" -lt 1 ]; then
    gbr_usage_error "job requires a job id"
  fi
  local job_id="$1"
  shift
  gbr_require_forgejo_runner
  gbr_require_workflows_dir
  DOCKER_HOST="$(gbr_podman_socket)" forgejo-runner exec \
    --workflows "$(gbr_workflows)" --image "$(gbr_image)" \
    --container-daemon-socket - --job "$job_id" "$@"
}
