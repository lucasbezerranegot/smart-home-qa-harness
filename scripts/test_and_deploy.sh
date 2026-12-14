#!/usr/bin/env bash

set -Eeuo pipefail

deploy_host="${DEPLOY_HOST:-pi@192.168.11.211}"
deploy_dir="${DEPLOY_DIR:-/home/pi/projects/smart-home-qa-harness}"
image_name="${IMAGE_NAME:-smart-home-qa-harness}"
dry_run=false

usage() {
    cat <<EOF
Uso: $0 [--dry-run]

Sem opções, testa e publica o HEAD, que deve ser o commit mais recente de
origin/main. Com --dry-run, executa os testes e consulta o Pi sem alterá-lo.

Variáveis opcionais:
  DEPLOY_HOST  Destino SSH (padrão: $deploy_host)
  DEPLOY_DIR   Repositório no Pi (padrão: $deploy_dir)
  IMAGE_NAME   Nome da imagem Docker (padrão: $image_name)
EOF
}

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
        if [[ "$dry_run" == true ]]; then
            log "AVISO: dry-run executado com alterações locais"
        else
            fail "Existem alterações locais não commitadas"
        fi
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
        ssh "$deploy_host" bash -s -- "$deploy_dir" <<'REMOTE_SCRIPT'
set -Eeuo pipefail
deploy_dir="$1"

[[ -d "$deploy_dir/.git" ]] || {
    printf 'ERRO: repositório remoto não encontrado: %s\n' "$deploy_dir" >&2
    exit 1
}

cd "$deploy_dir"
git rev-parse HEAD
REMOTE_SCRIPT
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
    log "Confirmando que o commit pertence à main remota"

    git fetch origin main ||
        fail "Não foi possível atualizar origin/main"

    git merge-base --is-ancestor "$commit" origin/main ||
        fail "O commit $short_commit não pertence a origin/main"

    if [[ "$commit" != "$(git rev-parse origin/main)" ]]; then
        fail "O commit local não é o commit mais recente de origin/main"
    fi
}

update_remote_repository() {
    log "Atualizando repositório em $deploy_host"

    ssh "$deploy_host" bash -s -- \
        "$deploy_dir" "$commit" <<'REMOTE_SCRIPT'

set -Eeuo pipefail

deploy_dir="$1"
expected_commit="$2"

cd "$deploy_dir" ||
    exit 1

if [[ -n "$(git status --porcelain)" ]]; then
    printf 'ERRO: existem alterações locais no servidor\n' >&2
    exit 1
fi

git fetch origin main
git switch main
git merge --ff-only origin/main

actual_commit="$(git rev-parse HEAD)"

if [[ "$actual_commit" != "$expected_commit" ]]; then
    printf 'ERRO: commit remoto diferente do esperado\n' >&2
    printf 'Esperado: %s\n' "$expected_commit" >&2
    printf 'Atual:    %s\n' "$actual_commit" >&2
    exit 1
fi
REMOTE_SCRIPT
}

build_remote_image() {
    log "Construindo imagem $image_name:$short_commit"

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
    printf 'ERRO: recusando build de um commit diferente\n' >&2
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
    log "Validando imagem $image_name:$short_commit"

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
    printf 'ERRO: a imagem não corresponde ao commit esperado\n' >&2
    exit 1
fi

docker run --rm "$version_tag" \
    python -c 'import smart_home_qa_harness; print("Importação da aplicação: OK")'
REMOTE_SCRIPT
}

promote_remote_image() {
    log "Promovendo imagem validada para runtime"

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
    printf 'ERRO: recusando promover uma imagem inesperada\n' >&2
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
    printf 'ERRO: verificação final da imagem runtime falhou\n' >&2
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
            fail "Opção desconhecida: $1"
            ;;
    esac

    if (( $# > 1 )); then
        usage >&2
        fail "Informe no máximo uma opção"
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
        log "Dry-run concluído; nenhuma alteração remota foi realizada"
        return
    fi

    if [[ -n "$(git status --porcelain)" ]]; then
        fail "O repositório local foi modificado durante os testes"
    fi

    update_remote_repository
    build_remote_image
    smoke_test_remote_image
    promote_remote_image

    log "Deploy concluído: $short_commit está na imagem $image_name:runtime"
}

main "$@"
