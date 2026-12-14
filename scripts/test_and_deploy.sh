#!/usr/bin/env bash

set -Eeuo pipefail

deploy_host="${DEPLOY_HOST:-pi@192.168.11.211}"
deploy_dir="${DEPLOY_DIR:-/home/pi/projects/smart-home-qa-harness}"

log() {
    printf '\n==> %s\n' "$*"
}

fail() {
    printf 'ERRO: %s\n' "$*" >&2
    exit 1
}

command_exists() {
    command -v "$1" >/dev/null 2>&1
}

check_requirements() {
    log "Verificando ferramentas necessárias"

    command_exists git ||
        fail "Git não está instalado"

    command_exists docker ||
        fail "Docker não está instalado"

    command_exists ssh ||
        fail "SSH não está instalado"
}

check_repository() {
    log "Verificando repositório local"

    repo_root="$(git rev-parse --show-toplevel 2>/dev/null)" ||
        fail "Execute o script dentro do repositório"

    cd "$repo_root"

    if [[ -n "$(git status --porcelain)" ]]; then
        fail "Existem alterações locais não commitadas"
    fi

    commit="$(git rev-parse HEAD)"
    short_commit="$(git rev-parse --short=12 HEAD)"

    log "Commit local: $short_commit"
}

run_tests() {
    log "Executando testes no Python 3.12 com Docker"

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
    log "Consultando $deploy_host"

    remote_commit="$(
        ssh "$deploy_host" \
            "cd '$deploy_dir' && git rev-parse HEAD"
    )" || fail "Não foi possível consultar o servidor"

    log "Commit no servidor: ${remote_commit:0:12}"

    if [[ "$remote_commit" == "$commit" ]]; then
        log "O servidor já está no commit local"
    else
        log "O servidor está em um commit diferente"
        printf 'Local:    %s\n' "$commit"
        printf 'Servidor: %s\n' "$remote_commit"
    fi
}

confirm_commit_main() {
    git fetch origin main
    git merge-base --is-ancestor "$commit" origin/main
}

main() {
    check_requirements
    check_repository
    run_tests
    inspect_remote

    log "Verificação concluída; nenhuma alteração remota foi realizada"
}

main "$@"