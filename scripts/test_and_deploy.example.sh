#!/usr/bin/env bash

set -Eeuo pipefail

deploy_host="${DEPLOY_HOST:-pi@raspberrypi.local}"
deploy_dir="${DEPLOY_DIR:-/home/pi/projects/smart-home-qa-harness}"
image_name="${IMAGE_NAME:-smart-home-qa-harness}"
dry_run=false

usage() {
    cat <<EOF
Usage: $0 [--dry-run]

Without options, test and deploy HEAD, which must be the latest origin/main
commit. With --dry-run, run the tests and inspect the Pi without changing it.

Optional environment variables:
  DEPLOY_HOST  SSH destination (default: $deploy_host)
  DEPLOY_DIR   Repository on the Pi (default: $deploy_dir)
  IMAGE_NAME   Docker image name (default: $image_name)
EOF
}

log() {
    printf '\n==> %s\n' "$*"
}

fail() {
    printf 'ERROR: %s\n' "$*" >&2
    exit 1
}

command_exists() {
    command -v "$1" >/dev/null 2>&1
}

check_requirements() {
    log "Checking required tools"

    command_exists git ||
        fail "Git is not installed"

    command_exists docker ||
        fail "Docker is not installed"

    command_exists ssh ||
        fail "SSH is not installed"
}

check_repository() {
    log "Checking local repository"

    repo_root="$(git rev-parse --show-toplevel 2>/dev/null)" ||
        fail "Run this script from inside the repository"

    cd "$repo_root"

    if [[ -n "$(git status --porcelain)" ]]; then
        if [[ "$dry_run" == true ]]; then
            log "WARNING: running dry-run with local changes"
        else
            fail "The local worktree has uncommitted changes"
        fi
    fi

    commit="$(git rev-parse HEAD)"
    short_commit="$(git rev-parse --short=12 HEAD)"

    log "Local commit: $short_commit"
}

run_tests() {
    log "Running tests on Python 3.12 with Docker"

    docker run --rm \
        --user "$(id -u):$(id -g)" \
        --env HOME=/tmp \
        --volume "$repo_root:/app" \
        --workdir /app \
        python:3.12-slim \
        sh -c '
            python -m venv /tmp/qa-venv &&
            /tmp/qa-venv/bin/python -m pip install -q -r requirements-dev.txt &&
            /tmp/qa-venv/bin/python -m pytest \
                --cov=smart_home_qa_harness \
                --cov-report=term-missing
        '
}

inspect_remote() {
    log "Inspecting $deploy_host"

    remote_commit="$(
        ssh "$deploy_host" bash -s -- "$deploy_dir" <<'REMOTE_SCRIPT'
set -Eeuo pipefail
deploy_dir="$1"

[[ -d "$deploy_dir/.git" ]] || {
    printf 'ERROR: remote repository not found: %s\n' "$deploy_dir" >&2
    exit 1
}

cd "$deploy_dir"
git rev-parse HEAD
REMOTE_SCRIPT
    )" || fail "Could not inspect the deployment host"

    log "Commit on deployment host: ${remote_commit:0:12}"

    if [[ "$remote_commit" == "$commit" ]]; then
        log "The deployment host is already on the local commit"
    else
        log "The deployment host is on a different commit"
        printf 'Local:    %s\n' "$commit"
        printf 'Remote:   %s\n' "$remote_commit"
    fi
}

confirm_commit_main() {
    log "Confirming the commit is the latest remote main"

    git fetch origin main ||
        fail "Could not fetch origin/main"

    git merge-base --is-ancestor "$commit" origin/main ||
        fail "Commit $short_commit is not contained in origin/main"

    if [[ "$commit" != "$(git rev-parse origin/main)" ]]; then
        fail "The local commit is not the latest origin/main commit"
    fi
}

update_remote_repository() {
    log "Updating repository on $deploy_host"

    ssh "$deploy_host" bash -s -- \
        "$deploy_dir" "$commit" <<'REMOTE_SCRIPT'

set -Eeuo pipefail

deploy_dir="$1"
expected_commit="$2"

cd "$deploy_dir" ||
    exit 1

if [[ -n "$(git status --porcelain)" ]]; then
    printf 'ERROR: the deployment worktree has local changes\n' >&2
    exit 1
fi

git fetch origin main
git switch main
git merge --ff-only origin/main

actual_commit="$(git rev-parse HEAD)"

if [[ "$actual_commit" != "$expected_commit" ]]; then
    printf 'ERROR: remote commit differs from the expected commit\n' >&2
    printf 'Expected: %s\n' "$expected_commit" >&2
    printf 'Actual:   %s\n' "$actual_commit" >&2
    exit 1
fi
REMOTE_SCRIPT
}

build_remote_image() {
    log "Building image $image_name:$short_commit"

    ssh "$deploy_host" bash -s -- \
        "$deploy_dir" "$commit" "$short_commit" "$image_name" <<'REMOTE_SCRIPT'
set -Eeuo pipefail

deploy_dir="$1"
expected_commit="$2"
short_commit="$3"
image_name="$4"
version_tag="${image_name}:${short_commit}"

cd "$deploy_dir"

actual_commit="$(git rev-parse HEAD)"
if [[ "$actual_commit" != "$expected_commit" ]]; then
    printf 'ERROR: refusing to build a different commit\n' >&2
    exit 1
fi

docker build \
    --file Dockerfile.runtime \
    --label "org.opencontainers.image.revision=${expected_commit}" \
    --tag "$version_tag" \
    .
REMOTE_SCRIPT
}

smoke_test_remote_image() {
    log "Validating image $image_name:$short_commit"

    ssh "$deploy_host" bash -s -- \
        "$commit" "$short_commit" "$image_name" <<'REMOTE_SCRIPT'
set -Eeuo pipefail

expected_commit="$1"
short_commit="$2"
image_name="$3"
version_tag="${image_name}:${short_commit}"

revision="$(
    docker image inspect "$version_tag" \
        --format '{{ index .Config.Labels "org.opencontainers.image.revision" }}'
)"

if [[ "$revision" != "$expected_commit" ]]; then
    printf 'ERROR: image does not match the expected commit\n' >&2
    exit 1
fi

docker run --rm "$version_tag" \
    python -c 'import smart_home_qa_harness; print("Application import: OK")'
REMOTE_SCRIPT
}

promote_remote_image() {
    log "Promoting validated image to runtime"

    ssh "$deploy_host" bash -s -- \
        "$commit" "$short_commit" "$image_name" <<'REMOTE_SCRIPT'
set -Eeuo pipefail

expected_commit="$1"
short_commit="$2"
image_name="$3"
version_tag="${image_name}:${short_commit}"
candidate_tag="${image_name}:candidate"
runtime_tag="${image_name}:runtime"
rollback_tag="${image_name}:rollback"

revision="$(
    docker image inspect "$version_tag" \
        --format '{{ index .Config.Labels "org.opencontainers.image.revision" }}'
)"

if [[ "$revision" != "$expected_commit" ]]; then
    printf 'ERROR: refusing to promote an unexpected image\n' >&2
    exit 1
fi

docker tag "$version_tag" "$candidate_tag"

if docker image inspect "$runtime_tag" >/dev/null 2>&1; then
    docker tag "$runtime_tag" "$rollback_tag"
fi

docker tag "$version_tag" "$runtime_tag"

runtime_revision="$(
    docker image inspect "$runtime_tag" \
        --format '{{ index .Config.Labels "org.opencontainers.image.revision" }}'
)"

if [[ "$runtime_revision" != "$expected_commit" ]]; then
    printf 'ERROR: final runtime image verification failed\n' >&2
    exit 1
fi
REMOTE_SCRIPT
}

parse_arguments() {
    case "${1:-}" in
        "") ;;
        --dry-run) dry_run=true ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            usage >&2
            fail "Unknown option: $1"
            ;;
    esac

    if (( $# > 1 )); then
        usage >&2
        fail "Provide at most one option"
    fi
}

main() {
    parse_arguments "$@"
    check_requirements
    check_repository

    if [[ "$dry_run" == false ]]; then
        confirm_commit_main
    fi

    run_tests
    inspect_remote

    if [[ "$dry_run" == true ]]; then
        log "Dry-run complete; no remote changes were made"
        return
    fi

    if [[ -n "$(git status --porcelain)" ]]; then
        fail "The local repository was modified during the tests"
    fi

    update_remote_repository
    build_remote_image
    smoke_test_remote_image
    promote_remote_image

    log "Deployment complete: $short_commit is in image $image_name:runtime"
}

main "$@"
