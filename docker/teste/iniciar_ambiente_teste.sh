#!/usr/bin/env bash
#' @title Inicialização do ambiente de teste integrado do gpc.ingestion
#'
#' @description
#' Sobe do zero o ambiente Docker do teste integrado do gpc.ingestion, prepara o Oracle de
#' teste e confere que cada serviço responde. No fim, o ambiente está pronto para
#' `docker/teste/executar_teste.R`.
#'
#' @details
#' ### Uso
#'
#' ```bash
#' bash docker/teste/iniciar_ambiente_teste.sh             # reaproveita camadas ja construidas
#' bash docker/teste/iniciar_ambiente_teste.sh --no-cache  # instala tudo do zero
#' ```
#'
#' Nada precisa estar instalado além do Docker: R, pacotes, DuckDB, extensões, Instant
#' Client e `ROracle` entram na construção da imagem `ludu`; Oracle e Valkey vêm das imagens
#' oficiais, baixadas pelo compose quando ausentes.
#'
#' ### Dependências
#'
#' | Componente | Origem |
#' | --- | --- |
#' | Docker Engine com Compose e BuildKit | máquina hospedeira |
#' | R 4.6.1 e pacotes do `_Setup.R`, inclusive `ROracle` | imagem `ludu` (`docker/Dockerfile`) |
#' | DuckDB 2.0.1 e extensões `quack`, `oracle`, `oraduck`, `encodings`, `yaml` | imagem `ludu` |
#' | Instant Client 19.32 (Basic e SDK) | imagem `ludu` |
#' | Servidores Quack `qk` e `im` | `quack_server/`, iniciados pelo contêiner `ludu` |
#' | Oracle Free 23 com o schema `BDQ` | imagem `gvenzl/oracle-free:23-slim` |
#' | Valkey 9.2.2 por socket Unix | imagem `valkey/valkey:9.2.2` e `valkey_server/` |
#' | `wc` | coreutils da imagem `ludu` |
#'
#' ### Etapas
#'
#' 1. Inicia o `dockerd` em segundo plano quando o Docker não responde (ambientes sem
#'    serviço do sistema) e espera até 60 s.
#' 1. Constrói a imagem `gpc-ingestion-teste-ludu:latest` a partir de `rocker/r-ver:4.6.1`
#'    (com `--no-cache --pull`, sem reaproveitar nada) e `--network host`, repassando
#'    `HTTPS_PROXY` e, quando existir, o certificado da cadeia do proxy como segredo
#'    `ca_extra` (variável `GI_CA_BUNDLE`; padrão `~/.ccr/ca-bundle.crt`).
#' 1. Baixa as imagens do Oracle e do Valkey e sobe `oracle`, `valkey` e `ludu` com
#'    `docker compose up --wait`.
#' 1. Espera até 60 s as portas 9494 (`qk`) e 9696 (`im`) dos servidores Quack.
#' 1. Recria as tabelas e os ZIPs de teste com `docker/teste/preparar_teste.R`.
#' 1. Confere os serviços com `docker/teste/conferir_ambiente.R`.
#'
#' Encerra com erro na primeira etapa que falhar.
#'
#' @references
#' Docker, Compose up. \url{https://docs.docker.com/reference/cli/docker/compose/up/}
#'
#' Docker, Build secrets. \url{https://docs.docker.com/build/building/secrets/}
#'
#' @md
#'
#' @author
#' {{< include /authors/authors.qmd >}}

set -euo pipefail

# ──────────────────────────────────────────────────────────────────────────────────────────────────
# SETUP
# ──────────────────────────────────────────────────────────────────────────────────────────────────

# Pasta docker/ do projeto, onde ficam o Dockerfile e o compose.yaml
v_path_docker="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Certificado da cadeia do proxy, entregue a construcao como segredo quando existir
v_path_ca_bundle="${GI_CA_BUNDLE:-${HOME}/.ccr/ca-bundle.crt}"

# Imagem do conteiner de processamento, com o nome que o compose espera
v_name_image_ludu="gpc-ingestion-teste-ludu:latest"

# Construcao sem cache quando o primeiro argumento e --no-cache
v_is_no_cache="false"
if [ "${1:-}" = "--no-cache" ]; then
  v_is_no_cache="true"
fi

# Log do dockerd iniciado por este script
v_path_log_dockerd="/tmp/dockerd.log"

# ──────────────────────────────────────────────────────────────────────────────────────────────────
# FUNCOES
# ──────────────────────────────────────────────────────────────────────────────────────────────────

# Inicia o dockerd quando o Docker nao responde e espera ate 60 s
test_env_start_dockerd() {
  if docker info > /dev/null 2>&1; then
    echo "Docker ativo."
    return 0
  fi
  echo "Iniciando o dockerd; log em ${v_path_log_dockerd}."
  (setsid nohup dockerd > "${v_path_log_dockerd}" 2>&1 &)
  timeout 60 bash -c 'until docker info > /dev/null 2>&1; do sleep 1; done'
}

# Constroi a imagem do ludu, com proxy e certificado quando houver
test_env_build_image_ludu() {
  local list_options_build=(--network host -t "${v_name_image_ludu}")
  if [ "${v_is_no_cache}" = "true" ]; then
    list_options_build+=(--no-cache --pull)
  fi
  if [ -s "${v_path_ca_bundle}" ]; then
    list_options_build+=(--secret "id=ca_extra,src=${v_path_ca_bundle}")
  fi
  if [ -n "${HTTPS_PROXY:-}" ]; then
    list_options_build+=(
      --build-arg "HTTPS_PROXY=${HTTPS_PROXY}"
      --build-arg "https_proxy=${HTTPS_PROXY}"
    )
  fi
  DOCKER_BUILDKIT=1 docker build "${list_options_build[@]}" "${v_path_docker}"
}

# Sobe os servicos e espera o Oracle e o Valkey saudaveis
test_env_start_services() {
  docker compose -f "${v_path_docker}/compose.yaml" pull oracle valkey
  docker compose -f "${v_path_docker}/compose.yaml" up -d --no-build --wait --wait-timeout 900
}

# Espera as portas dos servidores Quack qk e im dentro do ludu
test_env_wait_quack() {
  docker compose -f "${v_path_docker}/compose.yaml" exec -T ludu timeout 60 bash -c \
    'until ss -ltnH | grep -q ":9494 " && ss -ltnH | grep -q ":9696 "; do sleep 1; done'
  echo "Servidores Quack qk e im ativos."
}

# Recria as tabelas e os ZIPs do teste
test_env_prepare_test() {
  docker compose -f "${v_path_docker}/compose.yaml" exec -T ludu \
    Rscript docker/teste/preparar_teste.R
}

# Confere que cada servico responde
test_env_check_environment() {
  docker compose -f "${v_path_docker}/compose.yaml" exec -T ludu \
    Rscript docker/teste/conferir_ambiente.R
}

# ──────────────────────────────────────────────────────────────────────────────────────────────────
# EXECUCAO
# ──────────────────────────────────────────────────────────────────────────────────────────────────

test_env_start_dockerd
test_env_build_image_ludu
test_env_start_services
test_env_wait_quack
test_env_prepare_test
test_env_check_environment
echo "Ambiente pronto. Teste: docker compose exec ludu Rscript docker/teste/executar_teste.R"

####
## Fim
#
