#!/usr/bin/env bash

set -Eeuo pipefail

echo "Iniciando teste e deploy"

# Auxiliary functions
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

# Check for required commands
log "Verificando Docker"

if ! command_exists docker; then
    fail "Docker não está instalado"
fi

# Check repo root
repo_root="$(git rev-parse --show-toplevel)"
cd "$repo_root"

# Check for uncommitted changes
if [[ -n "$(git status --porcelain)" ]]; then
    fail "Existem alterações não commitadas"
fi

# Get current commit
commit="$(git rev-parse HEAD)"
short_commit="$(git rev-parse --short=12 HEAD)"

log "Commit selecionado: $short_commit"

run_tests() {
    log "Executando testes"
    pytest \
        --cov=smart_home_qa_harness \
        --cov-report=term-missing
}

deploy() {
    log "Deploy ainda não implementado"
}

main() {
    run_tests
    deploy
}

main "$@"